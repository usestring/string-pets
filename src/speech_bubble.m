#import "speech_bubble.h"
#import <QuartzCore/QuartzCore.h>

#define SB_PAD 8.0
#define SB_TAIL 8.0
#define SB_MAXW 240.0

@implementation SpeechBubble {
    NSWindow *_win;
    CALayer *_box, *_dot, *_tail1, *_tail2;
    NSTextField *_name, *_body;
    NSUInteger _gen;
    NSSize _size;
}

static CGColorRef sb_rgb(double r, double g, double b) { return CGColorCreateSRGB(r, g, b, 1.0); }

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
    CGColorRef ink = sb_rgb(0.078, 0.094, 0.141), paper = sb_rgb(0.957, 0.969, 0.988);
    _box = [CALayer layer];
    _box.backgroundColor = paper; _box.borderColor = ink; _box.borderWidth = 2;
    _tail1 = [CALayer layer]; _tail1.backgroundColor = paper; _tail1.borderColor = ink; _tail1.borderWidth = 2;
    _tail2 = [CALayer layer]; _tail2.backgroundColor = ink;
    _dot = [CALayer layer]; _dot.borderColor = ink; _dot.borderWidth = 1;
    CGColorRelease(ink); CGColorRelease(paper);
    for (CALayer *l in @[ _box, _tail1, _tail2, _dot ]) [v.layer addSublayer:l];
    _name = [NSTextField labelWithString:@""];
    _name.font = [NSFont monospacedSystemFontOfSize:11 weight:NSFontWeightBold];
    _name.textColor = [NSColor colorWithSRGBRed:0.078 green:0.094 blue:0.141 alpha:1];
    _body = [NSTextField wrappingLabelWithString:@""];
    _body.font = [NSFont systemFontOfSize:12];
    _body.textColor = [NSColor colorWithSRGBRed:0.078 green:0.094 blue:0.141 alpha:1];
    _body.preferredMaxLayoutWidth = SB_MAXW - 2 * SB_PAD;
    [v addSubview:_name];
    [v addSubview:_body];
    _win.contentView = v;
}

- (void)showText:(NSString *)text name:(NSString *)name accent:(NSColor *)accent above:(NSRect)petFrame {
    if (!_win) [self build];
    _name.stringValue = name ?: @"";
    _body.stringValue = text ?: @"";
    NSSize ns = _name.intrinsicContentSize;
    NSSize bs = [_body.cell cellSizeForBounds:NSMakeRect(0, 0, SB_MAXW - 2 * SB_PAD, 1000)];
    CGFloat w = ceil(MAX(ns.width + 14, bs.width)) + 2 * SB_PAD;
    w = MIN(MAX(w, 90), SB_MAXW);
    CGFloat h = ceil(ns.height + bs.height) + 2 * SB_PAD + 2;
    _size = NSMakeSize(w, h + SB_TAIL);
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    _box.frame = CGRectMake(0, SB_TAIL, w, h);
    _tail1.frame = CGRectMake(14, SB_TAIL - 4, 8, 6);
    _tail2.frame = CGRectMake(12, 0, 4, 4);
    _dot.frame = CGRectMake(SB_PAD, SB_TAIL + h - SB_PAD - 10, 8, 8);
    _dot.backgroundColor = accent.CGColor;
    [CATransaction commit];
    _name.frame = NSMakeRect(SB_PAD + 12, SB_TAIL + h - SB_PAD - ns.height, w - 2 * SB_PAD - 12, ns.height);
    _body.frame = NSMakeRect(SB_PAD, SB_TAIL + SB_PAD, w - 2 * SB_PAD, ceil(bs.height));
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
    CGFloat bx = NSMidX(r) - 18, by = NSMaxY(r) + 2;
    bx = MAX(NSMinX(vis), MIN(bx, NSMaxX(vis) - _size.width));
    by = MIN(by, NSMaxY(vis) - _size.height);
    NSRect f = NSMakeRect(round(bx), round(by), _size.width, _size.height);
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
