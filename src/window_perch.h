#ifndef STRING_PETS_WINDOW_PERCH_H
#define STRING_PETS_WINDOW_PERCH_H
#import <Cocoa/Cocoa.h>

/* Lazily queried (>=1.5s rate limit) top edges of other apps' on-screen windows,
 * in Cocoa screen coordinates. Uses only window numbers and kCGWindowBounds (no Screen Recording). */
BOOL wp_find_landing(double prevY, double newY, double cx, double *top, double *minX, double *maxX);
void wp_invalidate(void);
/* The window whose top edge holds the spot (cx, top), and its frame, from that same list; 0 if none. */
CGWindowID wp_window_at(double top, double cx, CGRect *frame);
/* YES when window `win` has left the screen or another window now covers the spot (cx, top) on its top edge. */
BOOL wp_spot_covered(CGWindowID win, double cx, double top);
/* Current frames of these windows, read by number in one call. A window that closed, minimized, hid or left the
 * Space comes back as CGRectNull. Also keeps the list's copies of them current for landings. NO if the read failed. */
BOOL wp_track(const CGWindowID *ids, int n, CGRect *frames);

/* A pet `w` x `h` with its left edge at `x` sits on a window's top edge, and the window's frame changes from `was` to
 * `now`. A move carries the pet along. A resize that keeps one side edge in place leaves the pet where it is; one
 * that moves both (zoom, tiling) keeps its distance from the left edge, pulled back onto the new width. Returns NO
 * when the pet loses its spot: off the new top edge, on no screen, or where a landing could not put it (within 20
 * points of the floor, or with less than half the pet below the top of the screen's usable area). */
typedef struct { double x, top, minX, maxX; } WPRide; /* left edge, ground, walk bounds */
BOOL wp_ride(CGRect was, CGRect now, double x, double w, double h, const CGRect *screens, const CGRect *visible,
             int nScreens, WPRide *out);

#endif
