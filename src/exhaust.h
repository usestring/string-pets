#ifndef STRING_PETS_EXHAUST_H
#define STRING_PETS_EXHAUST_H
#import <Cocoa/Cocoa.h>

/* The jetpack's embers and smoke: a pool of at most EX_MAX square pixels in the overlay that drift down and
 * fade. Each is one small layer, so nothing is drawn per frame; a full pool drops new ones. */
#define EX_MAX 12
void ex_emit(NSPoint globalPoint, BOOL smoke, int scale);
BOOL ex_step(double dt); /* moves and fades them; NO once none is left */
void ex_clear(void);

#endif
