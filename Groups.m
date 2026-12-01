#import "Groups.h"
#import "ShortcutIcons.h"
@interface Groups ()
@property NSWindow *window;
@property NSOutlineView *outline;
@property NSMutableArray<NSMutableDictionary *> *groups;
@property NSArray<NSDictionary *> *finderItems;
@property NSTextField *status;
@property NSArray *draggedItems;
@end
@implementation Groups
- (NSURL *)storage {
    NSURL *support=[NSFileManager.defaultManager URLsForDirectory:NSApplicationSupportDirectory inDomains:NSUserDomainMask].firstObject;
    return [[support URLByAppendingPathComponent:@"Sidebar Manager"] URLByAppendingPathComponent:@"Groups.plist"];
}
- (void)alert:(NSString *)title detail:(NSString *)detail {
    NSAlert *a=[NSAlert new]; a.messageText=title; a.informativeText=detail; [a runModal];
}
- (NSString *)ask:(NSString *)title initial:(NSString *)value {
    NSAlert *a=[NSAlert new]; a.messageText=title; [a addButtonWithTitle:@"Save"]; [a addButtonWithTitle:@"Cancel"];
    NSTextField *field=[[NSTextField alloc] initWithFrame:NSMakeRect(0,0,360,26)]; field.stringValue=value ?: @""; a.accessoryView=field; a.window.initialFirstResponder=field;
    return [a runModal]==NSAlertFirstButtonReturn ? [field.stringValue stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet] : nil;
}
- (NSButton *)button:(NSString *)name action:(SEL)action { return [NSButton buttonWithTitle:name target:self action:action]; }
- (instancetype)initWithFinderItems:(NSArray<NSDictionary *> *)items {
    if ((self=[super init])) {
        self.finderItems=items; self.groups=[NSMutableArray new];
        NSData *data=[NSData dataWithContentsOfURL:[self storage]];
        if (data) {
            NSError *error=nil;
            id saved=[NSPropertyListSerialization propertyListWithData:data options:NSPropertyListMutableContainersAndLeaves format:NULL error:&error];
            BOOL valid=[saved isKindOfClass:NSArray.class];
            if (valid) for (id g in saved) {
                if (![g isKindOfClass:NSDictionary.class] || ![g[@"name"] isKindOfClass:NSString.class] || ![g[@"items"] isKindOfClass:NSArray.class]) { valid=NO; break; }
                for (id item in g[@"items"]) if (![item isKindOfClass:NSDictionary.class] || ![item[@"name"] isKindOfClass:NSString.class] || ![item[@"url"] isKindOfClass:NSString.class]) { valid=NO; break; }
            }
            if (valid) self.groups=saved;
            else { [self alert:@"Couldn’t read saved groups" detail:@"Your saved file has been left untouched. Close this window before making changes and check Groups.plist in Application Support/Sidebar Manager."]; return nil; }
        }
    } return self;
}
- (void)show {
    if (self.window) { [self.window makeKeyAndOrderFront:nil]; return; }
    self.window=[[NSWindow alloc] initWithContentRect:NSMakeRect(0,0,850,620) styleMask:NSWindowStyleMaskTitled|NSWindowStyleMaskClosable|NSWindowStyleMaskMiniaturizable|NSWindowStyleMaskResizable backing:NSBackingStoreBuffered defer:NO];
    self.window.title=@"Sidebar Manager — App Sections"; self.window.releasedWhenClosed=NO; self.window.minSize=NSMakeSize(800,470);
    NSTextField *heading=[NSTextField labelWithString:@"App sections"]; heading.font=[NSFont systemFontOfSize:24 weight:NSFontWeightSemibold];
    NSTextField *info=[NSTextField wrappingLabelWithString:@"Custom names and twirl-down groups live here. Open a shortcut to use Finder or its usual app. Your Finder favourites stay separate."]; info.textColor=NSColor.secondaryLabelColor;
    NSStackView *top=[NSStackView stackViewWithViews:@[[self button:@"New Section…" action:@selector(newGroup:)],[self button:@"Add Separator" action:@selector(separator:)],[self button:@"Add Files / Folders…" action:@selector(add:)],[self button:@"Import Finder Favourites" action:@selector(import:)]]]; top.spacing=8;
    self.outline=[NSOutlineView new]; self.outline.rowHeight=32; self.outline.allowsMultipleSelection=YES; self.outline.dataSource=self; self.outline.delegate=self; self.outline.target=self; self.outline.doubleAction=@selector(open:); self.outline.usesAlternatingRowBackgroundColors=YES;
    NSTableColumn *column=[[NSTableColumn alloc] initWithIdentifier:@"name"]; column.title=@"Groups and shortcuts"; column.width=740; [self.outline addTableColumn:column]; self.outline.outlineTableColumn=column;
    [self.outline registerForDraggedTypes:@[NSPasteboardTypeFileURL,@"au.local.sidebarmanager.section-order"]];
    [self.outline setDraggingSourceOperationMask:NSDragOperationMove forLocal:YES];
    NSScrollView *scroll=[NSScrollView new]; scroll.documentView=self.outline; scroll.hasVerticalScroller=YES; scroll.borderType=NSBezelBorder;
    NSStackView *bottom=[NSStackView stackViewWithViews:@[[self button:@"Open" action:@selector(open:)],[self button:@"Rename…" action:@selector(rename:)],[self button:@"Remove Selected" action:@selector(remove:)],[self button:@"Move to Group…" action:@selector(move:)],[self button:@"Undo Last Change" action:@selector(undo:)]]]; bottom.spacing=8;
    self.status=[NSTextField labelWithString:@"Drag to reorder sections, shortcuts and separators. These sections live inside this app."];
    NSStackView *stack=[NSStackView stackViewWithViews:@[heading,info,top,scroll,bottom,self.status]]; stack.orientation=NSUserInterfaceLayoutOrientationVertical; stack.alignment=NSLayoutAttributeLeading; stack.spacing=12; stack.translatesAutoresizingMaskIntoConstraints=NO; [self.window.contentView addSubview:stack];
    [NSLayoutConstraint activateConstraints:@[[stack.leadingAnchor constraintEqualToAnchor:self.window.contentView.leadingAnchor constant:20],[stack.trailingAnchor constraintEqualToAnchor:self.window.contentView.trailingAnchor constant:-20],[stack.topAnchor constraintEqualToAnchor:self.window.contentView.topAnchor constant:20],[stack.bottomAnchor constraintEqualToAnchor:self.window.contentView.bottomAnchor constant:-20],[info.widthAnchor constraintEqualToAnchor:stack.widthAnchor],[scroll.widthAnchor constraintEqualToAnchor:stack.widthAnchor],[scroll.heightAnchor constraintGreaterThanOrEqualToConstant:180]]];
    [scroll setContentHuggingPriority:1 forOrientation:NSLayoutConstraintOrientationVertical]; [scroll setContentCompressionResistancePriority:1 forOrientation:NSLayoutConstraintOrientationVertical];
    [self.outline reloadData]; [self.window center]; [self.window makeKeyAndOrderFront:nil];
}
- (BOOL)save {
    NSError *error=nil; NSURL *url=[self storage]; NSFileManager *fm=NSFileManager.defaultManager;
    if (![fm createDirectoryAtURL:url.URLByDeletingLastPathComponent withIntermediateDirectories:YES attributes:nil error:&error]) { [self alert:@"Groups weren’t saved" detail:error.localizedDescription]; return NO; }
    // Retain the previous saved state before replacing it.
    NSData *previous=[NSData dataWithContentsOfURL:url];
    if (previous && ![previous writeToURL:[url URLByAppendingPathExtension:@"previous"] options:NSDataWritingAtomic error:&error]) { [self alert:@"Groups weren’t saved" detail:error.localizedDescription]; return NO; }
    NSData *data=[NSPropertyListSerialization dataWithPropertyList:self.groups format:NSPropertyListBinaryFormat_v1_0 options:0 error:&error];
    if (!data || ![data writeToURL:url options:NSDataWritingAtomic error:&error]) { [self alert:@"Groups weren’t saved" detail:error.localizedDescription]; return NO; }
    self.status.stringValue=@"Groups saved on this Mac. Original files and folders are unchanged."; return YES;
}
- (NSInteger)outlineView:(NSOutlineView *)view numberOfChildrenOfItem:(id)item { return item ? [item[@"items"] count] : self.groups.count; }
- (id)outlineView:(NSOutlineView *)view child:(NSInteger)index ofItem:(id)item { return item ? item[@"items"][index] : self.groups[index]; }
- (BOOL)outlineView:(NSOutlineView *)view isItemExpandable:(id)item { return item[@"items"] != nil; }
- (NSView *)outlineView:(NSOutlineView *)view viewForTableColumn:(NSTableColumn *)column item:(id)item {
    if([item[@"kind"] isEqual:@"separator"]){NSBox *line=[NSBox new];line.boxType=NSBoxSeparator;[line setAccessibilityLabel:@"Separator"];return line;}
    NSTextField *field=[NSTextField labelWithString:item[@"name"]]; field.lineBreakMode=NSLineBreakByTruncatingMiddle;
    if (item[@"items"]) field.font=[NSFont systemFontOfSize:13 weight:NSFontWeightSemibold]; else field.toolTip=item[@"url"];
    if(item[@"items"])return field;
    NSView *container=[NSView new];field.translatesAutoresizingMaskIntoConstraints=NO;[container addSubview:field];NSImageView *icon=[NSImageView new];NSURL *url=[NSURL URLWithString:item[@"url"] ?: @""];NSDictionary *custom=SOIconRecords([[NSFileManager.defaultManager URLsForDirectory:NSApplicationSupportDirectory inDomains:NSUserDomainMask].firstObject URLByAppendingPathComponent:@"Sidebar Manager"])[url.absoluteString ?: @""];icon.image=SOShortcutImage(url,custom,item[@"name"]);icon.imageScaling=NSImageScaleProportionallyDown;icon.translatesAutoresizingMaskIntoConstraints=NO;[container addSubview:icon];[NSLayoutConstraint activateConstraints:@[[icon.leadingAnchor constraintEqualToAnchor:container.leadingAnchor],[icon.centerYAnchor constraintEqualToAnchor:container.centerYAnchor],[icon.widthAnchor constraintEqualToConstant:20],[icon.heightAnchor constraintEqualToConstant:20],[field.leadingAnchor constraintEqualToAnchor:icon.trailingAnchor constant:8],[field.trailingAnchor constraintEqualToAnchor:container.trailingAnchor],[field.centerYAnchor constraintEqualToAnchor:container.centerYAnchor]]];return container;
}
- (NSMutableDictionary *)selectedGroup {
    id selected=[self.outline itemAtRow:self.outline.selectedRow];
    if (selected[@"items"]) return selected;
    id parent=selected ? [self.outline parentForItem:selected] : nil;
    if (parent) return parent;
    if (self.groups.count==1) return self.groups.firstObject;
    [self alert:@"Select a group" detail:@"Choose the group that should receive these shortcuts, or create a new one."]; return nil;
}
- (void)newGroup:(id)sender {
    NSString *name=[self ask:@"New group" initial:@""]; if (!name.length) return;
    NSMutableDictionary *group=[@{@"id":NSUUID.UUID.UUIDString,@"name":name,@"items":[NSMutableArray new]} mutableCopy];
    [self.groups addObject:group]; [self save]; [self.outline reloadData]; [self.outline expandItem:group];
    [self.outline selectRowIndexes:[NSIndexSet indexSetWithIndex:[self.outline rowForItem:group]] byExtendingSelection:NO];
}
- (void)newSection { [self show]; [self newGroup:nil]; }
- (void)separator:(id)sender {
    NSMutableDictionary *group=[self selectedGroup];if(!group)return;
    NSMutableDictionary *separator=[@{@"id":NSUUID.UUID.UUIDString,@"name":@"Separator",@"url":@"",@"kind":@"separator"} mutableCopy];
    id selected=[self.outline itemAtRow:self.outline.selectedRow];NSUInteger index=[group[@"items"] indexOfObjectIdenticalTo:selected];
    if(index==NSNotFound)[group[@"items"] addObject:separator];else[group[@"items"] insertObject:separator atIndex:index+1];
    [self save];[self.outline reloadData];[self.outline expandItem:group];
}
- (NSMutableDictionary *)record:(NSURL *)url name:(NSString *)name {
    NSMutableDictionary *record=[@{@"id":NSUUID.UUID.UUIDString,@"name":name ?: url.lastPathComponent,@"url":url.absoluteString} mutableCopy];
    if (url.isFileURL) { NSData *bookmark=[url bookmarkDataWithOptions:NSURLBookmarkCreationMinimalBookmark includingResourceValuesForKeys:nil relativeToURL:nil error:nil]; if (bookmark) record[@"bookmark"]=bookmark; }
    return record;
}
- (void)addURLs:(NSArray<NSURL *> *)urls group:(NSMutableDictionary *)group {
    for (NSURL *url in urls) {
        BOOL duplicate=NO; for (NSDictionary *existing in group[@"items"]) if ([existing[@"url"] isEqual:url.absoluteString]) { duplicate=YES; break; }
        if (!duplicate) [group[@"items"] addObject:[self record:url name:url.lastPathComponent]];
    }
    [self save]; [self.outline reloadData]; [self.outline expandItem:group];
}
- (void)add:(id)sender {
    NSMutableDictionary *group=[self selectedGroup]; if (!group) return;
    NSOpenPanel *panel=[NSOpenPanel openPanel]; panel.canChooseFiles=YES; panel.canChooseDirectories=YES; panel.allowsMultipleSelection=YES; panel.prompt=@"Add Shortcuts";
    if ([panel runModal]==NSModalResponseOK) [self addURLs:panel.URLs group:group];
}
- (void)import:(id)sender {
    NSMutableDictionary *group=[self selectedGroup]; if (!group) return; NSUInteger skipped=0;
    for (NSDictionary *item in self.finderItems) {
        NSURL *url=[item[@"url"] length] ? [NSURL URLWithString:item[@"url"]] : nil; if (!url) { skipped++; continue; }
        BOOL duplicate=NO; for (NSDictionary *existing in group[@"items"]) if ([existing[@"url"] isEqual:url.absoluteString]) { duplicate=YES; break; }
        if (!duplicate) [group[@"items"] addObject:[self record:url name:item[@"name"]]];
    }
    [self save]; [self.outline reloadData]; [self.outline expandItem:group];
    if (skipped) self.status.stringValue=[NSString stringWithFormat:@"Imported available favourites. %lu offline shortcuts skipped; Finder’s originals are unchanged.",(unsigned long)skipped];
}
- (NSArray *)selection {
    NSMutableArray *items=[NSMutableArray new]; NSIndexSet *indexes=self.outline.selectedRowIndexes;
    [indexes enumerateIndexesUsingBlock:^(NSUInteger i,BOOL *stop){ id item=[self.outline itemAtRow:i]; if (item) [items addObject:item]; }]; return items;
}
- (void)rename:(id)sender {
    NSArray *selected=[self selection]; if (selected.count!=1) return; NSMutableDictionary *item=selected.firstObject;
    if([item[@"kind"] isEqual:@"separator"])return;
    NSString *name=[self ask:@"Rename shortcut or group" initial:item[@"name"]]; if (!name.length) return;
    item[@"name"]=name; [self save]; [self.outline reloadData];
}
- (void)remove:(id)sender {
    NSArray *selected=[self selection]; if (!selected.count) return;
    NSAlert *alert=[NSAlert new]; alert.messageText=@"Remove selected groups and shortcuts?"; alert.informativeText=@"Removing a group removes its shortcut list from this app. Your original files, folders and Finder favourites stay in place."; [alert addButtonWithTitle:@"Remove"]; [alert addButtonWithTitle:@"Cancel"];
    if ([alert runModal]!=NSAlertFirstButtonReturn) return;
    for (id item in selected) {
        if (item[@"items"]) [self.groups removeObjectIdenticalTo:item];
        else for (NSMutableDictionary *group in self.groups) [group[@"items"] removeObjectIdenticalTo:item];
    }
    [self save]; [self.outline reloadData];
}
- (void)move:(id)sender {
    NSArray *selected=[self selection]; if (!selected.count || !self.groups.count) return;
    for (id item in selected) if (item[@"items"]) { [self alert:@"Select shortcuts to move" detail:@"Choose one or more shortcuts, then select their destination group."]; return; }
    NSAlert *a=[NSAlert new]; a.messageText=@"Move shortcuts to group"; [a addButtonWithTitle:@"Move"]; [a addButtonWithTitle:@"Cancel"];
    NSPopUpButton *popup=[[NSPopUpButton alloc] initWithFrame:NSMakeRect(0,0,350,28) pullsDown:NO];
    for (NSDictionary *g in self.groups) [popup addItemWithTitle:g[@"name"]]; a.accessoryView=popup;
    if ([a runModal]!=NSAlertFirstButtonReturn) return;
    NSMutableDictionary *target=self.groups[popup.indexOfSelectedItem];
    for (id item in selected) { for (NSMutableDictionary *g in self.groups) [g[@"items"] removeObjectIdenticalTo:item]; [target[@"items"] addObject:item]; }
    [self save]; [self.outline reloadData]; [self.outline expandItem:target];
}
- (void)open:(id)sender {
    NSArray *selected=[self selection]; if (selected.count!=1) return; NSDictionary *item=selected.firstObject;
    if([item[@"kind"] isEqual:@"separator"])return;
    if (item[@"items"]) { if ([self.outline isItemExpanded:item]) [self.outline collapseItem:item]; else [self.outline expandItem:item]; return; }
    NSURL *url=nil; BOOL stale=NO; NSData *bookmark=item[@"bookmark"];
    if (bookmark) url=[NSURL URLByResolvingBookmarkData:bookmark options:NSURLBookmarkResolutionWithoutUI|NSURLBookmarkResolutionWithoutMounting relativeToURL:nil bookmarkDataIsStale:&stale error:nil];
    if (!url) url=[NSURL URLWithString:item[@"url"]];
    if (url && [NSWorkspace.sharedWorkspace openURL:url]) return;
    [self alert:@"Couldn’t open this shortcut" detail:@"Check that the file still exists or reconnect its server in Finder."];
}
- (void)undo:(id)sender {
    NSData *previous=[NSData dataWithContentsOfURL:[[self storage] URLByAppendingPathExtension:@"previous"]];
    id groups=previous ? [NSPropertyListSerialization propertyListWithData:previous options:NSPropertyListMutableContainersAndLeaves format:NULL error:nil] : nil;
    if (![groups isKindOfClass:NSArray.class]) { [self alert:@"No previous change to restore" detail:@"The previous saved group list becomes available after your next edit."]; return; }
    NSMutableArray *current=self.groups; self.groups=groups;
    if (![self save]) self.groups=current;
    [self.outline reloadData]; self.status.stringValue=@"Restored the previous saved group list.";
}
- (NSDragOperation)outlineView:(NSOutlineView *)view validateDrop:(id<NSDraggingInfo>)info proposedItem:(id)item proposedChildIndex:(NSInteger)index {
    if(info.draggingSource==view){
        if(!self.draggedItems.count)return NSDragOperationNone;
        BOOL groups=self.draggedItems.firstObject[@"items"]!=nil;
        for(NSDictionary *moving in self.draggedItems)if((moving[@"items"]!=nil)!=groups)return NSDragOperationNone;
        if(groups)return item ? NSDragOperationNone : NSDragOperationMove;
        id group=item[@"items"] ? item : (item ? [view parentForItem:item] : nil);if(!group)return NSDragOperationNone;
        if(!item[@"items"])[view setDropItem:group dropChildIndex:[group[@"items"] indexOfObjectIdenticalTo:item]];
        return NSDragOperationMove;
    }
    if (!item) return NSDragOperationNone;
    id group=item[@"items"] ? item : [view parentForItem:item];
    [view setDropItem:group dropChildIndex:NSOutlineViewDropOnItemIndex]; return NSDragOperationCopy;
}
- (BOOL)outlineView:(NSOutlineView *)view acceptDrop:(id<NSDraggingInfo>)info item:(id)item childIndex:(NSInteger)index {
    if(info.draggingSource==view){
        NSArray *moving=self.draggedItems;if(!moving.count)return NO;BOOL groups=moving.firstObject[@"items"]!=nil;
        if((groups && item) || (!groups && !item[@"items"]))return NO;
        NSMutableArray *destination=groups ? self.groups : item[@"items"];
        NSUInteger position=index<0 ? destination.count : MIN((NSUInteger)index,destination.count),adjustment=0;
        for(id entry in moving){NSUInteger old=[destination indexOfObjectIdenticalTo:entry];if(old!=NSNotFound && old<position)adjustment++;}
        position-=adjustment;
        // Keep a complete in-memory copy in case saving fails.
        NSData *before=[NSPropertyListSerialization dataWithPropertyList:self.groups format:NSPropertyListBinaryFormat_v1_0 options:0 error:nil];
        for(id entry in moving){if(groups)[self.groups removeObjectIdenticalTo:entry];else for(NSMutableDictionary *g in self.groups)[g[@"items"] removeObjectIdenticalTo:entry];}
        [destination insertObjects:moving atIndexes:[NSIndexSet indexSetWithIndexesInRange:NSMakeRange(MIN(position,destination.count),moving.count)]];
        BOOL saved=[self save];if(!saved && before)self.groups=[NSPropertyListSerialization propertyListWithData:before options:NSPropertyListMutableContainersAndLeaves format:NULL error:nil];
        [view reloadData];if(item && saved)[view expandItem:item];return saved;
    }
    if (!item[@"items"]) return NO;
    NSArray *urls=[info.draggingPasteboard readObjectsForClasses:@[NSURL.class] options:@{NSPasteboardURLReadingFileURLsOnlyKey:@YES}]; [self addURLs:urls group:item]; return urls.count>0;
}
- (id<NSPasteboardWriting>)outlineView:(NSOutlineView *)view pasteboardWriterForItem:(id)item {
    NSPasteboardItem *paste=[NSPasteboardItem new];[paste setString:item[@"id"] ?: item[@"name"] forType:@"au.local.sidebarmanager.section-order"];return paste;
}
- (void)outlineView:(NSOutlineView *)view draggingSession:(NSDraggingSession *)session willBeginAtPoint:(NSPoint)point forItems:(NSArray *)items {
    self.draggedItems=[items sortedArrayUsingComparator:^NSComparisonResult(id a,id b){NSInteger x=[view rowForItem:a],y=[view rowForItem:b];return x<y ? NSOrderedAscending : x>y ? NSOrderedDescending : NSOrderedSame;}];
}
- (void)outlineView:(NSOutlineView *)view draggingSession:(NSDraggingSession *)session endedAtPoint:(NSPoint)point operation:(NSDragOperation)operation {self.draggedItems=nil;}
@end
