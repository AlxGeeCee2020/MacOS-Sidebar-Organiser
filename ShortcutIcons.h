#import <Cocoa/Cocoa.h>
#import <CoreServices/CoreServices.h>

// Icon records contain only property-list values, including a local copy of imported art.
extern NSString * const SOOverrideKey;
NSDictionary *SOEditIcon(NSString *name, NSDictionary *existing, BOOL finderAvailable);
NSImage *SOShortcutImage(NSURL *url, NSDictionary *record, NSString *name);
NSDictionary *SOIconRecords(NSURL *support);
BOOL SOSaveIcons(NSURL *support, NSDictionary *records, NSError **error);
NSDictionary *SORegisterIcon(NSURL *support, NSDictionary *record, NSError **error);
NSDictionary *SOIconProperties(NSDictionary *record);
