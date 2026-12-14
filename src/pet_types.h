#ifndef STRING_PETS_TYPES_H
#define STRING_PETS_TYPES_H

#include <stdbool.h>
#include <stddef.h>
#include <stdint.h>

#define PET_MAX_PALETTE 16
#define PET_MAX_FRAMES_PER_ANIM 4
#define PET_HUMAN_WIDTH 24
#define PET_HUMAN_HEIGHT 28
#define PET_CAT_WIDTH 28
#define PET_CAT_HEIGHT 24
#define PET_YARN_SIZE 8
#define PET_TOTAL_COUNT 18

typedef struct {
    uint8_t r;
    uint8_t g;
    uint8_t b;
    uint8_t a;
} PetRGBA;

typedef enum {
    PET_ANIM_IDLE = 0,    /* 2 frames: gentle breathing + blink */
    PET_ANIM_WALK = 1,    /* 4 frames: facing right (engine mirrors left) */
    PET_ANIM_SIT = 2,     /* 2 frames: perched / sitting on floor or window */
    PET_ANIM_CHEER = 3,   /* 2 frames: waving / happy encouragement pose */
    PET_ANIM_SLEEP = 4,   /* 2 frames: curled / dozing with pixel Zzz */
    PET_ANIM_DRAG = 5,    /* 2 frames: dangling / kicking while picked up */
    PET_ANIM_SPECIAL = 6, /* 4 frames: cat bats/pounces yarn; humans signature emote */
    PET_ANIM_COUNT = 7
} PetAnimState;

typedef struct {
    const char *id;
    uint8_t width;
    uint8_t height;
    PetRGBA palette[PET_MAX_PALETTE]; /* index 0 must be transparent {0,0,0,0} */
    uint8_t frame_counts[PET_ANIM_COUNT];
    const uint8_t *frames[PET_ANIM_COUNT][PET_MAX_FRAMES_PER_ANIM];
} PetSpriteData;

typedef struct {
    uint8_t size; /* PET_YARN_SIZE (8) */
    PetRGBA palette[PET_MAX_PALETTE];
    uint8_t frame_count; /* 4 rolling frames */
    const uint8_t *frames[4];
} YarnSpriteData;

typedef struct {
    const char *id;
    const char *const *quotes;
    uint8_t count;
} PetQuoteBank;

typedef struct {
    const char *id;
    const char *display_name;
    const char *role;
    bool is_mascot;
    uint8_t accent_rgb[3];
    const PetSpriteData *sprite;
    const PetQuoteBank *quotes;
} PetDefinition;

/* Provided by src/pet_registry.c (or test_stub_registry.c for isolated engine tests) */
extern const PetDefinition g_all_pets[];
extern const size_t g_all_pets_count;
extern const YarnSpriteData g_yarn_sprite;

const PetDefinition *pet_find_by_id(const char *id);

#endif /* STRING_PETS_TYPES_H */
