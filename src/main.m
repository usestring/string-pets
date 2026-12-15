#import <Cocoa/Cocoa.h>
#import "pet_engine.h"
#import "menu_bar.h"
#import "resource_monitor.h"
#import "window_perch.h"
#import "dock_bin.h"

/* A 72 x 96 pet on a window whose frame changes. Screen 1 is 1440 x 900 with an 80-point Dock and a 25-point menu bar;
 * screen 2 (some cases only) is 1920 x 1080, to its right. */
static int ride_selftest(void) {
    static const CGRect screens[2] = { { { 0, 0 }, { 1440, 900 } }, { { 1440, 0 }, { 1920, 1080 } } };
    static const CGRect visible[2] = { { { 0, 80 }, { 1440, 795 } }, { { 1440, 0 }, { 1920, 1080 } } };
    static const struct { const char *what; CGRect was, now; double x; int nScreens; BOOL rides; WPRide want; } cases[] = {
        { "move", { { 100, 300 }, { 800, 500 } }, { { 300, 250 }, { 800, 500 } }, 464, 1, YES, { 664, 750, 300, 1100 } },
        { "resize keeps the spot", { { 100, 300 }, { 800, 500 } }, { { 100, 300 }, { 600, 450 } }, 464, 1, YES, { 464, 750, 100, 700 } },
        { "zoom clamps x", { { 100, 300 }, { 800, 500 } }, { { 0, 100 }, { 400, 600 } }, 764, 1, YES, { 348, 700, 0, 400 } },
        { "second screen", { { 900, 300 }, { 500, 400 } }, { { 1500, 300 }, { 500, 400 } }, 1314, 2, YES, { 1914, 700, 1500, 2000 } },
        { "resize off the edge", { { 100, 300 }, { 800, 500 } }, { { 100, 300 }, { 300, 500 } }, 464, 1, NO, { 0, 0, 0, 0 } },
        { "off every screen", { { 900, 300 }, { 500, 400 } }, { { 1100, 300 }, { 500, 400 } }, 1314, 1, NO, { 0, 0, 0, 0 } },
        { "under the menu bar", { { 100, 300 }, { 800, 500 } }, { { 100, 340 }, { 800, 500 } }, 464, 1, NO, { 0, 0, 0, 0 } },
        { "behind the Dock", { { 100, 300 }, { 800, 500 } }, { { 100, -405 }, { 800, 500 } }, 464, 1, NO, { 0, 0, 0, 0 } },
    };
    const size_t nCases = sizeof(cases) / sizeof(cases[0]);
    int fails = 0;
    for (size_t k = 0; k < nCases; k++) {
        WPRide got = { 0, 0, 0, 0 }, want = cases[k].want;
        BOOL rides = wp_ride(cases[k].was, cases[k].now, cases[k].x, 72, 96, screens, visible, cases[k].nScreens, &got);
        if (rides != cases[k].rides) { printf("FAIL ride %s: %s\n", cases[k].what, rides ? "rode" : "fell"); fails++; continue; }
        if (rides && (fabs(got.x - want.x) > 1e-9 || fabs(got.top - want.top) > 1e-9 || fabs(got.minX - want.minX) > 1e-9 ||
                      fabs(got.maxX - want.maxX) > 1e-9)) {
            printf("FAIL ride %s: x %.1f top %.1f bounds %.1f-%.1f\n", cases[k].what, got.x, got.top, got.minX, got.maxX);
            fails++;
        }
    }
    printf("selftest: %zu window ride cases\n", nCases);
    return fails;
}

static int selftest(void) {
    static const char *ids[PET_TOTAL_COUNT] = { "string-cat", "rohit", "logan", "bruce", "robert", "tufayl", "dias", "sergiy", "ashbin",
                                                "jonathan", "brian", "arya", "josh", "yash", "laika", "ashish", "brenna", "mark" };
    int fails = ride_selftest();
    fails += db_selftest();
    if (g_all_pets_count != PET_TOTAL_COUNT) { printf("FAIL count %zu\n", g_all_pets_count); fails++; }
    for (int i = 0; i < PET_TOTAL_COUNT; i++) {
        const PetDefinition *d = pet_find_by_id(ids[i]);
        if (!d || !d->sprite) { printf("FAIL missing %s\n", ids[i]); fails++; continue; }
        const PetSpriteData *s = d->sprite;
        if (s->palette[0].a != 0) { printf("FAIL %s palette[0] not transparent\n", ids[i]); fails++; }
        for (int a = 0; a < PET_ANIM_COUNT; a++) {
            BOOL optional = a == PET_ANIM_HOVER; /* only pets that can wear the jetpack have hover frames */
            if ((s->frame_counts[a] == 0 && !optional) || s->frame_counts[a] > PET_MAX_FRAMES_PER_ANIM) { printf("FAIL %s anim %d count\n", ids[i], a); fails++; continue; }
            for (int f = 0; f < s->frame_counts[a]; f++) {
                const uint8_t *px = s->frames[a][f];
                if (!px) { printf("FAIL %s anim %d frame %d null\n", ids[i], a, f); fails++; continue; }
                for (int k = 0; k < s->width * s->height; k++)
                    if (px[k] >= PET_MAX_PALETTE) { printf("FAIL %s index\n", ids[i]); fails++; break; }
                CGImageRef img = pet_decode_frame(px, s->width, s->height, s->palette);
                if (!img) { printf("FAIL %s decode\n", ids[i]); fails++; } else CGImageRelease(img);
            }
        }
        if (!d->quotes || d->quotes->count == 0) { printf("FAIL %s quotes\n", ids[i]); fails++; }
    }
    if (g_yarn_sprite.size != PET_YARN_SIZE || g_yarn_sprite.frame_count == 0) { printf("FAIL yarn\n"); fails++; }
    /* the jetpack: String Cat's hover pose, two frames so its paws wiggle, and a flame of at least six frames
     * running short to long, since the engine picks short ones to hover, the middle ones to sink and long ones
     * to brake */
    const PetDefinition *cat = pet_find_by_id("string-cat");
    const PetSpriteData *cs = cat ? cat->sprite : NULL;
    int hoverFrames = cs ? cs->frame_counts[PET_ANIM_HOVER] : 0;
    if (hoverFrames < 2) { printf("FAIL jetpack hover frames\n"); fails++; }
    /* one flame per tank, one either side of the middle. In every hover frame each anchor is inside the sprite,
     * right under a drawn pixel (its tank's nozzle) with nothing drawn below it in that column, so the flame
     * leaves the bottom of the tank and clears the legs */
    if (g_jet_flame.anchor_count != 2) { printf("FAIL jetpack nozzles %d\n", g_jet_flame.anchor_count); fails++; }
    for (int n = 0; cs && n < g_jet_flame.anchor_count && n < PET_FX_MAX_ANCHORS; n++) {
        int ax = g_jet_flame.at[n].x, ay = g_jet_flame.at[n].y, w = cs->width;
        BOOL ok = ax < w && ay >= 1 && ay < cs->height && (n == 0 ? 2 * ax < w : 2 * ax > w);
        for (int f = 0; ok && f < hoverFrames && f < PET_MAX_FRAMES_PER_ANIM; f++) {
            const uint8_t *px = cs->frames[PET_ANIM_HOVER][f];
            ok = px && px[(ay - 1) * w + ax] != 0;
            for (int y = ay + 1; ok && y < cs->height; y++) ok = px[y * w + ax] == 0;
        }
        if (!ok) { printf("FAIL jetpack nozzle %d at %d,%d\n", n, ax, ay); fails++; }
    }
    if (g_jet_flame.frame_count < 6 || g_jet_flame.frame_count > PET_FX_MAX_FRAMES) { printf("FAIL jetpack flame count\n"); fails++; }
    for (int f = 0; f < g_jet_flame.frame_count && f < PET_FX_MAX_FRAMES; f++) {
        CGImageRef img = pet_decode_frame(g_jet_flame.frames[f], g_jet_flame.width, g_jet_flame.height, g_jet_flame.palette);
        if (!img || pe_flame_length(f) == 0 || (f && pe_flame_length(f) < pe_flame_length(f - 1))) { printf("FAIL jetpack flame frame %d\n", f); fails++; }
        if (img) CGImageRelease(img);
    }
    /* coins: each kind of play pays 1 coin once 3 s have passed since it last paid; the trickle pays 1 per full
     * 15 s awake and keeps the rest; the jetpack, the first item, costs 100 */
    for (int k = 0; k < PE_PLAY_COUNT; k++)
        if (pe_play_coins((PEPlay)k, 3) != 1 || pe_play_coins((PEPlay)k, 2.9) != 0) { printf("FAIL coins play %d\n", k); fails++; }
    double awake = 14.9, awake2 = 60.5;
    int early = pe_trickle_coins(&awake), late = pe_trickle_coins(&awake2);
    if (early != 0 || awake != 14.9 || late != 4 || awake2 != 0.5) { printf("FAIL coins trickle\n"); fails++; }
    const PEShopItem *jet = pe_shop_find("jetpack");
    if (!jet || jet != &pe_shop_items[0] || strcmp(jet->pet, "string-cat") || pe_can_buy(99, jet) || !pe_can_buy(100, jet)) { printf("FAIL shop jetpack\n"); fails++; }
    /* flying: braking after a toss runs at the falling rate, hovering and sinking at the walking rate (the 12
     * column below, so Low Power Mode or heat gives 8 and critical heat 1) */
    if (pe_flight_fps(0, 3) != 12 || pe_flight_fps(16.0 * 3, 3) != 12 || pe_flight_fps(1400, 3) != 24) { printf("FAIL flight fps\n"); fails++; }
    /* Low Power Mode / heat: normal rate (falling or braking, walking or hovering, idle, asleep, stopped) -> rate in each state */
    static const double rates[5] = { 24, 12, 3, 1, 0 };
    static const struct { BOOL low; NSProcessInfoThermalState heat; double want[5]; const char *why; } power[] = {
        { NO, NSProcessInfoThermalStateNominal, { 24, 12, 3, 1, 0 }, NULL },
        { NO, NSProcessInfoThermalStateFair, { 24, 12, 3, 1, 0 }, NULL },
        { YES, NSProcessInfoThermalStateNominal, { 12, 8, 1.5, 1, 0 }, "Low Power" },
        { NO, NSProcessInfoThermalStateSerious, { 12, 8, 1.5, 1, 0 }, "Hot" },
        { YES, NSProcessInfoThermalStateSerious, { 12, 8, 1.5, 1, 0 }, "Hot" },
        { NO, NSProcessInfoThermalStateCritical, { 1, 1, 1, 1, 0 }, "Hot" },
        { YES, NSProcessInfoThermalStateCritical, { 1, 1, 1, 1, 0 }, "Hot" },
    };
    const size_t nPower = sizeof(power) / sizeof(power[0]);
    for (size_t k = 0; k < nPower; k++) {
        int low = power[k].low;
        long heat = (long)power[k].heat;
        for (int r = 0; r < 5; r++) {
            double got = pe_power_fps(rates[r], NO, power[k].low, power[k].heat);
            if (got != power[k].want[r]) { printf("FAIL power low=%d heat=%ld: %.1f FPS -> %.1f, want %.1f\n", low, heat, rates[r], got, power[k].want[r]); fails++; }
        }
        if (pe_power_fps(24, YES, power[k].low, power[k].heat) != 24) { printf("FAIL power low=%d heat=%ld: drag slowed\n", low, heat); fails++; }
        if (pe_power_fps(PE_RIDE_FPS, YES, power[k].low, power[k].heat) != PE_RIDE_FPS) { printf("FAIL power low=%d heat=%ld: window ride slowed\n", low, heat); fails++; }
        const char *why = pe_power_reason(power[k].low, power[k].heat), *want = power[k].why;
        if ((why && want) ? strcmp(why, want) != 0 : why != want) { printf("FAIL power low=%d heat=%ld: reason %s\n", low, heat, why ? why : "none"); fails++; }
    }
    printf("selftest: %d pets, %zu power states, %d failures\n", (int)g_all_pets_count, nPower, fails);
    return fails ? 1 : 0;
}

@interface AppDelegate : NSObject <NSApplicationDelegate>
@property (nonatomic, strong) PetEngine *engine;
@property (nonatomic, strong) MenuBarController *menu;
@property (nonatomic, strong) NSMutableArray<NSString *> *cliPets;
@property (nonatomic) int cliScale;
@property (nonatomic) double bench;
@property (nonatomic) int benchMode;
@end

@implementation AppDelegate
- (void)applicationDidFinishLaunching:(NSNotification *)n {
    (void)n;
    self.engine = [[PetEngine alloc] init];
    self.engine.persist = (self.cliPets.count == 0 && self.bench <= 0);
    if (self.bench <= 0) [self.engine loadShop]; /* before any pet spawns, so a jetpack cat flies in */
    if (self.persist) [self.engine loadPreferences];
    if (self.cliScale) self.engine.scale = self.cliScale;
    if (self.bench > 0) { self.engine.benchMode = self.benchMode; self.engine.perching = NO; /* deterministic floor-only bench */ }
    if (self.bench > 0) {
        NSMutableArray *ids = [NSMutableArray arrayWithObject:@"string-cat"];
        /* default bench squad: String Cat + 1 teammate; `--pet all` or several --pet flags bench a bigger squad */
        if (self.cliPets.count == 0) [ids addObject:@"rohit"];
        for (NSString *pid in self.cliPets) if (![ids containsObject:pid]) [ids addObject:pid];
        [self.engine setActivePets:ids];
    } else if (self.cliPets.count) {
        [self.engine setActivePets:self.cliPets];
    }
    self.menu = [[MenuBarController alloc] initWithEngine:self.engine];
    if (self.bench > 0) {
        /* 1.5 s warmup (spawn fall, lazy decode, overlay setup), then measure steady state only */
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.5 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            RMSnapshot a;
            rm_snapshot(&a);
            double startupMs = a.cpu_ns / 1e6;
            uint64_t t0 = self.engine.tickCount, n0 = self.engine.tickNanos;
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(self.bench * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
                RMSnapshot b;
                rm_snapshot(&b);
                RMDelta d = rm_delta(&a, &b);
                static const char *modes[] = { "auto", "walk", "idle", "sleep" };
                printf("{\"mode\":\"%s\",\"startup_ms\":%.2f,\"bench_seconds\":%.2f,\"steady_cpu_pct\":%.4f,\"steady_cpu_ms\":%.2f,"
                       "\"engine_tick_ms\":%.2f,\"phys_footprint_mb\":%.2f,\"ticks_per_sec\":%.2f,\"wakeups_per_sec\":%.2f,\"timer_fps\":%.2f,\"pets\":%lu}\n",
                       modes[self.engine.benchMode & 3], startupMs, d.seconds, d.cpu_percent, d.cpu_ms,
                       (self.engine.tickNanos - n0) / 1e6, d.phys_mb, (self.engine.tickCount - t0) / d.seconds,
                       d.wakeups_per_sec, self.engine.currentFPS, (unsigned long)self.engine.activeIds.count);
                fflush(stdout);
                exit(0);
            });
        });
    }
}
- (BOOL)persist { return self.cliPets.count == 0 && self.bench <= 0; }
- (void)applicationWillTerminate:(NSNotification *)n { (void)n; [self.engine savePreferences]; }
@end

int main(int argc, const char *argv[]) {
    @autoreleasepool {
        AppDelegate *del = [[AppDelegate alloc] init];
        del.cliPets = [NSMutableArray array];
        for (int i = 1; i < argc; i++) {
            const char *a = argv[i];
            if (!strcmp(a, "--list")) {
                for (size_t k = 0; k < g_all_pets_count; k++)
                    printf("%-11s %-22s %s\n", g_all_pets[k].id, g_all_pets[k].display_name, g_all_pets[k].role);
                return 0;
            } else if (!strcmp(a, "--selftest")) {
                return selftest();
            } else if (!strcmp(a, "--pet") && i + 1 < argc) {
                if (!strcmp(argv[++i], "all")) {
                    for (size_t k = 0; k < g_all_pets_count; k++) [del.cliPets addObject:@(g_all_pets[k].id)];
                    continue;
                }
                if (!pet_find_by_id(argv[i])) { fprintf(stderr, "unknown pet id: %s (see --list)\n", argv[i]); return 2; }
                [del.cliPets addObject:@(argv[i])];
            } else if (!strcmp(a, "--scale") && i + 1 < argc) {
                int s = atoi(argv[++i]);
                if (s < 2 || s > 4) { fprintf(stderr, "--scale must be 2, 3 or 4\n"); return 2; }
                del.cliScale = s;
            } else if (!strcmp(a, "--bench") && i + 1 < argc) {
                del.bench = atof(argv[++i]);
                if (del.bench <= 0) { fprintf(stderr, "--bench needs seconds > 0\n"); return 2; }
            } else if (!strcmp(a, "--bench-mode") && i + 1 < argc) {
                const char *m = argv[++i];
                del.benchMode = !strcmp(m, "walk") ? 1 : !strcmp(m, "idle") ? 2 : !strcmp(m, "sleep") ? 3 : 0;
            } else if (!strcmp(a, "--help") || !strcmp(a, "-h")) {
                printf("usage: StringPets [--pet <id>|all]... [--scale 2|3|4] [--list] [--bench <seconds> [--bench-mode auto|walk|idle|sleep]] [--selftest]\n");
                return 0;
            } else if (!strncmp(a, "-psn_", 5) || !strncmp(a, "-NS", 3)) {
                if (!strncmp(a, "-NS", 3) && i + 1 < argc) i++;
            } else {
                fprintf(stderr, "unknown argument: %s\n", a);
                return 2;
            }
        }
        NSApplication *app = NSApplication.sharedApplication;
        app.activationPolicy = NSApplicationActivationPolicyAccessory;
        app.delegate = del;
        [app run];
    }
    return 0;
}
