#ifndef STRING_PETS_YARN_BALL_H
#define STRING_PETS_YARN_BALL_H
#import <Cocoa/Cocoa.h>

@interface YarnBall : NSObject {
@public
    double x, y, vx, vy; /* ball center (pts) */
    BOOL dragging;
}
- (instancetype)initWithScale:(int)scale;
- (void)setScale:(int)scale;
- (void)placeAt:(NSPoint)center;
- (void)kick:(NSPoint)velocity;
- (BOOL)step:(double)dt;   /* returns YES while moving */
- (BOOL)airborne;
- (double)floorY;
- (void)render;
- (BOOL)hitAt:(NSPoint)globalPoint;
- (void)invalidateScreens;
- (void)dismiss;
@end

#endif
