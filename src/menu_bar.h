#ifndef STRING_PETS_MENU_BAR_H
#define STRING_PETS_MENU_BAR_H
#import <Cocoa/Cocoa.h>
#import "pet_engine.h"

@interface MenuBarController : NSObject <NSMenuDelegate>
- (instancetype)initWithEngine:(PetEngine *)engine;
@end

NSImage *menu_bar_cat_icon(int scale, BOOL templ);

#endif
