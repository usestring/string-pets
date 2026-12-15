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
@property (nonatomic, readonly) long coins;
- (void)loadPreferences;
- (void)loadShop; /* coins and gear: every launch but --bench, --pet ones included */
- (BOOL)owns:(NSString *)itemId;
- (BOOL)isEquipped:(NSString *)itemId;
- (void)buy:(NSString *)itemId; /* spends its price; new gear starts equipped */
- (void)toggleEquipped:(NSString *)itemId;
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

/* Flying on the jetpack: hovering and sinking run at this rate; braking after a toss runs at the falling rate. */
#define PE_FLIGHT_FPS 12.0
double pe_flight_fps(double speed, int scale); /* speed in pts/s */
int pe_flame_length(int frame);                /* rows of g_jet_flame's frame down to its tip */

/* Coins: play earns them, the Shop submenu spends them. --selftest checks these rules. */
typedef enum { PE_PLAY_TALK, PE_PLAY_TOSS, PE_PLAY_YARN, PE_PLAY_COUNT } PEPlay;
int pe_play_coins(PEPlay play, double secondsSinceLastPaid); /* 1, or 0 within 3 s of the last paid play of that kind */
int pe_trickle_coins(double *awakeSeconds); /* 1 per full 15 s with a pet awake on screen; keeps the remainder */

/* One row per item. A new item needs a row and whatever it does; the jetpack makes String Cat fly. */
typedef struct {
    const char *id;  /* kept in the ShopOwned and ShopEquipped defaults */
    const char *title;
    const char *pet; /* id of the pet that wears it */
    int price;       /* coins */
    const char *tooltip;
} PEShopItem;
extern const PEShopItem pe_shop_items[];
extern const size_t pe_shop_count;
const PEShopItem *pe_shop_find(const char *id);
BOOL pe_can_buy(long coins, const PEShopItem *item);

#endif
