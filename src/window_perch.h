#ifndef STRING_PETS_WINDOW_PERCH_H
#define STRING_PETS_WINDOW_PERCH_H
#import <Cocoa/Cocoa.h>

/* Lazily queried (>=1.5s rate limit) top edges of other apps' on-screen windows,
 * in Cocoa screen coordinates. Uses only kCGWindowBounds (no Screen Recording). */
BOOL wp_find_landing(double prevY, double newY, double cx, double *top, double *minX, double *maxX);
BOOL wp_surface_valid(double top, double cx);
void wp_invalidate(void);

#endif
