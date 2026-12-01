#import "ShortcutIcons.h"

NSString * const SOOverrideKey = @"com.apple.LSSharedFileList.OverrideIcon.OSType";
static NSError *SOError(NSString *message) { return [NSError errorWithDomain:@"SidebarOrganiser.Icons" code:1 userInfo:@{NSLocalizedDescriptionKey:message}]; }
static NSURL *SOFile(NSURL *support) { return [support URLByAppendingPathComponent:@"Shortcut Icons.plist"]; }
NSDictionary *SOIconRecords(NSURL *support) {
    id value=[NSDictionary dictionaryWithContentsOfURL:SOFile(support)];
    return [value isKindOfClass:NSDictionary.class] ? value : @{};
}
BOOL SOSaveIcons(NSURL *support, NSDictionary *records, NSError **error) {
    if (![NSFileManager.defaultManager createDirectoryAtURL:support withIntermediateDirectories:YES attributes:nil error:error]) return NO;
    NSData *data=[NSPropertyListSerialization dataWithPropertyList:records format:NSPropertyListBinaryFormat_v1_0 options:0 error:error];
    return data && [data writeToURL:SOFile(support) options:NSDataWritingAtomic error:error];
}
static NSString *SOTool(void) {
    for (NSString *path in @[@"/opt/homebrew/bin/swiftdraw",@"/usr/local/bin/swiftdraw"]) if ([NSFileManager.defaultManager isExecutableFileAtPath:path]) return path;
    return nil;
}
// No shell interpolation. All imported paths are passed as individual arguments.
static BOOL SORun(NSString *path, NSArray *args, NSError **error) {
    NSTask *task=[NSTask new]; task.executableURL=[NSURL fileURLWithPath:path]; task.arguments=args;
    NSURL *log=[NSURL fileURLWithPath:[NSTemporaryDirectory() stringByAppendingPathComponent:NSUUID.UUID.UUIDString]];
    if (![NSFileManager.defaultManager createFileAtPath:log.path contents:nil attributes:nil]) { if(error)*error=SOError(@"Could not create a temporary tool log."); return NO; }
    NSFileHandle *handle=[NSFileHandle fileHandleForWritingAtPath:log.path]; task.standardOutput=handle;task.standardError=handle;
    NSError *launch=nil; BOOL started=[task launchAndReturnError:&launch];
    if(started)[task waitUntilExit]; [handle closeFile];
    NSData *logData=[NSData dataWithContentsOfURL:log]; [NSFileManager.defaultManager removeItemAtURL:log error:nil];
    if(!started || task.terminationStatus!=0){NSString *detail=[[NSString alloc] initWithData:logData encoding:NSUTF8StringEncoding] ?: @""; if(detail.length>1200)detail=[detail substringFromIndex:detail.length-1200];if(error)*error=launch ?: SOError([NSString stringWithFormat:@"%@ failed. %@",path.lastPathComponent,detail]);return NO;} return YES;
}
static NSData *SORenderSVG(NSData *svg, NSError **error) {
    NSString *tool=SOTool(); if(!tool){if(error)*error=SOError(@"SVG import requires SwiftDraw. Install it with: brew install swiftdraw");return nil;}
    NSURL *dir=[NSURL fileURLWithPath:[NSTemporaryDirectory() stringByAppendingPathComponent:NSUUID.UUID.UUIDString] isDirectory:YES];
    if(![NSFileManager.defaultManager createDirectoryAtURL:dir withIntermediateDirectories:NO attributes:nil error:error])return nil;
    NSURL *input=[dir URLByAppendingPathComponent:@"input.svg"], *output=[dir URLByAppendingPathComponent:@"preview.png"];
    NSData *result=nil;
    if([svg writeToURL:input options:NSDataWritingAtomic error:error] && SORun(tool,@[input.path,@"--format",@"png",@"--size",@"128x128",@"--output",output.path],error)) {
        result=[NSData dataWithContentsOfURL:output options:0 error:error]; if(result && ![[NSImage alloc] initWithData:result]) {result=nil;if(error)*error=SOError(@"The SVG did not produce a readable image.");}
    }
    [NSFileManager.defaultManager removeItemAtURL:dir error:nil];return result;
}
static NSData *SOBlankSVG(void) { return [@"<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"128\" height=\"128\" viewBox=\"0 0 128 128\"><path fill=\"#000\" fill-opacity=\"0\" d=\"M1 1H127V127H1Z\"/></svg>" dataUsingEncoding:NSUTF8StringEncoding]; }
static BOOL SOSeparator(NSURL *url, NSString *name) { return [url.path containsString:@"/Sidebar Manager Separators/"] || [name hasPrefix:@"────"]; }
NSImage *SOShortcutImage(NSURL *url, NSDictionary *record, NSString *name) {
    NSString *kind=record[@"kind"];
    if([kind isEqual:@"blank"] || (!kind && SOSeparator(url,name))) return [[NSImage alloc] initWithSize:NSMakeSize(20,20)];
    NSImage *image=nil;
    if([kind isEqual:@"svg"] && [record[@"preview"] isKindOfClass:NSData.class]){image=[[NSImage alloc] initWithData:record[@"preview"]];image.template=NO;}
    else if([kind isEqual:@"symbol"])image=[NSImage imageWithSystemSymbolName:record[@"symbol"] accessibilityDescription:name];
    if(!image && url.isFileURL){NSNumber *folder=nil;[url getResourceValue:&folder forKey:NSURLIsDirectoryKey error:nil];if(folder.boolValue && ![url.pathExtension.lowercaseString isEqual:@"app"])image=[NSImage imageWithSystemSymbolName:@"folder" accessibilityDescription:@"Folder"];else image=[NSWorkspace.sharedWorkspace iconForFile:url.path];}
    if(!image)image=[NSImage imageWithSystemSymbolName:url && !url.isFileURL ? @"server.rack":@"folder.badge.questionmark" accessibilityDescription:name];
    return image;
}

@interface SOIconEditor : NSObject <NSTextFieldDelegate>
@property NSAlert *alert;
@property NSPopUpButton *kind;
@property NSPopUpButton *presets;
@property NSTextField *symbol;
@property NSTextField *fileLabel;
@property NSButton *browse;
@property NSButton *native;
@property NSImageView *preview;
@property NSSlider *scale;
@property NSTextField *scaleLabel;
@property NSData *svg;
@property NSData *png;
@property NSString *filename;
@property NSString *name;
@property NSArray<NSButton *> *symbolButtons;
@property BOOL finderAvailable;
@end
@implementation SOIconEditor
- (void)update:(id)sender {
    NSInteger k=self.kind.indexOfSelectedItem;
    self.symbol.enabled=k==1;self.presets.enabled=k==1;self.browse.enabled=k==2;self.native.enabled=self.finderAvailable&&(k==1||k==2||k==3);
    for(NSButton *b in self.symbolButtons){b.enabled=k==1;b.state=[b.identifier isEqual:self.symbol.stringValue]?NSControlStateValueOn:NSControlStateValueOff;}
    self.scale.enabled=k==1||k==2;self.scaleLabel.stringValue=[NSString stringWithFormat:@"Preview size %.0f%%",self.scale.doubleValue];
    NSImage *im=nil;if(k==1)im=[NSImage imageWithSystemSymbolName:self.symbol.stringValue accessibilityDescription:self.symbol.stringValue];else if(k==2&&self.png){im=[[NSImage alloc] initWithData:self.png];im.template=NO;}else if(k==0)im=[NSImage imageWithSystemSymbolName:@"folder" accessibilityDescription:@"Default"];
    self.preview.image=im;CGFloat size=40*self.scale.doubleValue/100;self.preview.frame=NSMakeRect(76-size/2,26-size/2,size,size);
    self.alert.buttons.firstObject.enabled=(k!=1||im!=nil)&&(k!=2||self.png!=nil);
}
- (void)controlTextDidChange:(NSNotification *)note {[self update:nil];}
- (void)preset:(id)sender {self.symbol.stringValue=self.presets.selectedItem.representedObject;[self update:nil];}
- (void)pickSymbol:(NSButton *)sender {self.symbol.stringValue=sender.identifier;for(NSMenuItem *item in self.presets.itemArray)if([item.representedObject isEqual:sender.identifier]){[self.presets selectItem:item];break;}[self update:nil];}
- (void)choose:(id)sender {
    NSOpenPanel *panel=[NSOpenPanel openPanel];panel.allowedFileTypes=@[@"svg"];panel.allowsMultipleSelection=NO;panel.canChooseDirectories=NO;panel.prompt=@"Import SVG";
    if([panel runModal]!=NSModalResponseOK)return;NSError *err=nil;NSNumber *fileSize=nil;[panel.URL getResourceValue:&fileSize forKey:NSURLFileSizeKey error:nil];if(fileSize.unsignedLongLongValue>2*1024*1024){[self error:@"Use an SVG smaller than 2 MB."];return;}
    NSData *data=[NSData dataWithContentsOfURL:panel.URL options:0 error:&err];if(!data){[self error:err.localizedDescription ?: @"Could not read SVG."];return;}
    NSData *png=SORenderSVG(data,&err);if(!png){[self error:err.localizedDescription ?: @"Could not render SVG."];return;}
    self.svg=data;self.png=png;self.filename=panel.URL.lastPathComponent;self.fileLabel.stringValue=self.filename;[self update:nil];
}
- (void)error:(NSString *)message {NSAlert *a=[NSAlert new];a.messageText=@"Icon import";a.informativeText=message;[a runModal];}
- (NSDictionary *)edit:(NSString *)name existing:(NSDictionary *)old finderAvailable:(BOOL)available {
    self.finderAvailable=available;
    self.name=name;self.alert=[NSAlert new];self.alert.messageText=@"Edit shortcut icon";self.alert.informativeText=name;[self.alert addButtonWithTitle:@"Apply"];[self.alert addButtonWithTitle:@"Cancel"];
    NSView *v=[[NSView alloc] initWithFrame:NSMakeRect(0,0,440,390)];
    self.kind=[[NSPopUpButton alloc] initWithFrame:NSMakeRect(0,358,440,26) pullsDown:NO];[self.kind addItemsWithTitles:@[@"Default icon",@"SF Symbol",@"Local SVG (colour in app)",@"Blank separator icon"]];self.kind.target=self;self.kind.action=@selector(update:);[v addSubview:self.kind];
    self.presets=[[NSPopUpButton alloc] initWithFrame:NSMakeRect(0,323,205,26) pullsDown:NO];
    NSArray *choices=@[@[@"Folder",@"folder"],@[@"Projects",@"briefcase"],@[@"Assets",@"square.stack"],@[@"WIP",@"clock"],@[@"Today",@"calendar"],@[@"Server",@"server.rack"],@[@"Print",@"printer"],@[@"Digital",@"display"],@[@"Motion",@"film"],@[@"Scripts",@"terminal"],@[@"Archive",@"archivebox"],@[@"AI",@"sparkles"],@[@"PDF",@"doc.text.magnifyingglass"],@[@"Separator",@"minus"],@[@"Star",@"star"],@[@"Tag",@"tag"]];NSMutableArray *buttons=[NSMutableArray new];NSUInteger index=0;
    for(NSArray *entry in choices){
        [self.presets addItemWithTitle:entry[0]];NSMenuItem *item=self.presets.lastItem;item.representedObject=entry[1];
        NSImage *image=[NSImage imageWithSystemSymbolName:entry[1] accessibilityDescription:entry[0]];
        item.image=[image imageWithSymbolConfiguration:[NSImageSymbolConfiguration configurationWithPointSize:16 weight:NSFontWeightRegular]];
        NSImage *thumbnail=[image imageWithSymbolConfiguration:[NSImageSymbolConfiguration configurationWithPointSize:23 weight:NSFontWeightRegular]];
        NSButton *b=thumbnail?[NSButton buttonWithImage:thumbnail target:self action:@selector(pickSymbol:)]:[NSButton buttonWithTitle:entry[0] target:self action:@selector(pickSymbol:)];
        [b setButtonType:NSButtonTypeToggle];b.bezelStyle=NSBezelStyleRegularSquare;if(thumbnail)b.imagePosition=NSImageOnly;b.identifier=entry[1];b.toolTip=entry[0];[b setAccessibilityLabel:entry[0]];
        b.frame=NSMakeRect(2+(index%8)*55,256-(index/8)*51,49,45);[v addSubview:b];[buttons addObject:b];index++;
    }self.symbolButtons=buttons;self.presets.target=self;self.presets.action=@selector(preset:);[v addSubview:self.presets];
    self.symbol=[[NSTextField alloc] initWithFrame:NSMakeRect(213,324,227,24)];self.symbol.placeholderString=@"SF Symbol name";self.symbol.delegate=self;self.symbol.stringValue=old[@"symbol"] ?: @"folder";[v addSubview:self.symbol];for(NSMenuItem *item in self.presets.itemArray)if([item.representedObject isEqual:self.symbol.stringValue]){[self.presets selectItem:item];break;}
    self.browse=[NSButton buttonWithTitle:@"Import SVG…" target:self action:@selector(choose:)];self.browse.frame=NSMakeRect(0,159,120,28);[v addSubview:self.browse];self.fileLabel=[NSTextField labelWithString:old[@"filename"] ?: @"No SVG selected"];self.fileLabel.frame=NSMakeRect(128,164,312,20);self.fileLabel.lineBreakMode=NSLineBreakByTruncatingMiddle;[v addSubview:self.fileLabel];self.svg=old[@"svg"];self.png=old[@"preview"];self.filename=old[@"filename"];
    NSView *previewBox=[[NSView alloc] initWithFrame:NSMakeRect(0,92,152,52)];self.preview=[[NSImageView alloc] initWithFrame:NSMakeRect(56,6,40,40)];self.preview.imageScaling=NSImageScaleProportionallyUpOrDown;[previewBox addSubview:self.preview];[v addSubview:previewBox];
    self.scaleLabel=[NSTextField labelWithString:@""];self.scaleLabel.frame=NSMakeRect(165,123,275,18);[v addSubview:self.scaleLabel];self.scale=[[NSSlider alloc] initWithFrame:NSMakeRect(165,96,275,22)];self.scale.minValue=50;self.scale.maxValue=150;self.scale.doubleValue=old[@"scale"] ? [old[@"scale"] doubleValue]:100;self.scale.target=self;self.scale.action=@selector(update:);[v addSubview:self.scale];
    self.native=[NSButton checkboxWithTitle:@"Apply to Finder sidebar (experimental)" target:self action:nil];self.native.frame=NSMakeRect(0,59,440,24);self.native.state=available ? NSControlStateValueOn:NSControlStateValueOff;[v addSubview:self.native];
    NSTextField *note=[NSTextField wrappingLabelWithString:@"Finder icons are monochrome and may need a Finder relaunch. Untick to save only in this app. SVG/blank Finder icons need SwiftDraw and Xcode actool. Size affects app previews only."];note.font=[NSFont systemFontOfSize:11];note.textColor=NSColor.secondaryLabelColor;note.frame=NSMakeRect(0,0,440,52);[v addSubview:note];
    NSArray *kinds=@[@"default",@"symbol",@"svg",@"blank"];NSUInteger k=[kinds indexOfObject:old[@"kind"] ?: @"symbol"];[self.kind selectItemAtIndex:k==NSNotFound?1:k];self.alert.accessoryView=v;[self update:nil];if([self.alert runModal]!=NSAlertFirstButtonReturn)return nil;
    k=self.kind.indexOfSelectedItem;NSMutableDictionary *record=[@{@"kind":kinds[k],@"scale":@(self.scale.doubleValue),@"nativeRequested":@(self.native.enabled && self.native.state==NSControlStateValueOn)} mutableCopy];
    if(k==1)record[@"symbol"]=self.symbol.stringValue;
    if(k==2){record[@"svg"]=self.svg;record[@"preview"]=self.png;record[@"filename"]=self.filename ?: @"Custom.svg";}
    return record;
}
@end
NSDictionary *SOEditIcon(NSString *name, NSDictionary *existing, BOOL finderAvailable) {return [[SOIconEditor new] edit:name existing:existing finderAvailable:finderAvailable];}

NSDictionary *SORegisterIcon(NSURL *support, NSDictionary *record, NSError **error) {
    // One inert, independently registered bundle per newly applied icon. Keeping older bundles
    // avoids invalidating hidden, backed-up or externally retained references.
    NSString *code=nil;for(NSUInteger i=0;i<200;i++){
        NSString *candidate=[NSString stringWithFormat:@"Q%03X",arc4random_uniform(4096)];
        NSURL *test=[[support URLByAppendingPathComponent:@"Icon Helpers"] URLByAppendingPathComponent:[candidate stringByAppendingPathExtension:@"app"]];
        if([NSFileManager.defaultManager fileExistsAtPath:test.path])continue;
        NSString *uti=CFBridgingRelease(UTTypeCreatePreferredIdentifierForTag(CFSTR("com.apple.ostype"),(__bridge CFStringRef)candidate,NULL));if(uti && UTTypeIsDynamic((__bridge CFStringRef)uti)){code=candidate;break;}
    }
    if(!code){if(error)*error=SOError(@"No unused icon identifier could be allocated.");return nil;}
    NSFileManager *fm=NSFileManager.defaultManager;NSURL *root=[support URLByAppendingPathComponent:@"Icon Helpers" isDirectory:YES];NSURL *bundle=[root URLByAppendingPathComponent:[code stringByAppendingPathExtension:@"app"] isDirectory:YES];NSURL *contents=[bundle URLByAppendingPathComponent:@"Contents" isDirectory:YES];NSURL *resources=[contents URLByAppendingPathComponent:@"Resources" isDirectory:YES];NSURL *macos=[contents URLByAppendingPathComponent:@"MacOS" isDirectory:YES];
    if(![fm createDirectoryAtURL:resources withIntermediateDirectories:YES attributes:nil error:error]||![fm createDirectoryAtURL:macos withIntermediateDirectories:YES attributes:nil error:error])return nil;
    NSString *symbol=record[@"symbol"];BOOL success=YES;
    if(![record[@"kind"] isEqual:@"symbol"]){
        NSString *tool=SOTool();if(!tool){if(error)*error=SOError(@"Install SwiftDraw with brew install swiftdraw before applying custom Finder icons.");success=NO;}
        NSURL *scratch=[NSURL fileURLWithPath:[NSTemporaryDirectory() stringByAppendingPathComponent:NSUUID.UUID.UUIDString] isDirectory:YES];NSURL *assets=[scratch URLByAppendingPathComponent:@"Icons.xcassets" isDirectory:YES];NSString *customName=[@"custom.organiser." stringByAppendingString:code.lowercaseString];NSURL *set=[assets URLByAppendingPathComponent:[customName stringByAppendingPathExtension:@"symbolset"] isDirectory:YES];
        if(success)success=[fm createDirectoryAtURL:set withIntermediateDirectories:YES attributes:nil error:error];
        NSURL *input=[scratch URLByAppendingPathComponent:@"input.svg"], *output=[set URLByAppendingPathComponent:@"symbol.svg"];
        NSData *svg=[record[@"kind"] isEqual:@"blank"]?SOBlankSVG():record[@"svg"];
        if(success)success=svg && [svg writeToURL:input options:NSDataWritingAtomic error:error] && SORun(tool,@[input.path,@"--format",@"sfsymbol",@"--output",output.path],error);
        if(success){NSDictionary *json=@{@"symbols":@[@{@"filename":@"symbol.svg",@"idiom":@"universal"}],@"info":@{@"author":@"xcode",@"version":@1}};NSData *data=[NSJSONSerialization dataWithJSONObject:json options:0 error:error];success=data && [data writeToURL:[set URLByAppendingPathComponent:@"Contents.json"] options:NSDataWritingAtomic error:error];}
        if(success){NSData *data=[NSJSONSerialization dataWithJSONObject:@{@"info":@{@"author":@"xcode",@"version":@1}} options:0 error:error];success=data && [data writeToURL:[assets URLByAppendingPathComponent:@"Contents.json"] options:NSDataWritingAtomic error:error];}
        if(success)success=SORun(@"/usr/bin/xcrun",@[@"actool",assets.path,@"--compile",resources.path,@"--platform",@"macosx",@"--minimum-deployment-target",@"14.0",@"--target-device",@"mac"],error) && [fm fileExistsAtPath:[resources URLByAppendingPathComponent:@"Assets.car"].path];
        [fm removeItemAtURL:scratch error:nil];symbol=customName;
    }
    NSString *identifier=[@"au.local.sidebarmanager.icon." stringByAppendingString:code.lowercaseString];
    if(success && symbol.length){NSDictionary *type=@{@"UTTypeIdentifier":identifier,@"UTTypeDescription":@"Sidebar Organiser icon",@"UTTypeConformsTo":@[@"public.folder"],@"UTTypeTagSpecification":@{@"com.apple.ostype":@[code]},@"UTTypeIcons":@{@"UTTypeSymbolName":symbol}};
        NSDictionary *info=@{@"CFBundleIdentifier":identifier,@"CFBundleName":@"Sidebar Organiser Icon",@"CFBundlePackageType":@"APPL",@"CFBundleExecutable":@"Icon",@"CFBundleVersion":@"1",@"LSUIElement":@YES,@"UTExportedTypeDeclarations":@[type]};
        NSData *plist=[NSPropertyListSerialization dataWithPropertyList:info format:NSPropertyListXMLFormat_v1_0 options:0 error:error];NSURL *exe=[macos URLByAppendingPathComponent:@"Icon"];success=plist && [plist writeToURL:[contents URLByAppendingPathComponent:@"Info.plist"] options:NSDataWritingAtomic error:error] && [@"#!/bin/sh\nexit 0\n" writeToURL:exe atomically:YES encoding:NSUTF8StringEncoding error:error] && [fm setAttributes:@{NSFilePosixPermissions:@0755} ofItemAtPath:exe.path error:error];
    }else success=NO;
    if(success){SORun(@"/usr/bin/codesign",@[@"--force",@"--sign",@"-",bundle.path],nil);success=SORun(@"/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister",@[@"-f",@"-R",@"-trusted",bundle.path],error);}
    if(success){
        BOOL resolved=NO;
        for(NSUInteger attempt=0;attempt<10;attempt++){
            NSString *type=CFBridgingRelease(UTTypeCreatePreferredIdentifierForTag(CFSTR("com.apple.ostype"),(__bridge CFStringRef)code,CFSTR("public.folder")));
            if(![type isEqualToString:identifier])type=CFBridgingRelease(UTTypeCreatePreferredIdentifierForTag(CFSTR("com.apple.ostype"),(__bridge CFStringRef)code,NULL));
            if([type isEqualToString:identifier]){resolved=YES;break;}[NSThread sleepForTimeInterval:.1];
        }
        if(!resolved){success=NO;if(error)*error=SOError(@"Launch Services did not resolve the registered icon. Finder was not changed. Try again on an authorised Mac; the system may be blocking registration.");
            SORun(@"/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister",@[@"-u",bundle.path],nil);
        }
    }
    if(!success){[fm removeItemAtURL:bundle error:nil];if(error && !*error)*error=SOError(@"The icon catalog could not be created. No Finder row was changed.");return nil;}
    NSMutableDictionary *result=[record mutableCopy];result[@"code"]=code;return result;
}
NSDictionary *SOIconProperties(NSDictionary *record) {NSString *code=record[@"code"];return code.length ? @{SOOverrideKey:code}:nil;}
