#import "pet_engine.h"
#import "speech_bubble.h"
#import "yarn_ball.h"
#import "window_perch.h"
#import <QuartzCore/QuartzCore.h>

static NSString *first_name(const PetDefinition *def) {
    NSString *n = @(def->display_name);
    if (def->is_mascot) return n;
    NSRange r = [n rangeOfString:@" "];
    return r.location == NSNotFound ? n : [n substringToIndex:r.location];
}

static double frand(double a, double b) { return a + (b - a) * (arc4random_uniform(1000000) / 1000000.0); }

double pe_power_fps(double fps, BOOL dragging, BOOL lowPower, NSProcessInfoThermalState thermal) {
    if (fps <= 0 || dragging) return fps;
    /* heat comes from CPU work, so critical heat drops every rate, even if that starts the cheap cursor poll */
    if (thermal >= NSProcessInfoThermalStateCritical) return 1;
    if (!lowPower && thermal < NSProcessInfoThermalStateSerious) return fps;
    /* halving a rate below PE_TICK_POLL_FPS would start the separate cursor poll: more wakeups, not fewer */
    double lowest = fps >= PE_TICK_POLL_FPS ? PE_TICK_POLL_FPS : 1;
    return MAX(lowest, fps / 2);
}

const char *pe_power_reason(BOOL lowPower, NSProcessInfoThermalState thermal) {
    if (thermal >= NSProcessInfoThermalStateSerious) return "Hot";
    return lowPower ? "Low Power" : NULL;
}

@implementation PetEngine {
    NSMutableArray<Pet *> *_pets;
    YarnBall *_yarn;
    dispatch_source_t _timer;
    BOOL _suspended, _displayAsleep, _sessionInactive, _screenLocked, _yarnMoving, _lowPower;
    NSProcessInfoThermalState _thermal;
    double _lastScreenRefresh;
    id _rideMonitor;
    double _rideUntil, _rideFastUntil, _rideCheckAt; /* DBL_MAX while the button is down in another app */
    double _interval, _lastTick, _nextAutoQuote, _socialCooldown;
    NSRect _scrFrame[8], _scrVis[8];
    int _nScreens;
}

- (instancetype)init {
    if ((self = [super init])) {
        _pets = [NSMutableArray array];
        _scale = 3; _perching = YES; _cadence = PE_CADENCE_OCCASIONAL; _mePetId = @"rohit";
        _timer = dispatch_source_create(DISPATCH_SOURCE_TYPE_TIMER, 0, 0, dispatch_get_main_queue());
        __weak PetEngine *ws = self;
        dispatch_source_set_event_handler(_timer, ^{ [ws tick]; });
        _suspended = YES; /* created suspended */
        NSNotificationCenter *wc = NSWorkspace.sharedWorkspace.notificationCenter;
        [wc addObserver:self selector:@selector(displaySlept:) name:NSWorkspaceScreensDidSleepNotification object:nil];
        [wc addObserver:self selector:@selector(displayWoke:) name:NSWorkspaceScreensDidWakeNotification object:nil];
        [wc addObserver:self selector:@selector(sessionResigned:) name:NSWorkspaceSessionDidResignActiveNotification object:nil];
        [wc addObserver:self selector:@selector(sessionActivated:) name:NSWorkspaceSessionDidBecomeActiveNotification object:nil];
        NSDistributedNotificationCenter *dc = NSDistributedNotificationCenter.defaultCenter;
        [dc addObserver:self selector:@selector(screenLocked:) name:@"com.apple.screenIsLocked" object:nil];
        [dc addObserver:self selector:@selector(screenUnlocked:) name:@"com.apple.screenIsUnlocked" object:nil];
        [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(screensChanged:)
                                                   name:NSApplicationDidChangeScreenParametersNotification object:nil];
        [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(powerChanged:)
                                                   name:NSProcessInfoThermalStateDidChangeNotification object:nil];
        if (@available(macOS 12.0, *))
            [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(powerChanged:)
                                                       name:NSProcessInfoPowerStateDidChangeNotification object:nil];
        [self readPowerState];
        [self scheduleAutoQuote];
        pw_overlay_setup(self);
    }
    return self;
}

#pragma mark - Preferences

- (void)loadPreferences {
    NSUserDefaults *d = NSUserDefaults.standardUserDefaults;
    int s = (int)[d integerForKey:@"Scale"];
    if (s >= 2 && s <= 4) _scale = s;
    if ([d objectForKey:@"Cadence"]) _cadence = (PECadence)[d integerForKey:@"Cadence"];
    if ([d objectForKey:@"Perching"]) _perching = [d boolForKey:@"Perching"];
    _quiet = [d boolForKey:@"Quiet"];
    if ([d stringForKey:@"MePetId"]) _mePetId = [d stringForKey:@"MePetId"];
    NSArray *ids = [d arrayForKey:@"ActivePets"];
    [self setActivePets:ids ?: @[ @"string-cat", _mePetId ]];
}

- (void)savePreferences {
    if (!_persist) return;
    NSUserDefaults *d = NSUserDefaults.standardUserDefaults;
    [d setInteger:_scale forKey:@"Scale"];
    [d setInteger:_cadence forKey:@"Cadence"];
    [d setBool:_perching forKey:@"Perching"];
    [d setBool:_quiet forKey:@"Quiet"];
    [d setObject:[self activeIds] forKey:@"ActivePets"];
}

- (void)setScale:(int)scale {
    if (scale < 2 || scale > 4) return;
    _scale = scale;
    for (Pet *p in _pets) { [p setScale:scale]; [self dropPet:p]; }
    [_yarn setScale:scale];
    [self savePreferences];
    [self updateCadence];
}
- (void)setCadence:(PECadence)c { _cadence = c; [self scheduleAutoQuote]; [self savePreferences]; }
- (void)setPerching:(BOOL)p {
    _perching = p;
    if (!p) for (Pet *pet in _pets) if (pet->perched) [self dropPet:pet];
    [self savePreferences];
    [self updateCadence];
}
- (void)setQuiet:(BOOL)q { _quiet = q; if (q) for (Pet *p in _pets) [p.bubble hide]; [self savePreferences]; }

#pragma mark - Roster

- (NSArray<NSString *> *)activeIds {
    NSMutableArray *a = [NSMutableArray array];
    for (Pet *p in _pets) [a addObject:@(p->def->id)];
    return a;
}

- (Pet *)petWithId:(NSString *)pid {
    for (Pet *p in _pets) if (strcmp(p->def->id, pid.UTF8String) == 0) return p;
    return nil;
}

- (BOOL)isActive:(NSString *)pid { return [self petWithId:pid] != nil; }

- (Pet *)addPet:(NSString *)pid at:(NSPoint)origin {
    const PetDefinition *def = pet_find_by_id(pid.UTF8String);
    if (!def || !def->sprite || [self petWithId:pid]) return nil;
    Pet *p = [[Pet alloc] initWithDefinition:def scale:_scale];
    p->x = origin.x; p->y = origin.y;
    p->facingLeft = arc4random_uniform(2);
    [_pets addObject:p];
    if (def->is_mascot && !_yarn) {
        _yarn = [[YarnBall alloc] initWithScale:_scale];
        [_yarn placeAt:NSMakePoint(origin.x + [p size].width * 1.5, origin.y)];
        [_yarn placeAt:NSMakePoint(_yarn->x, [_yarn floorY])]; /* spawn resting on the floor: no startup bounce */
        [_yarn render];
        _yarnMoving = NO;
    }
    [p render];
    [self updateCadence];
    return p;
}

- (NSPoint)spawnPoint {
    NSRect vis = NSScreen.mainScreen.visibleFrame;
    double w = 28.0 * _scale;
    return NSMakePoint(frand(NSMinX(vis) + w, NSMaxX(vis) - 2 * w), NSMaxY(vis) - 40.0 * _scale);
}

- (void)removePet:(Pet *)p {
    BOOL mascot = p->def->is_mascot;
    [p dismiss];
    [_pets removeObject:p];
    if (mascot && _yarn) { [_yarn dismiss]; _yarn = nil; _yarnMoving = NO; }
    [self savePreferences];
    [self updateCadence];
}

- (void)togglePet:(NSString *)pid {
    Pet *p = [self petWithId:pid];
    if (p) [self removePet:p];
    else [self addPet:pid at:[self spawnPoint]];
    [self savePreferences];
}

- (void)setActivePets:(NSArray<NSString *> *)ids {
    for (Pet *p in [_pets copy])
        if (![ids containsObject:@(p->def->id)]) [self removePet:p];
    for (NSString *pid in ids)
        if (![self petWithId:pid]) [self addPet:pid at:[self spawnPoint]];
    [self savePreferences];
}

#pragma mark - Screen / lock handling

/* Three independent suspend reasons: any one set keeps the timer suspended (0 wakeups). */
- (BOOL)hidden { return _displayAsleep || _sessionInactive || _screenLocked; }
- (void)displaySlept:(NSNotification *)n { (void)n; _displayAsleep = YES; [self updateCadence]; }
- (void)displayWoke:(NSNotification *)n { (void)n; _displayAsleep = NO; [self updateCadence]; }
- (void)sessionResigned:(NSNotification *)n { (void)n; _sessionInactive = YES; [self updateCadence]; }
- (void)sessionActivated:(NSNotification *)n { (void)n; _sessionInactive = NO; [self updateCadence]; }
- (void)screenLocked:(NSNotification *)n { (void)n; _screenLocked = YES; [self updateCadence]; }
- (void)screenUnlocked:(NSNotification *)n { (void)n; _screenLocked = NO; [self updateCadence]; }
- (void)screensChanged:(NSNotification *)n { (void)n; [self refreshScreens]; pw_overlay_rebuild(); [_yarn invalidateScreens]; for (Pet *p in _pets) [self dropPet:p]; _yarnMoving = YES; [self updateCadence]; }

#pragma mark - Low Power Mode / heat

- (void)readPowerState {
    NSProcessInfo *pi = NSProcessInfo.processInfo;
    _thermal = pi.thermalState;
    _lowPower = NO;
    if (@available(macOS 12.0, *)) _lowPower = pi.lowPowerModeEnabled;
}
/* both notifications can arrive on any thread: re-read on the main queue, where the engine runs */
- (void)powerChanged:(NSNotification *)n {
    (void)n;
    __weak PetEngine *ws = self;
    dispatch_async(dispatch_get_main_queue(), ^{ [ws readPowerState]; [ws updateCadence]; });
}
- (NSString *)powerReason {
    const char *r = pe_power_reason(_lowPower, _thermal);
    return r ? @(r) : nil;
}

#pragma mark - Timer cadence

- (void)updateCadence {
    pw_tx_flush();
    double fps = 0;
    BOOL dragging = NO;
    BOOL perched = ![self hidden] && [self anyPerched];
    if (![self hidden] && _pets.count > 0) {
        fps = 1.0;
        if (_yarnMoving) fps = MAX(fps, (_yarn && [_yarn airborne]) ? 24 : 12);
        for (Pet *p in _pets) {
            if (p->behavior == PB_DRAG) dragging = YES;
            switch (p->behavior) {
                case PB_DRAG: case PB_FALL: fps = MAX(fps, 24); break;
                case PB_WALK: case PB_CHEER: case PB_SPECIAL: fps = MAX(fps, 12); break;
                case PB_IDLE: case PB_SIT: case PB_LOOK: fps = MAX(fps, 3); break;
                case PB_SLEEP: break;
            }
        }
        double now = CACurrentMediaTime();
        if (perched && now < _rideUntil) {
            BOOL fast = now < _rideFastUntil;
            fps = MAX(fps, fast ? PE_RIDE_FPS : PE_TICK_POLL_FPS);
            if (fast) dragging = YES; /* user-driven like a drag: Low Power and heat keep the rate */
        }
    }
    [self watchWindowDrags:perched];
    fps = pe_power_fps(fps, dragging, _lowPower, _thermal);
    _currentFPS = fps;
    if (fps == 0) {
        pw_overlay_monitor_stop(); /* 0 pets or hidden: no cursor poll */
        if (!_suspended) { dispatch_suspend(_timer); _suspended = YES; }
        _interval = 0;
        return;
    }
    double interval = 1.0 / fps;
    if (interval != _interval) {
        _interval = interval;
        double leeway = fps >= 48 ? 0.002 : fps >= 24 ? 0.008 : fps >= 12 ? 0.015 : fps >= 8 ? 0.025 : fps >= 3 ? 0.075 : 0.200;
        dispatch_source_set_timer(_timer, dispatch_time(DISPATCH_TIME_NOW, (int64_t)(interval * NSEC_PER_SEC)),
                                  (uint64_t)(interval * NSEC_PER_SEC), (uint64_t)(leeway * NSEC_PER_SEC));
    }
    /* hover checks ride on a fast enough sim tick; slower ticks run the dedicated cursor poll */
    pw_overlay_monitor_start(fps < PE_TICK_POLL_FPS);
    if (_suspended) { _lastTick = CACurrentMediaTime(); _suspended = NO; dispatch_resume(_timer); }
}

#pragma mark - Geometry

- (void)refreshScreens {
    _nScreens = 0;
    for (NSScreen *sc in NSScreen.screens) {
        if (_nScreens >= 8) break;
        _scrFrame[_nScreens] = sc.frame; _scrVis[_nScreens] = sc.visibleFrame; _nScreens++;
    }
}

- (NSRect)visibleFrameFor:(Pet *)p {
    if (_nScreens == 0) [self refreshScreens];
    CGSize sz = [p size];
    NSPoint c = NSMakePoint(p->x + sz.width / 2, p->y + sz.height / 2);
    int best = 0;
    double bd = DBL_MAX;
    for (int i = 0; i < _nScreens; i++) {
        if (NSPointInRect(c, _scrFrame[i])) return _scrVis[i];
        double dx = MAX(0, MAX(NSMinX(_scrFrame[i]) - c.x, c.x - NSMaxX(_scrFrame[i])));
        double dy = MAX(0, MAX(NSMinY(_scrFrame[i]) - c.y, c.y - NSMaxY(_scrFrame[i])));
        if (dx + dy < bd) { bd = dx + dy; best = i; }
    }
    return _nScreens ? _scrVis[best] : NSScreen.mainScreen.visibleFrame;
}

- (double)groundFor:(Pet *)p { return p->perched ? p->perchTop : NSMinY([self visibleFrameFor:p]); }

- (void)dropPet:(Pet *)p {
    if (p->behavior == PB_DRAG) return;
    p->perched = NO;
    p->behavior = PB_FALL;
    p.anim = PET_ANIM_DRAG;
}

#pragma mark - Behaviors

- (void)enter:(Pet *)p behavior:(PetBehavior)b duration:(double)d {
    p->behavior = b;
    p->stateTime = d;
    p->chasing = NO;
    static const PetAnimState map[] = { PET_ANIM_DRAG, PET_ANIM_IDLE, PET_ANIM_IDLE, PET_ANIM_WALK, PET_ANIM_SIT,
                                        PET_ANIM_CHEER, PET_ANIM_SLEEP, PET_ANIM_DRAG, PET_ANIM_SPECIAL };
    p.anim = map[b];
}

- (void)chooseNext:(Pet *)p {
    if (_lastTick - _lastScreenRefresh > 10) { _lastScreenRefresh = _lastTick; [self refreshScreens]; [_yarn invalidateScreens]; }
    if (_benchMode == 1) { [self enter:p behavior:PB_WALK duration:30]; return; }
    if (_benchMode == 2) { [self enter:p behavior:PB_SIT duration:600]; return; }
    if (_benchMode == 3) { [self enter:p behavior:PB_SLEEP duration:600]; return; }
    if (p->quietTime > 120 && arc4random_uniform(100) < 35) { [self enter:p behavior:PB_SLEEP duration:frand(120, 600)]; return; }
    uint32_t r = arc4random_uniform(100);
    if (r < 45) {
        if (arc4random_uniform(100) < 40) p->facingLeft = !p->facingLeft;
        [self enter:p behavior:PB_WALK duration:frand(2.5, 7)];
    } else if (r < 63) [self enter:p behavior:PB_IDLE duration:frand(2, 5)];
    else if (r < 75) {
        [self enter:p behavior:PB_LOOK duration:frand(1.5, 3)];
    } else if (r < 94) [self enter:p behavior:PB_SIT duration:frand(6, 16)];
    else [self enter:p behavior:PB_CHEER duration:1.6];
}

- (void)stepPet:(Pet *)p dt:(double)dt {
    CGSize sz = [p size];
    NSRect vis = [self visibleFrameFor:p];
    double minX = NSMinX(vis), maxX = NSMaxX(vis) - sz.width;
    p->quietTime += dt;
    p->stateTime -= dt;
    switch (p->behavior) {
        case PB_DRAG:
            [p advanceAnim:dt fps:10];
            return;
        case PB_FALL: {
            /* substeps of at most 50 ms: a slower tick still simulates the full dt */
            int steps = MAX(1, (int)ceil(dt / 0.05));
            double stepDt = dt / steps;
            for (int i = 0; i < steps && p->behavior == PB_FALL; i++) {
                double prevY = p->y;
                double g = 1800.0 * _scale / 3.0;
                p->vy -= g * stepDt;
                p->vx *= pow(0.65, stepDt);
                p->x += p->vx * stepDt;
                p->y += p->vy * stepDt;
                if (fabs(p->vx) > 40) p->facingLeft = (p->vx < 0);
                if (p->x < minX) { p->x = minX; p->vx = fabs(p->vx) * 0.45; }
                if (p->x > maxX) { p->x = maxX; p->vx = -fabs(p->vx) * 0.45; }
                double maxY = NSMaxY(vis) - sz.height;
                if (p->y > maxY) {
                    p->y = maxY;
                    if (p->vy > 0) p->vy = -p->vy * 0.25;
                }
                double top, pmin, pmax, floorY = NSMinY(vis);
                if (_perching && p->vy < 0 && wp_find_landing(prevY, p->y, p->x + sz.width / 2, &top, &pmin, &pmax) &&
                    top > floorY + 20 && top < NSMaxY(vis) - sz.height * 0.5) {
                    p->perched = YES; p->perchTop = top; p->perchMinX = pmin; p->perchMaxX = pmax; p->perchCheck = 10;
                    p->y = top; p->vx = p->vy = 0;
                    [self enter:p behavior:PB_SIT duration:frand(4, 10)];
                } else if (p->y <= floorY) {
                    p->y = floorY; p->vx = p->vy = 0; p->perched = NO;
                    [self enter:p behavior:PB_IDLE duration:_benchMode ? 0 : frand(0.8, 2)];
                }
            }
            if (p->behavior == PB_FALL) [p advanceAnim:dt fps:10];
            return;
        }
        default: break;
    }
    /* grounded: keep feet on current ground; ridePerches moves window perches, this checks what covers them */
    if (p->perched) {
        p->perchCheck -= dt;
        if (p->perchCheck <= 0) {
            p->perchCheck = 10;
            if (!_perching || wp_spot_covered(p->perchWin, p->x + sz.width / 2, p->perchTop)) { [self dropPet:p]; return; }
        }
        minX = MAX(minX, p->perchMinX - sz.width / 2);
        maxX = MIN(maxX, p->perchMaxX - sz.width / 2);
    }
    p->y = [self groundFor:p];

    /* String Cat chases a moving yarn ball */
    if (p->def->is_mascot && _yarn && _yarnMoving && !p->perched && (_benchMode == 0 || _benchMode == 1) &&
        (p->behavior == PB_WALK || p->behavior == PB_IDLE || p->behavior == PB_SIT || p->behavior == PB_LOOK)) {
        double cx = p->x + sz.width / 2, dx = _yarn->x - cx;
        if (fabs(dx) < sz.width * 0.55 && _yarn->y < p->y + sz.height * 0.6) {
            [self enter:p behavior:PB_SPECIAL duration:1.0];
            p->facingLeft = dx < 0;
            [_yarn kick:NSMakePoint((dx < 0 ? -1 : 1) * frand(140, 260) * _scale, frand(120, 260) * _scale)];
        } else if (p->behavior != PB_WALK || !p->chasing) {
            [self enter:p behavior:PB_WALK duration:6];
            p->chasing = YES;
        }
        if (p->behavior == PB_WALK) p->facingLeft = dx < 0;
    }

    switch (p->behavior) {
        case PB_WALK: {
            double speed = (p->chasing ? 34.0 : 14.0) * _scale;
            p->x += (p->facingLeft ? -speed : speed) * dt;
            if (p->perched && (p->x < p->perchMinX - sz.width * 0.4 || p->x > p->perchMaxX - sz.width * 0.6)) {
                [self dropPet:p];
                p->vx = (p->facingLeft ? -speed : speed);
                return;
            }
            if (p->x <= minX) { p->x = minX; p->facingLeft = NO; }
            if (p->x >= maxX) { p->x = maxX; p->facingLeft = YES; }
            [p advanceAnim:dt fps:8];
            break;
        }
        case PB_LOOK:
            [p advanceAnim:dt fps:3];
            if (p->stateTime < 1.0 && p->stateTime + dt >= 1.0) p->facingLeft = !p->facingLeft;
            break;
        case PB_CHEER: case PB_SPECIAL: [p advanceAnim:dt fps:8]; break;
        case PB_SLEEP: [p advanceAnim:dt fps:1.0]; break;
        default: [p advanceAnim:dt fps:3]; break;
    }
    if (p->stateTime <= 0) {
        if (p->behavior == PB_SLEEP) { p->quietTime = 0; [self enter:p behavior:PB_IDLE duration:2]; }
        else [self chooseNext:p];
    }
}

- (void)socialStep:(double)dt {
    _socialCooldown -= dt;
    if (_socialCooldown > 0 || _pets.count < 2 || _benchMode) return;
    for (NSUInteger i = 0; i < _pets.count; i++) {
        Pet *a = _pets[i];
        if (a->behavior != PB_WALK || a->chasing) continue;
        for (NSUInteger j = i + 1; j < _pets.count; j++) {
            Pet *b = _pets[j];
            if (b->behavior != PB_WALK && b->behavior != PB_IDLE) continue;
            if (fabs(a->y - b->y) > 4 || fabs(a->x - b->x) > [a size].width * 1.6) continue;
            _socialCooldown = 45;
            if (arc4random_uniform(100) < 40) return;
            BOOL aLeft = a->x > b->x;
            [self enter:a behavior:PB_CHEER duration:2.5];
            [self enter:b behavior:PB_CHEER duration:2.5];
            a->facingLeft = aLeft; b->facingLeft = !aLeft;
            if (!_quiet) [self speak:(arc4random_uniform(2) ? a : b)];
            return;
        }
    }
}

#pragma mark - Window rides

/* How long a press or a window move keeps PE_RIDE_FPS, how long the engine keeps reading perch windows after the
 * button comes up or a window stops, and how often it reads them otherwise, inside ticks that run anyway. */
#define PE_RIDE_HOLD_SEC 0.25
#define PE_RIDE_TAIL_SEC 0.5
#define PE_RIDE_CHECK_SEC 1.0

- (BOOL)anyPerched {
    for (Pet *p in _pets) if (p->perched) return YES;
    return NO;
}

/* Left button down and up in other apps while a pet sits on a window, since a press may start a window drag. Mouse
 * monitors need no permission (only key monitors need Accessibility); the handler only stamps times. */
- (void)watchWindowDrags:(BOOL)on {
    if (on == (_rideMonitor != nil)) return;
    if (!on) {
        [NSEvent removeMonitor:_rideMonitor];
        _rideMonitor = nil;
        if (_rideUntil == DBL_MAX) _rideUntil = 0;
        return;
    }
    __weak PetEngine *ws = self;
    _rideMonitor = [NSEvent addGlobalMonitorForEventsMatchingMask:NSEventMaskLeftMouseDown | NSEventMaskLeftMouseUp
                                                          handler:^(NSEvent *e) { [ws otherAppButton:e.type == NSEventTypeLeftMouseDown]; }];
}

- (void)otherAppButton:(BOOL)down {
    double now = CACurrentMediaTime();
    if (down) { _rideUntil = DBL_MAX; _rideFastUntil = now + PE_RIDE_HOLD_SEC; }
    else _rideUntil = now + PE_RIDE_TAIL_SEC;
    [self updateCadence];
}

/* Perched pets ride the windows under them. One window-server call reads every perch window by number: each tick
 * while following (the button is down in another app, or a perch window has just moved), else every
 * PE_RIDE_CHECK_SEC. */
- (void)ridePerches:(double)now {
    if (_rideUntil == DBL_MAX && !(NSEvent.pressedMouseButtons & 1)) _rideUntil = now + PE_RIDE_TAIL_SEC; /* missed mouse up */
    BOOL following = now < _rideUntil;
    if (_rideUntil > 0 && !following) {
        /* following ended: a click may have raised another window over a perch, so check covers on a fresh list */
        _rideUntil = 0;
        wp_invalidate();
        for (Pet *p in _pets) if (p->perched) p->perchCheck = 0;
    }
    enum { MAX_RIDERS = 32 };
    Pet *riders[MAX_RIDERS];
    CGWindowID ids[MAX_RIDERS];
    int n = 0;
    for (Pet *p in _pets) {
        if (!p->perched || n == MAX_RIDERS) continue;
        CGRect f = p->perchWinFrame;
        if (!p->perchWin || p->perchTop != CGRectGetMaxY(f) || p->perchMinX != CGRectGetMinX(f) || p->perchMaxX != CGRectGetMaxX(f)) {
            /* a new landing: find its window in the list the landing used */
            p->perchWin = wp_window_at(p->perchTop, p->x + [p size].width / 2, &p->perchWinFrame);
            if (!p->perchWin) { [self dropPet:p]; continue; }
            f = p->perchWinFrame;
            p->perchTop = CGRectGetMaxY(f); p->perchMinX = CGRectGetMinX(f); p->perchMaxX = CGRectGetMaxX(f);
        }
        riders[n] = p;
        ids[n++] = p->perchWin;
    }
    if (n == 0 || (!following && now < _rideCheckAt)) return;
    _rideCheckAt = now + PE_RIDE_CHECK_SEC - _interval / 2; /* half a tick early, or timer leeway at 1 FPS skips checks */
    CGRect frames[MAX_RIDERS];
    if (!wp_track(ids, n, frames)) return; /* no answer is not a closed window: try again next check */
    if (_nScreens == 0) [self refreshScreens];
    for (int i = 0; i < n; i++) {
        Pet *p = riders[i];
        if (CGRectEqualToRect(frames[i], p->perchWinFrame)) continue;
        CGSize sz = [p size];
        WPRide r;
        /* closed, minimized, hidden, on another Space, or moved where the pet cannot sit: it falls, as before */
        if (CGRectIsNull(frames[i]) || !wp_ride(p->perchWinFrame, frames[i], p->x, sz.width, sz.height, _scrFrame, _scrVis, _nScreens, &r)) {
            [self dropPet:p];
            continue;
        }
        p->x = r.x; p->y = r.top;
        p->perchTop = r.top; p->perchMinX = r.minX; p->perchMaxX = r.maxX; p->perchWinFrame = frames[i];
        _rideFastUntil = now + PE_RIDE_HOLD_SEC;
        _rideUntil = MAX(_rideUntil, now + PE_RIDE_TAIL_SEC);
    }
}

#pragma mark - Encouragement

- (void)scheduleAutoQuote {
    double base = _cadence == PE_CADENCE_OCCASIONAL ? 300 : _cadence == PE_CADENCE_RARE ? 900 : 0;
    _nextAutoQuote = base > 0 ? CACurrentMediaTime() + base * frand(0.7, 1.3) : DBL_MAX;
}

- (void)speak:(Pet *)p {
    const PetQuoteBank *qb = p->def->quotes;
    if (!qb || qb->count == 0) return;
    int idx = (int)arc4random_uniform(qb->count);
    if (qb->count > 1 && idx == p->quoteLast) idx = (idx + 1) % qb->count;
    p->quoteLast = idx;
    if (!p.bubble) p.bubble = [[SpeechBubble alloc] init];
    const uint8_t *c = p->def->accent_rgb;
    [p.bubble showText:@(qb->quotes[idx]) name:@(p->def->display_name)
                accent:[NSColor colorWithSRGBRed:c[0] / 255.0 green:c[1] / 255.0 blue:c[2] / 255.0 alpha:1]
                 above:[p frameRect]];
}

- (void)encourageNow {
    if (_pets.count == 0) return;
    Pet *p = _pets[arc4random_uniform((uint32_t)_pets.count)];
    if (p->behavior == PB_SLEEP || p->behavior == PB_SIT || p->behavior == PB_IDLE || p->behavior == PB_LOOK || p->behavior == PB_WALK)
        [self enter:p behavior:PB_CHEER duration:2];
    [self speak:p];
    [self updateCadence];
}

#pragma mark - Tick

- (void)tick {
    double now = CACurrentMediaTime();
    /* clamp only real stalls: a 2 s sleep tick must advance 2 s of simulated time */
    double dt = MIN(MAX(now - _lastTick, 0), MAX(0.5, _interval * 1.25));
    _lastTick = now;
    _tickCount++;
    uint64_t t0 = clock_gettime_nsec_np(CLOCK_UPTIME_RAW);
    [self ridePerches:now];
    for (NSUInteger i = 0; i < _pets.count; i++) [self stepPet:_pets[i] dt:dt];
    if (_yarn && _yarnMoving) { _yarnMoving = [_yarn step:dt]; [_yarn render]; }
    [self socialStep:dt];
    if (now >= _nextAutoQuote) {
        [self scheduleAutoQuote];
        if (!_quiet && _pets.count) [self encourageNow];
    }
    for (Pet *p in _pets) {
        [p render];
        if (p.bubble.visible) [p.bubble followRect:[p frameRect]];
    }
    pw_tx_flush();
    if (_currentFPS >= PE_TICK_POLL_FPS) pw_overlay_poll(); /* poll timer is paused at these rates */
    [self updateCadence];
    _tickNanos += clock_gettime_nsec_np(CLOCK_UPTIME_RAW) - t0;
}

#pragma mark - Interaction delegate

- (void)wake:(Pet *)p { p->quietTime = 0; }

- (void)petClicked:(Pet *)p {
    [self wake:p];
    if (p->behavior == PB_FALL || p->behavior == PB_DRAG) return;
    [self enter:p behavior:PB_CHEER duration:2];
    [self speak:p];
    [self updateCadence];
}

- (void)petDoubleClicked:(Pet *)p {
    [self wake:p];
    if (p->behavior == PB_FALL || p->behavior == PB_DRAG) return;
    [self enter:p behavior:PB_SPECIAL duration:2];
    if (p->def->is_mascot) [self tossYarnFrom:p];
    [self updateCadence];
}

- (void)petDragBegan:(Pet *)p {
    [self wake:p];
    p->perched = NO;
    [self enter:p behavior:PB_DRAG duration:0];
    [self updateCadence];
}

- (void)pet:(Pet *)p draggedTo:(NSPoint)o {
    p->x = o.x; p->y = o.y;
    [p render];
    pw_tx_flush();
    if (p.bubble.visible) [p.bubble followRect:[p frameRect]];
}

- (void)pet:(Pet *)p dragEndedWithVelocity:(NSPoint)v {
    double capX = 1400, capY = 1600;
    p->vx = MAX(-capX, MIN(capX, v.x));
    p->vy = MAX(-capY, MIN(capY, v.y));
    if (fabs(p->vx) > 40) p->facingLeft = (p->vx < 0);
    p->behavior = PB_FALL;
    p.anim = PET_ANIM_DRAG;
    _lastTick = CACurrentMediaTime();
    wp_invalidate();
    [self updateCadence];
}

- (void)tossYarnFrom:(Pet *)p {
    if (!_yarn) return;
    CGSize sz = [p size];
    double dir = p->facingLeft ? -1 : 1;
    [_yarn placeAt:NSMakePoint(p->x + sz.width / 2 + dir * sz.width * 0.6, p->y + sz.height * 0.5)];
    [_yarn kick:NSMakePoint(dir * frand(160, 300) * _scale, frand(200, 320) * _scale)];
    _yarnMoving = YES;
    [self updateCadence];
}

- (void)tossYarn {
    Pet *cat = nil;
    for (Pet *p in _pets) if (p->def->is_mascot) cat = p;
    if (!cat) { cat = [self addPet:@"string-cat" at:[self spawnPoint]]; [self savePreferences]; }
    if (cat && cat->behavior != PB_DRAG) {
        [self wake:cat];
        if (cat->behavior != PB_FALL) [self enter:cat behavior:PB_SPECIAL duration:1.2];
        [self tossYarnFrom:cat];
    }
}

- (id)hitObjectAt:(NSPoint)g {
    if (_yarn && [_yarn hitAt:g]) return _yarn;
    for (NSInteger i = (NSInteger)_pets.count - 1; i >= 0; i--)
        if ([_pets[(NSUInteger)i] hitAt:g]) return _pets[(NSUInteger)i];
    return nil;
}

- (void)yarnDraggedTo:(NSPoint)c {
    if (!_yarn) return;
    _yarn->dragging = YES;
    _yarn->x = c.x; _yarn->y = c.y;
    [_yarn render];
    pw_tx_flush();
}

- (void)yarnReleasedWithVelocity:(NSPoint)v moved:(BOOL)moved {
    if (!_yarn) return;
    _yarn->dragging = NO;
    double cap = 1600;
    NSPoint cv = NSMakePoint(MAX(-cap, MIN(cap, v.x)), MAX(-cap, MIN(cap, v.y)));
    if (moved) [_yarn kick:cv];
    else [_yarn kick:NSMakePoint((arc4random_uniform(2) ? 1 : -1) * frand(150, 350), frand(250, 400))];
    _yarnMoving = YES;
    _lastTick = CACurrentMediaTime();
    [self updateCadence];
}

#pragma mark - Context menu

- (NSMenuItem *)item:(NSString *)t action:(SEL)a pet:(Pet *)p {
    NSMenuItem *i = [[NSMenuItem alloc] initWithTitle:t action:a keyEquivalent:@""];
    i.target = self;
    i.representedObject = p;
    return i;
}

- (NSMenu *)menuForPet:(Pet *)p {
    NSMenu *m = [[NSMenu alloc] initWithTitle:@""];
    NSMenuItem *h = [[NSMenuItem alloc] initWithTitle:first_name(p->def) action:nil keyEquivalent:@""];
    h.enabled = NO;
    [m addItem:h];
    [m addItem:[self item:@"Encourage me" action:@selector(menuEncourage:) pet:p]];
    [m addItem:[self item:(p->behavior == PB_SLEEP ? @"Wake up" : @"Nap") action:@selector(menuNap:) pet:p]];
    if (p->def->is_mascot) [m addItem:[self item:@"Toss Yarn" action:@selector(menuToss:) pet:p]];
    NSMenuItem *ad = [[NSMenuItem alloc] initWithTitle:@"Add Pet" action:nil keyEquivalent:@""];
    NSMenu *am = [[NSMenu alloc] initWithTitle:@""];
    NSMenuItem *sw = [[NSMenuItem alloc] initWithTitle:@"Switch Pet" action:nil keyEquivalent:@""];
    NSMenu *sm = [[NSMenu alloc] initWithTitle:@""];
    for (size_t i = 0; i < g_all_pets_count; i++) {
        NSString *pid = @(g_all_pets[i].id);
        if ([self isActive:pid]) continue;
        NSMenuItem *it = [self item:first_name(&g_all_pets[i]) action:@selector(menuSwitch:) pet:p];
        it.toolTip = pid;
        [sm addItem:it];
        NSMenuItem *ai = [self item:first_name(&g_all_pets[i]) action:@selector(menuAdd:) pet:p];
        ai.toolTip = pid;
        [am addItem:ai];
    }
    ad.submenu = am;
    ad.enabled = am.numberOfItems > 0;
    [m addItem:ad];
    sw.submenu = sm;
    sw.enabled = sm.numberOfItems > 0;
    [m addItem:sw];
    [m addItem:NSMenuItem.separatorItem];
    [m addItem:[self item:@"Dismiss" action:@selector(menuDismiss:) pet:p]];
    return m;
}

- (void)menuEncourage:(NSMenuItem *)i { [self petClicked:i.representedObject]; }
- (void)menuNap:(NSMenuItem *)i {
    Pet *p = i.representedObject;
    if (p->behavior == PB_SLEEP) { [self wake:p]; [self enter:p behavior:PB_CHEER duration:1.5]; }
    else if (p->behavior != PB_FALL && p->behavior != PB_DRAG) [self enter:p behavior:PB_SLEEP duration:frand(300, 900)];
    [self updateCadence];
}
- (void)menuToss:(NSMenuItem *)i { (void)i; [self tossYarn]; }
- (void)menuDismiss:(NSMenuItem *)i { [self removePet:i.representedObject]; }
- (void)menuAdd:(NSMenuItem *)i {
    [self addPet:i.toolTip at:[self spawnPoint]];
    [self savePreferences];
}
- (void)menuSwitch:(NSMenuItem *)i {
    Pet *p = i.representedObject;
    NSPoint o = NSMakePoint(p->x, p->y);
    [self removePet:p];
    [self addPet:i.toolTip at:o];
    [self savePreferences];
}
@end
