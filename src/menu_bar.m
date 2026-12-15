#import "menu_bar.h"
#import "resource_monitor.h"

static NSString *first_name(const PetDefinition *def) {
    NSString *n = @(def->display_name);
    if (def->is_mascot) return n;
    NSRange r = [n rangeOfString:@" "];
    return r.location == NSNotFound ? n : [n substringToIndex:r.location];
}

static const char *kCatIcon[16] = {
    "................", "................", "..#.........#...", "..##.......##...",
    "..###.....###...", "..###########...", "..#..###..###...", "..#.#.##.#.##...",
    "..###########...", "..#####..####...", "...#########....", "...#########..#.",
    "...#########.##.", "...#.#...#.###..", "...#.#...#.#....", "................",
};

NSImage *menu_bar_cat_icon(int scale, BOOL templ) {
    int s = 16 * scale;
    NSBitmapImageRep *rep = [[NSBitmapImageRep alloc] initWithBitmapDataPlanes:NULL pixelsWide:s pixelsHigh:s bitsPerSample:8
                                                               samplesPerPixel:4 hasAlpha:YES isPlanar:NO
                                                                colorSpaceName:NSCalibratedRGBColorSpace bytesPerRow:s * 4 bitsPerPixel:32];
    unsigned char *d = rep.bitmapData;
    memset(d, 0, (size_t)s * s * 4);
    for (int y = 0; y < 16; y++)
        for (int x = 0; x < 16; x++) {
            if (kCatIcon[y][x] != '#') continue;
            BOOL eye = (y == 6 || y == 7) && !templ;
            unsigned char r = templ ? 0 : (eye ? 46 : 20), g = templ ? 0 : (eye ? 151 : 25), b = templ ? 0 : (eye ? 250 : 38);
            for (int yy = 0; yy < scale; yy++)
                for (int xx = 0; xx < scale; xx++) {
                    unsigned char *p = d + ((y * scale + yy) * s + x * scale + xx) * 4;
                    p[0] = r; p[1] = g; p[2] = b; p[3] = 255;
                }
        }
    NSImage *img = [[NSImage alloc] initWithSize:NSMakeSize(16, 16)];
    rep.size = NSMakeSize(16, 16);
    [img addRepresentation:rep];
    img.template = templ;
    return img;
}

typedef struct { const char *title; const char *ids[8]; } MBGroup;
static const MBGroup kGroups[] = {
    { "Mascot", { "string-cat" } },
    { "Founders & Leadership", { "rohit", "logan", "bruce", "robert" } },
    { "Engineering", { "tufayl", "dias", "sergiy", "ashbin", "jonathan", "arya" } },
    { "Growth & Marketing", { "brian", "josh", "yash", "laika", "ashish", "brenna", "mark" } },
};

@implementation MenuBarController {
    PetEngine *_engine;
    NSStatusItem *_item;
    NSMenuItem *_footprint;
    RMSnapshot _last;
}

- (instancetype)initWithEngine:(PetEngine *)engine {
    if ((self = [super init])) {
        _engine = engine;
        rm_snapshot(&_last);
        _item = [NSStatusBar.systemStatusBar statusItemWithLength:NSSquareStatusItemLength];
        _item.button.image = menu_bar_cat_icon(2, YES);
        _item.button.toolTip = @"String Pets";
        NSMenu *m = [[NSMenu alloc] initWithTitle:@"String Pets"];
        m.delegate = self;
        _item.menu = m;
    }
    return self;
}

- (NSMenuItem *)add:(NSMenu *)m title:(NSString *)t action:(SEL)a obj:(id)o state:(BOOL)on {
    NSMenuItem *i = [m addItemWithTitle:t action:a keyEquivalent:@""];
    i.target = self;
    i.representedObject = o;
    i.state = on ? NSControlStateValueOn : NSControlStateValueOff;
    return i;
}

- (void)menuNeedsUpdate:(NSMenu *)m {
    [m removeAllItems];
    RMSnapshot now;
    rm_snapshot(&now);
    RMDelta d = rm_delta(&_last, &now);
    _last = now;
    NSString *why = _engine.powerReason;
    NSMenuItem *fp = [m addItemWithTitle:[NSString stringWithFormat:@"CPU: %.1f%% · RAM: %.0f MB · %.1f FPS%@", d.cpu_percent, d.phys_mb, _engine.currentFPS,
                                                                    why ? [NSString stringWithFormat:@" (%@)", why] : @""]
                                  action:nil keyEquivalent:@""];
    fp.enabled = NO;
    [m addItem:NSMenuItem.separatorItem];

    NSMenuItem *petsItem = [m addItemWithTitle:@"Active Pets" action:nil keyEquivalent:@""];
    NSMenu *pets = [[NSMenu alloc] init];
    for (size_t g = 0; g < sizeof(kGroups) / sizeof(kGroups[0]); g++) {
        if (g) [pets addItem:NSMenuItem.separatorItem];
        NSMenuItem *h = [pets addItemWithTitle:@(kGroups[g].title) action:nil keyEquivalent:@""];
        h.enabled = NO;
        for (int k = 0; k < 8 && kGroups[g].ids[k]; k++) {
            const PetDefinition *def = pet_find_by_id(kGroups[g].ids[k]);
            if (!def) continue;
            NSString *pid = @(def->id);
            NSMenuItem *it = [self add:pets title:[NSString stringWithFormat:@"  %@", first_name(def)]
                                action:@selector(togglePet:) obj:pid state:[_engine isActive:pid]];
            it.toolTip = @(def->role);
        }
    }
    petsItem.submenu = pets;

    NSMenuItem *squadItem = [m addItemWithTitle:@"Squad Presets" action:nil keyEquivalent:@""];
    NSMenu *squad = [[NSMenu alloc] init];
    NSString *me = _engine.mePetId ?: @"rohit";
    NSArray *presets = @[
        @[ @"String Cat Only", @[ @"string-cat" ] ],
        @[ @"Cat + Me", @[ @"string-cat", me ] ],
        @[ @"Founders", @[ @"string-cat", @"rohit", @"logan" ] ],
        @[ @"Engineering", @[ @"string-cat", @"logan", @"tufayl", @"dias", @"sergiy", @"ashbin", @"jonathan", @"arya" ] ],
        @[ @"Growth", @[ @"string-cat", @"brian", @"josh", @"yash", @"laika", @"ashish", @"brenna", @"mark" ] ],
    ];
    for (NSArray *p in presets) [self add:squad title:p[0] action:@selector(preset:) obj:p[1] state:NO];
    NSMutableArray *all = [NSMutableArray array];
    for (size_t i = 0; i < g_all_pets_count; i++) [all addObject:@(g_all_pets[i].id)];
    [self add:squad title:[NSString stringWithFormat:@"Full Chaos (All %zu)", g_all_pets_count] action:@selector(preset:) obj:all state:NO];
    squadItem.submenu = squad;

    NSMenuItem *shopItem = [m addItemWithTitle:@"Shop" action:nil keyEquivalent:@""];
    NSMenu *shop = [[NSMenu alloc] init];
    shop.autoenablesItems = NO; /* an item is enabled when the coins cover it */
    NSMenuItem *bal = [shop addItemWithTitle:[NSString stringWithFormat:@"Coins: %ld", _engine.coins] action:nil keyEquivalent:@""];
    bal.enabled = NO;
    [shop addItem:NSMenuItem.separatorItem];
    for (size_t k = 0; k < pe_shop_count; k++) {
        const PEShopItem *it = &pe_shop_items[k];
        NSString *iid = @(it->id);
        const PetDefinition *def = pet_find_by_id(it->pet);
        NSString *name = [NSString stringWithFormat:@"%s for %@", it->title, def ? first_name(def) : @(it->pet)];
        NSMenuItem *mi;
        if ([_engine owns:iid]) {
            mi = [self add:shop title:name action:@selector(equip:) obj:iid state:[_engine isEquipped:iid]];
        } else {
            mi = [self add:shop title:[NSString stringWithFormat:@"%@ · %d coins", name, it->price] action:@selector(buy:) obj:iid state:NO];
            mi.enabled = pe_can_buy(_engine.coins, it);
        }
        mi.toolTip = @(it->tooltip);
    }
    shopItem.submenu = shop;

    [m addItem:NSMenuItem.separatorItem];
    [self add:m title:@"Toss Yarn Ball" action:@selector(toss:) obj:nil state:NO];
    [self add:m title:@"Encourage Now" action:@selector(encourage:) obj:nil state:NO];
    [m addItem:NSMenuItem.separatorItem];

    NSMenuItem *scaleItem = [m addItemWithTitle:@"Scale" action:nil keyEquivalent:@""];
    NSMenu *sc = [[NSMenu alloc] init];
    for (int s = 2; s <= 4; s++) [self add:sc title:[NSString stringWithFormat:@"%dx", s] action:@selector(scale:) obj:@(s) state:_engine.scale == s];
    scaleItem.submenu = sc;

    NSMenuItem *cadItem = [m addItemWithTitle:@"Encouragement Cadence" action:nil keyEquivalent:@""];
    NSMenu *cad = [[NSMenu alloc] init];
    NSArray *cn = @[ @"Occasional (~5 min)", @"Rare (~15 min)", @"Click-only" ];
    for (int c = 0; c < 3; c++) [self add:cad title:cn[c] action:@selector(cadence:) obj:@(c) state:(int)_engine.cadence == c];
    cadItem.submenu = cad;

    [self add:m title:@"Window Perching" action:@selector(perch:) obj:nil state:_engine.perching];
    [self add:m title:@"Quiet / Focus Mode" action:@selector(quiet:) obj:nil state:_engine.quiet];
    [m addItem:NSMenuItem.separatorItem];
    NSMenuItem *q = [m addItemWithTitle:@"Quit String Pets" action:@selector(terminate:) keyEquivalent:@"q"];
    q.target = NSApp;
}

- (void)togglePet:(NSMenuItem *)i { [_engine togglePet:i.representedObject]; }
- (void)preset:(NSMenuItem *)i { [_engine setActivePets:i.representedObject]; }
- (void)toss:(NSMenuItem *)i { (void)i; [_engine tossYarn]; }
- (void)encourage:(NSMenuItem *)i { (void)i; [_engine encourageNow]; }
- (void)buy:(NSMenuItem *)i { [_engine buy:i.representedObject]; }
- (void)equip:(NSMenuItem *)i { [_engine toggleEquipped:i.representedObject]; }
- (void)scale:(NSMenuItem *)i { _engine.scale = [i.representedObject intValue]; }
- (void)cadence:(NSMenuItem *)i { _engine.cadence = (PECadence)[i.representedObject intValue]; }
- (void)perch:(NSMenuItem *)i { (void)i; _engine.perching = !_engine.perching; }
- (void)quiet:(NSMenuItem *)i { (void)i; _engine.quiet = !_engine.quiet; }
@end
