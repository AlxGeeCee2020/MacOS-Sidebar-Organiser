#import <Cocoa/Cocoa.h>
#import <CoreServices/CoreServices.h>
#import <QuartzCore/QuartzCore.h>
#import "Groups.h"
#import "ShortcutIcons.h"

static LSSharedFileListItemRef Item(id item) { return (__bridge LSSharedFileListItemRef)item; }
static NSURL *Location(id item) { return CFBridgingRelease(LSSharedFileListItemCopyResolvedURL(Item(item),kLSSharedFileListNoUserInteraction|kLSSharedFileListDoNotMountVolumes,NULL)); }
static NSString *Name(id item) { return CFBridgingRelease(LSSharedFileListItemCopyDisplayName(Item(item))) ?: @"Untitled shortcut"; }

@interface RemovalBurstView : NSView
@property BOOL positive;
@end

@implementation RemovalBurstView
- (instancetype)initWithFrame:(NSRect)frame {
    self=[super initWithFrame:frame];
    if(self){self.wantsLayer=YES;}
    return self;
}
- (void)drawRect:(NSRect)rect {
    NSPoint c=NSMakePoint(NSMidX(self.bounds),NSMidY(self.bounds));
    NSArray *colours=self.positive ? @[NSColor.systemTealColor,NSColor.systemBlueColor,NSColor.systemYellowColor] : @[NSColor.systemOrangeColor,NSColor.systemYellowColor,NSColor.systemRedColor];
    for(NSInteger i=0;i<12;i++){
        CGFloat angle=(CGFloat)i*M_PI/6.0, inner=16.0, outer=(i%2?30.0:36.0);
        NSBezierPath *ray=[NSBezierPath bezierPath];[ray moveToPoint:NSMakePoint(c.x+cos(angle)*inner,c.y+sin(angle)*inner)];[ray lineToPoint:NSMakePoint(c.x+cos(angle)*outer,c.y+sin(angle)*outer)];ray.lineWidth=i%2?2.0:3.0;[(colours[i%colours.count]) setStroke];[ray stroke];
    }
    NSBezierPath *burst=[NSBezierPath bezierPathWithOvalInRect:NSMakeRect(c.x-13,c.y-13,26,26)];[(self.positive ? NSColor.systemTealColor : NSColor.systemOrangeColor) setFill];[burst fill];
    NSBezierPath *shine=[NSBezierPath bezierPathWithOvalInRect:NSMakeRect(c.x-6,c.y+1,8,8)];[NSColor.whiteColor setFill];[shine fill];
}
- (void)play {
    CAKeyframeAnimation *scale=[CAKeyframeAnimation animationWithKeyPath:@"transform.scale"];scale.values=@[@.12,@.85,@1.2,@1.45];scale.keyTimes=@[@0,@.22,@.55,@1];scale.timingFunctions=@[[CAMediaTimingFunction functionWithName:kCAMediaTimingFunctionEaseOut],[CAMediaTimingFunction functionWithName:kCAMediaTimingFunctionEaseOut],[CAMediaTimingFunction functionWithName:kCAMediaTimingFunctionEaseOut]];
    CAKeyframeAnimation *fade=[CAKeyframeAnimation animationWithKeyPath:@"opacity"];fade.values=@[@0,@1,@.9,@0];fade.keyTimes=@[@0,@.1,@.48,@1];
    CAAnimationGroup *group=[CAAnimationGroup animation];group.animations=@[scale,fade];group.duration=.7;group.removedOnCompletion=NO;group.fillMode=kCAFillModeForwards;
    [self.layer addAnimation:group forKey:@"sidebar-manager-removal-burst"];
    [self performSelector:@selector(removeFromSuperview) withObject:nil afterDelay:.75];
}
@end

@interface SOControlPanel : NSView
@property NSColor *panelTint;
@end
@implementation SOControlPanel
- (void)drawRect:(NSRect)dirtyRect {
    [(self.panelTint ?: NSColor.clearColor) setFill];
    [[NSBezierPath bezierPathWithRoundedRect:self.bounds xRadius:10 yRadius:10] fill];
}
@end
static NSView *SOPanel(NSArray<NSView *> *views) {
    SOControlPanel *panel=[SOControlPanel new];panel.translatesAutoresizingMaskIntoConstraints=NO;
    NSStackView *stack=[NSStackView stackViewWithViews:views];stack.orientation=NSUserInterfaceLayoutOrientationVertical;stack.alignment=NSLayoutAttributeLeading;stack.spacing=7;stack.translatesAutoresizingMaskIntoConstraints=NO;[panel addSubview:stack];
    [NSLayoutConstraint activateConstraints:@[[stack.leadingAnchor constraintEqualToAnchor:panel.leadingAnchor constant:12],[stack.trailingAnchor constraintEqualToAnchor:panel.trailingAnchor constant:-12],[stack.topAnchor constraintEqualToAnchor:panel.topAnchor constant:9],[stack.bottomAnchor constraintEqualToAnchor:panel.bottomAnchor constant:-9]]];
    return panel;
}

@interface FinderManager : NSObject <NSApplicationDelegate,NSTableViewDelegate,NSTableViewDataSource>
@property NSWindow *window;
@property NSTableView *table;
@property NSTextField *status;
@property NSPopover *popover;
@property NSDictionary *detailRow;
@property NSArray *items;
@property NSArray<NSDictionary *> *rows;
@property NSMutableArray<NSDictionary *> *hidden;
@property NSMutableArray<NSArray<NSDictionary *> *> *undoStack;
@property LSSharedFileListRef list;
@property BOOL storageValid;
@property Groups *groups;
@property UInt32 snapshotSeed;
@property NSArray<NSDictionary *> *draggedRows;
@property (nonatomic, copy) NSString *theme;
@property (nonatomic, copy) NSString *fontStyle;
@property CGFloat fontScale;
@property NSTextField *heading;
@property NSWindow *settingsWindow;
@property NSView *backdrop;
@property NSDictionary *iconRecords;
@property SOControlPanel *topControls;
@property SOControlPanel *bottomControls;
@property NSArray<NSButton *> *toolbarButtons;
@end

@interface ThemeBackdropView : NSView
@property (nonatomic, copy) NSString *theme;
@end

@implementation ThemeBackdropView
- (void)drawRect:(NSRect)rect {
    NSString *theme=self.theme ?: @"anime";NSArray *colors;
    BOOL pastel=[theme isEqual:@"finder"] || [theme isEqual:@"mono"] || [theme isEqual:@"mint"] || [theme isEqual:@"midnight"];
    if([theme isEqual:@"psychedelic"])colors=@[[NSColor colorWithRed:1 green:.03 blue:.42 alpha:1],[NSColor colorWithRed:.40 green:.02 blue:1 alpha:1],[NSColor colorWithRed:.02 green:.95 blue:.86 alpha:1],[NSColor colorWithRed:1 green:.72 blue:.02 alpha:1]];
    else if([theme isEqual:@"vaporwave"])colors=@[[NSColor colorWithRed:.02 green:.78 blue:1 alpha:1],[NSColor colorWithRed:.78 green:.05 blue:1 alpha:1],[NSColor colorWithRed:1 green:.15 blue:.55 alpha:1]];
    else if([theme isEqual:@"candy"])colors=@[[NSColor colorWithRed:1 green:.04 blue:.55 alpha:1],[NSColor colorWithRed:1 green:.38 blue:.04 alpha:1],[NSColor colorWithRed:.58 green:.04 blue:1 alpha:1]];
    else if([theme isEqual:@"sakura"])colors=@[[NSColor colorWithRed:1 green:.12 blue:.38 alpha:1],[NSColor colorWithRed:1 green:.55 blue:.06 alpha:1],[NSColor colorWithRed:.95 green:.03 blue:.70 alpha:1]];
    else if([theme isEqual:@"ocean"])colors=@[[NSColor colorWithRed:.03 green:.19 blue:.34 alpha:1],[NSColor colorWithRed:.02 green:.47 blue:.56 alpha:1]];
    else if([theme isEqual:@"mint"])colors=@[[NSColor colorWithRed:.15 green:.55 blue:.40 alpha:1],[NSColor colorWithRed:.65 green:.90 blue:.76 alpha:1]];
    else if([theme isEqual:@"tron"])colors=@[[NSColor colorWithRed:.02 green:.95 blue:.85 alpha:1],[NSColor colorWithRed:.02 green:.35 blue:.42 alpha:1]];
    else if([theme isEqual:@"midnight"])colors=@[[NSColor colorWithRed:.08 green:.10 blue:.16 alpha:1],[NSColor colorWithRed:.18 green:.22 blue:.30 alpha:1]];
    else colors=@[[NSColor colorWithRed:.95 green:.25 blue:.48 alpha:1],[NSColor colorWithRed:.32 green:.12 blue:.65 alpha:1],[NSColor colorWithRed:.08 green:.62 blue:.80 alpha:1]];
    if (pastel) {
        NSColor *base=[theme isEqual:@"finder"] ? NSColor.windowBackgroundColor : ([theme isEqual:@"mono"] ? [NSColor colorWithRed:.93 green:.93 blue:.95 alpha:1] : ([theme isEqual:@"midnight"] ? [NSColor colorWithRed:.10 green:.12 blue:.17 alpha:1] : [NSColor colorWithRed:.90 green:.98 blue:.94 alpha:1]));
        [base setFill]; NSRectFill(self.bounds);
    } else {
        NSGradient *gradient=[[NSGradient alloc] initWithColors:colors];[gradient drawInRect:self.bounds angle:25];
        NSInteger count=[theme isEqual:@"psychedelic"]?14:8;for(NSInteger i=0;i<count;i++){CGFloat size=70+(i%4)*38;CGFloat x=fmod((i*137.0)+35,MAX(1,self.bounds.size.width))-size/2;CGFloat y=fmod((i*89.0)+20,MAX(1,self.bounds.size.height))-size/2;NSColor *c=colors[i%colors.count];[[c colorWithAlphaComponent:.12] setFill];[[NSBezierPath bezierPathWithOvalInRect:NSMakeRect(x,y,size,size)] fill];}
    }
    NSColor *frame=[theme isEqual:@"mono"]?[NSColor colorWithWhite:.35 alpha:.45]:([theme isEqual:@"finder"]?[NSColor.separatorColor colorWithAlphaComponent:.35]:[colors.firstObject colorWithAlphaComponent:.55]);
    [frame setStroke]; NSBezierPath *border=[NSBezierPath bezierPathWithRoundedRect:NSInsetRect(self.bounds,7,7) xRadius:14 yRadius:14];border.lineWidth=2;[border stroke];
}
@end

static void Changed(LSSharedFileListRef list,void *context) {
    FinderManager *manager=(__bridge FinderManager *)context;
    [NSObject cancelPreviousPerformRequestsWithTarget:manager selector:@selector(refresh:) object:nil];
    [manager performSelector:@selector(refresh:) withObject:nil afterDelay:0.2];
}

@implementation FinderManager
- (void)showRemovalBurstForRows:(NSArray<NSDictionary *> *)rows {
    if(!rows.count || !self.table.window)return;
    NSDictionary *row=rows.firstObject;NSUInteger index=[self.rows indexOfObjectIdenticalTo:row];if(index==NSNotFound)return;
    NSRect rowRect=[self.table rectOfRow:index];if(NSIsEmptyRect(rowRect))return;
    NSPoint point=[self.table convertPoint:NSMakePoint(NSMidX(rowRect),NSMidY(rowRect)) toView:self.window.contentView];
    RemovalBurstView *burst=[[RemovalBurstView alloc] initWithFrame:NSMakeRect(point.x-38,point.y-38,76,76)];burst.positive=NO;[self.window.contentView addSubview:burst];[burst play];
}
- (void)showAdditionBurstAtDisplayRow:(NSUInteger)displayRow {
    if(!self.table.window)return;
    NSUInteger row=MIN(displayRow,self.rows.count);NSRect rowRect=row<self.rows.count ? [self.table rectOfRow:row] : NSMakeRect(0,NSMaxY(self.table.bounds)-self.table.rowHeight,self.table.bounds.size.width,self.table.rowHeight);if(NSIsEmptyRect(rowRect))return;
    NSPoint point=[self.table convertPoint:NSMakePoint(NSMidX(rowRect),NSMidY(rowRect)) toView:self.window.contentView];RemovalBurstView *burst=[[RemovalBurstView alloc] initWithFrame:NSMakeRect(point.x-38,point.y-38,76,76)];burst.positive=YES;[self.window.contentView addSubview:burst];[burst play];
}
- (NSURL *)support {
    NSURL *root=[NSFileManager.defaultManager URLsForDirectory:NSApplicationSupportDirectory inDomains:NSUserDomainMask].firstObject;
    return [root URLByAppendingPathComponent:@"Sidebar Manager"];
}
- (NSURL *)hiddenFile { return [[self support] URLByAppendingPathComponent:@"Hidden Shortcuts.plist"]; }
- (NSURL *)groupsFile { return [[self support] URLByAppendingPathComponent:@"Groups.plist"]; }
- (void)message:(NSString *)title detail:(NSString *)detail {
    NSAlert *a=[NSAlert new]; a.messageText=title; a.informativeText=detail; [a runModal];
}
- (NSButton *)button:(NSString *)title action:(SEL)action { return [NSButton buttonWithTitle:title target:self action:action]; }
- (NSPopUpButton *)menu:(NSString *)title entries:(NSArray<NSArray *> *)entries {
    NSPopUpButton *button=[[NSPopUpButton alloc] initWithFrame:NSZeroRect pullsDown:YES]; [button addItemWithTitle:title];
    for (NSArray *entry in entries) {
        NSMenuItem *item=[[NSMenuItem alloc] initWithTitle:entry[0] action:NSSelectorFromString(entry[1]) keyEquivalent:@""]; item.target=self; [button.menu addItem:item];
    } return button;
}
- (void)applyTheme {
    NSString *theme=self.theme ?: @"anime";
    BOOL dark=[theme isEqual:@"neon"] || [theme isEqual:@"ocean"] || [theme isEqual:@"tron"] || [theme isEqual:@"midnight"] || [theme isEqual:@"psychedelic"];
    self.window.appearance=[NSAppearance appearanceNamed:dark ? NSAppearanceNameDarkAqua : NSAppearanceNameAqua];
    if([theme isEqual:@"anime"]){self.window.backgroundColor=[NSColor colorWithRed:.99 green:.93 blue:.97 alpha:1];self.table.backgroundColor=[NSColor colorWithWhite:1 alpha:.82];self.heading.textColor=[NSColor colorWithRed:.82 green:.08 blue:.42 alpha:1];self.window.title=@"Sidebar Organiser — Anime Mode";}
    else if([theme isEqual:@"neon"]){self.window.backgroundColor=[NSColor colorWithRed:.13 green:.04 blue:.20 alpha:1];self.table.backgroundColor=[NSColor colorWithRed:.20 green:.06 blue:.28 alpha:1];self.heading.textColor=[NSColor colorWithRed:1 green:.35 blue:.84 alpha:1];self.window.title=@"Sidebar Organiser ⚡ Neon Mode";}
    else if([theme isEqual:@"sakura"]){self.window.backgroundColor=[NSColor colorWithRed:1 green:.78 blue:.87 alpha:1];self.table.backgroundColor=[NSColor colorWithWhite:1 alpha:.76];self.heading.textColor=[NSColor colorWithRed:.95 green:.02 blue:.40 alpha:1];self.window.title=@"Sidebar Manager 🌸 Sakura Riot";}
    else if([theme isEqual:@"sunset"]){self.window.backgroundColor=[NSColor colorWithRed:1 green:.93 blue:.84 alpha:1];self.table.backgroundColor=[NSColor colorWithRed:1 green:.98 blue:.93 alpha:1];self.heading.textColor=[NSColor colorWithRed:.78 green:.22 blue:.08 alpha:1];self.window.title=@"Sidebar Manager 🌅 Sunset";}
    else if([theme isEqual:@"mint"]){self.window.backgroundColor=[NSColor colorWithRed:.88 green:.98 blue:.94 alpha:1];self.table.backgroundColor=[NSColor colorWithRed:.96 green:1 blue:.98 alpha:1];self.heading.textColor=[NSColor colorWithRed:.05 green:.47 blue:.38 alpha:1];self.window.title=@"Sidebar Manager 🍃 Mint";}
    else if([theme isEqual:@"ocean"]){self.window.backgroundColor=[NSColor colorWithRed:.04 green:.12 blue:.22 alpha:1];self.table.backgroundColor=[NSColor colorWithRed:.06 green:.18 blue:.30 alpha:1];self.heading.textColor=[NSColor colorWithRed:.32 green:.86 blue:1 alpha:1];self.window.title=@"Sidebar Organiser 🌊 Ocean";}
    else if([theme isEqual:@"mono"]){self.window.backgroundColor=[NSColor colorWithRed:.93 green:.93 blue:.95 alpha:1];self.table.backgroundColor=[NSColor colorWithWhite:1 alpha:.78];self.heading.textColor=[NSColor colorWithWhite:.20 alpha:1];self.window.title=@"Sidebar Manager ◼ Mono";}
    else if([theme isEqual:@"psychedelic"]){self.window.backgroundColor=[NSColor colorWithRed:.28 green:.01 blue:.32 alpha:1];self.table.backgroundColor=[NSColor colorWithWhite:.08 alpha:.72];self.heading.textColor=[NSColor colorWithRed:1 green:.93 blue:.02 alpha:1];self.window.title=@"Sidebar Manager ☯ Acid Trip";}
    else if([theme isEqual:@"vaporwave"]){self.window.backgroundColor=[NSColor colorWithRed:.05 green:.02 blue:.22 alpha:1];self.table.backgroundColor=[NSColor colorWithRed:.05 green:.02 blue:.20 alpha:.72];self.heading.textColor=[NSColor colorWithRed:.02 green:1 blue:.94 alpha:1];self.window.title=@"Sidebar Manager ◈ Vaporwave";}
    else if([theme isEqual:@"candy"]){self.window.backgroundColor=[NSColor colorWithRed:.34 green:.01 blue:.25 alpha:1];self.table.backgroundColor=[NSColor colorWithRed:.20 green:.01 blue:.18 alpha:.72];self.heading.textColor=[NSColor colorWithRed:1 green:.78 blue:.03 alpha:1];self.window.title=@"Sidebar Manager 🍬 Candy Blast";}
    else if([theme isEqual:@"tron"]){self.window.backgroundColor=[NSColor colorWithRed:.02 green:.08 blue:.10 alpha:1];self.table.backgroundColor=[NSColor colorWithRed:.03 green:.13 blue:.16 alpha:1];self.heading.textColor=[NSColor colorWithRed:.24 green:1 blue:.88 alpha:1];self.window.title=@"Sidebar Manager ⌁ Tron Grid";}
    else if([theme isEqual:@"midnight"]){self.window.backgroundColor=[NSColor colorWithRed:.10 green:.12 blue:.17 alpha:1];self.table.backgroundColor=[NSColor colorWithRed:.15 green:.17 blue:.22 alpha:1];self.heading.textColor=[NSColor colorWithRed:.78 green:.84 blue:.95 alpha:1];self.window.title=@"Sidebar Manager ◐ Midnight";}
    else {self.window.backgroundColor=NSColor.windowBackgroundColor;self.table.backgroundColor=NSColor.controlBackgroundColor;self.heading.textColor=NSColor.labelColor;self.window.title=@"Sidebar Manager";}
    self.window.title=[self.window.title stringByReplacingOccurrencesOfString:@"Sidebar Manager" withString:@"Sidebar Organiser"];
    if([self.backdrop isKindOfClass:ThemeBackdropView.class]){((ThemeBackdropView *)self.backdrop).theme=theme;[self.backdrop setNeedsDisplay:YES];}
    // Restore translucent theme controls, with a contrast scrim for bright gradients.
    BOOL plain=[theme isEqual:@"finder"];
    BOOL bright=[@[@"anime",@"psychedelic",@"neon",@"ocean",@"tron"] containsObject:theme];
    BOOL lightText=bright || [theme isEqual:@"midnight"];
    NSAppearance *toolbarAppearance=[NSAppearance appearanceNamed:lightText?NSAppearanceNameDarkAqua:NSAppearanceNameAqua];
    NSColor *ink=lightText?NSColor.whiteColor:[NSColor colorWithWhite:.12 alpha:1];
    for(SOControlPanel *panel in @[self.topControls ?: [SOControlPanel new],self.bottomControls ?: [SOControlPanel new]]){
        panel.appearance=toolbarAppearance;
        panel.panelTint=bright?[NSColor colorWithWhite:0 alpha:.55]:NSColor.clearColor;
        [panel setNeedsDisplay:YES];
    }
    self.heading.textColor=ink;self.status.textColor=ink;self.status.drawsBackground=NO;
    for(NSButton *button in self.toolbarButtons){
        button.appearance=toolbarAppearance;
        button.bordered=plain;
        button.bezelStyle=plain?NSBezelStyleRounded:NSBezelStyleTexturedRounded;
        button.wantsLayer=YES;button.layer.cornerRadius=7;
        button.layer.backgroundColor=(plain?NSColor.clearColor:[NSColor colorWithWhite:lightText?1:0 alpha:lightText?.13:.08]).CGColor;
        button.layer.borderWidth=plain?0:1;
        button.layer.borderColor=[NSColor colorWithWhite:lightText?1:0 alpha:.18].CGColor;
        [button setNeedsDisplay:YES];
    }
    self.table.backgroundColor=NSColor.controlBackgroundColor;
    NSString *version=[[NSBundle mainBundle] objectForInfoDictionaryKey:@"CFBundleShortVersionString"] ?: @"dev";
    self.window.title=[self.window.title stringByAppendingFormat:@" · v%@",version];
    [self.window.contentView setNeedsDisplay:YES];[self.table reloadData];
    if(self.settingsWindow)self.settingsWindow.appearance=self.window.appearance;
    [[NSUserDefaults standardUserDefaults] setObject:theme forKey:@"SidebarManagerTheme"];
}
- (NSFont *)fontForSize:(CGFloat)size { CGFloat s=size*(self.fontScale>0?self.fontScale:1);if([self.fontStyle isEqual:@"cute"])return [NSFont fontWithName:@"Avenir Next Rounded" size:s] ?: [NSFont systemFontOfSize:s weight:NSFontWeightMedium];if([self.fontStyle isEqual:@"comic"])return [NSFont fontWithName:@"Comic Sans MS" size:s] ?: [NSFont fontWithName:@"Chalkboard SE" size:s] ?: [NSFont systemFontOfSize:s];if([self.fontStyle isEqual:@"bold"])return [NSFont systemFontOfSize:s weight:NSFontWeightBold];if([self.fontStyle isEqual:@"rounded"])return [NSFont systemFontOfSize:s weight:NSFontWeightMedium];if([self.fontStyle isEqual:@"mono"])return [NSFont monospacedSystemFontOfSize:s weight:NSFontWeightRegular];if([self.fontStyle isEqual:@"serif"])return [NSFont fontWithName:@"Georgia" size:s] ?: [NSFont systemFontOfSize:s];return [NSFont systemFontOfSize:s]; }
- (void)applyFontSettings { self.heading.font=[self fontForSize:23];[self.table reloadData]; }
- (void)updateThemeMenuChecks { NSMenu *main=NSApp.mainMenu;if(!main || !main.itemArray.count)return;NSMenu *settings=main.itemArray.firstObject.submenu;if(!settings)return;for(NSMenuItem *item in settings.itemArray)if(item.representedObject)item.state=[item.representedObject isEqual:self.theme] ? NSControlStateValueOn : NSControlStateValueOff; }
- (void)setTheme:(NSString *)theme { _theme=[@[@"finder",@"anime",@"psychedelic",@"neon",@"ocean",@"mint",@"mono",@"tron",@"midnight"] containsObject:theme]?[theme copy]:@"finder"; [self applyTheme]; [self updateThemeMenuChecks]; }
- (void)themeAnime:(id)sender { [self setTheme:@"anime"]; }
- (void)themeNeon:(id)sender { [self setTheme:@"neon"]; }
- (void)themeFinder:(id)sender { [self setTheme:@"finder"]; }
- (void)themeSakura:(id)sender { [self setTheme:@"sakura"]; }
- (void)themeSunset:(id)sender { [self setTheme:@"sunset"]; }
- (void)themeMint:(id)sender { [self setTheme:@"mint"]; }
- (void)themeOcean:(id)sender { [self setTheme:@"ocean"]; }
- (void)themeMono:(id)sender { [self setTheme:@"mono"]; }
- (void)themePsychedelic:(id)sender { [self setTheme:@"psychedelic"]; }
- (void)themeVaporwave:(id)sender { [self setTheme:@"vaporwave"]; }
- (void)themeCandy:(id)sender { [self setTheme:@"candy"]; }
- (void)themeTron:(id)sender { [self setTheme:@"tron"]; }
- (void)themeMidnight:(id)sender { [self setTheme:@"midnight"]; }
- (void)themePopupChanged:(NSPopUpButton *)popup { id theme=popup.selectedItem.representedObject;if([theme isKindOfClass:NSString.class])[self setTheme:theme]; }
- (void)fontPopupChanged:(NSPopUpButton *)popup { id style=popup.selectedItem.representedObject;if([style isKindOfClass:NSString.class]){self.fontStyle=style;[[NSUserDefaults standardUserDefaults] setObject:style forKey:@"SidebarManagerFontStyle"];[self applyFontSettings];} }
- (void)fontSizeChanged:(NSSlider *)slider { self.fontScale=slider.doubleValue;[[NSUserDefaults standardUserDefaults] setDouble:self.fontScale forKey:@"SidebarManagerFontScale"];[self applyFontSettings]; }
- (void)about:(id)sender { NSAlert *alert=[NSAlert new];alert.messageText=@"Sidebar Organiser";NSString *version=[[NSBundle mainBundle] objectForInfoDictionaryKey:@"CFBundleShortVersionString"] ?: @"0.4.1";alert.informativeText=[NSString stringWithFormat:@"Built by Alex G Cooney\nFreeware\nVersion %@\n\nA playful control centre for organising Finder shortcuts.",version];[alert addButtonWithTitle:@"Nice!"];[alert runModal]; }
- (void)help:(id)sender {
    NSAlert *alert=[NSAlert new]; alert.messageText=@"Using Sidebar Organiser";
    alert.informativeText=@"ADD SHORTCUTS\nDrag files, pictures, folders, aliases or apps into the list, or use Add… to choose files, folders, applications, a server or a separator. Finder decides which items it accepts. Dropped files are added as shortcuts.\n\nORGANISE AND REMOVE\nDrag shortcuts within the list to reorder them. Drag a visible shortcut out of the list, or select it and click Remove. Removing a shortcut does not delete the original. Use Undo Remove to restore recent removals, or untick Show / Hide to hide a shortcut.\n\nSAVE AND RESTORE A SETUP\nChoose More… → Export setup… and save the .sidebarsetup file somewhere safe. To restore it, choose More… → Import setup… and select that file. A setup records shortcuts and their order, hidden items and theme; it does not back up your original files. Unavailable servers or moved files may need reconnecting.\n\nShow backups in More… opens automatic snapshots made before edits.";
    alert.informativeText=[alert.informativeText stringByReplacingOccurrencesOfString:@" Dropped files are added as shortcuts." withString:@""];
    [alert addButtonWithTitle:@"Got it"]; [alert runModal];
}
- (void)settings:(id)sender {
    if(self.settingsWindow){[self.settingsWindow makeKeyAndOrderFront:nil];return;}
    self.settingsWindow=[[NSWindow alloc] initWithContentRect:NSMakeRect(0,0,480,330) styleMask:NSWindowStyleMaskTitled|NSWindowStyleMaskClosable backing:NSBackingStoreBuffered defer:NO];self.settingsWindow.title=@"Sidebar Organiser Settings";
    NSTextField *title=[NSTextField labelWithString:@"Appearance"];title.font=[NSFont systemFontOfSize:22 weight:NSFontWeightSemibold];
    NSTextField *note=[NSTextField wrappingLabelWithString:@"Choose a look for your sidebar control centre."];note.textColor=NSColor.secondaryLabelColor;
    NSPopUpButton *popup=[[NSPopUpButton alloc] initWithFrame:NSZeroRect pullsDown:NO];NSArray *themes=@[@[@"Finder",@"finder"],@[@"Anime",@"anime"],@[@"Acid Trip",@"psychedelic"],@[@"Neon",@"neon"],@[@"Ocean",@"ocean"],@[@"Mint",@"mint"],@[@"Mono",@"mono"]];for(NSArray *entry in themes){[popup addItemWithTitle:entry[0]];popup.lastItem.representedObject=entry[1];}for(NSArray *entry in @[@[@"Tron Grid",@"tron"],@[@"Midnight",@"midnight"]]){[popup addItemWithTitle:entry[0]];popup.lastItem.representedObject=entry[1];}for(NSMenuItem *item in popup.itemArray)if([item.representedObject isEqual:self.theme])[popup selectItem:item];popup.target=self;popup.action=@selector(themePopupChanged:);
    NSTextField *fontLabel=[NSTextField labelWithString:@"Font style"];NSPopUpButton *fontPopup=[[NSPopUpButton alloc] initWithFrame:NSZeroRect pullsDown:NO];for(NSArray *entry in @[@[@"System",@"system"],@[@"Cute Rounded",@"cute"],@[@"Comic",@"comic"],@[@"Bold",@"bold"],@[@"Rounded",@"rounded"],@[@"Monospaced",@"mono"],@[@"Serif",@"serif"]]){[fontPopup addItemWithTitle:entry[0]];fontPopup.lastItem.representedObject=entry[1];}for(NSMenuItem *item in fontPopup.itemArray)if([item.representedObject isEqual:self.fontStyle])[fontPopup selectItem:item];fontPopup.target=self;fontPopup.action=@selector(fontPopupChanged:);
    NSTextField *sizeLabel=[NSTextField labelWithString:@"Text size"];NSSlider *size=[[NSSlider alloc] initWithFrame:NSZeroRect];size.minValue=.85;size.maxValue=1.25;size.doubleValue=self.fontScale;size.target=self;size.action=@selector(fontSizeChanged:);
    NSStackView *stack=[NSStackView stackViewWithViews:@[title,note,popup,fontLabel,fontPopup,sizeLabel,size]];stack.orientation=NSUserInterfaceLayoutOrientationVertical;stack.alignment=NSLayoutAttributeLeading;stack.spacing=12;stack.translatesAutoresizingMaskIntoConstraints=NO;[self.settingsWindow.contentView addSubview:stack];[NSLayoutConstraint activateConstraints:@[[stack.leadingAnchor constraintEqualToAnchor:self.settingsWindow.contentView.leadingAnchor constant:24],[stack.trailingAnchor constraintEqualToAnchor:self.settingsWindow.contentView.trailingAnchor constant:-24],[stack.topAnchor constraintEqualToAnchor:self.settingsWindow.contentView.topAnchor constant:22],[size.widthAnchor constraintEqualToAnchor:stack.widthAnchor]]];[self applyTheme];[self.settingsWindow center];[self.settingsWindow makeKeyAndOrderFront:nil];
}
- (void)applicationDidFinishLaunching:(NSNotification *)note {
    self.iconRecords=SOIconRecords([self support]);
    self.storageValid=YES; self.hidden=[NSMutableArray new]; self.undoStack=[NSMutableArray new];
    self.theme=[[NSUserDefaults standardUserDefaults] stringForKey:@"SidebarManagerTheme"] ?: @"finder";
    self.fontStyle=[[NSUserDefaults standardUserDefaults] stringForKey:@"SidebarManagerFontStyle"] ?: @"system";self.fontScale=[[NSUserDefaults standardUserDefaults] doubleForKey:@"SidebarManagerFontScale"];if(self.fontScale<=0)self.fontScale=1;
    NSData *saved=[NSData dataWithContentsOfURL:[self hiddenFile]];
    if (saved) {
        id records=[NSPropertyListSerialization propertyListWithData:saved options:NSPropertyListMutableContainersAndLeaves format:NULL error:nil];
        BOOL valid=[records isKindOfClass:NSArray.class];
        if (valid) for (id record in records) {
            if (![record isKindOfClass:NSDictionary.class] || ![record[@"id"] isKindOfClass:NSString.class] || ![record[@"name"] isKindOfClass:NSString.class] || ![record[@"url"] isKindOfClass:NSString.class] || ![record[@"slot"] isKindOfClass:NSNumber.class]) { valid=NO; break; }
        }
        if (valid) self.hidden=records; else self.storageValid=NO;
    }
    self.list=LSSharedFileListCreate(NULL,kLSSharedFileListFavoriteItems,NULL);
    if (self.list) LSSharedFileListAddObserver(self.list,CFRunLoopGetMain(),kCFRunLoopCommonModes,Changed,(__bridge void *)self);
    self.window=[[NSWindow alloc] initWithContentRect:NSMakeRect(0,0,620,650) styleMask:NSWindowStyleMaskTitled|NSWindowStyleMaskClosable|NSWindowStyleMaskMiniaturizable|NSWindowStyleMaskResizable backing:NSBackingStoreBuffered defer:NO];
    self.window.title=@"Sidebar Organiser"; self.window.minSize=NSMakeSize(550,400);
    self.heading=[NSTextField labelWithString:@"Sidebar Organiser"]; self.heading.font=[self fontForSize:23];
    NSStackView *actions=[NSStackView stackViewWithViews:@[
        [self menu:@"Add…" entries:@[@[@"Files or folders…",@"add:"],@[@"Application…",@"addApplication:"],@[@"Server…",@"server:"],@[@"Separator alias in Finder…",@"divider:"]]],
        [self button:@"Remove" action:@selector(remove:)], [self button:@"Undo Remove" action:@selector(undo:)],
        [self menu:@"More…" entries:@[@[@"Refresh",@"refresh:"],@[@"Show backups",@"backups:"],@[@"Export setup…",@"exportSetup:"],@[@"Import setup…",@"importSetup:"],@[@"Rename file in Finder…",@"rename:"],@[@"Edit shortcut icon…",@"editIcon:"],@[@"Relaunch Finder…",@"relaunchFinder:"]]], [self button:@"?" action:@selector(help:)]]];
    actions.spacing=8;
    self.table=[NSTableView new]; self.table.delegate=self; self.table.dataSource=self; self.table.rowHeight=42; self.table.intercellSpacing=NSMakeSize(8,0); self.table.headerView=[[NSTableHeaderView alloc] initWithFrame:NSMakeRect(0,0,580,28)]; self.table.allowsMultipleSelection=YES; self.table.usesAlternatingRowBackgroundColors=YES; self.table.target=self; self.table.doubleAction=@selector(open:);
    for (NSString *key in @[@"show",@"icon",@"name",@"location"]) {
        NSTableColumn *column=[[NSTableColumn alloc] initWithIdentifier:key];
        if ([key isEqual:@"name"]) { column.title=@"Shortcut";column.width=370; column.minWidth=200; column.resizingMask=NSTableColumnAutoresizingMask; }
        else if([key isEqual:@"icon"]){column.title=@"Icon";column.headerCell.alignment=NSTextAlignmentCenter;column.width=48;column.minWidth=48;column.maxWidth=48;column.resizingMask=NSTableColumnNoResizing;}
        else { column.title=[key isEqual:@"show"] ? @"Show / Hide" : @"Location";column.headerCell.alignment=NSTextAlignmentCenter;column.width=[key isEqual:@"show"] ? 78 : 68; column.minWidth=column.width; column.maxWidth=column.width; column.resizingMask=NSTableColumnNoResizing; }
        [self.table addTableColumn:column];
    }
    self.table.columnAutoresizingStyle=NSTableViewUniformColumnAutoresizingStyle;
    [self.table registerForDraggedTypes:@[NSPasteboardTypeFileURL,@"au.local.sidebarmanager.finder-order"]];
    [self.table setDraggingSourceOperationMask:NSDragOperationMove forLocal:YES];
    NSScrollView *scroll=[NSScrollView new]; scroll.documentView=self.table; scroll.hasVerticalScroller=YES; scroll.borderType=NSBezelBorder;
    NSStackView *navigation=[NSStackView stackViewWithViews:@[[self button:@"Open" action:@selector(open:)],[self button:@"Edit Icon…" action:@selector(editIcon:)],[self button:@"Move Up" action:@selector(up:)],[self button:@"Move Down" action:@selector(down:)]]]; navigation.spacing=8;
    self.status=[NSTextField labelWithString:@""]; self.status.font=[NSFont systemFontOfSize:11]; self.status.textColor=NSColor.labelColor; self.status.drawsBackground=NO;self.status.lineBreakMode=NSLineBreakByTruncatingTail;
    self.backdrop=[ThemeBackdropView new];self.backdrop.translatesAutoresizingMaskIntoConstraints=NO;[self.window.contentView addSubview:self.backdrop];
    self.toolbarButtons=(NSArray<NSButton *> *)[actions.arrangedSubviews arrayByAddingObjectsFromArray:navigation.arrangedSubviews];
    for(NSButton *button in self.toolbarButtons){
        CGFloat width=MAX(30,button.fittingSize.width+8);
        [NSLayoutConstraint activateConstraints:@[[button.widthAnchor constraintGreaterThanOrEqualToConstant:width],[button.heightAnchor constraintGreaterThanOrEqualToConstant:26]]];
    }
    SOControlPanel *top=(SOControlPanel *)SOPanel(@[self.heading,actions]);SOControlPanel *bottom=(SOControlPanel *)SOPanel(@[navigation,self.status]);
    self.topControls=top;self.bottomControls=bottom;
    NSStackView *stack=[NSStackView stackViewWithViews:@[top,scroll,bottom]]; stack.orientation=NSUserInterfaceLayoutOrientationVertical; stack.alignment=NSLayoutAttributeLeading; stack.spacing=12; stack.translatesAutoresizingMaskIntoConstraints=NO; [self.window.contentView addSubview:stack];
    [NSLayoutConstraint activateConstraints:@[[self.backdrop.leadingAnchor constraintEqualToAnchor:self.window.contentView.leadingAnchor],[self.backdrop.trailingAnchor constraintEqualToAnchor:self.window.contentView.trailingAnchor],[self.backdrop.topAnchor constraintEqualToAnchor:self.window.contentView.topAnchor],[self.backdrop.bottomAnchor constraintEqualToAnchor:self.window.contentView.bottomAnchor],[stack.leadingAnchor constraintEqualToAnchor:self.window.contentView.leadingAnchor constant:20],[stack.trailingAnchor constraintEqualToAnchor:self.window.contentView.trailingAnchor constant:-20],[stack.topAnchor constraintEqualToAnchor:self.window.contentView.topAnchor constant:18],[stack.bottomAnchor constraintEqualToAnchor:self.window.contentView.bottomAnchor constant:-16],[top.widthAnchor constraintEqualToAnchor:stack.widthAnchor],[bottom.widthAnchor constraintEqualToAnchor:stack.widthAnchor],[scroll.widthAnchor constraintEqualToAnchor:stack.widthAnchor],[scroll.heightAnchor constraintGreaterThanOrEqualToConstant:150]]];
    [scroll setContentHuggingPriority:1 forOrientation:NSLayoutConstraintOrientationVertical]; [scroll setContentCompressionResistancePriority:1 forOrientation:NSLayoutConstraintOrientationVertical];
    NSMenu *menu=[NSMenu new]; NSMenuItem *app=[NSMenuItem new]; app.title=@"Sidebar Organiser"; [menu addItem:app]; app.submenu=[NSMenu new];
    NSMenuItem *about=[app.submenu addItemWithTitle:@"About Sidebar Organiser" action:@selector(about:) keyEquivalent:@""];about.target=self;[app.submenu addItem:[NSMenuItem separatorItem]];
    NSMenuItem *appearance=[app.submenu addItemWithTitle:@"Settings…" action:@selector(settings:) keyEquivalent:@","];appearance.target=self;[app.submenu addItem:[NSMenuItem separatorItem]];
    for(NSArray *entry in @[@[@"Anime",@"themeAnime:",@"anime"],@[@"Sakura Riot",@"themeSakura:",@"sakura"],@[@"Acid Trip",@"themePsychedelic:",@"psychedelic"],@[@"Vaporwave",@"themeVaporwave:",@"vaporwave"],@[@"Candy Blast",@"themeCandy:",@"candy"],@[@"Neon",@"themeNeon:",@"neon"],@[@"Sunset",@"themeSunset:",@"sunset"],@[@"Ocean",@"themeOcean:",@"ocean"],@[@"Mint",@"themeMint:",@"mint"],@[@"Mono",@"themeMono:",@"mono"],@[@"Finder",@"themeFinder:",@"finder"]]){NSMenuItem *item=[app.submenu addItemWithTitle:entry[0] action:NSSelectorFromString(entry[1]) keyEquivalent:@""];item.target=self;item.representedObject=entry[2];}
    for(NSArray *entry in @[@[@"Tron Grid",@"themeTron:",@"tron"],@[@"Midnight",@"themeMidnight:",@"midnight"]]){NSMenuItem *item=[app.submenu addItemWithTitle:entry[0] action:NSSelectorFromString(entry[1]) keyEquivalent:@""];item.target=self;item.representedObject=entry[2];}
    for(NSString *removed in @[@"Sakura Riot",@"Vaporwave",@"Candy Blast",@"Sunset"]){NSMenuItem *item=[app.submenu itemWithTitle:removed];if(item)[app.submenu removeItem:item];}
    NSMenuItem *oldFinder=[app.submenu itemWithTitle:@"Finder"];if(oldFinder)[app.submenu removeItem:oldFinder];NSMenuItem *finderItem=[[NSMenuItem alloc] initWithTitle:@"Finder" action:@selector(themeFinder:) keyEquivalent:@""];finderItem.target=self;finderItem.representedObject=@"finder";[app.submenu insertItem:finderItem atIndex:4];
    [app.submenu addItem:[NSMenuItem separatorItem]];[app.submenu addItemWithTitle:@"Quit Sidebar Manager" action:@selector(terminate:) keyEquivalent:@"q"];
    NSMenuItem *edit=[NSMenuItem new]; [menu addItem:edit]; edit.submenu=[[NSMenu alloc] initWithTitle:@"Edit"];
    for (NSArray *entry in @[@[@"Cut",@"cut:",@"x"],@[@"Copy",@"copy:",@"c"],@[@"Paste",@"paste:",@"v"],@[@"Select All",@"selectAll:",@"a"]]) [edit.submenu addItemWithTitle:entry[0] action:NSSelectorFromString(entry[1]) keyEquivalent:entry[2]];
    NSApp.mainMenu=menu;
    [self applyTheme]; [self updateThemeMenuChecks]; [self refresh:nil]; [self.window center]; [self.window makeKeyAndOrderFront:nil]; [NSApp activateIgnoringOtherApps:YES];
    if (!self.storageValid) [self message:@"Hidden shortcuts couldn’t be read" detail:@"Your saved file was left untouched. Sidebar edits are disabled until it can be recovered."];
}
- (BOOL)applicationShouldTerminateAfterLastWindowClosed:(NSApplication *)sender { return YES; }
- (void)applicationDidBecomeActive:(NSNotification *)note { if(self.table && self.list && LSSharedFileListGetSeedValue(self.list)!=self.snapshotSeed)[self refresh:nil]; }
- (void)applicationWillTerminate:(NSNotification *)note { if (self.list) LSSharedFileListRemoveObserver(self.list,CFRunLoopGetMain(),kCFRunLoopCommonModes,Changed,(__bridge void *)self); }
- (BOOL)saveHidden {
    if (!self.storageValid) return NO;
    NSError *error=nil; NSFileManager *fm=NSFileManager.defaultManager;
    if (![fm createDirectoryAtURL:[self support] withIntermediateDirectories:YES attributes:nil error:&error]) { [self message:@"Couldn’t save shortcut visibility" detail:error.localizedDescription]; return NO; }
    NSData *data=[NSPropertyListSerialization dataWithPropertyList:self.hidden format:NSPropertyListBinaryFormat_v1_0 options:0 error:&error];
    if (!data || ![data writeToURL:[self hiddenFile] options:NSDataWritingAtomic error:&error]) { [self message:@"Couldn’t save shortcut visibility" detail:error.localizedDescription]; return NO; } return YES;
}
- (void)refresh:(id)sender {
    NSMutableSet *selected=[NSMutableSet new];
    [self.table.selectedRowIndexes enumerateIndexesUsingBlock:^(NSUInteger i,BOOL *stop){ if(i<self.rows.count) [selected addObject:self.rows[i][@"key"]]; }];
    UInt32 seed=0;NSArray *snapshot=self.list ? CFBridgingRelease(LSSharedFileListCopySnapshot(self.list,&seed)) : nil;
    if (!snapshot) { self.status.stringValue=@"Finder shortcuts are unavailable. No changes made."; return; }
    self.snapshotSeed=seed;self.items=snapshot; NSMutableArray *rows=[NSMutableArray new]; NSMutableSet *visibleURLs=[NSMutableSet new];
    for (id item in snapshot) {
        NSURL *url=Location(item); if (url) [visibleURLs addObject:url.absoluteString];
        [rows addObject:@{@"key":[NSString stringWithFormat:@"visible:%u",LSSharedFileListItemGetID(Item(item))],@"name":Name(item),@"url":url ?: NSNull.null,@"native":item}];
    }
    // A shortcut re-added in Finder is visible again; discard its parked duplicate.
    NSMutableArray *clean=[NSMutableArray new];
    for (NSDictionary *record in self.hidden) if (![visibleURLs containsObject:record[@"url"]]) [clean addObject:record];
    if (clean.count!=self.hidden.count) { NSMutableArray *previous=self.hidden; self.hidden=clean; if (![self saveHidden]) self.hidden=previous; }
    NSArray *parked=[self.hidden sortedArrayUsingComparator:^NSComparisonResult(NSDictionary *a,NSDictionary *b){return [a[@"slot"] compare:b[@"slot"]];}];
    for (NSDictionary *record in parked) {
        if ([visibleURLs containsObject:record[@"url"]]) continue;
        NSURL *url=[NSURL URLWithString:record[@"url"]];
        [rows insertObject:@{@"key":record[@"id"],@"name":record[@"name"],@"url":url ?: NSNull.null,@"hidden":record} atIndex:MIN([record[@"slot"] unsignedIntegerValue],rows.count)];
    }
    self.rows=rows; [self.table reloadData]; NSMutableIndexSet *indexes=[NSMutableIndexSet new];
    for(NSUInteger i=0;i<rows.count;i++) if([selected containsObject:rows[i][@"key"]]) [indexes addIndex:i];
    [self.table selectRowIndexes:indexes byExtendingSelection:NO]; [self updateStatus];
}
- (void)updateStatus { self.status.stringValue=[NSString stringWithFormat:@"%lu in Finder · %lu hidden · %lu selected",(unsigned long)self.items.count,(unsigned long)(self.rows.count-self.items.count),(unsigned long)self.table.selectedRowIndexes.count]; }
- (void)tableViewSelectionDidChange:(NSNotification *)note { [self updateStatus]; }
- (NSInteger)numberOfRowsInTableView:(NSTableView *)view { return self.rows.count; }
- (NSView *)tableView:(NSTableView *)view viewForTableColumn:(NSTableColumn *)column row:(NSInteger)index {
    NSDictionary *row=self.rows[index];
    if ([column.identifier isEqual:@"show"]) {
        NSButton *tick=[NSButton checkboxWithTitle:@"" target:self action:@selector(toggle:)]; tick.state=row[@"hidden"] ? NSControlStateValueOff : NSControlStateValueOn; tick.identifier=row[@"key"];
        tick.toolTip=row[@"hidden"] ? @"Show this shortcut in Finder" : @"Hide this shortcut from Finder";
        [tick setAccessibilityLabel:[NSString stringWithFormat:@"Show %@ in Finder",row[@"name"]]];
        NSView *container=[NSView new];tick.translatesAutoresizingMaskIntoConstraints=NO;[container addSubview:tick];
        [NSLayoutConstraint activateConstraints:@[[tick.centerXAnchor constraintEqualToAnchor:container.centerXAnchor],[tick.centerYAnchor constraintEqualToAnchor:container.centerYAnchor]]];return container;
    }
    if ([column.identifier isEqual:@"location"]) {
        NSButton *info=[NSButton buttonWithImage:[NSImage imageWithSystemSymbolName:@"info.circle" accessibilityDescription:@"Show location"] target:self action:@selector(details:)]; info.bordered=NO; info.identifier=row[@"key"]; info.toolTip=@"Show location and reveal in Finder"; [info setAccessibilityLabel:[NSString stringWithFormat:@"Location of %@",row[@"name"]]]; return info;
    }
    if([column.identifier isEqual:@"icon"]){
        NSTableCellView *cell=[NSTableCellView new];NSImageView *icon=[NSImageView new];NSURL *url=[row[@"url"] isKindOfClass:NSURL.class]?row[@"url"]:nil;NSDictionary *custom=url?self.iconRecords[url.absoluteString]:nil;
        NSImage *image=SOShortcutImage(url,custom,row[@"name"]);CGFloat size=26*MIN(1.4,MAX(.5,custom[@"scale"]?[custom[@"scale"] doubleValue]/100:1));
        if(image.isTemplate){NSImage *configured=[image imageWithSymbolConfiguration:[NSImageSymbolConfiguration configurationWithPointSize:size weight:NSFontWeightRegular]];if(configured)image=configured;}
        icon.image=image;icon.imageScaling=NSImageScaleProportionallyUpOrDown;icon.translatesAutoresizingMaskIntoConstraints=NO;cell.imageView=icon;[cell addSubview:icon];cell.toolTip=custom?([custom[@"kind"] isEqual:@"symbol"]?custom[@"symbol"]:custom[@"filename"] ?: @"Custom icon"):@"Default icon";
        [NSLayoutConstraint activateConstraints:@[[icon.centerXAnchor constraintEqualToAnchor:cell.centerXAnchor],[icon.centerYAnchor constraintEqualToAnchor:cell.centerYAnchor],[icon.widthAnchor constraintEqualToConstant:size],[icon.heightAnchor constraintEqualToConstant:size]]];return cell;
    }
    NSTableCellView *cell=[NSTableCellView new];NSTextField *field=[NSTextField labelWithString:row[@"name"]];field.font=[self fontForSize:13];field.lineBreakMode=NSLineBreakByTruncatingMiddle;field.textColor=row[@"hidden"]?NSColor.secondaryLabelColor:NSColor.labelColor;field.translatesAutoresizingMaskIntoConstraints=NO;cell.textField=field;[cell addSubview:field];[NSLayoutConstraint activateConstraints:@[[field.leadingAnchor constraintEqualToAnchor:cell.leadingAnchor constant:3],[field.trailingAnchor constraintEqualToAnchor:cell.trailingAnchor constant:-3],[field.centerYAnchor constraintEqualToAnchor:cell.centerYAnchor]]];return cell;
}
- (NSDictionary *)rowForControl:(NSControl *)control { for(NSDictionary *row in self.rows) if([row[@"key"] isEqual:control.identifier]) return row; return nil; }
- (NSArray *)selection {
    NSMutableArray *selected=[NSMutableArray new]; [self.table.selectedRowIndexes enumerateIndexesUsingBlock:^(NSUInteger i,BOOL *stop){if(i<self.rows.count) [selected addObject:self.rows[i]];}]; return selected;
}
- (BOOL)current {
    if (!self.storageValid || !self.list) { [self message:@"Sidebar edits are unavailable" detail:@"The saved shortcut list could not be loaded. No changes were made."]; return NO; }
    NSArray *now=CFBridgingRelease(LSSharedFileListCopySnapshot(self.list,NULL)); BOOL same=now && now.count==self.items.count;
    if (same) for(NSUInteger i=0;i<now.count;i++) if(LSSharedFileListItemGetID(Item(now[i]))!=LSSharedFileListItemGetID(Item(self.items[i]))) {same=NO;break;}
    if(!same){[self refresh:nil];[self message:@"Finder’s list changed" detail:@"The list has been refreshed. Select the shortcuts again."];} return same;
}
- (BOOL)backup {
    NSError *error=nil; NSURL *dir=[[[self support] URLByAppendingPathComponent:@"Backups"] URLByAppendingPathComponent:NSUUID.UUID.UUIDString];
    if(![NSFileManager.defaultManager createDirectoryAtURL:dir withIntermediateDirectories:YES attributes:nil error:&error]){[self message:@"Couldn’t back up the sidebar" detail:error.localizedDescription];return NO;}
    NSMutableArray *records=[NSMutableArray new];
    for(id item in self.items){NSURL *url=Location(item);NSMutableDictionary *r=[@{@"name":Name(item),@"url":url.absoluteString ?: @"",@"id":@(LSSharedFileListItemGetID(Item(item)))} mutableCopy];id prop=CFBridgingRelease(LSSharedFileListItemCopyProperty(Item(item),(__bridge CFStringRef)SOOverrideKey));if([prop isKindOfClass:NSString.class])r[@"iconOverride"]=prop;[records addObject:r];}
    NSDictionary *state=@{@"date":NSDate.date,@"items":records,@"hidden":self.hidden,@"icons":self.iconRecords ?: @{} };
    NSData *data=[NSPropertyListSerialization dataWithPropertyList:state format:NSPropertyListXMLFormat_v1_0 options:0 error:&error];
    if(!data || ![data writeToURL:[dir URLByAppendingPathComponent:@"Snapshot.plist"] options:NSDataWritingAtomic error:&error]){[self message:@"Couldn’t back up the sidebar" detail:error.localizedDescription];return NO;}return YES;
}
- (NSMutableDictionary *)record:(NSDictionary *)row {
    NSUInteger slot=[self.rows indexOfObjectIdenticalTo:row];
    NSMutableDictionary *record=[@{@"id":NSUUID.UUID.UUIDString,@"name":row[@"name"],@"url":[row[@"url"] absoluteString],@"slot":@(slot==NSNotFound ? self.rows.count : slot)} mutableCopy];
    if(row[@"native"]){id prop=CFBridgingRelease(LSSharedFileListItemCopyProperty(Item(row[@"native"]),(__bridge CFStringRef)SOOverrideKey));if([prop isKindOfClass:NSString.class])record[@"iconOverride"]=prop;}
    NSURL *url=row[@"url"]; if(url.isFileURL){NSData *bookmark=[url bookmarkDataWithOptions:NSURLBookmarkCreationMinimalBookmark includingResourceValuesForKeys:nil relativeToURL:nil error:nil];if(bookmark)record[@"bookmark"]=bookmark;}
    return record;
}
- (BOOL)containsID:(UInt32)identifier {
    NSArray *snapshot=CFBridgingRelease(LSSharedFileListCopySnapshot(self.list,NULL));
    for(id item in snapshot)if(LSSharedFileListItemGetID(Item(item))==identifier)return YES;return NO;
}
- (LSSharedFileListItemRef)preceding:(NSDictionary *)row {
    NSUInteger index=[self.rows indexOfObjectIdenticalTo:row]; if(index==NSNotFound)return kLSSharedFileListItemLast;
    while(index>0){index--;if(self.rows[index][@"native"])return Item(self.rows[index][@"native"]);}return kLSSharedFileListItemBeforeFirst;
}
- (void)toggle:(NSButton *)button {
    NSDictionary *row=[self rowForControl:button];if(!row)return;
    if(row[@"url"]==NSNull.null){[self message:@"This location is offline" detail:@"Reconnect it first so the shortcut can be saved and shown again later."];[self refresh:nil];return;}
    if(![self current] || ![self backup]){[self refresh:nil];return;}
    if(row[@"hidden"]){
        NSDictionary *record=row[@"hidden"]; NSURL *url=row[@"url"]; NSData *bookmark=record[@"bookmark"];
        if(bookmark){BOOL stale=NO;NSURL *resolved=[NSURL URLByResolvingBookmarkData:bookmark options:NSURLBookmarkResolutionWithoutUI|NSURLBookmarkResolutionWithoutMounting relativeToURL:nil bookmarkDataIsStale:&stale error:nil];if(resolved)url=resolved;}
        LSSharedFileListItemRef inserted=LSSharedFileListInsertItemURL(self.list,[self preceding:row],(__bridge CFStringRef)record[@"name"],NULL,(__bridge CFURLRef)url,(__bridge CFDictionaryRef)(record[@"iconOverride"]?@{SOOverrideKey:record[@"iconOverride"]}:nil),NULL);
        if(inserted){CFRelease(inserted);NSMutableArray *previous=[self.hidden mutableCopy];[self.hidden removeObject:record];if(![self saveHidden])self.hidden=previous;}
        else [self message:@"Couldn’t show this shortcut" detail:@"Check that its location is available. It is still saved in the manager."];
    }else{
        NSDictionary *record=[self record:row];[self.hidden addObject:record];
        if(![self saveHidden]){[self.hidden removeObject:record];[self refresh:nil];return;}
        id native=row[@"native"];UInt32 identifier=LSSharedFileListItemGetID(Item(native));
        OSStatus result=LSSharedFileListItemRemove(self.list,Item(native));
        if(result!=noErr || [self containsID:identifier]){[self.hidden removeObject:record];[self saveHidden];[self message:@"Finder couldn’t hide this shortcut" detail:@"The list has been refreshed. Its original file or folder is unchanged."];}
    }
    [self refresh:nil];
}
- (void)editIcon:(id)sender {
    NSArray *selected=[self selection];if(selected.count!=1){[self message:@"Select one shortcut" detail:@"Choose a single shortcut, then Edit Icon…"];return;}
    NSDictionary *row=selected.firstObject;NSURL *url=row[@"url"];if(![url isKindOfClass:NSURL.class]){[self message:@"Location unavailable" detail:@"Reconnect this location first."];return;}
    NSString *key=url.absoluteString;NSDictionary *old=self.iconRecords[key];NSDictionary *edited=SOEditIcon(row[@"name"],old,row[@"native"]!=nil);if(!edited)return;
    BOOL native=[edited[@"nativeRequested"] boolValue];BOOL hadNative=[old[@"code"] isKindOfClass:NSString.class];
    if((native||hadNative)&&!row[@"native"]){[self message:@"Show the shortcut first" detail:@"Tick Show / Hide before applying or removing a Finder icon."];return;}
    if(![self current]||![self backup])return;
    NSError *error=nil;NSMutableDictionary *record=[edited mutableCopy];[record removeObjectForKey:@"nativeRequested"];
    id prior=nil;LSSharedFileListItemRef item=row[@"native"]?Item(row[@"native"]):NULL;
    if(item)prior=CFBridgingRelease(LSSharedFileListItemCopyProperty(item,(__bridge CFStringRef)SOOverrideKey));
    BOOL owns=hadNative && [prior isEqual:old[@"code"]];
    if(native && prior && !owns){[self message:@"Existing Finder icon" detail:@"This shortcut has an icon assigned by another tool or macOS. Restore its default in that tool first; Sidebar Organiser will not overwrite it."];return;}
    if(native){NSDictionary *registered=SORegisterIcon([self support],record,&error);if(!registered){[self message:@"Finder icon wasn’t applied" detail:error.localizedDescription ?: @"The icon could not be registered."];return;}record=[registered mutableCopy];if(![self current])return;id fresh=CFBridgingRelease(LSSharedFileListItemCopyProperty(item,(__bridge CFStringRef)SOOverrideKey));if(fresh!=prior && ![fresh isEqual:prior]){[self refresh:nil];[self message:@"Finder icon changed" detail:@"No change applied. Select the shortcut and try again."];return;}}
    NSMutableDictionary *next=[self.iconRecords mutableCopy];if([record[@"kind"] isEqual:@"default"]) [next removeObjectForKey:key];else next[key]=record;
    if(!SOSaveIcons([self support],next,&error)){[self message:@"Icon settings weren’t saved" detail:error.localizedDescription];return;}
    BOOL ok=YES;
    if(native){OSStatus result=LSSharedFileListItemSetProperty(item,(__bridge CFStringRef)SOOverrideKey,(__bridge CFTypeRef)record[@"code"]);ok=result==noErr;}
    else if(owns){
        // NULL to ItemSetProperty is unsafe; clear the property with the in-place URL upsert.
        LSSharedFileListItemRef changed=LSSharedFileListInsertItemURL(self.list,[self preceding:row],(__bridge CFStringRef)row[@"name"],NULL,(__bridge CFURLRef)url,NULL,(__bridge CFArrayRef)@[SOOverrideKey]);
        ok=changed && LSSharedFileListItemGetID(changed)==LSSharedFileListItemGetID(item);if(changed)CFRelease(changed);
    }
    if(native||owns){NSArray *now=CFBridgingRelease(LSSharedFileListCopySnapshot(self.list,NULL));BOOL same=now.count==self.items.count;id confirmed=nil;for(NSUInteger i=0;same&&i<now.count;i++){same=LSSharedFileListItemGetID(Item(now[i]))==LSSharedFileListItemGetID(Item(self.items[i]));if(LSSharedFileListItemGetID(Item(now[i]))==LSSharedFileListItemGetID(item))confirmed=CFBridgingRelease(LSSharedFileListItemCopyProperty(Item(now[i]),(__bridge CFStringRef)SOOverrideKey));}ok=ok&&same&&(native?[confirmed isEqual:record[@"code"]]:confirmed==nil);}
    if(!ok){SOSaveIcons([self support],self.iconRecords,nil);[self refresh:nil];[self message:@"Finder couldn’t confirm the icon change" detail:@"The manager retained your previous icon settings. Inspect Finder before retrying; a backup was made. Original files were not modified."];return;}
    self.iconRecords=next;[self refresh:nil];self.status.stringValue=native?@"Finder override saved. Use More → Relaunch Finder if needed.":@"Icon saved in Sidebar Organiser only.";
    if(native||owns){NSAlert *notice=[NSAlert new];notice.messageText=@"Finder icon setting updated";notice.informativeText=@"The sidebar setting was verified, but Finder may still display its cached icon. Relaunch Finder when no file transfers or other Finder operations are running.";[notice addButtonWithTitle:@"Later"];[notice addButtonWithTitle:@"Relaunch Finder…"];if([notice runModal]==NSAlertSecondButtonReturn)[self relaunchFinder:nil];}
}
- (void)relaunchFinder:(id)sender {
    NSAlert *a=[NSAlert new];a.messageText=@"Relaunch Finder?";a.informativeText=@"Finish all file copies, moves and renames first. Relaunching Finder may interrupt them and close windows. Sidebar Organiser will not relaunch Finder automatically.";[a addButtonWithTitle:@"Cancel"];[a addButtonWithTitle:@"Relaunch Finder"];if([a runModal]!=NSAlertSecondButtonReturn)return;
    NSTask *task=[NSTask new];task.executableURL=[NSURL fileURLWithPath:@"/usr/bin/killall"];task.arguments=@[@"Finder"];NSError *error=nil;if(![task launchAndReturnError:&error]){[self message:@"Finder couldn’t relaunch" detail:error.localizedDescription];return;}[task waitUntilExit];if(task.terminationStatus!=0){[self message:@"Finder couldn’t relaunch" detail:@"Use Force Quit → Finder → Relaunch when Finder is idle."];return;}self.status.stringValue=@"Finder relaunch requested. Check the actual Finder sidebar.";
}
- (void)details:(NSButton *)button {
    NSDictionary *row=[self rowForControl:button];if(!row)return;[self.popover close];self.detailRow=row;
    NSViewController *controller=[NSViewController new];NSView *view=[[NSView alloc] initWithFrame:NSMakeRect(0,0,420,180)];controller.view=view;
    NSTextField *title=[NSTextField labelWithString:row[@"name"]];title.font=[NSFont systemFontOfSize:14 weight:NSFontWeightSemibold];title.lineBreakMode=NSLineBreakByTruncatingMiddle;
    NSURL *url=row[@"url"]==NSNull.null ? nil : row[@"url"];
    NSString *unavailableDetail=row[@"native"]?[NSString stringWithFormat:@"Destination unavailable (Finder item ID %u). Reconnect its drive/server if needed. To discard this shortcut, select it and click Remove; Undo cannot restore an unknown destination.",LSSharedFileListItemGetID(Item(row[@"native"]))]:@"Location unavailable. Reconnect its server or drive.";
    NSTextField *path=[NSTextField wrappingLabelWithString:url ? (url.isFileURL ? url.path : url.absoluteString) : unavailableDetail];path.selectable=YES;path.font=[NSFont systemFontOfSize:12];
    NSRect bounds=[path.stringValue boundingRectWithSize:NSMakeSize(388,1000) options:NSStringDrawingUsesLineFragmentOrigin attributes:@{NSFontAttributeName:path.font}];
    view.frame=NSMakeRect(0,0,420,MAX(180,ceil(bounds.size.height)+110));
    NSButton *reveal=[self button:@"Reveal in Finder" action:@selector(revealDetail:)];reveal.enabled=url!=nil;
    NSButton *open=[self button:@"Open" action:@selector(openDetail:)];open.enabled=url!=nil;
    NSStackView *buttons=[NSStackView stackViewWithViews:@[reveal,open]];buttons.spacing=8;
    NSStackView *stack=[NSStackView stackViewWithViews:@[title,path,buttons]];stack.orientation=NSUserInterfaceLayoutOrientationVertical;stack.alignment=NSLayoutAttributeLeading;stack.spacing=12;stack.translatesAutoresizingMaskIntoConstraints=NO;[view addSubview:stack];
    [NSLayoutConstraint activateConstraints:@[[stack.leadingAnchor constraintEqualToAnchor:view.leadingAnchor constant:16],[stack.trailingAnchor constraintEqualToAnchor:view.trailingAnchor constant:-16],[stack.topAnchor constraintEqualToAnchor:view.topAnchor constant:16],[stack.bottomAnchor constraintLessThanOrEqualToAnchor:view.bottomAnchor constant:-16],[path.widthAnchor constraintEqualToAnchor:stack.widthAnchor],[title.widthAnchor constraintEqualToAnchor:stack.widthAnchor]]];
    self.popover=[NSPopover new];self.popover.contentViewController=controller;self.popover.behavior=NSPopoverBehaviorTransient;[self.popover showRelativeToRect:button.bounds ofView:button preferredEdge:NSRectEdgeMinX];
}
- (void)revealDetail:(id)sender { id raw=self.detailRow[@"url"];[self.popover close];if(!raw || raw==NSNull.null)return;NSURL *url=raw;if(url.isFileURL)[NSWorkspace.sharedWorkspace activateFileViewerSelectingURLs:@[url]];else[NSWorkspace.sharedWorkspace openURL:url]; }
- (void)openDetail:(id)sender { NSDictionary *row=self.detailRow;[self.popover close];[self openRow:row]; }
- (void)openRow:(NSDictionary *)row { id raw=row[@"url"];if(!raw || raw==NSNull.null){[self message:@"Location unavailable" detail:@"Reconnect its server or drive in Finder first."];return;}NSURL *url=raw;[NSWorkspace.sharedWorkspace openURL:url]; }
- (void)open:(id)sender { NSArray *selected=[self selection];if(selected.count==1)[self openRow:selected.firstObject]; }
- (NSString *)ask:(NSString *)title detail:(NSString *)detail initial:(NSString *)value {
    NSAlert *a=[NSAlert new];a.messageText=title;a.informativeText=detail;[a addButtonWithTitle:@"Save"];[a addButtonWithTitle:@"Cancel"];NSTextField *field=[[NSTextField alloc] initWithFrame:NSMakeRect(0,0,380,26)];field.stringValue=value ?: @"";a.accessoryView=field;a.window.initialFirstResponder=field;return [a runModal]==NSAlertFirstButtonReturn ? [field.stringValue stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet] : nil;
}
- (void)addURLs:(NSArray<NSURL *> *)urls atDisplayRow:(NSUInteger)displayRow {
    if(!urls.count || ![self current] || ![self backup])return;NSUInteger failures=0;
    LSSharedFileListItemRef after=kLSSharedFileListItemLast;
    if(displayRow!=NSNotFound){
        after=kLSSharedFileListItemBeforeFirst;
        NSUInteger limit=MIN(displayRow,self.rows.count);
        for(NSUInteger i=0;i<limit;i++) if(self.rows[i][@"native"]) after=Item(self.rows[i][@"native"]);
    }
    NSUInteger insertedCount=0;for(NSURL *url in urls){BOOL duplicate=NO;for(id item in self.items)if([Location(item) isEqual:url]){duplicate=YES;break;}if(duplicate)continue;
        LSSharedFileListItemRef inserted=LSSharedFileListInsertItemURL(self.list,after,NULL,NULL,(__bridge CFURLRef)url,NULL,NULL);if(inserted){after=inserted;CFRelease(inserted);insertedCount++;}else failures++;}
    if(insertedCount)[self showAdditionBurstAtDisplayRow:(displayRow==NSNotFound ? self.rows.count : displayRow)];[self refresh:nil];if(failures)[self message:@"Some shortcuts couldn’t be added" detail:@"Check that their locations are available."];
}
- (void)addURLs:(NSArray<NSURL *> *)urls { [self addURLs:urls atDisplayRow:NSNotFound]; }
- (void)add:(id)sender { NSOpenPanel *panel=[NSOpenPanel openPanel];panel.canChooseFiles=YES;panel.canChooseDirectories=YES;panel.allowsMultipleSelection=YES;panel.prompt=@"Add Shortcuts";if([panel runModal]==NSModalResponseOK)[self addURLs:panel.URLs]; }
- (void)addApplication:(id)sender {
    NSOpenPanel *panel=[NSOpenPanel openPanel];
    panel.title=@"Add Applications";
    panel.directoryURL=[NSURL fileURLWithPath:@"/Applications" isDirectory:YES];
    panel.canChooseFiles=YES;
    panel.canChooseDirectories=NO;
    panel.treatsFilePackagesAsDirectories=NO;
    panel.allowsMultipleSelection=YES;
    panel.allowedFileTypes=@[@"app"];
    panel.prompt=@"Add Applications";
    if([panel runModal]!=NSModalResponseOK)return;
    NSMutableArray<NSURL *> *apps=[NSMutableArray array];
    for(NSURL *url in panel.URLs){
        if(url.isFileURL && [url.pathExtension.lowercaseString isEqualToString:@"app"] && [NSWorkspace.sharedWorkspace isFilePackageAtPath:url.path]) [apps addObject:url];
    }
    if(apps.count!=panel.URLs.count){[self message:@"Choose applications" detail:@"Select one or more .app application bundles. No shortcuts were added."];return;}
    [self addURLs:apps];
}
- (void)server:(id)sender { NSString *text=[self ask:@"Add a server" detail:@"Enter a server address, such as smb://server/share, without a username or password." initial:@"smb://"];if(!text.length)return;NSURL *url=[NSURL URLWithString:text];if(!url.host.length || url.user || url.password || ![@[@"smb",@"afp",@"nfs"] containsObject:url.scheme.lowercaseString]){[self message:@"Use a server address" detail:@"For example: smb://server/share"];return;}[self addURLs:@[url]]; }
- (void)remove:(id)sender {
    NSArray *selected=[self selection];if(!selected.count){[self message:@"Select shortcuts to remove" detail:@"Use Command-click or Shift-click to select several."];return;}
    NSUInteger unresolved=0;
    for(NSDictionary *row in selected)if(row[@"url"]==NSNull.null && row[@"native"])unresolved++;
    if(unresolved){
        NSAlert *alert=[NSAlert new];alert.alertStyle=NSAlertStyleWarning;alert.messageText=@"Remove unavailable shortcuts?";
        alert.informativeText=[NSString stringWithFormat:@"%lu selected Finder shortcut(s) have no resolvable destination. This can happen when a drive or server is offline, or when a shortcut is broken. A metadata backup will be saved, but these unavailable entries cannot be restored with Undo. Removing them does not delete files or folders. Reconnect the location first if you want to preserve the shortcut.",(unsigned long)unresolved];
        [alert addButtonWithTitle:@"Cancel"];[alert addButtonWithTitle:@"Remove Shortcuts"];
        if([alert runModal]!=NSAlertSecondButtonReturn)return;
    }
    if(![self current] || ![self backup])return;
    [self showRemovalBurstForRows:selected];
    NSMutableArray *removed=[NSMutableArray new];NSMutableArray *previous=[self.hidden mutableCopy];NSUInteger failures=0,unavailableRemoved=0;NSMutableArray<NSString *> *diagnostics=[NSMutableArray new];
    for(NSDictionary *row in selected){
        if(row[@"hidden"]){[self.hidden removeObject:row[@"hidden"]];[removed addObject:@{@"parked":row[@"hidden"]}];continue;}
        if(!row[@"native"]){failures++;continue;}
        UInt32 identifier=LSSharedFileListItemGetID(Item(row[@"native"]));
        BOOL unavailable=(row[@"url"]==NSNull.null);
        NSUInteger index=[self.items indexOfObjectIdenticalTo:row[@"native"]];
        NSMutableDictionary *record=nil;
        if(!unavailable){record=[self record:row];record[@"beforeID"]=index>0 && index!=NSNotFound ? @(LSSharedFileListItemGetID(Item(self.items[index-1]))) : @0;record[@"oldID"]=@(identifier);}
        OSStatus result=LSSharedFileListItemRemove(self.list,Item(row[@"native"]));
        NSArray *now=CFBridgingRelease(LSSharedFileListCopySnapshot(self.list,NULL));BOOL gone=now!=nil;
        for(id item in now)if(LSSharedFileListItemGetID(Item(item))==identifier){gone=NO;break;}
        if(result==noErr && gone){if(unavailable)unavailableRemoved++;else [removed addObject:record];}
        else {failures++;[diagnostics addObject:[NSString stringWithFormat:@"Item %u: Finder status %d (%@)",identifier,(int)result,now?(@"check current Finder list"):@"snapshot unavailable"]];}
    }
    if(![self saveHidden]){self.hidden=previous;[removed filterUsingPredicate:[NSPredicate predicateWithBlock:^BOOL(NSDictionary *r,NSDictionary *bindings){return r[@"parked"]==nil;}]];}
    if(removed.count){[self.undoStack addObject:[removed copy]];while(self.undoStack.count>10)[self.undoStack removeObjectAtIndex:0];}
    [self refresh:nil];self.status.stringValue=[NSString stringWithFormat:@"Removed %lu shortcuts (%lu unavailable; no Undo). Original files unchanged.",(unsigned long)(removed.count+unavailableRemoved),(unsigned long)unavailableRemoved];
    if(failures)[self message:@"Some shortcuts weren’t confirmed removed" detail:[NSString stringWithFormat:@"The current Finder list is shown. Undo is available only for successful removals with known destinations.\n%@",[diagnostics componentsJoinedByString:@"\n"]]];
}
- (void)undo:(id)sender {
    NSArray *batch=self.undoStack.lastObject;if(!batch.count){[self message:@"Nothing to undo" detail:@"Undo Remove keeps up to 10 recent removal batches until you quit."];return;}[self.undoStack removeLastObject];
    [self refresh:nil];if(![self current] || ![self backup])return;NSMutableArray *failed=[NSMutableArray new];NSMutableDictionary *restored=[NSMutableDictionary new];NSMutableArray *previous=[self.hidden mutableCopy];NSMutableArray *parked=[NSMutableArray new];
    for(NSDictionary *record in batch){if(record[@"parked"]){[self.hidden addObject:record[@"parked"]];[parked addObject:record];continue;}
        NSArray *now=CFBridgingRelease(LSSharedFileListCopySnapshot(self.list,NULL));LSSharedFileListItemRef after=kLSSharedFileListItemBeforeFirst;
        for(id item in now)if(LSSharedFileListItemGetID(Item(item))==[record[@"beforeID"] unsignedIntValue]){after=Item(item);break;}
        if(restored[record[@"beforeID"]])after=Item(restored[record[@"beforeID"]]);NSURL *url=[NSURL URLWithString:record[@"url"]];
        LSSharedFileListItemRef inserted=LSSharedFileListInsertItemURL(self.list,after,(__bridge CFStringRef)record[@"name"],NULL,(__bridge CFURLRef)url,(__bridge CFDictionaryRef)(record[@"iconOverride"]?@{SOOverrideKey:record[@"iconOverride"]}:nil),NULL);if(inserted)restored[record[@"oldID"]]=CFBridgingRelease(inserted);else[failed addObject:record];
    }
    if(![self saveHidden]){self.hidden=previous;[failed addObjectsFromArray:parked];}if(failed.count){[self.undoStack addObject:[failed copy]];while(self.undoStack.count>10)[self.undoStack removeObjectAtIndex:0];}[self refresh:nil];if(failed.count)[self message:@"Some shortcuts couldn’t be restored" detail:@"Check their locations and try Undo Remove again."];
}
- (void)move:(BOOL)up {
    NSArray *selected=[self selection];if(selected.count!=1){[self message:@"Select one shortcut to move" detail:@"Use Move Up or Move Down with one visible shortcut at a time."];return;}NSDictionary *row=selected.firstObject;if(row[@"hidden"]){[self message:@"Show this shortcut first" detail:@"Tick it before changing its order in Finder."];return;}
    NSUInteger index=[self.items indexOfObjectIdenticalTo:row[@"native"]];if(index==NSNotFound || (up && index==0) || (!up && index+1>=self.items.count))return;
    if(![self current] || ![self backup])return;LSSharedFileListItemRef after=up ? (index>1 ? Item(self.items[index-2]) : kLSSharedFileListItemBeforeFirst) : Item(self.items[index+1]);UInt32 identifier=LSSharedFileListItemGetID(Item(row[@"native"]));OSStatus result=LSSharedFileListItemMove(self.list,Item(row[@"native"]),after);[self refresh:nil];NSUInteger destination=up ? index-1 : index+1;
    if(result!=noErr || destination>=self.items.count || LSSharedFileListItemGetID(Item(self.items[destination]))!=identifier)[self message:@"Finder couldn’t confirm the move" detail:@"The list has been refreshed."];else self.status.stringValue=@"Updated the order in Finder.";
}
- (void)up:(id)sender{[self move:YES];}
- (void)down:(id)sender{[self move:NO];}
- (void)rename:(id)sender {
    NSArray *selected=[self selection];if(selected.count!=1)return;NSDictionary *row=selected.firstObject;id raw=row[@"url"];NSURL *url=[raw isKindOfClass:NSURL.class] ? raw : nil;
    if(row[@"hidden"] || !url || !url.isFileURL){[self message:@"This location can’t be renamed" detail:@"Reconnect the location first, and choose a local file or folder."];return;}
    NSString *name=[self ask:@"Rename file in Finder" detail:@"This renames the actual file or folder. Its contents are not changed." initial:url.lastPathComponent];if(!name.length || [name isEqual:url.lastPathComponent])return;
    if([name rangeOfCharacterFromSet:[NSCharacterSet characterSetWithCharactersInString:@"/\n\r"]].location!=NSNotFound){[self message:@"Use a valid Finder name" detail:@"Names can’t contain slashes or line breaks."];return;}
    NSURL *destination=[url.URLByDeletingLastPathComponent URLByAppendingPathComponent:name];if([NSFileManager.defaultManager fileExistsAtPath:destination.path]){[self message:@"That name is already in use" detail:@"Choose a different name in the same folder."];return;}
    if(![self current] || ![self backup])return;NSError *error=nil;
    if(![NSFileManager.defaultManager moveItemAtURL:url toURL:destination error:&error]){[self message:@"Couldn’t rename it" detail:error.localizedDescription];return;}
    NSUInteger index=[self.items indexOfObjectIdenticalTo:row[@"native"]];LSSharedFileListItemRef after=index>0 ? Item(self.items[index-1]) : kLSSharedFileListItemBeforeFirst;
    LSSharedFileListItemRemove(self.list,Item(row[@"native"]));LSSharedFileListItemRef inserted=LSSharedFileListInsertItemURL(self.list,after,(__bridge CFStringRef)name,NULL,(__bridge CFURLRef)destination,NULL,NULL);
    if(!inserted){[NSFileManager.defaultManager moveItemAtURL:destination toURL:url error:nil];[self message:@"The file was renamed but Finder rejected the sidebar update" detail:@"The original name has been restored where possible. Refresh Finder and try again."];}
    if(inserted)CFRelease(inserted);[self refresh:nil];
}
- (void)backups:(id)sender { NSURL *url=[[self support] URLByAppendingPathComponent:@"Backups"];if([NSFileManager.defaultManager fileExistsAtPath:url.path])[NSWorkspace.sharedWorkspace openURL:url];else[self message:@"No backups yet" detail:@"A snapshot is saved before every edit, including visibility changes."]; }
- (NSDictionary *)setupState {
    NSData *groups=[NSData dataWithContentsOfURL:[self groupsFile]];
    NSMutableArray *items=[NSMutableArray new];for(id item in self.items){NSURL *url=Location(item);[items addObject:@{ @"name":Name(item), @"url":url.absoluteString ?: @"" }];}
    return @{@"version":@1, @"theme":self.theme ?: @"anime", @"hidden":self.hidden ?: @[], @"items":items, @"groups":groups ?: [NSData data], @"icons":self.iconRecords ?: @{} };
}
- (void)exportSetup:(id)sender {
    NSSavePanel *panel=[NSSavePanel savePanel];panel.nameFieldStringValue=@"Sidebar Manager Setup.sidebarsetup";panel.allowedFileTypes=@[@"sidebarsetup"];panel.canCreateDirectories=YES;
    if([panel runModal]!=NSModalResponseOK)return;
    NSError *error=nil;NSDictionary *state=[self setupState];NSData *data=[NSPropertyListSerialization dataWithPropertyList:state format:NSPropertyListBinaryFormat_v1_0 options:0 error:&error];
    if(!data || ![data writeToURL:panel.URL options:NSDataWritingAtomic error:&error])[self message:@"Couldn’t export setup" detail:error.localizedDescription ?: @"The setup file could not be written."];else self.status.stringValue=@"Setup exported.";
}
- (void)restoreFinderOrder:(NSArray *)records {
    if(![records isKindOfClass:NSArray.class] || ![self current])return;
    NSMutableDictionary *byURL=[NSMutableDictionary new];for(id item in self.items){NSURL *url=Location(item);if(url)byURL[url.absoluteString]=item;}
    LSSharedFileListItemRef after=kLSSharedFileListItemBeforeFirst;
    for(NSDictionary *record in records){NSString *url=record[@"url"];id item=byURL[url];if(!item)continue;if(LSSharedFileListItemMove(self.list,Item(item),after)==noErr)after=Item(item);}
    [self refresh:nil];
}
- (void)importSetup:(id)sender {
    NSOpenPanel *panel=[NSOpenPanel openPanel];panel.canChooseFiles=YES;panel.canChooseDirectories=NO;panel.allowsMultipleSelection=NO;panel.allowedFileTypes=@[@"sidebarsetup",@"plist"];panel.prompt=@"Restore Setup";
    if([panel runModal]!=NSModalResponseOK)return;
    NSError *error=nil;NSData *data=[NSData dataWithContentsOfURL:panel.URL options:0 error:&error];id raw=data ? [NSPropertyListSerialization propertyListWithData:data options:NSPropertyListMutableContainersAndLeaves format:NULL error:&error] : nil;
    if(![raw isKindOfClass:NSDictionary.class] || ![raw[@"hidden"] isKindOfClass:NSArray.class] || ![raw[@"items"] isKindOfClass:NSArray.class]){[self message:@"That setup file isn’t valid" detail:@"Choose a Sidebar Manager .sidebarsetup file."];return;}
    self.hidden=[raw[@"hidden"] mutableCopy];
    NSMutableSet *hiddenURLs=[NSMutableSet new];for(NSDictionary *record in self.hidden){NSString *url=record[@"url"];if([url isKindOfClass:NSString.class]) [hiddenURLs addObject:url];}
    NSArray *beforeHide=[self.items copy];for(id item in beforeHide){NSURL *url=Location(item);if(url && [hiddenURLs containsObject:url.absoluteString])LSSharedFileListItemRemove(self.list,Item(item));}
    NSMutableSet *visibleURLs=[NSMutableSet new];for(id item in CFBridgingRelease(LSSharedFileListCopySnapshot(self.list,NULL))){NSURL *url=Location(item);if(url)[visibleURLs addObject:url.absoluteString];}
    for(NSDictionary *record in raw[@"items"]){NSString *urlString=record[@"url"];if(![urlString isKindOfClass:NSString.class] || [hiddenURLs containsObject:urlString] || [visibleURLs containsObject:urlString])continue;NSURL *url=[NSURL URLWithString:urlString];if(url)LSSharedFileListInsertItemURL(self.list,kLSSharedFileListItemLast,NULL,NULL,(__bridge CFURLRef)url,NULL,NULL);}
    if(![self saveHidden])return;
    NSData *groups=raw[@"groups"];if([groups isKindOfClass:NSData.class] && groups.length){NSURL *dir=[self support];if(![NSFileManager.defaultManager createDirectoryAtURL:dir withIntermediateDirectories:YES attributes:nil error:&error] || ![groups writeToURL:[self groupsFile] options:NSDataWritingAtomic error:&error]){[self message:@"Couldn’t restore app sections" detail:error.localizedDescription];return;}}
    NSDictionary *incoming=raw[@"icons"];if([incoming isKindOfClass:NSDictionary.class]){NSMutableDictionary *merged=[self.iconRecords mutableCopy];for(id k in incoming){id r=incoming[k];if(![k isKindOfClass:NSString.class]||![r isKindOfClass:NSDictionary.class]||merged[k][@"code"])continue;NSString *kind=r[@"kind"];if(![@[@"symbol",@"svg",@"blank"] containsObject:kind])continue;if([kind isEqual:@"symbol"]&&![r[@"symbol"] isKindOfClass:NSString.class])continue;if([kind isEqual:@"svg"]&&(![r[@"preview"] isKindOfClass:NSData.class]||![r[@"svg"] isKindOfClass:NSData.class]||[r[@"svg"] length]>2*1024*1024||[r[@"preview"] length]>4*1024*1024))continue;NSMutableDictionary *safe=[r mutableCopy];[safe removeObjectForKey:@"code"];if(![safe[@"scale"] isKindOfClass:NSNumber.class])safe[@"scale"]=@100;if(![safe[@"filename"] isKindOfClass:NSString.class])[safe removeObjectForKey:@"filename"];merged[k]=safe;}if(SOSaveIcons([self support],merged,&error))self.iconRecords=merged;else [self message:@"Icon settings weren’t restored" detail:error.localizedDescription];}
    NSString *theme=raw[@"theme"];if([theme isKindOfClass:NSString.class])self.theme=theme;
    [self restoreFinderOrder:raw[@"items"]];[self refresh:nil];[self applyTheme];self.status.stringValue=@"Setup restored. Finder order and manager sections were refreshed; original files and folders were unchanged.";
}
- (void)groups:(id)sender { if(!self.groups){NSMutableArray *records=[NSMutableArray new];for(id item in self.items){NSURL *url=Location(item);[records addObject:@{@"name":Name(item),@"url":url.absoluteString ?: @""}];}self.groups=[[Groups alloc] initWithFinderItems:records];}[self.groups show]; }
- (void)newSection:(id)sender { [self groups:nil]; [self.groups newSection]; }
- (void)divider:(id)sender {
    NSString *label=[self ask:@"Add a separator alias to Finder" detail:@"This creates a real macOS alias in Documents/Sidebar Manager Separators, then adds that alias to Finder’s sidebar. Drag it between your jobs or assets afterwards. Leave the label blank for a plain line." initial:@""];
    if(!label)return;
    if([label rangeOfCharacterFromSet:[NSCharacterSet characterSetWithCharactersInString:@"/:\n\r"]].location!=NSNotFound || label.length>60){[self message:@"Use a shorter label" detail:@"Use up to 60 characters, without slashes, colons or line breaks."];return;}
    NSString *name=label.length ? [NSString stringWithFormat:@"──── %@ ────",label] : @"────────────────";
    NSURL *documents=[NSFileManager.defaultManager URLsForDirectory:NSDocumentDirectory inDomains:NSUserDomainMask].firstObject;
    NSURL *container=[documents URLByAppendingPathComponent:@"Sidebar Manager Separators" isDirectory:YES];
    NSURL *target=[container URLByAppendingPathComponent:@"Separator Target" isDirectory:YES];
    NSError *error=nil;
    if(![NSFileManager.defaultManager createDirectoryAtURL:target withIntermediateDirectories:YES attributes:nil error:&error]){[self message:@"Couldn’t create the separator folder" detail:error.localizedDescription];return;}
    NSURL *alias=[container URLByAppendingPathComponent:name];
    NSData *bookmark=[target bookmarkDataWithOptions:NSURLBookmarkCreationSuitableForBookmarkFile includingResourceValuesForKeys:nil relativeToURL:nil error:&error];
    if(!bookmark || ![NSURL writeBookmarkData:bookmark toURL:alias options:0 error:&error]){[self message:@"Couldn’t create the separator alias" detail:error.localizedDescription ?: @"macOS did not accept the alias file."];return;}
    [self addURLs:@[alias]];
}
- (id<NSPasteboardWriting>)tableView:(NSTableView *)view pasteboardWriterForRow:(NSInteger)index {
    NSDictionary *row=self.rows[index];if(!row[@"native"])return nil;
    self.draggedRows=[self selection];
    if(!self.draggedRows.count)self.draggedRows=@[row];
    NSPasteboardItem *paste=[NSPasteboardItem new];[paste setString:[@(LSSharedFileListItemGetID(Item(row[@"native"]))) stringValue] forType:@"au.local.sidebarmanager.finder-order"];return paste;
}
- (NSDragOperation)tableView:(NSTableView *)view validateDrop:(id<NSDraggingInfo>)info proposedRow:(NSInteger)row proposedDropOperation:(NSTableViewDropOperation)op {
    if(info.draggingSource==view && [info.draggingPasteboard availableTypeFromArray:@[@"au.local.sidebarmanager.finder-order"]]){[view setDropRow:MAX(0,row) dropOperation:NSTableViewDropAbove];return NSDragOperationMove;}
    [view setDropRow:MAX(0,row) dropOperation:NSTableViewDropAbove];return NSDragOperationCopy;
}
- (BOOL)tableView:(NSTableView *)view acceptDrop:(id<NSDraggingInfo>)info row:(NSInteger)row dropOperation:(NSTableViewDropOperation)op {
    if(info.draggingSource!=view && ![info.draggingPasteboard availableTypeFromArray:@[@"au.local.sidebarmanager.finder-order"]]){NSArray *urls=[info.draggingPasteboard readObjectsForClasses:@[NSURL.class] options:@{NSPasteboardURLReadingFileURLsOnlyKey:@YES}];[self addURLs:urls atDisplayRow:MAX(0,row)];return urls.count>0;}
    if(info.draggingSource!=view || ![info.draggingPasteboard availableTypeFromArray:@[@"au.local.sidebarmanager.finder-order"]]){NSArray *urls=[info.draggingPasteboard readObjectsForClasses:@[NSURL.class] options:@{NSPasteboardURLReadingFileURLsOnlyKey:@YES}];NSUInteger target=MAX(0,row);if(target<self.rows.count){id raw=self.rows[target][@"url"];NSURL *application=[raw isKindOfClass:NSURL.class] ? raw : nil;if(application && [application.pathExtension.lowercaseString isEqual:@"app"] && urls.count){NSError *error=nil;BOOL opened=[NSWorkspace.sharedWorkspace openURLs:urls withApplicationAtURL:application options:NSWorkspaceLaunchDefault configuration:@{} error:&error];if(opened){self.status.stringValue=[NSString stringWithFormat:@"Opened %lu file%@ with %@.",(unsigned long)urls.count,urls.count==1?@"":@"s",application.lastPathComponent.stringByDeletingPathExtension];}else if(error)[self message:@"Couldn’t open those files" detail:error.localizedDescription];return opened;}}[self addURLs:urls atDisplayRow:target];return urls.count>0;}
    if(![self current])return NO;
    NSMutableSet *ids=[NSMutableSet new];for(NSPasteboardItem *paste in info.draggingPasteboard.pasteboardItems){NSString *value=[paste stringForType:@"au.local.sidebarmanager.finder-order"];if(value)[ids addObject:@(value.longLongValue)];}
    NSMutableArray *moving=[NSMutableArray new],*remaining=[NSMutableArray new];NSUInteger insertion=0;
    for(NSUInteger i=0;i<MIN((NSUInteger)MAX(0,row),self.rows.count);i++){id native=self.rows[i][@"native"];if(native && ![ids containsObject:@(LSSharedFileListItemGetID(Item(native)))])insertion++;}
    for(id item in self.items){if([ids containsObject:@(LSSharedFileListItemGetID(Item(item)))])[moving addObject:item];else[remaining addObject:item];}
    if(!moving.count || moving.count!=ids.count)return NO;
    insertion=MIN(insertion,remaining.count);NSMutableArray *desired=[remaining mutableCopy];[desired insertObjects:moving atIndexes:[NSIndexSet indexSetWithIndexesInRange:NSMakeRange(insertion,moving.count)]];
    if([desired isEqual:self.items])return YES;if(![self backup])return NO;
    BOOL success=YES;LSSharedFileListItemRef after=insertion ? Item(desired[insertion-1]) : kLSSharedFileListItemBeforeFirst;
    for(id item in moving){if(LSSharedFileListItemMove(self.list,Item(item),after)!=noErr){success=NO;break;}after=Item(item);}
    [self refresh:nil];if(self.items.count!=desired.count)success=NO;
    if(success)for(NSUInteger i=0;i<desired.count;i++)if(LSSharedFileListItemGetID(Item(desired[i]))!=LSSharedFileListItemGetID(Item(self.items[i]))){success=NO;break;}
    if(!success)[self message:@"Finder couldn’t confirm the complete reorder" detail:@"The current order is shown. Your files and folders are unchanged."];else self.status.stringValue=@"Updated the shortcut order in Finder.";return success;
}
- (void)tableView:(NSTableView *)view draggingSession:(NSDraggingSession *)session endedAtPoint:(NSPoint)screenPoint operation:(NSDragOperation)operation {
    NSArray *dragged=self.draggedRows;self.draggedRows=nil;
    if(operation!=NSDragOperationNone || !dragged.count)return;
    NSPoint local=[view convertPoint:[view.window convertPointFromScreen:screenPoint] fromView:nil];
    if(NSPointInRect(local,view.bounds))return;
    NSMutableArray *valid=[NSMutableArray new];
    for(NSDictionary *row in dragged) if(row[@"native"] && row[@"url"]!=NSNull.null) [valid addObject:row];
    if(!valid.count || ![self current] || ![self backup])return;
    [self showRemovalBurstForRows:valid];
    NSMutableArray *removed=[NSMutableArray new];
    for(NSDictionary *row in valid){
        NSUInteger index=[self.items indexOfObjectIdenticalTo:row[@"native"]];
        if(index==NSNotFound)continue;
        NSMutableDictionary *record=[self record:row];record[@"beforeID"]=index>0 ? @(LSSharedFileListItemGetID(Item(self.items[index-1]))) : @0;record[@"oldID"]=@(LSSharedFileListItemGetID(Item(row[@"native"])));
        if(LSSharedFileListItemRemove(self.list,Item(row[@"native"]))==noErr && ![self containsID:[record[@"oldID"] unsignedIntValue]]) [removed addObject:record];
    }
    if(removed.count){[self.undoStack addObject:[removed copy]];while(self.undoStack.count>10)[self.undoStack removeObjectAtIndex:0];[self refresh:nil];self.status.stringValue=[NSString stringWithFormat:@"Removed %lu shortcuts from Finder. Original files and folders are unchanged.",(unsigned long)removed.count];}
}
@end
int main(int argc,const char *argv[]){@autoreleasepool{NSApplication *app=NSApplication.sharedApplication;app.activationPolicy=NSApplicationActivationPolicyRegular;FinderManager *manager=[FinderManager new];app.delegate=manager;[app run];return 0;}}
