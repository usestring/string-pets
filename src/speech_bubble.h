#ifndef STRING_PETS_SPEECH_BUBBLE_H
#define STRING_PETS_SPEECH_BUBBLE_H
#import <Cocoa/Cocoa.h>

/* One reusable chat bubble (name/accent args ignored) window per pet; orderedOut when hidden (0 redraw cost). */
@interface SpeechBubble : NSObject
@property (nonatomic, readonly) BOOL visible;
- (void)showText:(NSString *)text name:(NSString *)name accent:(NSColor *)accent above:(NSRect)petFrame;
- (void)followRect:(NSRect)petFrame;
- (void)hide;
- (void)close;
@end

#endif
