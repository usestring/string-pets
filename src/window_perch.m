#import "window_perch.h"
#import <QuartzCore/QuartzCore.h>
#include <unistd.h>

#define WP_MAX 48
static CGRect s_rects[WP_MAX]; /* Cocoa coords, front-to-back */
static int s_count = 0;
static double s_last = -100;

static void wp_refresh(void) {
    double now = CACurrentMediaTime();
    if (now - s_last < 1.5) return;
    s_last = now;
    s_count = 0;
    CFArrayRef list = CGWindowListCopyWindowInfo(kCGWindowListOptionOnScreenOnly | kCGWindowListExcludeDesktopElements, kCGNullWindowID);
    if (!list) return;
    double primaryH = NSMaxY([NSScreen screens].firstObject.frame);
    pid_t me = getpid();
    CFIndex n = CFArrayGetCount(list);
    for (CFIndex i = 0; i < n && s_count < WP_MAX; i++) {
        NSDictionary *w = (__bridge NSDictionary *)CFArrayGetValueAtIndex(list, i);
        if ([w[(id)kCGWindowLayer] intValue] != 0) continue;
        if ([w[(id)kCGWindowOwnerPID] intValue] == me) continue;
        if ([w[(id)kCGWindowAlpha] doubleValue] < 0.1) continue;
        if (w[(id)kCGWindowIsOnscreen] && ![w[(id)kCGWindowIsOnscreen] boolValue]) continue;
        NSString *owner = w[(id)kCGWindowOwnerName];
        if (!owner || [owner isEqualToString:@"Window Server"] || [owner isEqualToString:@"Wallpaper"] ||
            [owner isEqualToString:@"Dock"] || [owner isEqualToString:@"Control Center"] ||
            [owner isEqualToString:@"Notification Center"] || [owner isEqualToString:@"SystemUIServer"] ||
            [owner isEqualToString:@"Spotlight"]) continue;
        CGRect b;
        if (!CGRectMakeWithDictionaryRepresentation((__bridge CFDictionaryRef)w[(id)kCGWindowBounds], &b)) continue;
        if (b.size.width < 120 || b.size.height < 60) continue;
        s_rects[s_count++] = CGRectMake(b.origin.x, primaryH - b.origin.y - b.size.height, b.size.width, b.size.height);
    }
    CFRelease(list);
}

static BOOL wp_occluded(int idx, double x, double y) {
    for (int j = 0; j < idx; j++)
        if (CGRectContainsPoint(s_rects[j], CGPointMake(x, y))) return YES;
    return NO;
}

BOOL wp_find_landing(double prevY, double newY, double cx, double *top, double *minX, double *maxX) {
    wp_refresh();
    BOOL found = NO;
    for (int i = 0; i < s_count; i++) {
        double t = CGRectGetMaxY(s_rects[i]);
        if (prevY + 0.5 < t || newY > t) continue;
        if (cx < CGRectGetMinX(s_rects[i]) + 16 || cx > CGRectGetMaxX(s_rects[i]) - 16) continue;
        if (wp_occluded(i, cx, t + 1)) continue;
        if (!found || t > *top) {
            *top = t;
            *minX = CGRectGetMinX(s_rects[i]);
            *maxX = CGRectGetMaxX(s_rects[i]);
            found = YES;
        }
    }
    return found;
}

BOOL wp_surface_valid(double top, double cx) {
    wp_refresh();
    for (int i = 0; i < s_count; i++)
        if (fabs(CGRectGetMaxY(s_rects[i]) - top) < 1.0 && cx >= CGRectGetMinX(s_rects[i]) && cx <= CGRectGetMaxX(s_rects[i]))
            return !wp_occluded(i, cx, top + 1);
    return NO;
}

void wp_invalidate(void) { s_last = -100; }
