#import "dock_bin.h"
#import <QuartzCore/QuartzCore.h>

#pragma mark - The Bin's drop area

/* the Dock's thickness on one screen: the gap the visible frame leaves at that edge */
static double db_gap(DBEdge e, CGRect f, CGRect v) {
    if (e == DB_LEFT) return CGRectGetMinX(v) - CGRectGetMinX(f);
    if (e == DB_RIGHT) return CGRectGetMaxX(f) - CGRectGetMaxX(v);
    return CGRectGetMinY(v) - CGRectGetMinY(f);
}

/* a shown Dock leaves its full thickness; an auto-hidden one at most a few points */
#define DB_HIDDEN_GAP 8.0

CGRect db_bin_area(DBDock d, CGRect f, CGRect v) {
    double t = d.tile, gap = db_gap(d.edge, f, v);
    /* a hidden Dock shows over the edge about a tile and a quarter thick: its icons and their margins */
    double thick = gap > DB_HIDDEN_GAP ? gap : d.hidden ? 1.25 * t : 0;
    if (t <= 0 || d.tiles <= 0 || thick <= 0) return CGRectNull;
    double band = thick + t / 4, half = MIN(d.tiles * t, d.edge == DB_BOTTOM ? CGRectGetWidth(f) : CGRectGetHeight(f)) / 2;
    if (d.edge == DB_BOTTOM) {
        double x0 = MAX(CGRectGetMinX(f), CGRectGetMidX(f) + half - 1.5 * t);
        return CGRectMake(x0, CGRectGetMinY(f), CGRectGetMaxX(f) - x0, band);
    }
    double y1 = MIN(CGRectGetMaxY(f), CGRectGetMidY(f) - half + 1.5 * t);
    return CGRectMake(d.edge == DB_LEFT ? CGRectGetMinX(f) : CGRectGetMaxX(f) - band, CGRectGetMinY(f), band, y1 - CGRectGetMinY(f));
}

#pragma mark - The swap

NSString *db_pick(NSArray<NSString *> *squad, NSString *thrown, uint32_t roll) {
    NSMutableArray<NSString *> *off = [NSMutableArray array], *out = [NSMutableArray array];
    for (size_t i = 0; i < g_all_pets_count; i++) {
        NSString *pid = @(g_all_pets[i].id);
        if (g_all_pets[i].is_mascot || [pid isEqualToString:thrown]) continue;
        [([squad containsObject:pid] ? out : off) addObject:pid];
    }
    NSArray<NSString *> *pool = off.count ? off : out;
    return pool.count ? pool[roll % pool.count] : nil;
}

NSArray<NSString *> *db_swap(NSArray<NSString *> *squad, NSString *thrown, NSString *pick) {
    NSMutableArray<NSString *> *after = [squad mutableCopy];
    [after removeObject:pick];
    NSUInteger slot = [after indexOfObject:thrown];
    if (slot == NSNotFound) return squad;
    after[slot] = pick;
    return after;
}

#pragma mark - Reading the Dock

static id db_setting(CFStringRef key, Class cls) {
    id v = CFBridgingRelease(CFPreferencesCopyAppValue(key, CFSTR("com.apple.dock")));
    return [v isKindOfClass:cls] ? v : nil;
}

static id db_field(id dict, NSString *key, Class cls) {
    id v = [dict isKindOfClass:NSDictionary.class] ? ((NSDictionary *)dict)[key] : nil;
    return [v isKindOfClass:cls] ? v : nil;
}

/* The Dock as its settings and the screens show it. The tiles counted are only those that surely show: recent apps,
 * minimized windows and the room around tiles make the Dock longer, which keeps its Bin inside db_bin_area. */
static DBDock db_read(const CGRect *frames, const CGRect *visible, int n) {
    CFPreferencesAppSynchronize(CFSTR("com.apple.dock")); /* the latest values; nothing here writes to the Dock */
    DBDock d = { DB_BOTTOM, NO, 48, 2 };                  /* Finder and the Bin */
    NSString *o = db_setting(CFSTR("orientation"), NSString.class);
    if ([o isEqualToString:@"left"]) d.edge = DB_LEFT;
    else if ([o isEqualToString:@"right"]) d.edge = DB_RIGHT;
    double t = [db_setting(CFSTR("tilesize"), NSNumber.class) doubleValue];
    if (t >= 16 && t <= 128) d.tile = t;
    d.hidden = [db_setting(CFSTR("autohide"), NSNumber.class) boolValue];
    NSArray *apps = db_setting(CFSTR("persistent-apps"), NSArray.class), *folders = db_setting(CFSTR("persistent-others"), NSArray.class);
    NSMutableSet<NSString *> *kept = [NSMutableSet setWithObject:@"com.apple.finder"];
    for (id a in apps) {
        NSString *bid = db_field(db_field(a, @"tile-data", NSDictionary.class), @"bundle-identifier", NSString.class);
        if (bid) [kept addObject:bid];
    }
    d.tiles += (int)(apps.count + folders.count);
    for (NSRunningApplication *app in NSWorkspace.sharedWorkspace.runningApplications)
        if (app.activationPolicy == NSApplicationActivationPolicyRegular && ![kept containsObject:app.bundleIdentifier ?: @""]) d.tiles++;
    /* the live layout wins: a screen whose visible frame leaves a gap at its bottom, left or right shows the Dock */
    BOOL shown = NO;
    for (int i = 0; i < n && !shown; i++)
        for (int e = DB_BOTTOM; e <= DB_RIGHT && !shown; e++)
            if (db_gap((DBEdge)e, frames[i], visible[i]) > DB_HIDDEN_GAP) { d.edge = (DBEdge)e; shown = YES; }
    if (!shown) d.hidden = YES;
    return d;
}

#pragma mark - The drag

#define DB_MAX_SCREENS 8
static CGRect s_area[DB_MAX_SCREENS];
static int s_nArea;
static NSPoint s_home;
static int s_lifts; /* a drag, or a throw still in the air, keeps the pets above the Dock */
static CALayer *s_drop;

static void db_lift(int by) {
    s_lifts = MAX(0, s_lifts + by);
    pw_overlay_above_dock(s_lifts > 0);
}

static BOOL db_over_bin(void) {
    NSPoint m = [NSEvent mouseLocation];
    for (int i = 0; i < s_nArea; i++)
        if (NSPointInRect(m, s_area[i])) return YES;
    return NO;
}

void db_drag_began(Pet *p) {
    s_home = NSMakePoint(p->x, p->y);
    CGRect f[DB_MAX_SCREENS], v[DB_MAX_SCREENS];
    int n = 0;
    for (NSScreen *sc in NSScreen.screens) {
        if (n == DB_MAX_SCREENS) break;
        f[n] = sc.frame; v[n] = sc.visibleFrame; n++;
    }
    DBDock d = db_read(f, v, n);
    s_nArea = 0;
    for (int i = 0; i < n; i++) {
        CGRect a = db_bin_area(d, f[i], v[i]);
        if (!CGRectIsNull(a)) s_area[s_nArea++] = a;
    }
    db_lift(1);
}

/* a pixel sweat drop by the head of a pet over the Bin */
static const uint8_t kDrop[6 * 5] = {
    0, 0, 1, 0, 0,
    0, 1, 2, 1, 0,
    1, 3, 2, 2, 1,
    1, 2, 2, 2, 1,
    1, 2, 2, 2, 1,
    0, 1, 1, 1, 0,
};
static const PetRGBA kDropPalette[PET_MAX_PALETTE] = { { 0, 0, 0, 0 }, { 30, 74, 150, 255 }, { 128, 196, 255, 255 }, { 244, 247, 252, 255 } };

void db_drag_moved(Pet *p) {
    BOOL over = db_over_bin();
    if (!over) {
        if (s_drop && !s_drop.hidden) { pw_tx_touch(); s_drop.hidden = YES; }
        return;
    }
    pw_tx_touch();
    if (!s_drop) {
        s_drop = [CALayer layer];
        s_drop.magnificationFilter = kCAFilterNearest;
        s_drop.anchorPoint = CGPointZero;
        s_drop.actions = @{ @"position" : [NSNull null], @"bounds" : [NSNull null], @"hidden" : [NSNull null],
                            @"onOrderIn" : [NSNull null], @"onOrderOut" : [NSNull null] };
        CGImageRef img = pet_decode_frame(kDrop, 5, 6, kDropPalette);
        s_drop.contents = (__bridge id)img;
        if (img) CGImageRelease(img);
        s_drop.hidden = YES;
    }
    NSRect r = [p frameRect];
    int s = p->scale;
    NSPoint at = NSMakePoint(p->facingLeft ? NSMinX(r) + s : NSMaxX(r) - 6 * s, NSMaxY(r) - 9 * s), origin;
    CALayer *root = pw_overlay_root_for(at, &origin);
    if (root && (s_drop.hidden || s_drop.superlayer != root)) [root addSublayer:s_drop]; /* on top of the pet */
    s_drop.bounds = CGRectMake(0, 0, 5 * s, 6 * s);
    s_drop.position = CGPointMake(at.x - origin.x, at.y - origin.y);
    s_drop.hidden = NO;
}

BOOL db_drag_ended(Pet *p) {
    (void)p;
    BOOL binned = db_over_bin();
    if (s_drop && !s_drop.hidden) { pw_tx_touch(); s_drop.hidden = YES; }
    s_nArea = 0;
    if (!binned) db_lift(-1); /* a throw keeps the lift until it lands */
    return binned;
}

NSPoint db_drag_home(void) { return s_home; }

#pragma mark - The throw

/* layers that only animate: nothing implicit */
static CALayer *db_bare_layer(void) {
    CALayer *l = [CALayer layer];
    l.actions = @{ @"position" : [NSNull null], @"bounds" : [NSNull null], @"opacity" : [NSNull null], @"transform" : [NSNull null],
                   @"contents" : [NSNull null], @"onOrderIn" : [NSNull null], @"onOrderOut" : [NSNull null] };
    return l;
}

#define DB_HOP_SEC 0.42
#define DB_PUFF_SEC 0.3

void db_throw(Pet *p) {
    NSRect r = [p frameRect];
    int s = p->scale;
    NSPoint c = NSMakePoint(lround(r.origin.x) + r.size.width / 2, lround(r.origin.y) + r.size.height / 2), to = [NSEvent mouseLocation], origin;
    CALayer *root = pw_overlay_root_for(c, &origin);
    CGImageRef img = [p currentImage];
    NSMutableArray<CALayer *> *layers = [NSMutableArray array];
    pw_tx_flush();
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    [CATransaction setCompletionBlock:^{
        for (CALayer *l in layers) [l removeFromSuperlayer];
        db_lift(-1);
    }];
    if (root && img) {
        CGPoint from = CGPointMake(c.x - origin.x, c.y - origin.y), into = CGPointMake(to.x - origin.x, to.y - origin.y);
        double total = DB_HOP_SEC + DB_PUFF_SEC, landed = DB_HOP_SEC / total;
        /* the pet: a short hop up, then down into the Bin, shrinking, turning and fading as it goes in */
        CALayer *g = db_bare_layer();
        g.contents = (__bridge id)img;
        g.magnificationFilter = kCAFilterNearest;
        g.minificationFilter = kCAFilterNearest;
        g.bounds = CGRectMake(0, 0, r.size.width, r.size.height);
        CATransform3D flip = p->facingLeft ? CATransform3DMakeScale(-1, 1, 1) : CATransform3DIdentity;
        CATransform3D gone = CATransform3DRotate(CATransform3DScale(flip, 0.15, 0.15, 1), (to.x < c.x ? 1 : -1) * M_PI / 2, 0, 0, 1);
        g.position = into;
        g.transform = gone;
        g.opacity = 0;
        CGMutablePathRef path = CGPathCreateMutable();
        CGPathMoveToPoint(path, NULL, from.x, from.y);
        CGPathAddQuadCurveToPoint(path, NULL, (from.x + into.x) / 2, MAX(from.y, into.y) + r.size.height * 0.6, into.x, into.y);
        CAKeyframeAnimation *hop = [CAKeyframeAnimation animationWithKeyPath:@"position"];
        hop.path = path;
        CGPathRelease(path);
        CABasicAnimation *shrink = [CABasicAnimation animationWithKeyPath:@"transform"];
        shrink.fromValue = [NSValue valueWithCATransform3D:flip];
        shrink.toValue = [NSValue valueWithCATransform3D:gone];
        CAKeyframeAnimation *fade = [CAKeyframeAnimation animationWithKeyPath:@"opacity"];
        fade.values = @[ @1, @1, @0 ];
        fade.keyTimes = @[ @0, @0.75, @1 ];
        CAAnimationGroup *fallIn = [CAAnimationGroup animation];
        fallIn.animations = @[ hop, shrink, fade ];
        fallIn.duration = DB_HOP_SEC;
        fallIn.timingFunction = [CAMediaTimingFunction functionWithName:kCAMediaTimingFunctionEaseIn];
        [root addSublayer:g];
        [g addAnimation:fallIn forKey:@"throw"];
        [layers addObject:g];
        /* a puff of dust from the Bin as it lands: six grey pixels flying out */
        CGColorRef grey = CGColorCreateSRGB(0.62, 0.65, 0.71, 1);
        for (int i = 0; i < 6; i++) {
            double a = M_PI / 6 + i * M_PI / 7.5, reach = (5 + i % 2 * 2) * s;
            CALayer *dust = db_bare_layer();
            dust.backgroundColor = grey;
            dust.bounds = CGRectMake(0, 0, 2 * s, 2 * s);
            dust.position = CGPointMake(into.x + cos(a) * reach, into.y + sin(a) * reach);
            dust.opacity = 0;
            CAKeyframeAnimation *fly = [CAKeyframeAnimation animationWithKeyPath:@"position"];
            fly.values = @[ [NSValue valueWithPoint:into], [NSValue valueWithPoint:into], [NSValue valueWithPoint:dust.position] ];
            fly.keyTimes = @[ @0, @(landed), @1 ];
            CAKeyframeAnimation *show = [CAKeyframeAnimation animationWithKeyPath:@"opacity"];
            show.values = @[ @0, @0, @0.8, @0 ];
            show.keyTimes = @[ @0, @(landed), @(landed), @1 ];
            CAAnimationGroup *puff = [CAAnimationGroup animation];
            puff.animations = @[ fly, show ];
            puff.duration = total;
            [root addSublayer:dust];
            [dust addAnimation:puff forKey:@"puff"];
            [layers addObject:dust];
        }
        CGColorRelease(grey);
    }
    [CATransaction commit];
}

#pragma mark - --selftest

/* Every roll: the pick is a person other than the thrown pet, off screen unless every person is out (`only`, if set,
 * is the one person it can be), and any of them can come up. The squad keeps its order with the pick in the thrown
 * pet's slot, and its size unless every person was out. */
static int db_check_swaps(NSArray<NSString *> *squad, NSString *thrown, NSString *only) {
    int fails = 0;
    NSMutableSet<NSString *> *pool = [NSMutableSet set], *outPool = [NSMutableSet set], *seen = [NSMutableSet set];
    for (size_t i = 0; i < g_all_pets_count; i++) {
        NSString *pid = @(g_all_pets[i].id);
        if (!g_all_pets[i].is_mascot && ![pid isEqualToString:thrown]) [([squad containsObject:pid] ? outPool : pool) addObject:pid];
    }
    BOOL everyoneOut = pool.count == 0;
    if (everyoneOut) pool = outPool;
    for (uint32_t roll = 0; roll < 64; roll++) {
        NSString *pick = db_pick(squad, thrown, roll);
        NSArray<NSString *> *after = pick ? db_swap(squad, thrown, pick) : nil;
        NSMutableArray<NSString *> *rest = [squad mutableCopy], *got = [after mutableCopy];
        [rest removeObject:pick ?: @""];
        NSUInteger slot = [rest indexOfObject:thrown], at = [got indexOfObject:pick ?: @""];
        [rest removeObject:thrown];
        [got removeObject:pick ?: @""];
        if (!pick || ![pool containsObject:pick] || (only && ![pick isEqualToString:only]) || at != slot || ![got isEqualToArray:rest] ||
            after.count != squad.count - (everyoneOut ? 1 : 0)) {
            printf("FAIL bin swap: %s out of %lu, roll %u -> %s\n", thrown.UTF8String, (unsigned long)squad.count, roll, pick ? pick.UTF8String : "nobody");
            fails++;
        }
        if (pick) [seen addObject:pick];
    }
    if (![seen isEqualToSet:pool]) { printf("FAIL bin swap: %s out of %lu, %lu of %lu people come up\n", thrown.UTF8String, (unsigned long)squad.count, (unsigned long)seen.count, (unsigned long)pool.count); fails++; }
    return fails;
}

int db_selftest(void) {
    int fails = 0;
    /* screens of 1440 x 900 with a 25-point menu bar unless the case says otherwise; 12 tiles of 48 points put the
     * nearest the Bin can be 264 points past the middle. A zero width means no area. */
    static const struct { const char *what; DBDock dock; CGRect frame, visible, want; } areas[] = {
        { "bottom", { DB_BOTTOM, NO, 48, 12 }, { { 0, 0 }, { 1440, 900 } }, { { 0, 70 }, { 1440, 805 } }, { { 936, 0 }, { 504, 82 } } },
        { "left", { DB_LEFT, NO, 48, 12 }, { { 0, 0 }, { 1440, 900 } }, { { 70, 0 }, { 1370, 875 } }, { { 0, 0 }, { 82, 234 } } },
        { "right", { DB_RIGHT, NO, 48, 12 }, { { 0, 0 }, { 1440, 900 } }, { { 0, 0 }, { 1370, 875 } }, { { 1358, 0 }, { 82, 234 } } },
        { "auto-hidden", { DB_BOTTOM, YES, 48, 12 }, { { 0, 0 }, { 1440, 900 } }, { { 0, 4 }, { 1440, 871 } }, { { 936, 0 }, { 504, 72 } } },
        { "on another screen", { DB_BOTTOM, NO, 48, 12 }, { { 0, 0 }, { 1440, 900 } }, { { 0, 0 }, { 1440, 875 } }, { { 0, 0 }, { 0, 0 } } },
        { "fuller than the screen", { DB_BOTTOM, NO, 48, 40 }, { { 0, 0 }, { 1440, 900 } }, { { 0, 70 }, { 1440, 805 } }, { { 1368, 0 }, { 72, 82 } } },
        { "second screen", { DB_BOTTOM, NO, 40, 10 }, { { 1440, 0 }, { 1920, 1080 } }, { { 1440, 60 }, { 1920, 995 } }, { { 2540, 0 }, { 820, 70 } } },
        { "left of the main screen", { DB_LEFT, NO, 48, 12 }, { { -1280, 100 }, { 1280, 800 } }, { { -1220, 100 }, { 1220, 775 } }, { { -1280, 100 }, { 72, 184 } } },
    };
    const size_t nAreas = sizeof(areas) / sizeof(areas[0]);
    for (size_t k = 0; k < nAreas; k++) {
        CGRect got = db_bin_area(areas[k].dock, areas[k].frame, areas[k].visible), want = areas[k].want;
        if (want.size.width == 0 ? !CGRectIsNull(got) : !CGRectEqualToRect(got, want)) {
            printf("FAIL bin area %s: %.1f,%.1f %.1fx%.1f\n", areas[k].what, got.origin.x, got.origin.y, got.size.width, got.size.height);
            fails++;
        }
    }
    /* a real Dock is longer than its counted tiles (recent apps, minimized windows, room between and around tiles):
     * the Bin's center stays inside the area for the bottom and left Docks above */
    for (int extra = 0; extra <= 6; extra += 3)
        for (double pitch = 48; pitch <= 60; pitch += 6)
            for (double pad = 0; pad <= 12; pad += 6) {
                double len = 2 * pad + (12 + extra) * pitch;
                CGPoint bin[2] = { { 720 + len / 2 - pad - pitch / 2, 35 }, { 35, 450 - len / 2 + pad + pitch / 2 } };
                for (int k = 0; k < 2; k++)
                    if (len <= (k ? 900 : 1440) && !CGRectContainsPoint(db_bin_area(areas[k].dock, areas[k].frame, areas[k].visible), bin[k])) {
                        printf("FAIL bin area %s misses a Dock of %d extra tiles, %.0f apart, %.0f padding\n", areas[k].what, extra, pitch, pad);
                        fails++;
                    }
            }
    NSMutableArray<NSString *> *people = [NSMutableArray array];
    for (size_t i = 0; i < g_all_pets_count; i++)
        if (!g_all_pets[i].is_mascot) [people addObject:@(g_all_pets[i].id)];
    /* the people are whoever the registry holds: the default squad, one left off screen, everyone out */
    NSString *first = people.firstObject, *second = people[1], *last = people.lastObject;
    NSArray<NSString *> *all = [@[ @"string-cat" ] arrayByAddingObjectsFromArray:people];
    NSMutableArray<NSString *> *allButSecond = [all mutableCopy];
    [allButSecond removeObject:second];
    fails += db_check_swaps(@[ @"string-cat", first ], first, nil);
    fails += db_check_swaps(@[ @"string-cat", first ], @"string-cat", nil);
    fails += db_check_swaps(@[ first ], first, nil);
    fails += db_check_swaps(allButSecond, first, second);
    fails += db_check_swaps(all, first, nil);         /* every person out: one moves over */
    fails += db_check_swaps(all, @"string-cat", nil); /* String Cat out too: still a person */
    fails += db_check_swaps(people, last, nil);
    printf("selftest: %zu Bin areas, 7 Bin swaps\n", nAreas);
    return fails;
}
