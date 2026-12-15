#import "window_perch.h"
#import <QuartzCore/QuartzCore.h>
#include <unistd.h>

#define WP_MAX 48
static CGRect s_rects[WP_MAX]; /* Cocoa coords, front-to-back */
static CGWindowID s_ids[WP_MAX];
static int s_count = 0;
static double s_last = -100;

static BOOL wp_perchable(NSDictionary *w, double primaryH, CGRect *frame) {
    if ([w[(id)kCGWindowLayer] intValue] != 0 || [w[(id)kCGWindowAlpha] doubleValue] < 0.1) return NO;
    CGRect b;
    if (!CGRectMakeWithDictionaryRepresentation((__bridge CFDictionaryRef)w[(id)kCGWindowBounds], &b)) return NO;
    if (b.size.width < 120 || b.size.height < 60) return NO;
    *frame = CGRectMake(b.origin.x, primaryH - b.origin.y - b.size.height, b.size.width, b.size.height);
    return YES;
}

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
        CGRect f;
        if (!wp_perchable(w, primaryH, &f)) continue;
        if ([w[(id)kCGWindowOwnerPID] intValue] == me) continue;
        if (w[(id)kCGWindowIsOnscreen] && ![w[(id)kCGWindowIsOnscreen] boolValue]) continue;
        NSString *owner = w[(id)kCGWindowOwnerName];
        if (!owner || [owner isEqualToString:@"Window Server"] || [owner isEqualToString:@"Wallpaper"] ||
            [owner isEqualToString:@"Dock"] || [owner isEqualToString:@"Control Center"] ||
            [owner isEqualToString:@"Notification Center"] || [owner isEqualToString:@"SystemUIServer"] ||
            [owner isEqualToString:@"Spotlight"]) continue;
        s_ids[s_count] = [w[(id)kCGWindowNumber] unsignedIntValue];
        s_rects[s_count++] = f;
    }
    CFRelease(list);
}

static BOOL wp_occluded(int idx, double x, double y) {
    for (int j = 0; j < idx; j++)
        if (CGRectContainsPoint(s_rects[j], CGPointMake(x, y))) return YES;
    return NO;
}

static int wp_index(CGWindowID win) {
    for (int i = 0; i < s_count; i++)
        if (s_ids[i] == win) return i;
    return -1;
}

static BOOL wp_listed(CGWindowID win) {
    wp_refresh();
    return wp_index(win) >= 0;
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

CGWindowID wp_window_at(double top, double cx, CGRect *frame) {
    wp_refresh();
    for (int i = 0; i < s_count; i++)
        if (fabs(CGRectGetMaxY(s_rects[i]) - top) < 1.0 && cx >= CGRectGetMinX(s_rects[i]) && cx <= CGRectGetMaxX(s_rects[i]) &&
            !wp_occluded(i, cx, top + 1)) {
            *frame = s_rects[i];
            return s_ids[i];
        }
    return 0;
}

BOOL wp_spot_covered(CGWindowID win, double cx, double top) {
    wp_refresh();
    int i = wp_index(win);
    return i < 0 || wp_occluded(i, cx, top + 1);
}

BOOL wp_track(const CGWindowID *ids, int n, CGRect *frames) {
    const void *want[WP_MAX]; /* the IDs themselves are the array's values, as the call expects */
    int u = 0;
    for (int i = 0; i < n; i++) {
        frames[i] = CGRectNull;
        int k = 0;
        while (k < u && (CGWindowID)(uintptr_t)want[k] != ids[i]) k++;
        if (k == u && u < WP_MAX) want[u++] = (const void *)(uintptr_t)ids[i];
    }
    if (u == 0) return YES;
    CFArrayRef arr = CFArrayCreate(NULL, want, u, NULL);
    CFArrayRef list = arr ? CGWindowListCreateDescriptionFromArray(arr) : NULL;
    if (arr) CFRelease(arr);
    if (!list) return NO;
    double primaryH = NSMaxY([NSScreen screens].firstObject.frame);
    for (CFIndex k = 0; k < CFArrayGetCount(list); k++) {
        NSDictionary *w = (__bridge NSDictionary *)CFArrayGetValueAtIndex(list, k);
        CGWindowID num = [w[(id)kCGWindowNumber] unsignedIntValue];
        /* the on-screen key is optional: without it, trust the on-screen list (at most 1.5 s old) */
        NSNumber *on = w[(id)kCGWindowIsOnscreen];
        CGRect f;
        if (!(on ? on.boolValue : wp_listed(num)) || !wp_perchable(w, primaryH, &f)) continue;
        for (int i = 0; i < n; i++)
            if (ids[i] == num) frames[i] = f;
        int listed = wp_index(num);
        if (listed >= 0) s_rects[listed] = f;
    }
    CFRelease(list);
    return YES;
}

BOOL wp_ride(CGRect was, CGRect now, double x, double w, double h, const CGRect *screens, const CGRect *visible,
             int nScreens, WPRide *out) {
    double cx = x + w / 2, dx = CGRectGetMinX(now) - CGRectGetMinX(was);
    if (fabs(CGRectGetWidth(now) - CGRectGetWidth(was)) < 0.5) {
        cx += dx;
    } else if (fabs(dx) >= 0.5 && fabs(CGRectGetMaxX(now) - CGRectGetMaxX(was)) >= 0.5) {
        /* both side edges moved (zoom, tiling): keep the distance from the left edge, inside the landing margin */
        double m = MIN(16, CGRectGetWidth(now) / 2);
        cx = MAX(CGRectGetMinX(now) + m, MIN(CGRectGetMaxX(now) - m, cx + dx));
    } /* else one side edge was dragged: the spot under the pet did not move */
    double top = CGRectGetMaxY(now);
    if (cx < CGRectGetMinX(now) || cx > CGRectGetMaxX(now)) return NO;
    for (int i = 0; i < nScreens; i++) {
        if (!CGRectContainsPoint(screens[i], CGPointMake(cx, top + h / 2))) continue;
        if (top <= CGRectGetMinY(visible[i]) + 20 || top >= CGRectGetMaxY(visible[i]) - h / 2) return NO;
        *out = (WPRide){ cx - w / 2, top, CGRectGetMinX(now), CGRectGetMaxX(now) };
        return YES;
    }
    return NO;
}

void wp_invalidate(void) { s_last = -100; }
