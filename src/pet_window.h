#ifndef STRING_PETS_PET_WINDOW_H
#define STRING_PETS_PET_WINDOW_H
#import <Cocoa/Cocoa.h>
#import <QuartzCore/QuartzCore.h>
#include "pet_types.h"

typedef enum { PB_FALL, PB_IDLE, PB_LOOK, PB_WALK, PB_SIT, PB_CHEER, PB_SLEEP, PB_DRAG, PB_SPECIAL } PetBehavior;

@class Pet, SpeechBubble;

@protocol PetInteractionDelegate <NSObject>
- (id)hitObjectAt:(NSPoint)globalPoint; /* Pet, YarnBall or nil */
- (BOOL)anyTargetNear:(NSPoint)globalPoint margin:(double)margin;
- (void)petClicked:(Pet *)pet;
- (void)petDoubleClicked:(Pet *)pet;
- (void)petDragBegan:(Pet *)pet;
- (void)pet:(Pet *)pet draggedTo:(NSPoint)origin;
- (void)pet:(Pet *)pet dragEndedWithVelocity:(NSPoint)v;
- (NSMenu *)menuForPet:(Pet *)pet;
- (void)yarnDraggedTo:(NSPoint)center;
- (void)yarnReleasedWithVelocity:(NSPoint)v moved:(BOOL)moved;
@end

/* Indexed pixels -> RGBA CGImage (+1 retained). */
CGImageRef pet_decode_frame(const uint8_t *px, int w, int h, const PetRGBA *pal);

/* One CATransaction per tick, opened lazily only when a layer actually changes. */
void pw_tx_touch(void);
void pw_tx_flush(void);

/* One stationary, transparent, borderless overlay window per NSScreen. Pets + yarn are sublayers.
 * Overlays ignore mouse events except while the cursor is over a pet/yarn pixel (or dragging). */
void pw_overlay_setup(id<PetInteractionDelegate> delegate);
void pw_overlay_rebuild(void);
CALayer *pw_overlay_root_for(NSPoint globalPoint, NSPoint *screenOrigin);
void pw_overlay_update_hover(void);
/* Per-tick: poll cursor, install the global mouse-moved monitor ONLY while the cursor is near a pet
 * (so moving the mouse elsewhere on screen never wakes the app), then refresh click-through. */
void pw_overlay_poll(void);
/* Dedicated 4 Hz cursor poll (decoupled from the sim tick so sleeping/sitting pets take a click at
 * normal mouse speed). start: idempotent, resumes the poll. stop: suspends the poll, removes the
 * global monitor and makes every overlay click-through again. Engine calls stop whenever fps == 0. */
void pw_overlay_monitor_start(BOOL ownTimer); /* ownTimer=NO: caller's >=4 Hz tick calls pw_overlay_poll() itself */
void pw_overlay_monitor_stop(void);

@interface Pet : NSObject {
@public
    const PetDefinition *def;
    PetBehavior behavior;
    double x, y, vx, vy;            /* sprite bottom-left in global screen pts + velocity (pts/s) */
    double stateTime, animTime, quietTime, perchCheck;
    double perchTop, perchMinX, perchMaxX;
    BOOL facingLeft, perched, chasing;
    int frame, scale, quoteLast;
}
@property (nonatomic, strong) SpeechBubble *bubble;
@property (nonatomic) PetAnimState anim;
- (instancetype)initWithDefinition:(const PetDefinition *)def scale:(int)scale;
- (void)advanceAnim:(double)dt fps:(double)fps;
- (void)setScale:(int)scale;
- (CGSize)size;
- (NSRect)frameRect;
- (BOOL)hitAt:(NSPoint)globalPoint; /* pixel-accurate */
- (void)render;
- (void)dismiss;
@end

#endif
