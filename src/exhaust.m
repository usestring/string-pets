#import "exhaust.h"
#import "pet_window.h"

typedef struct { double x, y, vx, vy, life, span; BOOL smoke; } ExBit;
static ExBit s_bits[EX_MAX];
static __strong CALayer *s_layers[EX_MAX];
static int s_live = 0;

static double ex_rand(double a, double b) { return a + (b - a) * (arc4random_uniform(1000000) / 1000000.0); }

static void ex_place(int i) {
    NSPoint origin;
    CALayer *root = pw_overlay_root_for(NSMakePoint(s_bits[i].x, s_bits[i].y), &origin);
    if (root && s_layers[i].superlayer != root) [root addSublayer:s_layers[i]];
    s_layers[i].position = CGPointMake(round(s_bits[i].x) - origin.x, round(s_bits[i].y) - origin.y);
}

void ex_emit(NSPoint g, BOOL smoke, int scale) {
    int i = 0;
    while (i < EX_MAX && s_bits[i].life > 0) i++;
    if (i == EX_MAX) return;
    if (!s_layers[i]) {
        s_layers[i] = [CALayer layer];
        s_layers[i].anchorPoint = CGPointZero; /* whole-point corners keep the pixels crisp */
        s_layers[i].actions = @{ @"position" : [NSNull null], @"opacity" : [NSNull null], @"bounds" : [NSNull null],
                                 @"backgroundColor" : [NSNull null], @"hidden" : [NSNull null], @"onOrderIn" : [NSNull null],
                                 @"onOrderOut" : [NSNull null] };
    }
    /* embers: one pixel of the flame's yellow, orange or red that falls fast; smoke: a slow grey 2x2 puff */
    static const uint8_t ember[3][3] = { { 0xFF, 0xC9, 0x3C }, { 0xFF, 0x8C, 0x1A }, { 0xE8, 0x43, 0x1E } };
    const uint8_t *c = ember[arc4random_uniform(3)];
    CGColorRef col = smoke ? CGColorCreateSRGB(0.62, 0.65, 0.71, 1) : CGColorCreateSRGB(c[0] / 255.0, c[1] / 255.0, c[2] / 255.0, 1);
    double px = smoke ? 2 * scale : scale;
    s_bits[i] = (ExBit){ g.x + ex_rand(-1, 1) * scale, g.y, ex_rand(-4, 4) * scale, -(smoke ? ex_rand(3, 7) : ex_rand(10, 18)) * scale,
                         0, smoke ? ex_rand(0.7, 1.2) : ex_rand(0.35, 0.7), smoke };
    s_bits[i].life = s_bits[i].span;
    pw_tx_touch();
    s_layers[i].backgroundColor = col;
    CGColorRelease(col);
    s_layers[i].bounds = CGRectMake(0, 0, px, px);
    s_layers[i].opacity = smoke ? 0.6 : 1;
    s_layers[i].hidden = NO;
    ex_place(i);
    s_live++;
}

BOOL ex_step(double dt) {
    if (s_live == 0) return NO;
    pw_tx_touch();
    for (int i = 0; i < EX_MAX; i++) {
        ExBit *b = &s_bits[i];
        if (b->life <= 0) continue;
        b->life -= dt;
        if (b->life <= 0) { s_layers[i].hidden = YES; s_live--; continue; }
        b->x += b->vx * dt;
        b->y += b->vy * dt;
        b->vx *= pow(0.3, dt); /* drift slows sideways, keeps falling */
        double t = b->life / b->span;
        s_layers[i].opacity = b->smoke ? 0.6 * t : (t > 0.5 ? 1 : 2 * t);
        ex_place(i);
    }
    return s_live > 0;
}

void ex_clear(void) {
    if (s_live == 0) return;
    pw_tx_touch();
    for (int i = 0; i < EX_MAX; i++)
        if (s_bits[i].life > 0) { s_bits[i].life = 0; s_layers[i].hidden = YES; }
    s_live = 0;
}
