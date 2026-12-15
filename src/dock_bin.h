#ifndef STRING_PETS_DOCK_BIN_H
#define STRING_PETS_DOCK_BIN_H
#import <Cocoa/Cocoa.h>
#import "pet_window.h"

/* Dropping a pet on the Dock's Bin swaps it for a different person. macOS has no public way to ask where a Dock item
 * is, so the Bin is placed from the Dock's settings (com.apple.dock), the apps running and the gap each screen's
 * visible frame leaves for the Dock. Nothing here needs a permission, touches a file or the real Bin, or talks to
 * the Dock, and it runs only when a pet is dragged: no timer, nothing between drags. */

typedef enum { DB_BOTTOM, DB_LEFT, DB_RIGHT } DBEdge;

typedef struct {
    DBEdge edge;
    BOOL hidden; /* it may show over any screen's edge: it auto-hides, or no screen leaves it a gap */
    double tile; /* tile size, points */
    int tiles;   /* Finder, kept and running apps, kept folders and the Bin: never more than the Dock shows */
} DBDock;

/* Where a drop counts as in the Bin on one screen (global points), or CGRectNull when that screen shows no Dock.
 * Tiles are at least `tile` apart and the Dock is centered, so the Bin is at or past the last of `tiles` tiles laid
 * out from the middle. The area runs from a tile before that to the screen's edge at the Dock's far end (right for a
 * bottom Dock, bottom for a side one), and across the Dock to a quarter tile past its inner edge. */
CGRect db_bin_area(DBDock dock, CGRect frame, CGRect visible);

/* Who replaces `thrown`: a person who is not out, picked by `roll`, never String Cat. When every other person is out,
 * one of them. nil when there is nobody. */
NSString *db_pick(NSArray<NSString *> *squad, NSString *thrown, uint32_t roll);
/* The squad after the swap: `pick` in the thrown pet's slot, everyone else in order. A pick who was already out
 * leaves their old slot, so the squad is one smaller only when every person was out. */
NSArray<NSString *> *db_swap(NSArray<NSString *> *squad, NSString *thrown, NSString *pick);

/* From the engine's drag callbacks. began: reads the Dock and lifts the pets above it; moved: a sweat drop on a pet
 * over the Bin; ended: YES when it was let go over the Bin, and then the caller calls db_throw before removing it. */
void db_drag_began(Pet *pet);
void db_drag_moved(Pet *pet);
BOOL db_drag_ended(Pet *pet);
NSPoint db_drag_home(void); /* where the pet was when the drag began */
/* The pet's look hops into the Bin and shrinks away in a puff, on Core Animation (no engine ticks); the pets go back
 * under the Dock after. */
void db_throw(Pet *pet);

int db_selftest(void); /* --selftest for the routines above; returns failures */

#endif
