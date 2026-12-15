/* Isolated engine test registry: procedural placeholder sprites + quotes.
 * ONLY linked by `make test-engine`; the real app links pet_registry.c. */
#include <string.h>
#include "../src/pet_types.h"

static uint8_t s_human[PET_ANIM_COUNT][2][PET_HUMAN_WIDTH * PET_HUMAN_HEIGHT];
static uint8_t s_cat[PET_ANIM_COUNT][2][PET_CAT_WIDTH * PET_CAT_HEIGHT];
static uint8_t s_yarn[4][PET_YARN_SIZE * PET_YARN_SIZE];
static uint8_t s_flame[6][5 * 13];

static void fill_box(uint8_t *px, int w, int h, int x0, int y0, int x1, int y1, uint8_t fill) {
    for (int y = y0; y <= y1 && y < h; y++)
        for (int x = x0; x <= x1 && x < w; x++)
            px[y * w + x] = (x == x0 || x == x1 || y == y0 || y == y1) ? 1 : fill;
}

__attribute__((constructor)) static void stub_build(void) {
    for (int a = 0; a < PET_ANIM_COUNT; a++) {
        for (int f = 0; f < 2; f++) {
            uint8_t *h = s_human[a][f];
            memset(h, 0, sizeof(s_human[a][f]));
            int bob = f;
            fill_box(h, PET_HUMAN_WIDTH, PET_HUMAN_HEIGHT, 7, 2 + bob, 16, 11 + bob, 2);  /* head */
            fill_box(h, PET_HUMAN_WIDTH, PET_HUMAN_HEIGHT, 5, 12, 18, 22, 3);             /* fleece */
            fill_box(h, PET_HUMAN_WIDTH, PET_HUMAN_HEIGHT, 7, 23, 10, 27, 5);             /* legs */
            fill_box(h, PET_HUMAN_WIDTH, PET_HUMAN_HEIGHT, 13, 23, 16, 27, 5);
            h[(6 + bob) * PET_HUMAN_WIDTH + 13] = 1; /* eye */
            h[15 * PET_HUMAN_WIDTH + 9] = 4;         /* String dot */
            uint8_t *c = s_cat[a][f];
            memset(c, 0, sizeof(s_cat[a][f]));
            fill_box(c, PET_CAT_WIDTH, PET_CAT_HEIGHT, 15, 4 + bob, 25, 13 + bob, 3);
            fill_box(c, PET_CAT_WIDTH, PET_CAT_HEIGHT, 3, 11, 22, 19, 3);
            fill_box(c, PET_CAT_WIDTH, PET_CAT_HEIGHT, 4, 20, 6, 23, 5);
            fill_box(c, PET_CAT_WIDTH, PET_CAT_HEIGHT, 18, 20, 20, 23, 5);
            c[(7 + bob) * PET_CAT_WIDTH + 22] = 4;
        }
    }
    for (int f = 0; f < 6; f++) /* stub flame: 3 wide, one row longer per frame */
        for (int y = 0; y < 4 + f; y++)
            for (int x = 1; x <= 3; x++) s_flame[f][y * 5 + x] = (uint8_t)(1 + (y & 1));
    for (int f = 0; f < 4; f++) {
        for (int y = 0; y < PET_YARN_SIZE; y++)
            for (int x = 0; x < PET_YARN_SIZE; x++) {
                int dx = 2 * x - 7, dy = 2 * y - 7, d = dx * dx + dy * dy;
                s_yarn[f][y * PET_YARN_SIZE + x] = d > 64 ? 0 : (d > 40 ? 1 : (((x + y + f) & 1) ? 2 : 3));
            }
    }
}

#define HF(a) { s_human[a][0], s_human[a][1] }
#define CF(a) { s_cat[a][0], s_cat[a][1] }
#define PAL { {0,0,0,0}, {20,24,36,255}, {224,176,140,255}, {30,42,66,255}, {46,151,250,255}, {244,247,252,255} }

static const PetSpriteData s_human_sprite = {
    "stub-human", PET_HUMAN_WIDTH, PET_HUMAN_HEIGHT, PAL, {2, 2, 2, 2, 2, 2, 2, 0},
    { HF(0), HF(1), HF(2), HF(3), HF(4), HF(5), HF(6), { NULL, NULL } } };
static const PetSpriteData s_cat_sprite = {
    "string-cat", PET_CAT_WIDTH, PET_CAT_HEIGHT, PAL, {2, 2, 2, 2, 2, 2, 2, 2},
    { CF(0), CF(1), CF(2), CF(3), CF(4), CF(5), CF(6), CF(7) } };

const YarnSpriteData g_yarn_sprite = {
    PET_YARN_SIZE, { {0,0,0,0}, {20,24,36,255}, {6,71,212,255}, {140,200,255,255} }, 4,
    { s_yarn[0], s_yarn[1], s_yarn[2], s_yarn[3] } };

const PetFxSprite g_jet_flame = { /* one flame under each side of the stub cat's body box, clear of its legs */
    5, 13, 2, { {8, 20}, {16, 20} }, { {0,0,0,0}, {255,201,60,255}, {232,67,30,255} }, 6,
    { s_flame[0], s_flame[1], s_flame[2], s_flame[3], s_flame[4], s_flame[5] } };

static const char *const s_quotes[] = {
    "Small steps still count. Keep going.",
    "You have done hard things before. This is one more.",
    "Take a breath, stretch, and ship the next tiny piece.",
};
static const PetQuoteBank s_bank = { "stub", s_quotes, 3 };

#define P(id, name, role, m, r, g, b) { id, name, role, m, {r, g, b}, m ? &s_cat_sprite : &s_human_sprite, &s_bank }
const PetDefinition g_all_pets[] = {
    P("string-cat", "String Cat", "Mascot", true, 46, 151, 250),
    P("rohit", "Rohit Shenoy", "CEO", false, 46, 151, 250),
    P("logan", "Logan Harless", "CTO", false, 6, 71, 212),
    P("bruce", "Bruce Magness", "Chief of Staff", false, 180, 120, 60),
    P("robert", "Robert Longwell", "Head of Sales", false, 200, 50, 60),
    P("tufayl", "Tufayl Rahman", "Member of Technical Staff", false, 90, 110, 60),
    P("dias", "Dias Khalniyasov", "Member of Technical Staff", false, 120, 120, 130),
    P("sergiy", "Sergiy", "Member of Technical Staff (Classified)", false, 46, 151, 250),
    P("ashbin", "Ashbin Rai", "Member of Technical Staff", false, 240, 240, 240),
    P("jonathan", "Jonathan Mascarenhas", "Member of Technical Staff", false, 226, 114, 91),
    P("brian", "Brian Zhou", "Growth", false, 150, 200, 240),
    P("arya", "Arya Alikhani", "Member of Technical Staff", false, 40, 40, 40),
    P("josh", "Josh Parmar", "Growth", false, 30, 42, 90),
    P("yash", "Yash Pandya", "Growth", false, 0, 76, 84),
    P("laika", "Laika Patel", "Growth", false, 150, 100, 60),
    P("ashish", "Ashish Kolli", "Growth", false, 70, 70, 80),
    P("brenna", "Brenna Ren", "Growth", false, 212, 175, 55),
    P("mark", "Mark Murdock", "Marketing", false, 245, 160, 40),
};
const size_t g_all_pets_count = sizeof(g_all_pets) / sizeof(g_all_pets[0]);

const PetDefinition *pet_find_by_id(const char *id) {
    if (!id) return NULL;
    for (size_t i = 0; i < g_all_pets_count; i++)
        if (strcmp(g_all_pets[i].id, id) == 0) return &g_all_pets[i];
    return NULL;
}
