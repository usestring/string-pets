#import "yarn_ball.h"
#import "pet_window.h"

@implementation YarnBall {
    CALayer *_box, *_ballLayer, *_tail;
    CGImageRef _frames[4];
    int _scale, _frame;
    double _roll, _tailAngle;
    long _shownX, _shownY;
    CGImageRef _shown;
    BOOL _tailOn, _shownTail, _dirty;
    double _shownAngle;
    NSRect _vis;
    double _visCheck;
}

- (instancetype)initWithScale:(int)scale {
    if ((self = [super init])) {
        for (int i = 0; i < 4 && i < g_yarn_sprite.frame_count; i++)
            _frames[i] = pet_decode_frame(g_yarn_sprite.frames[i], g_yarn_sprite.size, g_yarn_sprite.size, g_yarn_sprite.palette);
        NSDictionary *noAnim = @{ @"contents" : [NSNull null], @"transform" : [NSNull null], @"bounds" : [NSNull null],
                                  @"position" : [NSNull null], @"hidden" : [NSNull null], @"sublayers" : [NSNull null],
                                  @"onOrderIn" : [NSNull null], @"onOrderOut" : [NSNull null] };
        _box = [CALayer layer];
        _box.actions = noAnim;
        _tail = [CALayer layer];
        CGColorRef cobalt = CGColorCreateSRGB(0.024, 0.278, 0.831, 1);
        _tail.backgroundColor = cobalt;
        CGColorRelease(cobalt);
        _tail.anchorPoint = CGPointMake(0, 0.5);
        _tail.allowsEdgeAntialiasing = NO;
        _tail.edgeAntialiasingMask = 0;
        _tail.actions = noAnim;
        _tail.opacity = 0.75; /* subtle speed-trail, never a hard stub */
        _tail.hidden = YES;
        _ballLayer = [CALayer layer];
        _ballLayer.magnificationFilter = kCAFilterNearest;
        _ballLayer.minificationFilter = kCAFilterNearest;
        _ballLayer.contentsScale = 1.0;
        _ballLayer.actions = noAnim;
        [_box addSublayer:_tail];
        [_box addSublayer:_ballLayer];
        _shownX = _shownY = LONG_MIN;
        [self setScale:scale];
    }
    return self;
}

- (double)ballSize { return g_yarn_sprite.size * _scale; }
- (double)margin { return 6.0 * _scale; }

- (void)setScale:(int)scale {
    _scale = scale;
    double b = [self ballSize], m = [self margin], W = b + 2 * m;
    pw_tx_touch();
    _box.bounds = CGRectMake(0, 0, W, W);
    _ballLayer.frame = CGRectMake(m, m, b, b);
    _tail.bounds = CGRectMake(0, 0, m + b / 2, scale);
    _tail.cornerRadius = scale * 0.5;
    _tail.position = CGPointMake(W / 2, W / 2);
    _dirty = YES;
}

- (void)placeAt:(NSPoint)c { x = c.x; y = c.y; vx = vy = 0; }
- (void)kick:(NSPoint)v { vx = v.x; vy = v.y; }

- (NSRect)visibleFrame {
    NSPoint c = NSMakePoint(x, y);
    if (_visCheck > 0 && NSPointInRect(c, NSInsetRect(_vis, -1, -200))) return _vis;
    _visCheck = 1;
    NSScreen *best = NSScreen.mainScreen;
    double bd = DBL_MAX;
    for (NSScreen *s in NSScreen.screens) {
        if (NSPointInRect(c, s.frame)) { best = s; break; }
        double d = fabs(NSMidX(s.frame) - x);
        if (d < bd) { bd = d; best = s; }
    }
    _vis = best.visibleFrame;
    return _vis;
}
- (void)invalidateScreens { _visCheck = 0; }

- (double)floorY { return NSMinY([self visibleFrame]) + [self ballSize] / 2; }
- (BOOL)airborne { return dragging || y > [self floorY] + 1 || fabs(vy) > 1; }

- (BOOL)hitAt:(NSPoint)g {
    double r = [self ballSize] / 2 + _scale;
    return fabs(g.x - x) <= r && fabs(g.y - y) <= r;
}

- (BOOL)step:(double)dt {
    if (dragging) return YES;
    /* substeps of at most 50 ms: a slower tick still simulates the full dt */
    int steps = MAX(1, (int)ceil(dt / 0.05));
    double stepDt = dt / steps;
    BOOL moving = YES;
    for (int i = 0; i < steps && moving; i++) {
        NSRect vis = [self visibleFrame];
        double r = [self ballSize] / 2, floor = NSMinY(vis) + r;
        double g = 700.0 * _scale;
        if (y > floor + 0.5 || vy > 0) vy -= g * stepDt;
        x += vx * stepDt;
        y += vy * stepDt;
        if (x < NSMinX(vis) + r) { x = NSMinX(vis) + r; vx = fabs(vx) * 0.7; }
        if (x > NSMaxX(vis) - r) { x = NSMaxX(vis) - r; vx = -fabs(vx) * 0.7; }
        if (y > NSMaxY(vis) - r) { y = NSMaxY(vis) - r; if (vy > 0) vy = -vy * 0.5; }
        if (y <= floor) {
            y = floor;
            vy = (fabs(vy) > 40.0 * _scale) ? -vy * 0.55 : 0;
            vx *= pow(0.3, stepDt);
            if (fabs(vx) < 4) vx = 0;
        }
        _roll += fabs(vx) * stepDt;
        double step = 2.0 * _scale;
        if (_roll >= step) { _frame = (_frame + (vx >= 0 ? 1 : 3) * (int)(_roll / step)) % 4; _roll = fmod(_roll, step); }
        double sp = hypot(vx, vy);
        _tailOn = sp > 45; /* resting/slow ball stays pure pixel art */
        if (_tailOn) _tailAngle = round(atan2(-vy, -vx) / (M_PI / 4)) * (M_PI / 4); /* 8 pixel-art directions */
        moving = sp > 0.5 || y > floor + 0.5;
    }
    return moving;
}

- (void)render {
    CGImageRef img = _frames[_frame % 4];
    long rx = lround(x), ry = lround(y);
    NSPoint origin;
    CALayer *root = pw_overlay_root_for(NSMakePoint(rx, ry), &origin);
    BOOL reparent = root && _box.superlayer != root;
    BOOL tailChanged = _tailOn != _shownTail || (_tailOn && _tailAngle != _shownAngle);
    if (img == _shown && rx == _shownX && ry == _shownY && !reparent && !tailChanged && !_dirty) return;
    pw_tx_touch();
    if (reparent) [root addSublayer:_box];
    if (img != _shown) { _ballLayer.contents = (__bridge id)img; _shown = img; }
    if (tailChanged) {
        _tail.hidden = !_tailOn;
        if (_tailOn) _tail.transform = CATransform3DMakeRotation(_tailAngle, 0, 0, 1);
        _shownTail = _tailOn; _shownAngle = _tailAngle;
    }
    _box.position = CGPointMake(rx - origin.x, ry - origin.y);
    _shownX = rx; _shownY = ry; _dirty = NO;
}

- (void)dismiss {
    pw_tx_touch();
    _ballLayer.contents = nil;
    [_box removeFromSuperlayer];
    for (int i = 0; i < 4; i++) if (_frames[i]) { CGImageRelease(_frames[i]); _frames[i] = NULL; }
    _shown = NULL;
}

- (void)dealloc { for (int i = 0; i < 4; i++) if (_frames[i]) CGImageRelease(_frames[i]); }
@end
