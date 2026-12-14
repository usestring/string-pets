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

#endif
