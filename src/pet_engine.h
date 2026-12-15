#ifndef STRING_PETS_PET_ENGINE_H
#define STRING_PETS_PET_ENGINE_H
#import <Cocoa/Cocoa.h>
#import "pet_window.h"

typedef enum { PE_CADENCE_OCCASIONAL = 0, PE_CADENCE_RARE = 1, PE_CADENCE_CLICK_ONLY = 2 } PECadence;

@interface PetEngine : NSObject <PetInteractionDelegate>
@property (nonatomic) int scale;           /* 2, 3, 4 */
@property (nonatomic) PECadence cadence;
@property (nonatomic) BOOL perching;
@property (nonatomic) BOOL quiet;
@property (nonatomic) BOOL persist;        /* write NSUserDefaults */
@property (nonatomic, copy) NSString *mePetId;
@property (nonatomic) int benchMode;      /* 0 auto, 1 walk, 2 idle/sit, 3 sleep */
@property (nonatomic, readonly) double currentFPS;
@property (nonatomic, readonly) NSString *powerReason; /* @"Low Power", @"Hot" or nil */
@property (nonatomic, readonly) uint64_t tickCount;
@property (nonatomic, readonly) uint64_t tickNanos; /* CPU-side time spent inside engine ticks */
- (void)loadPreferences;
- (void)savePreferences;
- (NSArray<NSString *> *)activeIds;
- (BOOL)isActive:(NSString *)petId;
- (void)togglePet:(NSString *)petId;
- (void)setActivePets:(NSArray<NSString *> *)ids;
- (void)tossYarn;
- (void)encourageNow;
@end

/* Ticks at this rate or faster check the cursor for hover themselves; slower ticks start the
 * separate cursor poll in pet_window.m, which adds wakeups of its own. */
#define PE_TICK_POLL_FPS 8.0

/* The tick rate while a window with a pet on it is moving. The pet moves only when the tick runs, so this is near the
 * display's rate; a pet drag gets by on 24 because the drag moves the pet on every mouse event. */
#define PE_RIDE_FPS 60.0

/* The frame rate to use in Low Power Mode or under thermal pressure; --selftest in main.m holds the
 * full table. A drag (of a pet, or of a window a pet rides) or a stopped timer keeps its rate. */
double pe_power_fps(double fps, BOOL dragging, BOOL lowPower, NSProcessInfoThermalState thermal);
const char *pe_power_reason(BOOL lowPower, NSProcessInfoThermalState thermal); /* "Hot", "Low Power" or NULL */

#endif
