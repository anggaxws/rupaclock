#import <AppKit/AppKit.h>
#import <CoreGraphics/CoreGraphics.h>
#import "Orbit.h"

// Rust ABI. All model calls are synchronous on the main thread.
typedef struct { uint32_t display, face, size, color; double x,y; } Settings;
typedef struct { uint32_t source; double points,gap,tracking; } Line;
extern bool load_settings(Settings *);
extern bool save_settings(Settings);
extern NSRect fit_clock(Settings,NSRect,double,double);
extern double next_tick(double);
extern bool face_line(uint32_t,uint32_t,Line *);

static uint32_t screenID(NSScreen *screen) {
    return [screen.deviceDescription[@"NSScreenNumber"] unsignedIntValue];
}
static NSScreen *hostScreen(Settings s) {
    for (NSScreen *screen in NSScreen.screens)
        if (screenID(screen)==s.display) return screen;
    return NSScreen.screens.firstObject;
}
static Settings centered(Settings s,NSScreen *screen) {
    s.display=screenID(screen);
    s.x=NSMidX(screen.visibleFrame)-NSMinX(screen.frame);
    s.y=NSMidY(screen.visibleFrame)-NSMinY(screen.frame);
    return s;
}
static NSString *formatted(NSDate *date,NSString *pattern) {
    NSDateFormatter *formatter=[NSDateFormatter new];
    formatter.locale=NSLocale.currentLocale;
    if (pattern) [formatter setLocalizedDateFormatFromTemplate:pattern];
    else formatter.timeStyle=NSDateFormatterShortStyle;
    return [formatter stringFromDate:date];
}

@interface PreviewWindow : NSWindow
@end
@implementation PreviewWindow
- (BOOL)canBecomeKeyWindow { return !self.ignoresMouseEvents; }
@end

@interface ClockView : NSView
@property(copy) NSArray<NSAttributedString *> *rows;
@property(copy) NSArray<NSNumber *> *positions;
@property NSSize natural;
@property BOOL stencil;
@property(strong) NSMutableDictionary<NSNumber *, NSBezierPath *> *outlines;
@property(copy) void (^moveCenter)(NSPoint);
@property NSPoint offset;
@end

@implementation ClockView
- (BOOL)isFlipped { return YES; }
- (BOOL)acceptsFirstResponder { return YES; }
- (BOOL)acceptsFirstMouse:(NSEvent *)event { return YES; }
- (void)mouseDown:(NSEvent *)event {
    [self.window makeKeyWindow];
    NSPoint p=NSEvent.mouseLocation;
    self.offset=NSMakePoint(p.x-NSMidX(self.window.frame),p.y-NSMidY(self.window.frame));
}
- (void)mouseDragged:(NSEvent *)event {
    NSPoint p=NSEvent.mouseLocation;
    self.moveCenter(NSMakePoint(p.x-self.offset.x,p.y-self.offset.y));
}
- (void)prepare:(Settings)s date:(NSDate *)date {
    NSString *time=formatted(date,nil);
    NSString *full=formatted(date,@"EEEEyMMMMd");
    NSLocale *locale=NSLocale.currentLocale;
    NSArray *strings=@[[formatted(date,@"EEEE") uppercaseStringWithLocale:locale],
                       [formatted(date,@"yMMMMd") uppercaseStringWithLocale:locale],
                       [NSString stringWithFormat:@"· %@ ·",time],time,full,
                       [NSString stringWithFormat:@"%@  ·  %@",time,formatted(date,@"EMMMd")]];
    [self setAccessibilityElement:YES];
    [self setAccessibilityRole:NSAccessibilityStaticTextRole];
    [self setAccessibilityLabel:[NSString stringWithFormat:@"%@, %@",full,time]];
    NSMutableArray *rows=[NSMutableArray array], *positions=[NSMutableArray array];
    if (s.face!=3) self.outlines=nil;
    else if (!self.outlines) self.outlines=[NSMutableDictionary dictionary];
    double width=0, height=6;
    Line l;
    for (unsigned i=0; face_line(s.face,i,&l); i++) {
        NSFont *font=nil;
        if (l.source==3) font=[NSFont fontWithName:@"Georgia" size:l.points];
        if (l.source==0) font=[NSFont fontWithName:@"AvenirNext-DemiBold" size:l.points];
        if (!font) font=[NSFont systemFontOfSize:l.points weight:NSFontWeightMedium];
        NSDictionary *attrs=@{NSFontAttributeName:font,NSKernAttributeName:@(l.tracking),
            NSForegroundColorAttributeName:s.color?NSColor.blackColor:NSColor.whiteColor};
        NSAttributedString *row=[[NSAttributedString alloc] initWithString:strings[l.source] attributes:attrs];
        // Only rebuild the Orbit rows whose localized text changed.
        if (self.outlines && (!self.outlines[@(i)] || i>=self.rows.count ||
                              ![self.rows[i].string isEqualToString:row.string])) {
            CGFloat capHeight=l.source==0 ? 36 : l.source==1 ? 16 : 12;
            self.outlines[@(i)]=orbitText([row.string uppercaseStringWithLocale:locale],capHeight);
        }
        NSBezierPath *outline=self.outlines[@(i)];
        height+=l.gap;
        [positions addObject:@(height)];
        [rows addObject:row];
        width=MAX(width,ceil(outline ? NSWidth(outline.bounds) : row.size.width));
        height+=ceil(row.size.height);
    }
    self.rows=rows;
    self.positions=positions;
    self.stencil=s.face==0;
    self.natural=NSMakeSize(width+20,height+6);
}
- (void)drawRect:(NSRect)dirty {
    NSRectFillUsingOperation(self.bounds,NSCompositingOperationClear);
    CGFloat scale=self.bounds.size.width/self.natural.width;
    CGContextRef ctx=NSGraphicsContext.currentContext.CGContext;
    CGContextScaleCTM(ctx,scale,scale);
    for (NSUInteger i=0;i<self.rows.count;i++) {
        NSAttributedString *row=self.rows[i];
        CGFloat x=(self.natural.width-row.size.width)/2, y=[self.positions[i] doubleValue];
        NSBezierPath *outline=self.outlines[@(i)];
        if (outline) {
            NSRect bounds=outline.bounds;
            CGContextSaveGState(ctx);
            CGContextTranslateCTM(ctx,self.natural.width/2-NSMidX(bounds),y+row.size.height/2-NSMidY(bounds));
            NSColor *ink=[row attribute:NSForegroundColorAttributeName atIndex:0 effectiveRange:NULL];
            [ink setFill];
            [outline fill];
            CGContextRestoreGState(ctx);
            continue;
        }
        [row drawAtPoint:NSMakePoint(x,y)];
        // Cut alternating bridges through Latin capitals only. Leave other scripts intact.
        if (i || !self.stencil || ![row.string canBeConvertedToEncoding:NSASCIIStringEncoding]) continue;
        NSFont *font=[row attribute:NSFontAttributeName atIndex:0 effectiveRange:NULL];
        CGFloat top=y+font.ascender-font.capHeight;
        for (NSUInteger j=0;j<row.length;j++) {
            CGFloat start=[row attributedSubstringFromRange:NSMakeRange(0,j)].size.width;
            CGFloat end=[row attributedSubstringFromRange:NSMakeRange(0,j+1)].size.width;
            CGFloat mid=x+(start+end-5)/2;
            if (j%2)
                CGContextClearRect(ctx,CGRectMake(mid-2,top-2,4,font.capHeight*0.49));
            else
                CGContextClearRect(ctx,CGRectMake(x+start,top+font.capHeight*0.49,end-start,3.8));
        }
    }
}
@end

@interface Clock : NSObject <NSApplicationDelegate,NSWindowDelegate> {
    PreviewWindow *window;
    ClockView *view;
    NSPanel *panel;
    NSStatusItem *status;
    NSButton *showMenuIcon;
    NSSegmentedControl *face,*size,*color;
    NSTimer *timer;
    Settings saved,draft;
    BOOL editing,configured,sleeping;
}
@end

@implementation Clock
- (void)position {
    NSScreen *screen=hostScreen(draft);
    if (!screen) return;
    Settings local=draft.display==screenID(screen)?draft:centered(draft,screen);
    NSPoint origin=screen.frame.origin;
    NSRect area=NSOffsetRect(screen.visibleFrame,-origin.x,-origin.y);
    NSRect frame=fit_clock(local,area,view.natural.width,view.natural.height);
    [window setFrame:NSOffsetRect(frame,origin.x,origin.y) display:NO];
    [view setNeedsDisplay:YES];
}
- (void)moveTo:(NSPoint)p {
    NSScreen *screen=hostScreen(draft);
    for (NSScreen *candidate in NSScreen.screens)
        if (NSPointInRect(NSEvent.mouseLocation,candidate.frame) && NSEvent.pressedMouseButtons)
            screen=candidate;
    BOOL changed=draft.display!=screenID(screen);
    draft.display=screenID(screen);
    draft.x=p.x-NSMinX(screen.frame);
    draft.y=p.y-NSMinY(screen.frame);
    if (changed) [self refresh:nil]; else [self position];
}
- (void)refresh:(id)sender {
    [timer invalidate];
    timer=nil;
    NSScreen *screen=hostScreen(draft);
    if (sleeping || (!configured && !editing) || !screen || CGDisplayIsAsleep(screenID(screen))) return;
    NSDate *now=NSDate.date;
    [view prepare:draft date:now];
    [self position];
    NSDate *boundary=[now dateByAddingTimeInterval:next_tick(now.timeIntervalSince1970)];
    timer=[[NSTimer alloc] initWithFireDate:boundary interval:0 target:self selector:@selector(refresh:) userInfo:nil repeats:NO];
    [NSRunLoop.mainRunLoop addTimer:timer forMode:NSRunLoopCommonModes];
}
- (void)sleep:(id)sender { sleeping=YES; [self refresh:nil]; }
- (void)wake:(id)sender { sleeping=NO; [self refresh:nil]; }
- (void)change:(id)sender {
    draft.face=face.selectedSegment;
    draft.size=size.selectedSegment;
    draft.color=color.selectedSegment;
    [self refresh:nil];
}
- (void)reset:(id)sender {
    draft=centered(draft,NSScreen.screens.firstObject);
    [self refresh:nil];
}
- (void)showDesktopClock {
    editing=NO;
    [panel orderOut:nil];
    window.ignoresMouseEvents=YES;
    window.level=CGWindowLevelForKey(kCGDesktopWindowLevelKey)+1;
    draft=saved;
    [self refresh:nil];
    if (configured) [window orderFrontRegardless]; else [window orderOut:nil];
}
- (void)cancel:(id)sender { [self showDesktopClock]; }
- (BOOL)windowShouldClose:(NSWindow *)sender { [self cancel:nil]; return NO; }
- (void)done:(id)sender {
    Settings result=draft;
    NSScreen *screen=hostScreen(draft);
    result.display=screenID(screen);
    result.x=NSMidX(window.frame)-NSMinX(screen.frame);
    result.y=NSMidY(window.frame)-NSMinY(screen.frame);
    if (!save_settings(result)) {
        NSAlert *alert=[NSAlert new];
        alert.messageText=@"Couldn’t save your clock settings.";
        alert.informativeText=@"Check that your Application Support folder is writable.";
        [alert addButtonWithTitle:@"Retry"];
        [alert addButtonWithTitle:@"Cancel"];
        [alert beginSheetModalForWindow:panel completionHandler:^(NSModalResponse response){
            if (response==NSAlertFirstButtonReturn) [self done:nil]; else [self cancel:nil];
        }];
        return;
    }
    // Commit the menu preference only after the clock settings were saved.
    status.visible=showMenuIcon.state==NSControlStateValueOn;
    [NSUserDefaults.standardUserDefaults setBool:!status.visible forKey:@"HideMenuIcon"];
    saved=result;
    configured=YES;
    [self showDesktopClock];
}
- (void)edit:(id)sender {
    if (!editing) {
        editing=YES;
        draft=configured?saved:centered((Settings){.size=1},NSScreen.screens.firstObject);
        showMenuIcon.state=status.visible ? NSControlStateValueOn : NSControlStateValueOff;
        face.selectedSegment=draft.face;
        size.selectedSegment=draft.size;
        color.selectedSegment=draft.color;
        window.ignoresMouseEvents=NO;
        window.level=NSFloatingWindowLevel;
        [self refresh:nil];
        [window orderFrontRegardless];
        NSRect area=hostScreen(draft).visibleFrame;
        NSRect f=panel.frame;
        f.origin=NSMakePoint(NSMidX(area)-NSWidth(f)/2,NSMinY(area)+32);
        if (NSIntersectsRect(f,window.frame)) f.origin.y=NSMaxY(area)-NSHeight(f)-32;
        [panel setFrame:f display:NO];
    }
    [NSApp activateIgnoringOtherApps:YES];
    [panel makeKeyAndOrderFront:nil];
}
- (NSSegmentedControl *)picker:(NSString *)label options:(NSArray *)options y:(CGFloat)y {
    NSTextField *title=[NSTextField labelWithString:label];
    title.frame=NSMakeRect(22,y+3,64,22);
    [panel.contentView addSubview:title];
    NSSegmentedControl *picker=[NSSegmentedControl segmentedControlWithLabels:options
        trackingMode:NSSegmentSwitchTrackingSelectOne target:self action:@selector(change:)];
    picker.frame=NSMakeRect(88,y,322,30);
    picker.segmentDistribution=NSSegmentDistributionFillEqually;
    [picker setAccessibilityLabel:label];
    [panel.contentView addSubview:picker];
    return picker;
}
- (void)setupPanel {
    panel=[[NSPanel alloc] initWithContentRect:NSMakeRect(0,0,432,292)
        styleMask:NSWindowStyleMaskTitled|NSWindowStyleMaskClosable backing:NSBackingStoreBuffered defer:NO];
    panel.title=@"RupaClock";
    panel.delegate=self;
    panel.hidesOnDeactivate=NO;
    panel.level=NSFloatingWindowLevel+1;
    NSTextField *hint=[NSTextField labelWithString:@"Drag the clock to place it on your desktop."];
    hint.textColor=NSColor.secondaryLabelColor;
    hint.frame=NSMakeRect(22,254,340,20);
    [panel.contentView addSubview:hint];
    face=[self picker:@"Face" options:@[@"Stencil",@"Editorial",@"Compact",@"Orbit"] y:213];
    size=[self picker:@"Size" options:@[@"Small",@"Medium",@"Large"] y:173];
    color=[self picker:@"Text" options:@[@"White",@"Black"] y:133];
    showMenuIcon=[NSButton checkboxWithTitle:@"Show clock icon in menu bar" target:nil action:NULL];
    showMenuIcon.frame=NSMakeRect(20,96,238,24);
    [panel.contentView addSubview:showMenuIcon];
    NSButton *quit=[NSButton buttonWithTitle:@"Quit App" target:NSApp action:@selector(terminate:)];
    quit.frame=NSMakeRect(321,91,95,34);
    [panel.contentView addSubview:quit];
    NSTextField *restore=[NSTextField labelWithString:@"Reopen RupaClock in Finder to edit or quit."];
    restore.font=[NSFont systemFontOfSize:NSFont.smallSystemFontSize];
    restore.textColor=NSColor.secondaryLabelColor;
    restore.frame=NSMakeRect(22,68,340,20);
    [panel.contentView addSubview:restore];
    NSButton *reset=[NSButton buttonWithTitle:@"Reset Position" target:self action:@selector(reset:)];
    NSButton *cancel=[NSButton buttonWithTitle:@"Cancel" target:self action:@selector(cancel:)];
    NSButton *done=[NSButton buttonWithTitle:@"Done" target:self action:@selector(done:)];
    reset.frame=NSMakeRect(14,14,132,34);
    cancel.frame=NSMakeRect(244,14,84,34);
    done.frame=NSMakeRect(330,14,84,34);
    done.keyEquivalent=@"\r";
    cancel.keyEquivalent=@"\033";
    for (NSButton *button in @[reset,cancel,done]) [panel.contentView addSubview:button];
}
- (NSEvent *)key:(NSEvent *)event {
    if (!editing || panel.attachedSheet) return event;
    if (event.keyCode==53) { [self cancel:nil]; return nil; }
    if (!window.isKeyWindow) return event;
    NSPoint p=NSMakePoint(NSMidX(window.frame),NSMidY(window.frame));
    switch(event.keyCode) {
        case 36: [self done:nil]; return nil;
        case 123: p.x--; break;
        case 124: p.x++; break;
        case 125: p.y--; break;
        case 126: p.y++; break;
        default: return event;
    }
    [self moveTo:p];
    return nil;
}
- (void)applicationDidFinishLaunching:(NSNotification *)note {
    status=[NSStatusBar.systemStatusBar statusItemWithLength:NSSquareStatusItemLength];
    status.button.image=[NSImage imageWithSystemSymbolName:@"clock" accessibilityDescription:@"RupaClock"];
    NSMenu *menu=[NSMenu new];
    [menu addItemWithTitle:@"Edit Clock…" action:@selector(edit:) keyEquivalent:@""].target=self;
    [menu addItem:NSMenuItem.separatorItem];
    [menu addItemWithTitle:@"Quit RupaClock" action:@selector(terminate:) keyEquivalent:@"q"];
    status.menu=menu;
    window=[[PreviewWindow alloc] initWithContentRect:NSMakeRect(0,0,100,100)
        styleMask:NSWindowStyleMaskBorderless backing:NSBackingStoreBuffered defer:NO];
    window.opaque=NO;
    window.backgroundColor=NSColor.clearColor;
    window.hasShadow=NO;
    window.collectionBehavior=NSWindowCollectionBehaviorCanJoinAllSpaces|NSWindowCollectionBehaviorStationary|NSWindowCollectionBehaviorIgnoresCycle;
    view=[ClockView new];
    window.contentView=view;
    __weak Clock *owner=self;
    view.moveCenter=^(NSPoint p){ [owner moveTo:p]; };
    [NSEvent addLocalMonitorForEventsMatchingMask:NSEventMaskKeyDown handler:^NSEvent *(NSEvent *event){
        return [owner key:event];
    }];
    [self setupPanel];
    NSNotificationCenter *center=NSNotificationCenter.defaultCenter;
    for (NSString *name in @[NSSystemClockDidChangeNotification,NSSystemTimeZoneDidChangeNotification,
            NSCurrentLocaleDidChangeNotification,NSApplicationDidChangeScreenParametersNotification])
        [center addObserver:self selector:@selector(refresh:) name:name object:nil];
    center=NSWorkspace.sharedWorkspace.notificationCenter;
    [center addObserver:self selector:@selector(sleep:) name:NSWorkspaceScreensDidSleepNotification object:nil];
    [center addObserver:self selector:@selector(wake:) name:NSWorkspaceScreensDidWakeNotification object:nil];
    [center addObserver:self selector:@selector(wake:) name:NSWorkspaceDidWakeNotification object:nil];
    configured=load_settings(&saved);
    // Keep the menu preference when upgrading from the old bundle identifier.
    NSUserDefaults *defaults=NSUserDefaults.standardUserDefaults;
    if (configured && ![defaults objectForKey:@"HideMenuIcon"]) {
        NSNumber *hidden=[defaults persistentDomainForName:@"local.desktop-clock.widget"][@"HideMenuIcon"];
        if (hidden) [defaults setBool:hidden.boolValue forKey:@"HideMenuIcon"];
    }
    status.visible=!configured || ![defaults boolForKey:@"HideMenuIcon"];
    if (configured) [self showDesktopClock]; else [self edit:nil];
}
- (BOOL)applicationShouldHandleReopen:(NSApplication *)app hasVisibleWindows:(BOOL)flag {
    [self edit:nil];
    return NO;
}
@end

void run_clock(void) {
    @autoreleasepool {
        NSApplication *app=NSApplication.sharedApplication;
        [app setActivationPolicy:NSApplicationActivationPolicyAccessory];
        __attribute__((objc_precise_lifetime)) Clock *clock=[Clock new];
        app.delegate=clock;
        [app run];
    }
}
