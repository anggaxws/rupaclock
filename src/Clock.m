#import <AppKit/AppKit.h>
#import <CoreGraphics/CoreGraphics.h>
#import "Orbit.h"

// Rust ABI. All model calls are synchronous on the main thread.
typedef struct { uint32_t display, face, size, color; double x,y; } Settings;
typedef struct { uint32_t source; double points,gap,tracking; } Line;
typedef struct { Settings widgets[3]; uint32_t visible; } Layout;
extern bool load_settings(Layout *);
extern bool save_settings(const Layout *);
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

#import "Widgets.h"
#import "Today.h"

@interface ClockView : WidgetView
@property(copy) NSArray<NSAttributedString *> *rows;
@property(copy) NSArray<NSNumber *> *positions;
@property BOOL stencil;
@property(strong) NSMutableDictionary<NSNumber *, NSBezierPath *> *outlines;
@end

@implementation ClockView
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
    [self startDrawing];
    CGContextRef ctx=NSGraphicsContext.currentContext.CGContext;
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

enum { ClockSlot, CalendarSlot, BatterySlot, WidgetCount };
static BOOL enabled(Layout layout, NSInteger index) {
    return (layout.visible & (1u<<index))!=0;
}

@interface WidgetRow : NSObject
@property(strong) NSButton *show, *reset;
@property(strong) NSPopUpButton *style, *size, *color;
@end

@implementation WidgetRow
- (void)configure:(Settings)s visible:(BOOL)visible {
    self.show.state=visible;
    [self.style selectItemAtIndex:s.face];
    [self.size selectItemAtIndex:s.size];
    [self.color selectItemAtIndex:s.color];
    self.style.enabled=self.size.enabled=self.color.enabled=self.reset.enabled=visible;
}
@end

@interface Clock : NSObject <NSApplicationDelegate,NSWindowDelegate> {
    PreviewWindow *windows[WidgetCount];
    WidgetView *views[WidgetCount];
    NSPanel *panel;
    NSButton *calendarSyncButton;
    TodayPopup *todayPopup;
    NSStatusItem *status;
    NSButton *showMenuIcon,*doneButton;
    NSArray<WidgetRow *> *rows;
    NSTimer *timer;
    NSDate *nextDay;
    CFRunLoopSourceRef powerSource;
    Layout saved,draft;
    BOOL editing,configured,sleeping;
}
@end

@implementation Clock
- (void)position:(NSInteger)i {
    Settings local=draft.widgets[i];
    NSScreen *screen=hostScreen(local);
    if (!screen || !views[i].natural.width) return;
    if (local.display!=screenID(screen)) local=centered(local,screen);
    NSPoint origin=screen.frame.origin;
    NSRect area=NSOffsetRect(screen.visibleFrame,-origin.x,-origin.y);
    NSSize natural=views[i].natural;
    NSRect frame=fit_clock(local,area,natural.width,natural.height);
    [windows[i] setFrame:NSOffsetRect(frame,origin.x,origin.y) display:NO];
    [views[i] setNeedsDisplay:YES];
}
- (void)move:(NSInteger)i to:(NSPoint)p {
    Settings *s=&draft.widgets[i];
    NSScreen *screen=hostScreen(*s);
    for (NSScreen *candidate in NSScreen.screens)
        if (NSPointInRect(NSEvent.mouseLocation,candidate.frame) && NSEvent.pressedMouseButtons)
            screen=candidate;
    BOOL changed=s->display!=screenID(screen);
    s->display=screenID(screen);
    s->x=p.x-NSMinX(screen.frame);
    s->y=p.y-NSMinY(screen.frame);
    if (changed) [self refresh:nil]; else [self position:i];
}
- (BOOL)active:(NSInteger)i {
    if (sleeping || (!configured && !editing) || !enabled(draft,i)) return NO;
    NSScreen *screen=hostScreen(draft.widgets[i]);
    return screen && !CGDisplayIsAsleep(screenID(screen));
}
- (void)update:(NSInteger)i date:(NSDate *)date {
    [views[i] prepare:draft.widgets[i] date:date];
    [self position:i];
}
- (void)batteryChanged {
    if ([self active:BatterySlot]) [self update:BatterySlot date:NSDate.date];
}
static void powerChanged(void *context) {
    @autoreleasepool { [(__bridge Clock *)context batteryChanged]; }
}
- (void)monitorPower:(BOOL)on {
    if (on && !powerSource) {
        powerSource=IOPSNotificationCreateRunLoopSource(powerChanged,(__bridge void *)self);
        if (powerSource) CFRunLoopAddSource(CFRunLoopGetMain(),powerSource,kCFRunLoopCommonModes);
    } else if (!on && powerSource) {
        CFRunLoopSourceInvalidate(powerSource);
        CFRelease(powerSource);
        powerSource=NULL;
    }
}
- (void)applicationWillTerminate:(NSNotification *)note {
    [self monitorPower:NO];
    [timer invalidate];
}
- (void)showToday:(id)sender {
    BOOL automatic=sender==nil;
    if (!todayPopup) todayPopup=[TodayPopup new];
    [todayPopup dismiss:nil];
    NSUInteger request=todayPopup.request;
    Settings settings=draft.widgets[CalendarSlot];
    NSScreen *screen=hostScreen(settings);
    BOOL light=settings.color==1;
    CalendarSync *sync=self.sync;
    if (!sync.ids.count || !sync.authorized) {
        if (!automatic) [todayPopup present:nil message:@"Enable Calendar Sync in Edit Widgets." screen:screen light:light];
        return;
    }
    NSDate *now=NSDate.date;
    [sync today:now completion:^(NSArray *items) {
        if (request!=self->todayPopup.request || self->sleeping || self.sync!=sync ||
            ![NSCalendar.currentCalendar isDateInToday:now]) return;
        if (automatic && !items.count) return;
        NSString *message=items?@"Nothing scheduled today.":@"Choose calendars in Calendar Sync.";
        [self->todayPopup present:items message:message screen:screen light:light];
    }];
}
- (void)toggleBriefing:(id)sender {
    NSUserDefaults *defaults=NSUserDefaults.standardUserDefaults;
    BOOL enable=![defaults boolForKey:@"DailyBriefing"];
    [defaults setBool:enable forKey:@"DailyBriefing"];
    if (!enable) [todayPopup dismiss:nil];
    [self refresh:nil];
}
// Share the clock's one-shot timer with the optional morning briefing.
- (void)refresh:(id)sender {
    BOOL tick=sender && sender==timer;
    [timer invalidate];
    timer=nil;
    NSDate *now=NSDate.date;
    NSDate *fire=nil;
    if ([self active:ClockSlot]) {
        [self update:ClockSlot date:now];
        fire=[now dateByAddingTimeInterval:next_tick(now.timeIntervalSince1970)];
    }
    if ([self active:CalendarSlot]) {
        if (!tick || !nextDay || [now compare:nextDay]!=NSOrderedAscending) {
            [self update:CalendarSlot date:now];
            NSCalendar *cal=NSCalendar.currentCalendar;
            NSDate *start=nil;
            NSTimeInterval duration=0;
            [cal rangeOfUnit:NSCalendarUnitDay startDate:&start interval:&duration forDate:now];
            nextDay=[start dateByAddingTimeInterval:duration];
        }
        if (!fire || [nextDay compare:fire]==NSOrderedAscending) fire=nextDay;
        NSUserDefaults *defaults=NSUserDefaults.standardUserDefaults;
        if (!editing && [defaults boolForKey:@"DailyBriefing"] && self.sync.ids.count) {
            NSDate *due=briefingTime(NSCalendar.currentCalendar,now,[defaults objectForKey:@"LastBriefing"]);
            if (due && [due compare:now]!=NSOrderedDescending && self.sync.authorized) {
                [defaults setObject:now forKey:@"LastBriefing"];
                [self showToday:nil];
            } else if (due && [due compare:now]==NSOrderedDescending && [due compare:fire]==NSOrderedAscending) {
                fire=due;
            }
        }
    } else {
        nextDay=nil;
        [todayPopup dismiss:nil];
    }
    BOOL battery=[self active:BatterySlot];
    [self monitorPower:battery];
    if (battery && !tick) [self batteryChanged];
    if (fire) {
        timer=[[NSTimer alloc] initWithFireDate:fire interval:0 target:self selector:@selector(refresh:) userInfo:nil repeats:NO];
        [NSRunLoop.mainRunLoop addTimer:timer forMode:NSRunLoopCommonModes];
    }
}
- (void)sleep:(id)sender { sleeping=YES; [self refresh:nil]; }
- (void)wake:(id)sender { sleeping=NO; [self refresh:nil]; }
- (void)syncRows {
    for (NSInteger i=0;i<WidgetCount;i++)
        [rows[i] configure:draft.widgets[i] visible:enabled(draft,i)];
    calendarSyncButton.enabled=enabled(draft,CalendarSlot);
    doneButton.enabled=draft.visible!=0;
    doneButton.toolTip=draft.visible?nil:@"Show at least one widget to save.";
}
- (void)change:(NSControl *)sender {
    NSInteger i=sender.tag;
    WidgetRow *row=rows[i];
    if (sender==row.show) {
        if (row.show.state==NSControlStateValueOn) draft.visible|=1u<<i;
        else draft.visible&=~(1u<<i);
        [self syncRows];
        [self displayLayout];
    } else {
        Settings *s=&draft.widgets[i];
        s->face=row.style.indexOfSelectedItem;
        s->size=row.size.indexOfSelectedItem;
        s->color=row.color.indexOfSelectedItem;
        if ([self active:i]) [self update:i date:NSDate.date];
    }
    [windows[i] orderFront:nil];
}
- (void)reset:(NSButton *)sender {
    NSInteger i=sender.tag;
    draft.widgets[i]=centered(draft.widgets[i],NSScreen.screens.firstObject);
    [self refresh:nil];
    [windows[i] orderFront:nil];
}
- (BOOL)isEditing { return editing; }
- (void)ensureWindow:(NSInteger)i {
    if (windows[i]) return;
    PreviewWindow *window=[[PreviewWindow alloc] initWithContentRect:NSMakeRect(0,0,100,100)
        styleMask:NSWindowStyleMaskBorderless backing:NSBackingStoreBuffered defer:NO];
    window.opaque=NO;
    window.backgroundColor=NSColor.clearColor;
    window.hasShadow=NO;
    window.collectionBehavior=NSWindowCollectionBehaviorCanJoinAllSpaces|NSWindowCollectionBehaviorStationary|NSWindowCollectionBehaviorIgnoresCycle;
    WidgetView *view;
    switch (i) {
        case ClockSlot: view=[ClockView new]; break;
        case CalendarSlot: view=[MonthView new]; break;
        case BatterySlot: view=[BatteryView new]; break;
        default: return;
    }
    window.contentView=view;
    __weak Clock *owner=self;
    view.moveCenter=^(NSPoint p){ if (owner && [owner isEditing]) [owner move:i to:p]; };
    windows[i]=window;
    views[i]=view;
}
- (void)displayLayout {
    for (NSInteger i=0;i<WidgetCount;i++) {
        if (!enabled(draft,i)) {
            [windows[i] orderOut:nil];
            windows[i]=nil;
            views[i]=nil;
            continue;
        }
        [self ensureWindow:i];
        if (!draft.widgets[i].display) {
            NSScreen *screen=NSScreen.screens.firstObject;
            Settings initial=centered(draft.widgets[i],screen);
            if (i==CalendarSlot) initial.x-=MIN(330,NSWidth(screen.visibleFrame)*0.32);
            if (i==BatterySlot) initial.x+=MIN(310,NSWidth(screen.visibleFrame)*0.32);
            draft.widgets[i]=initial;
        }
        windows[i].ignoresMouseEvents=!editing;
        windows[i].level=editing?NSFloatingWindowLevel:CGWindowLevelForKey(kCGDesktopWindowLevelKey)+1;
    }
    [self refresh:nil];
    for (NSInteger i=0;i<WidgetCount;i++) {
        if (enabled(draft,i)) [windows[i] orderFrontRegardless];
    }
}
- (void)showDesktopClock {
    editing=NO;
    [panel orderOut:nil];
    draft=saved;
    [self displayLayout];
}
- (void)cancel:(id)sender { [self showDesktopClock]; }
- (BOOL)windowShouldClose:(NSWindow *)sender { [self cancel:nil]; return NO; }
- (void)done:(id)sender {
    if (!draft.visible) return;
    Layout result=draft;
    for (NSInteger i=0;i<WidgetCount;i++) {
        if (!enabled(result,i)) continue;
        Settings *s=&result.widgets[i];
        NSScreen *screen=hostScreen(*s);
        if (!screen || s->display!=screenID(screen)) continue;
        s->x=NSMidX(windows[i].frame)-NSMinX(screen.frame);
        s->y=NSMidY(windows[i].frame)-NSMinY(screen.frame);
    }
    if (!save_settings(&result)) {
        NSAlert *alert=[NSAlert new];
        alert.messageText=@"Couldn’t save your widget settings.";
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
        if (!panel) [self setupPanel];
        editing=YES;
        Settings normal={.size=1};
        draft=configured?saved:(Layout){.widgets={normal,normal,normal},.visible=1};
        showMenuIcon.state=status.visible ? NSControlStateValueOn : NSControlStateValueOff;
        [self displayLayout];
        NSInteger first=0;
        while (first<WidgetCount-1 && !enabled(draft,first)) first++;
        [self syncRows];
        NSRect area=hostScreen(draft.widgets[first]).visibleFrame;
        NSRect f=panel.frame;
        f.origin=NSMakePoint(NSMidX(area)-NSWidth(f)/2,NSMinY(area)+20);
        if (NSIntersectsRect(f,windows[first].frame))
            f.origin.x=NSMaxX(area)-NSWidth(f)-20;
        [panel setFrame:[panel constrainFrameRect:f toScreen:hostScreen(draft.widgets[first])] display:NO];
    }
    [NSApp activateIgnoringOtherApps:YES];
    [panel makeKeyAndOrderFront:nil];
}
- (NSPopUpButton *)picker:(NSString *)label options:(NSArray *)options frame:(NSRect)frame slot:(NSInteger)i {
    NSPopUpButton *picker=[[NSPopUpButton alloc] initWithFrame:frame pullsDown:NO];
    [picker addItemsWithTitles:options];
    picker.tag=i;
    picker.target=self;
    picker.action=@selector(change:);
    [picker setAccessibilityLabel:label];
    [panel.contentView addSubview:picker];
    return picker;
}
- (void)setupPanel {
    panel=[[NSPanel alloc] initWithContentRect:NSMakeRect(0,0,534,322)
        styleMask:NSWindowStyleMaskTitled|NSWindowStyleMaskClosable backing:NSBackingStoreBuffered defer:NO];
    panel.title=@"RupaClock";
    panel.delegate=self;
    panel.hidesOnDeactivate=NO;
    panel.level=NSFloatingWindowLevel+1;
    NSTextField *hint=[NSTextField labelWithString:@"Check the widgets you want, then drag each one into place."];
    hint.textColor=NSColor.secondaryLabelColor;
    hint.frame=NSMakeRect(20,284,500,20);
    [panel.contentView addSubview:hint];
    NSArray *headers=@[@"Show",@"Style",@"Size",@"Text",@"Position"];
    CGFloat columns[]={20,134,249,351,441};
    for (NSInteger j=0;j<headers.count;j++) {
        NSTextField *header=[NSTextField labelWithString:headers[j]];
        header.font=[NSFont systemFontOfSize:12 weight:NSFontWeightSemibold];
        header.frame=NSMakeRect(columns[j],252,88,18);
        [panel.contentView addSubview:header];
    }
    NSArray *names=@[@"Clock",@"Calendar",@"Battery"];
    NSArray *styles=@[@[@"Stencil",@"Editorial",@"Compact",@"Orbit"],
                      @[@"Month",@"Week",@"Today"],@[@"Classic",@"Ring",@"Compact"]];
    NSMutableArray *controls=[NSMutableArray array];
    for (NSInteger i=0;i<WidgetCount;i++) {
        WidgetRow *row=[WidgetRow new];
        CGFloat y=215-i*40;
        NSString *name=names[i];
        row.show=[NSButton checkboxWithTitle:name target:self action:@selector(change:)];
        row.show.tag=i;
        row.show.frame=NSMakeRect(18,y+3,108,23);
        [panel.contentView addSubview:row.show];
        row.style=[self picker:[name stringByAppendingString:@" style"] options:styles[i]
                         frame:NSMakeRect(127,y,107,28) slot:i];
        row.size=[self picker:[name stringByAppendingString:@" size"] options:@[@"Small",@"Medium",@"Large"]
                        frame:NSMakeRect(242,y,94,28) slot:i];
        row.color=[self picker:[name stringByAppendingString:@" text color"] options:@[@"White",@"Black"]
                         frame:NSMakeRect(344,y,82,28) slot:i];
        row.reset=[NSButton buttonWithTitle:@"Reset" target:self action:@selector(reset:)];
        row.reset.tag=i;
        row.reset.frame=NSMakeRect(434,y-1,86,32);
        row.reset.toolTip=[NSString stringWithFormat:@"Center %@ on the primary display",name];
        [row.reset setAccessibilityLabel:row.reset.toolTip];
        [panel.contentView addSubview:row.reset];
        [controls addObject:row];
    }
    rows=controls;
    showMenuIcon=[NSButton checkboxWithTitle:@"Show clock icon in menu bar" target:nil action:NULL];
    showMenuIcon.frame=NSMakeRect(20,96,238,24);
    [panel.contentView addSubview:showMenuIcon];
    calendarSyncButton=[NSButton buttonWithTitle:@"Calendar Sync…" target:self action:@selector(showCalendars:)];
    calendarSyncButton.frame=NSMakeRect(263,91,157,34);
    [panel.contentView addSubview:calendarSyncButton];
    NSButton *quit=[NSButton buttonWithTitle:@"Quit App" target:NSApp action:@selector(terminate:)];
    quit.frame=NSMakeRect(423,91,95,34);
    [panel.contentView addSubview:quit];
    NSTextField *restore=[NSTextField labelWithString:@"Reopen RupaClock in Finder to edit or quit."];
    restore.font=[NSFont systemFontOfSize:NSFont.smallSystemFontSize];
    restore.textColor=NSColor.secondaryLabelColor;
    restore.frame=NSMakeRect(22,68,340,20);
    [panel.contentView addSubview:restore];
    NSButton *cancel=[NSButton buttonWithTitle:@"Cancel" target:self action:@selector(cancel:)];
    NSButton *done=[NSButton buttonWithTitle:@"Done" target:self action:@selector(done:)];
    cancel.frame=NSMakeRect(338,14,84,34);
    done.frame=NSMakeRect(432,14,84,34);
    doneButton=done;
    done.keyEquivalent=@"\r";
    cancel.keyEquivalent=@"\033";
    for (NSButton *button in @[cancel,done]) [panel.contentView addSubview:button];
}
- (CalendarSync *)sync {
    return ((MonthView *)views[CalendarSlot]).sync;
}
- (void)selectCalendar:(NSMenuItem *)item {
    NSMutableArray *ids=self.sync.ids.mutableCopy;
    NSString *identifier=item.representedObject;
    if (!identifier) [ids removeAllObjects];
    else if ([ids containsObject:identifier]) [ids removeObject:identifier];
    else [ids addObject:identifier];
    [todayPopup dismiss:nil];
    if (!ids.count) [NSUserDefaults.standardUserDefaults removeObjectForKey:@"DailyBriefing"];
    [self.sync selectIDs:ids];
}
- (void)showCalendars:(id)sender {
    NSMenu *menu=[NSMenu new];
    if (!self.sync.store || !self.sync.authorized) {
        [menu addItemWithTitle:@"Connect Apple Calendar…" action:@selector(connectCalendar:) keyEquivalent:@""].target=self;
    } else {
        [menu addItemWithTitle:@"Mark dates from" action:NULL keyEquivalent:@""];
        for (EKCalendar *c in self.sync.choices) {
            NSString *title=[NSString stringWithFormat:@"%@ — %@",c.title,c.source.title];
            NSMenuItem *item=[menu addItemWithTitle:title action:@selector(selectCalendar:) keyEquivalent:@""];
            item.target=self;
            item.representedObject=c.calendarIdentifier;
            item.state=[self.sync.ids containsObject:c.calendarIdentifier]?NSControlStateValueOn:NSControlStateValueOff;
        }
    }
    if (self.sync.ids.count && self.sync.authorized) {
        [menu addItem:NSMenuItem.separatorItem];
        [menu addItemWithTitle:@"Today’s Agenda" action:@selector(showToday:) keyEquivalent:@""].target=self;
        NSMenuItem *daily=[menu addItemWithTitle:@"Show agenda at 9 AM" action:@selector(toggleBriefing:) keyEquivalent:@""];
        daily.target=self;
        daily.state=[NSUserDefaults.standardUserDefaults boolForKey:@"DailyBriefing"]?NSControlStateValueOn:NSControlStateValueOff;
    }
    if (self.sync.store || self.sync.ids.count) {
        [menu addItem:NSMenuItem.separatorItem];
        [menu addItemWithTitle:@"Disconnect" action:@selector(selectCalendar:) keyEquivalent:@""].target=self;
    }
    [menu popUpMenuPositioningItem:nil atLocation:NSZeroPoint inView:calendarSyncButton];
}
- (void)connectCalendar:(id)sender {
    [NSApp activateIgnoringOtherApps:YES];
    __weak Clock *owner=self;
    [self.sync connect:^(BOOL granted) {
        Clock *clock=owner;
        if (!clock || !clock->panel.visible || !clock->calendarSyncButton.enabled) return;
        if (granted) { [clock showCalendars:nil]; return; }
        NSAlert *alert=[NSAlert new];
        alert.messageText=@"Calendar access is off";
        alert.informativeText=@"Allow RupaClock full access in System Settings → Privacy & Security → Calendars, then reconnect.";
        [alert runModal];
    }];
}
- (NSEvent *)key:(NSEvent *)event {
    if (!editing || panel.attachedSheet) return event;
    if (event.keyCode==53) { [self cancel:nil]; return nil; }
    NSInteger i=0;
    while (i<WidgetCount && !windows[i].isKeyWindow) i++;
    if (i==WidgetCount) return event;
    PreviewWindow *window=windows[i];
    NSPoint p=NSMakePoint(NSMidX(window.frame),NSMidY(window.frame));
    switch(event.keyCode) {
        case 36: [self done:nil]; return nil;
        case 123: p.x--; break;
        case 124: p.x++; break;
        case 125: p.y--; break;
        case 126: p.y++; break;
        default: return event;
    }
    [self move:i to:p];
    return nil;
}
- (void)applicationDidFinishLaunching:(NSNotification *)note {
    status=[NSStatusBar.systemStatusBar statusItemWithLength:NSSquareStatusItemLength];
    status.button.image=[NSImage imageWithSystemSymbolName:@"clock" accessibilityDescription:@"RupaClock"];
    NSMenu *menu=[NSMenu new];
    [menu addItemWithTitle:@"Today’s Agenda" action:@selector(showToday:) keyEquivalent:@""].target=self;
    [menu addItemWithTitle:@"Edit Widgets…" action:@selector(edit:) keyEquivalent:@""].target=self;
    [menu addItem:NSMenuItem.separatorItem];
    [menu addItemWithTitle:@"Quit RupaClock" action:@selector(terminate:) keyEquivalent:@"q"];
    status.menu=menu;
    __weak Clock *owner=self;
    [NSEvent addLocalMonitorForEventsMatchingMask:NSEventMaskKeyDown handler:^NSEvent *(NSEvent *event){
        return [owner key:event];
    }];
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
