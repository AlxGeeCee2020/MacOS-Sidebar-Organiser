#import <Cocoa/Cocoa.h>
@interface Groups : NSObject <NSOutlineViewDataSource, NSOutlineViewDelegate, NSWindowDelegate>
- (instancetype)initWithFinderItems:(NSArray<NSDictionary *> *)items;
- (void)show;
- (void)newSection;
@end
