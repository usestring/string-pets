/* String Pets - master registry of all 18 pets in canonical order. */
#include <string.h>

#include "pet_types.h"
#include "sprites_core_team.h"
#include "sprites_growth_team.h"
#include "pet_quotes.h"

#define PET(ident, pet_id, name, role_str, mascot, r, g, b)            \
    {pet_id, name, role_str, mascot, {r, g, b}, &g_sprite_##ident,     \
     &g_quotes_##ident}

const PetDefinition g_all_pets[] = {
    PET(string_cat, "string-cat", "String Cat", "Mascot", true, 0x2E, 0x97, 0xFA),
    PET(rohit, "rohit", "Rohit Shenoy", "CEO", false, 0x06, 0x47, 0xD4),
    PET(logan, "logan", "Logan Harless", "CTO", false, 0x4A, 0x6F, 0x9C),
    PET(bruce, "bruce", "Bruce Magness", "Chief of Staff", false, 0x8B, 0x5A, 0x2B),
    PET(robert, "robert", "Robert Longwell", "Head of Sales", false, 0xC0, 0x39, 0x2B),
    PET(tufayl, "tufayl", "Tufayl Rahman", "Member of Technical Staff", false, 0x6B, 0x7A, 0x3C),
    PET(dias, "dias", "Dias Khalniyasov", "Member of Technical Staff", false, 0x3A, 0x41, 0x4F),
    PET(sergiy, "sergiy", "Sergiy", "Member of Technical Staff (Classified)", false, 0x11, 0x13, 0xDF),
    PET(ashbin, "ashbin", "Ashbin Rai", "Member of Technical Staff", false, 0x26, 0xA6, 0x9A),
    PET(jonathan, "jonathan", "Jonathan Mascarenhas", "Member of Technical Staff", false, 0xE0, 0x7A, 0x5F),
    PET(brian, "brian", "Brian Zhou", "Growth", false, 0x8C, 0xC8, 0xFF),
    PET(arya, "arya", "Arya Alikhani", "Member of Technical Staff", false, 0xF0, 0x6A, 0x2E),
    PET(josh, "josh", "Josh Parmar", "Growth", false, 0x1E, 0x2A, 0x6E),
    PET(yash, "yash", "Yash Pandya", "Growth", false, 0x00, 0x7A, 0x3D),
    PET(laika, "laika", "Laika Patel", "Growth", false, 0xB0, 0x7A, 0x4A),
    PET(ashish, "ashish", "Ashish Kolli", "Growth", false, 0x00, 0x53, 0xBC),
    PET(brenna, "brenna", "Brenna Ren", "Growth", false, 0xD4, 0xA0, 0x3A),
    PET(mark, "mark", "Mark Murdock", "Marketing", false, 0xFF, 0xB3, 0x00),
};

const size_t g_all_pets_count = sizeof(g_all_pets) / sizeof(g_all_pets[0]);

_Static_assert(sizeof(g_all_pets) / sizeof(g_all_pets[0]) == PET_TOTAL_COUNT,
               "registry must contain exactly PET_TOTAL_COUNT pets");

const PetDefinition *pet_find_by_id(const char *id) {
    if (id == NULL) {
        return NULL;
    }
    for (size_t i = 0; i < g_all_pets_count; i++) {
        if (strcmp(g_all_pets[i].id, id) == 0) {
            return &g_all_pets[i];
        }
    }
    return NULL;
}
