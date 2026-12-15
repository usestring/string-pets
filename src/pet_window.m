#import "pet_window.h"
#import "speech_bubble.h"
#import "yarn_ball.h"
#include <stdlib.h>

static void pet_release_pixels(void *info, const void *data, size_t size) {
    (void)info; (void)size;
    free((void *)data);
}

CGImageRef pet_decode_frame(const uint8_t *px, int w, int h, const PetRGBA *pal) {
    if (!px || w <= 0 || h <= 0) return NULL;
    size_t n = (size_t)w * (size_t)h;
    uint8_t *rgba = malloc(n * 4);
    if (!rgba) return NULL;
    for (size_t i = 0; i < n; i++) {
        uint8_t idx = px[i] & 0x0F;
        PetRGBA c = idx ? pal[idx] : (PetRGBA){0, 0, 0, 0};
        rgba[i * 4 + 0] = (uint8_t)((c.r * c.a) / 255); /* premultiplied */
        rgba[i * 4 + 1] = (uint8_t)((c.g * c.a) / 255);
        rgba[i * 4 + 2] = (uint8_t)((c.b * c.a) / 255);
        rgba[i * 4 + 3] = c.a;
    }
    CGDataProviderRef dp = CGDataProviderCreateWithData(NULL, rgba, n * 4, pet_release_pixels);
    CGColorSpaceRef cs = CGColorSpaceCreateWithName(kCGColorSpaceSRGB);
    CGImageRef img = CGImageCreate((size_t)w, (size_t)h, 8, 32, (size_t)w * 4, cs,
                                   kCGImageAlphaPremultipliedLast | kCGBitmapByteOrderDefault, dp, NULL, false,
                                   kCGRenderingIntentDefault);
    CGColorSpaceRelease(cs);
    CGDataProviderRelease(dp);
    return img;
}

#pragma mark - Lazy per-tick transaction

static BOOL s_txOpen = NO;
void pw_tx_touch(void) {
    if (s_txOpen) return;
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    s_txOpen = YES;
}
void pw_tx_flush(void) {
    if (!s_txOpen) return;
    [CATransaction commit];
    s_txOpen = NO;
}

#pragma mark - Overlay windows

#define PW_MAX_SCREENS 8
static __weak id<PetInteractionDelegate> s_delegate;
static NSPanel *s_wins[PW_MAX_SCREENS];
static CALayer *s_roots[PW_MAX_SCREENS];
static NSRect s_frames[PW_MAX_SCREENS];
static BOOL s_ignore[PW_MAX_SCREENS];
static int s_n = 0;
static BOOL s_mouseCaptured = NO; /* mouse down on a pet/yarn until mouse up */
static NSPoint s_lastMouse = {-1e9, -1e9};
#define PW_POLL_SEC 0.10
#define PW_POLL_LEEWAY_SEC 0.025
static dispatch_source_t s_pollTimer = nil;
static BOOL s_pollRunning = NO;
static BOOL s_aboveDock = NO;

/* floating, or while lifted, between the Dock (level 20) and the menu bar */
static NSWindowLevel pw_level(void) { return s_aboveDock ? NSMainMenuWindowLevel - 1 : NSFloatingWindowLevel; }

@interface PetOverlayWindow : NSPanel
@end
@implementation PetOverlayWindow
- (BOOL)canBecomeKeyWindow { return NO; }
- (BOOL)canBecomeMainWindow { return NO; }
@end

#define PW_DRAG_HIST 8
typedef struct { NSPoint pt; NSTimeInterval t; } PWDragSample;

@interface PetOverlayView : NSView {
    id _target;
    NSPoint _grab, _downLoc;
    PWDragSample _hist[PW_DRAG_HIST];
    int _histN, _histHead;
    BOOL _dragging;
    NSUInteger _clickGen;
}
@end

@implementation PetOverlayView
- (BOOL)acceptsFirstMouse:(NSEvent *)e { (void)e; return YES; }
- (BOOL)isOpaque { return NO; }
- (NSView *)hitTest:(NSPoint)p {
    (void)p;
    if (s_mouseCaptured) return self;
    return [s_delegate hitObjectAt:[NSEvent mouseLocation]] ? self : nil;
}
- (void)pushSample:(NSPoint)pt time:(NSTimeInterval)t {
    _hist[_histHead] = (PWDragSample){ pt, t };
    _histHead = (_histHead + 1) % PW_DRAG_HIST;
    if (_histN < PW_DRAG_HIST) _histN++;
}
- (NSPoint)releaseVelocityAt:(NSTimeInterval)now {
    if (_histN < 2) return NSZeroPoint;
    int latestIdx = (_histHead + PW_DRAG_HIST - 1) % PW_DRAG_HIST;
    PWDragSample latest = _hist[latestIdx];
    /* if cursor paused > 75 ms before mouseUp, drop straight down instead of flinging */
    if (now - latest.t > 0.075) return NSZeroPoint;
    /* pick the oldest sample within an 80 ms window for smooth, spike-free toss velocity */
    PWDragSample base = latest;
    for (int i = 1; i < _histN; i++) {
        PWDragSample s = _hist[(_histHead + PW_DRAG_HIST - 1 - i) % PW_DRAG_HIST];
        if (latest.t - s.t > 0.085) break;
        base = s;
    }
    double dt = latest.t - base.t;
    if (dt < 0.012) return NSZeroPoint;
    return NSMakePoint((latest.pt.x - base.pt.x) / dt, (latest.pt.y - base.pt.y) / dt);
}
- (void)mouseDown:(NSEvent *)e {
    NSPoint m = [NSEvent mouseLocation];
    _target = [s_delegate hitObjectAt:m];
    if (!_target) return;
    s_mouseCaptured = YES;
    if ([_target isKindOfClass:[Pet class]]) {
        NSRect r = [(Pet *)_target frameRect]; /* where it is drawn, so a bobbing pet does not jump when grabbed */
        _grab = NSMakePoint(m.x - r.origin.x, m.y - r.origin.y);
    } else {
        _grab = NSZeroPoint;
    }
    _downLoc = m; _histN = 0; _histHead = 0; _dragging = NO;
    [self pushSample:m time:e.timestamp];
}
- (void)mouseDragged:(NSEvent *)e {
    if (!_target) return;
    NSPoint m = [NSEvent mouseLocation];
    BOOL isPet = [_target isKindOfClass:[Pet class]];
    if (!_dragging) {
        if (hypot(m.x - _downLoc.x, m.y - _downLoc.y) < 3) return;
        _dragging = YES;
        _histN = 0; _histHead = 0;
        [self pushSample:_downLoc time:e.timestamp];
        if (isPet) [s_delegate petDragBegan:_target];
    }
    [self pushSample:m time:e.timestamp];
    if (isPet) [s_delegate pet:_target draggedTo:NSMakePoint(m.x - _grab.x, m.y - _grab.y)];
    else [s_delegate yarnDraggedTo:m];
}
- (void)mouseUp:(NSEvent *)e {
    s_mouseCaptured = NO;
    id t = _target;
    _target = nil;
    if (!t) return;
    NSPoint v = [self releaseVelocityAt:e.timestamp];
    if (![t isKindOfClass:[Pet class]]) {
        [s_delegate yarnReleasedWithVelocity:v moved:_dragging];
        _dragging = NO;
        pw_overlay_update_hover();
        return;
    }
    if (_dragging) {
        _dragging = NO;
        [s_delegate pet:t dragEndedWithVelocity:v];
        pw_overlay_update_hover();
        return;
    }
    NSUInteger g = ++_clickGen;
    if (e.clickCount >= 2) { [s_delegate petDoubleClicked:t]; return; }
    double wait = MIN([NSEvent doubleClickInterval], 0.3);
    __weak PetOverlayView *ws = self;
    __weak Pet *wp = t;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(wait * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        PetOverlayView *s = ws;
        Pet *p = wp;
        if (s && p && s->_clickGen == g) [s_delegate petClicked:p];
    });
}
- (void)rightMouseDown:(NSEvent *)e {
    id t = [s_delegate hitObjectAt:[NSEvent mouseLocation]];
    if (![t isKindOfClass:[Pet class]]) return;
    NSMenu *m = [s_delegate menuForPet:t];
    if (m) [NSMenu popUpContextMenu:m withEvent:e forView:self];
    pw_overlay_update_hover();
}
@end

void pw_overlay_rebuild(void) {
    for (int i = 0; i < s_n; i++) {
        for (CALayer *l in [s_roots[i].sublayers copy]) [l removeFromSuperlayer];
        [s_wins[i] orderOut:nil];
        [s_wins[i] close];
        s_wins[i] = nil; s_roots[i] = nil;
    }
    s_n = 0;
    for (NSScreen *sc in NSScreen.screens) {
        if (s_n >= PW_MAX_SCREENS) break;
        NSRect f = sc.frame;
        PetOverlayWindow *w = [[PetOverlayWindow alloc] initWithContentRect:f styleMask:NSWindowStyleMaskBorderless | NSWindowStyleMaskNonactivatingPanel
                                                                    backing:NSBackingStoreBuffered defer:NO];
        w.releasedWhenClosed = NO;
        w.hidesOnDeactivate = NO; /* LSUIElement app is almost never active */
        w.becomesKeyOnlyIfNeeded = YES;
        w.floatingPanel = YES;
        w.opaque = NO;
        w.hasShadow = NO;
        w.backgroundColor = NSColor.clearColor;
        w.level = pw_level();
        w.ignoresMouseEvents = YES;
        w.acceptsMouseMovedEvents = YES;
        w.collectionBehavior = NSWindowCollectionBehaviorCanJoinAllSpaces | NSWindowCollectionBehaviorStationary |
                               NSWindowCollectionBehaviorFullScreenAuxiliary | NSWindowCollectionBehaviorIgnoresCycle;
        PetOverlayView *v = [[PetOverlayView alloc] initWithFrame:NSMakeRect(0, 0, f.size.width, f.size.height)];
        CALayer *root = [CALayer layer];
        v.layer = root; /* layer-hosting: AppKit never redraws it */
        v.wantsLayer = YES;
        w.contentView = v;
        [w setFrame:f display:NO];
        [w orderFrontRegardless];
        s_wins[s_n] = w; s_roots[s_n] = root; s_frames[s_n] = f; s_ignore[s_n] = YES;
        s_n++;
    }
}

void pw_overlay_setup(id<PetInteractionDelegate> delegate) {
    s_delegate = delegate;
    pw_overlay_rebuild();
    /* No global monitor (costly SkyLight event stream). Hover is polled in-process; local monitor only sees events aimed at our own overlay (i.e. while hovering a pet), so leaving a pet re-ignores mouse events instantly. */
    [NSEvent addLocalMonitorForEventsMatchingMask:NSEventMaskMouseMoved handler:^NSEvent *(NSEvent *e) { pw_overlay_update_hover(); return e; }];
}

CALayer *pw_overlay_root_for(NSPoint g, NSPoint *origin) {
    int best = 0;
    double bd = DBL_MAX;
    for (int i = 0; i < s_n; i++) {
        if (NSPointInRect(g, s_frames[i])) { best = i; bd = 0; break; }
        double dx = MAX(0, MAX(NSMinX(s_frames[i]) - g.x, g.x - NSMaxX(s_frames[i])));
        double dy = MAX(0, MAX(NSMinY(s_frames[i]) - g.y, g.y - NSMaxY(s_frames[i])));
        if (dx + dy < bd) { bd = dx + dy; best = i; }
    }
    if (s_n == 0) { *origin = NSZeroPoint; return nil; }
    *origin = s_frames[best].origin;
    return s_roots[best];
}

static void pw_hover_at(NSPoint m);
void pw_overlay_update_hover(void) {
    s_lastMouse = [NSEvent mouseLocation];
    pw_hover_at(s_lastMouse);
}
void pw_overlay_poll(void) {
    pw_overlay_update_hover();
}
void pw_overlay_monitor_start(BOOL ownTimer) {
    if (!s_pollTimer) {
        s_pollTimer = dispatch_source_create(DISPATCH_SOURCE_TYPE_TIMER, 0, 0, dispatch_get_main_queue());
        dispatch_source_set_event_handler(s_pollTimer, ^{ pw_overlay_poll(); });
        dispatch_source_set_timer(s_pollTimer, dispatch_time(DISPATCH_TIME_NOW, (int64_t)(PW_POLL_SEC * NSEC_PER_SEC)),
                                  (uint64_t)(PW_POLL_SEC * NSEC_PER_SEC), (uint64_t)(PW_POLL_LEEWAY_SEC * NSEC_PER_SEC));
    }
    if (ownTimer && !s_pollRunning) {
        s_pollRunning = YES;
        dispatch_resume(s_pollTimer);
        pw_overlay_poll();
    } else if (!ownTimer && s_pollRunning) {
        s_pollRunning = NO;
        dispatch_suspend(s_pollTimer);
    }
}

void pw_overlay_monitor_stop(void) {
    if (s_pollRunning) { dispatch_suspend(s_pollTimer); s_pollRunning = NO; }
    s_mouseCaptured = NO;
    for (int i = 0; i < s_n; i++)
        if (!s_ignore[i]) { s_wins[i].ignoresMouseEvents = YES; s_ignore[i] = YES; }
}

void pw_overlay_above_dock(BOOL above) {
    if (above == s_aboveDock) return;
    s_aboveDock = above;
    for (int i = 0; i < s_n; i++) s_wins[i].level = pw_level();
}

static void pw_hover_at(NSPoint m) {
    if (s_n == 0) return;
    BOOL hit = s_mouseCaptured || [s_delegate hitObjectAt:m] != nil;
    for (int i = 0; i < s_n; i++) {
        BOOL ignore = !(hit && NSPointInRect(m, s_frames[i]));
        if (s_ignore[i] != ignore) { s_wins[i].ignoresMouseEvents = ignore; s_ignore[i] = ignore; }
    }
}

#pragma mark - Pet

static CGImageRef s_flameImgs[PET_FX_MAX_FRAMES]; /* decoded once, shared, never freed: a few hundred bytes */

@implementation Pet {
    CGImageRef _imgs[PET_ANIM_COUNT][PET_MAX_FRAMES_PER_ANIM];
    CGImageRef _shown;
    BOOL _shownFlip, _dirtyGeom;
    long _shownX, _shownY;
    CALayer *_layer, *_flames[PET_FX_MAX_ANCHORS];
}

- (instancetype)initWithDefinition:(const PetDefinition *)d scale:(int)s {
    if ((self = [super init])) {
        def = d; scale = s; quoteLast = -1; behavior = PB_FALL; _anim = PET_ANIM_DRAG;
        _layer = [CALayer layer];
        _layer.magnificationFilter = kCAFilterNearest;
        _layer.minificationFilter = kCAFilterNearest;
        _layer.contentsScale = 1.0;
        _layer.contentsGravity = kCAGravityResize;
        _layer.anchorPoint = CGPointMake(0.5, 0);
        _layer.actions = @{ @"contents" : [NSNull null], @"transform" : [NSNull null], @"bounds" : [NSNull null],
                            @"position" : [NSNull null], @"onOrderIn" : [NSNull null], @"onOrderOut" : [NSNull null],
                            @"sublayers" : [NSNull null] };
        [self setScale:s];
    }
    return self;
}

- (CGSize)size { return CGSizeMake(def->sprite->width * scale, def->sprite->height * scale); }
- (NSRect)frameRect { CGSize s = [self size]; return NSMakeRect(x, y + lift, s.width, s.height); }

/* each flame is a sublayer, so it moves and mirrors with the pet; it may hang below the pet's bounds */
- (void)layoutFlame:(int)n {
    const PetFxSprite *fx = &g_jet_flame;
    double w = fx->width * scale, h = fx->height * scale, top = (def->sprite->height - fx->at[n].y) * scale;
    _flames[n].bounds = CGRectMake(0, 0, w, h); /* not frame: the flame may carry a flip transform */
    _flames[n].position = CGPointMake((fx->at[n].x - fx->width / 2) * scale + w / 2, top - h / 2);
}

- (void)setScale:(int)s {
    scale = s;
    CGSize sz = [self size];
    pw_tx_touch();
    _layer.bounds = CGRectMake(0, 0, sz.width, sz.height);
    for (int n = 0; n < PET_FX_MAX_ANCHORS; n++)
        if (_flames[n]) [self layoutFlame:n];
    _dirtyGeom = YES;
}

- (void)showFlame:(int)f flipped:(BOOL)flipped nozzle:(int)n {
    const PetFxSprite *fx = &g_jet_flame;
    if (n < 0 || n >= fx->anchor_count || n >= PET_FX_MAX_ANCHORS) return;
    CALayer *l = _flames[n];
    if (f < 0 || f >= fx->frame_count) {
        if (l && !l.hidden) { pw_tx_touch(); l.hidden = YES; }
        return;
    }
    pw_tx_touch();
    if (!l) {
        l = _flames[n] = [CALayer layer];
        l.magnificationFilter = kCAFilterNearest;
        l.contentsScale = 1.0;
        l.actions = _layer.actions;
        [_layer addSublayer:l];
        [self layoutFlame:n];
    }
    if (!s_flameImgs[f]) s_flameImgs[f] = pet_decode_frame(fx->frames[f], fx->width, fx->height, fx->palette);
    l.contents = (__bridge id)s_flameImgs[f];
    l.transform = flipped ? CATransform3DMakeScale(-1, 1, 1) : CATransform3DIdentity;
    l.hidden = NO;
}

- (void)setAnim:(PetAnimState)a {
    if (a != _anim) { _anim = a; frame = 0; animTime = 0; }
}

- (void)advanceAnim:(double)dt fps:(double)fps {
    animTime += dt;
    double per = 1.0 / fps;
    /* at most one frame per tick so 4-frame cycles never skip a pose */
    if (animTime >= per) { frame++; animTime = MIN(animTime - per, per); }
}

- (int)resolve:(PetAnimState *)a frame:(int)f {
    const PetSpriteData *s = def->sprite;
    int n = s->frame_counts[*a];
    if (n <= 0) { *a = PET_ANIM_IDLE; n = s->frame_counts[*a]; }
    if (n <= 0) return -1;
    if (n > PET_MAX_FRAMES_PER_ANIM) n = PET_MAX_FRAMES_PER_ANIM;
    return f % n;
}

- (CGImageRef)currentImage {
    PetAnimState a = _anim;
    int f = [self resolve:&a frame:frame];
    if (f < 0) return NULL;
    const PetSpriteData *s = def->sprite;
    if (!_imgs[a][f]) _imgs[a][f] = pet_decode_frame(s->frames[a][f], s->width, s->height, s->palette);
    return _imgs[a][f];
}

- (BOOL)hitAt:(NSPoint)g {
    NSRect r = [self frameRect];
    if (!NSPointInRect(g, r)) return NO;
    PetAnimState a = _anim;
    int f = [self resolve:&a frame:frame];
    if (f < 0) return YES;
    const PetSpriteData *s = def->sprite;
    const uint8_t *px = s->frames[a][f];
    if (!px) return YES;
    int sx = (int)((g.x - r.origin.x) / scale), sy = s->height - 1 - (int)((g.y - r.origin.y) / scale);
    if (facingLeft) sx = s->width - 1 - sx;
    if (sx < 0 || sy < 0 || sx >= s->width || sy >= s->height) return NO;
    /* 1-sprite-pixel slack so thin outlines are still easy to grab */
    for (int dy = -1; dy <= 1; dy++)
        for (int dx = -1; dx <= 1; dx++) {
            int xx = sx + dx, yy = sy + dy;
            if (xx >= 0 && yy >= 0 && xx < s->width && yy < s->height && px[yy * s->width + xx]) return YES;
        }
    return NO;
}

- (void)render {
    CGImageRef img = [self currentImage];
    CGSize sz = [self size];
    long rx = lround(x), ry = lround(y + lift);
    NSPoint origin;
    CALayer *root = pw_overlay_root_for(NSMakePoint(rx + sz.width / 2, ry + sz.height / 2), &origin);
    BOOL reparent = root && _layer.superlayer != root;
    if (img == _shown && facingLeft == _shownFlip && rx == _shownX && ry == _shownY && !reparent && !_dirtyGeom) return;
    pw_tx_touch();
    if (reparent) [root addSublayer:_layer];
    if (img != _shown) { _layer.contents = (__bridge id)img; _shown = img; }
    if (facingLeft != _shownFlip) {
        _layer.transform = facingLeft ? CATransform3DMakeScale(-1, 1, 1) : CATransform3DIdentity;
        _shownFlip = facingLeft;
    }
    _layer.position = CGPointMake(rx + sz.width / 2 - origin.x, ry - origin.y);
    _shownX = rx; _shownY = ry; _dirtyGeom = NO;
}

- (void)releaseImages {
    for (int a = 0; a < PET_ANIM_COUNT; a++)
        for (int f = 0; f < PET_MAX_FRAMES_PER_ANIM; f++)
            if (_imgs[a][f]) { CGImageRelease(_imgs[a][f]); _imgs[a][f] = NULL; }
    _shown = NULL;
}

- (void)dismiss {
    [self.bubble close];
    self.bubble = nil;
    pw_tx_touch();
    _layer.contents = nil;
    [_layer removeFromSuperlayer];
    [self releaseImages];
}

- (void)dealloc { [self releaseImages]; }
@end
