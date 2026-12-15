#ifndef STRING_PETS_PET_WINDOW_H
#define STRING_PETS_PET_WINDOW_H
#import <Cocoa/Cocoa.h>
#import <QuartzCore/QuartzCore.h>
#include "pet_types.h"

typedef enum { PB_FALL, PB_IDLE, PB_LOOK, PB_WALK, PB_SIT, PB_CHEER, PB_SLEEP, PB_DRAG, PB_SPECIAL, PB_HOVER } PetBehavior;

@class Pet, SpeechBubble;

@protocol PetInteractionDelegate <NSObject>
- (id)hitObjectAt:(NSPoint)globalPoint; /* Pet, YarnBall or nil */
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
/* Per-tick: read the cursor position, then refresh click-through. */
void pw_overlay_poll(void);
/* Dedicated 10 Hz cursor poll (PW_POLL_SEC; decoupled from the sim tick so sleeping/sitting pets take a
 * click at normal mouse speed). start: idempotent, resumes the poll. stop: suspends the poll and makes
 * every overlay click-through again. Engine calls stop whenever fps == 0. */
void pw_overlay_monitor_start(BOOL ownTimer); /* ownTimer=NO: the caller's tick polls instead (PE_TICK_POLL_FPS) */
void pw_overlay_monitor_stop(void);
/* YES lifts the overlays just above the Dock, so a dragged or thrown pet shows over it; NO puts them back. */
void pw_overlay_above_dock(BOOL above);

@interface Pet : NSObject {
@public
    const PetDefinition *def;
    PetBehavior behavior;
    double x, y, vx, vy;            /* sprite bottom-left in global screen pts + velocity (pts/s) */
    double stateTime, animTime, quietTime, perchCheck;
    double perchTop, perchMinX, perchMaxX;
    CGWindowID perchWin;            /* the window under a perched pet, and its frame when last read */
    CGRect perchWinFrame;
    double lift;                    /* drawn this far above y (pts): the jetpack's bob, not simulated */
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
- (CGImageRef)currentImage;         /* the frame it shows now; the pet owns it */
- (void)showFlame:(int)frame flipped:(BOOL)flipped nozzle:(int)n; /* a frame of g_jet_flame under nozzle n; -1 hides it */
- (void)render;
- (void)dismiss;
@end

#endif
