#import "speech_bubble.h"
#import <QuartzCore/QuartzCore.h>

#define SB_PADX 11.0   /* text padding inside bubble */
#define SB_PADY 7.0
#define SB_R 12.0      /* corner radius */
#define SB_TAIL_H 7.0  /* pointer height */
#define SB_TAIL_HALF 6.0 /* half of pointer base width (12pt) */
#define SB_SHADOW 9.0  /* transparent window padding so the shadow never clips */
#define SB_MINW 54.0
#define SB_MAXW 230.0

@implementation SpeechBubble {
    NSWindow *_win;
    CAShapeLayer *_shape;
    NSTextField *_body;
    NSUInteger _gen;
    NSSize _size;     /* window size incl. shadow padding */
    CGFloat _bw, _bh; /* bubble body size (excl. tail & padding) */
    CGFloat _tailX;   /* tail centre, in bubble-local x */
}

- (void)build {
    _win = [[NSWindow alloc] initWithContentRect:NSMakeRect(0, 0, 100, 40) styleMask:NSWindowStyleMaskBorderless
                                         backing:NSBackingStoreBuffered defer:YES];
    _win.releasedWhenClosed = NO;
    _win.opaque = NO;
    _win.hasShadow = NO;
    _win.backgroundColor = NSColor.clearColor;
    _win.ignoresMouseEvents = YES;
    _win.level = NSFloatingWindowLevel + 1;
    _win.collectionBehavior = NSWindowCollectionBehaviorCanJoinAllSpaces | NSWindowCollectionBehaviorStationary |
                              NSWindowCollectionBehaviorFullScreenAuxiliary | NSWindowCollectionBehaviorIgnoresCycle;
    NSView *v = [[NSView alloc] initWithFrame:NSMakeRect(0, 0, 100, 40)];
    v.wantsLayer = YES;
    _shape = [CAShapeLayer layer];
    _shape.fillColor = [NSColor colorWithSRGBRed:1 green:1 blue:1 alpha:0.97].CGColor;
    _shape.strokeColor = [NSColor colorWithSRGBRed:0.078 green:0.094 blue:0.141 alpha:0.22].CGColor;
    _shape.lineWidth = 1.25;
    _shape.lineJoin = kCALineJoinRound;
    _shape.shadowColor = NSColor.blackColor.CGColor;
    _shape.shadowOpacity = 0.20f;
    _shape.shadowRadius = 4;
    _shape.shadowOffset = CGSizeMake(0, -1.5);
    [v.layer addSublayer:_shape];
    _body = [NSTextField wrappingLabelWithString:@""];
    _body.font = [NSFont systemFontOfSize:12.5 weight:NSFontWeightRegular];
    _body.textColor = [NSColor colorWithSRGBRed:0.067 green:0.094 blue:0.153 alpha:1];
    _body.alignment = NSTextAlignmentLeft;
    _body.preferredMaxLayoutWidth = SB_MAXW - 2 * SB_PADX;
    [v addSubview:_body];
    _win.contentView = v;
}

/* Rounded rect + seamless triangular pointer on the bottom edge, in window coordinates. */
- (void)updatePath {
    CGFloat x0 = SB_SHADOW, y0 = SB_SHADOW + SB_TAIL_H, x1 = x0 + _bw, y1 = y0 + _bh, r = SB_R;
    CGFloat tx = x0 + _tailX;
    CGMutablePathRef p = CGPathCreateMutable();
    CGPathMoveToPoint(p, NULL, x0 + r, y0);
    CGPathAddLineToPoint(p, NULL, tx - SB_TAIL_HALF, y0);
    CGPathAddLineToPoint(p, NULL, tx, SB_SHADOW);
    CGPathAddLineToPoint(p, NULL, tx + SB_TAIL_HALF, y0);
    CGPathAddLineToPoint(p, NULL, x1 - r, y0);
    CGPathAddArcToPoint(p, NULL, x1, y0, x1, y0 + r, r);
    CGPathAddLineToPoint(p, NULL, x1, y1 - r);
    CGPathAddArcToPoint(p, NULL, x1, y1, x1 - r, y1, r);
    CGPathAddLineToPoint(p, NULL, x0 + r, y1);
    CGPathAddArcToPoint(p, NULL, x0, y1, x0, y1 - r, r);
    CGPathAddLineToPoint(p, NULL, x0, y0 + r);
    CGPathAddArcToPoint(p, NULL, x0, y0, x0 + r, y0, r);
    CGPathCloseSubpath(p);
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    _shape.frame = CGRectMake(0, 0, _size.width, _size.height);
    _shape.path = p;
    _shape.shadowPath = p;
    [CATransaction commit];
    CGPathRelease(p);
}

- (void)showText:(NSString *)text name:(NSString *)name accent:(NSColor *)accent above:(NSRect)petFrame {
    (void)name; (void)accent;
    if (!_win) [self build];
    _body.stringValue = text ?: @"";
    NSSize bs = [_body.cell cellSizeForBounds:NSMakeRect(0, 0, SB_MAXW - 2 * SB_PADX, 1000)];
    CGFloat tw = ceil(bs.width) + 1, th = ceil(bs.height);
    _bw = MIN(MAX(tw + 2 * SB_PADX, SB_MINW), SB_MAXW);
    _bh = th + 2 * SB_PADY;
    _size = NSMakeSize(_bw + 2 * SB_SHADOW, _bh + SB_TAIL_H + 2 * SB_SHADOW);
    _tailX = _bw / 2;
    _body.frame = NSMakeRect(SB_SHADOW + (_bw - tw) / 2, SB_SHADOW + SB_TAIL_H + SB_PADY, tw, th);
    [self updatePath];
    [self followRect:petFrame force:YES];
    [_win orderFrontRegardless];
    _visible = YES;
    NSUInteger g = ++_gen;
    __weak SpeechBubble *ws = self;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 6 * NSEC_PER_SEC), dispatch_get_main_queue(), ^{
        SpeechBubble *s = ws;
        if (s && s->_gen == g) [s hide];
    });
}

- (void)followRect:(NSRect)r { [self followRect:r force:NO]; }

- (void)followRect:(NSRect)r force:(BOOL)force {
    if (!_visible && !force) return;
    NSRect vis = NSScreen.mainScreen.visibleFrame;
    for (NSScreen *s in NSScreen.screens)
        if (NSPointInRect(NSMakePoint(NSMidX(r), NSMidY(r)), s.frame)) { vis = s.visibleFrame; break; }
    CGFloat mid = NSMidX(r);
    CGFloat bx = mid - _bw / 2; /* bubble body left edge, screen coords */
    bx = MAX(NSMinX(vis), MIN(bx, NSMaxX(vis) - _bw));
    CGFloat by = MIN(NSMaxY(r) + 2 - SB_SHADOW, NSMaxY(vis) - _size.height + SB_SHADOW);
    CGFloat lo = SB_R + SB_TAIL_HALF, hi = _bw - SB_R - SB_TAIL_HALF;
    CGFloat tx = MAX(lo, MIN(mid - bx, hi));
    if (fabs(tx - _tailX) > 0.25) { _tailX = tx; [self updatePath]; }
    NSRect f = NSMakeRect(round(bx - SB_SHADOW), round(by), _size.width, _size.height);
    if (!NSEqualRects(f, _win.frame)) [_win setFrame:f display:NO];
}

- (void)hide {
    _gen++;
    _visible = NO;
    [_win orderOut:nil];
}

- (void)close {
    [self hide];
    [_win close];
    _win = nil;
}
@end
