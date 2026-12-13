// Run this in a logged-in macOS session using tests/widgets.sh.
// Link to the actual Rust layout codec, with an isolated home for the test process.
#import "../src/Clock.m"
#include <assert.h>

static NSWindow *preview(Class cls) {
    for (NSWindow *w in NSApp.windows)
        if (w.visible && [w.contentView isKindOfClass:cls]) return w;
    return nil;
}
static void checkBattery(void) {
    BatteryView *v=[BatteryView new];
    [v readPower:nil];
    assert(v.percent==-1);
    NSMutableDictionary *input=[@{@kIOPSCurrentCapacityKey:@39,@kIOPSMaxCapacityKey:@50,
        @kIOPSIsChargingKey:@YES} mutableCopy];
    [v readPower:input];
    assert(v.percent==78 && [v.state isEqual:@"Charging"]);
    input[@kIOPSIsChargingKey]=@NO;
    [v readPower:input];
    assert([v.state isEqual:@"On battery"]);
    input[@kIOPSPowerSourceStateKey]=@kIOPSACPowerValue;
    [v readPower:input];
    assert([v.state isEqual:@"Plugged in"]);
    input[@kIOPSCurrentCapacityKey]=@50;
    [v readPower:input];
    assert(v.percent==100 && [v.state isEqual:@"Fully charged"]);
    input[@kIOPSMaxCapacityKey]=@0;
    [v readPower:input];
    assert(v.percent==-1);
}
static void checkMonth(void) {
    MonthView *v=[MonthView new];
    NSCalendar *cal=NSCalendar.currentCalendar;
    if (![cal.calendarIdentifier isEqual:NSCalendarIdentifierGregorian]) return;
    NSDate *leap=[cal dateWithEra:1 year:2024 month:2 day:29 hour:12 minute:0 second:0 nanosecond:0];
    [v prepare:(Settings){0} date:leap];
    assert(v.days==29 && v.today==29 && v.labels.count==36);
    assert(v.firstColumn==(5+7-cal.firstWeekday)%7);
    [v prepare:(Settings){0} date:[cal dateByAddingUnit:NSCalendarUnitDay value:1 toDate:leap options:0]];
    assert(v.days==31 && v.today==1);
    [v prepare:(Settings){.face=WeekStrip} date:leap];
    assert(v.labels.count==14 && v.days==7);
    for (NSInteger i=0;i<7;i++) {
        NSDate *day=[cal dateByAddingUnit:NSCalendarUnitDay value:i+1-v.today toDate:leap options:0];
        NSInteger n=[cal component:NSCalendarUnitDay fromDate:day];
        assert([v.labels[7+i] isEqual:[NSNumberFormatter localizedStringFromNumber:@(n) numberStyle:NSNumberFormatterNoStyle]]);
    }
    [v prepare:(Settings){.face=TodayCard} date:leap];
    assert(v.labels.count==1 && v.weekday.length>0);
}
static GlassButton *control(NSView *view, SEL action, NSInteger tag) {
    for (NSView *child in view.subviews) {
        if ([child isKindOfClass:GlassButton.class] && [(GlassButton *)child action]==action &&
            child.tag==tag) return (GlassButton *)child;
        GlassButton *found=control(child,action,tag);
        if (found) return found;
    }
    return nil;
}
static void checkGlass(Clock *clock, WidgetRow *row) {
    [clock edit:nil];
    [row.style selectItemAtIndex:3];
    [row.size selectItemAtIndex:1];
    [clock change:row.style];
    [clock done:nil];
    NSWindow *window=preview(GlassCalendar.class);
    assert(window && !window.ignoresMouseEvents);
    GlassCalendar *v=(GlassCalendar *)window.contentView;
    assert([v.store.file.path hasPrefix:NSProcessInfo.processInfo.environment[@"HOME"]]);
    NSCalendar *greg=[NSCalendar calendarWithIdentifier:NSCalendarIdentifierGregorian];
    NSDate *sample=[greg dateWithEra:1 year:2026 month:12 day:13 hour:12 minute:0 second:0 nanosecond:0];
    [v prepare:(Settings){.face=3,.size=1} date:sample];
    assert([dayKey(greg,v.selection) isEqual:@"2026-12-13"]);
    [control(v,@selector(navigate:),1) performClick:nil];
    assert([dayKey(greg,v.selection) isEqual:@"2027-01-13"]);
    [control(v,@selector(switchTab:),3) performClick:nil];
    assert([dayKey(greg,v.selection) isEqual:@"2026-12-13"]);
    NSArray *titles=@[@"Evening Run",@"Widget UI Review",@"Sync with Design Team"];
    int hours[]={18,10,14};
    for (int i=0;i<3;i++) {
        [control(v,@selector(toggleAdd:),1) performClick:nil];
        assert(v.adding);
        assert(v.titleField.window==window && v.timeField.window==window);
        v.titleField.stringValue=titles[i];
        v.timeField.dateValue=[greg dateBySettingHour:hours[i] minute:i==2?30:0 second:0 ofDate:sample options:0];
        [control(v,@selector(addEvent:),0) performClick:nil];
        assert(!v.adding);
    }
    assert(v.store.events.count==3 && [v.store.events[0][@"title"] isEqual:titles[1]]);
    [control(v,@selector(toggleEvent:),0) performClick:nil];
    AgendaStore *persisted=[AgendaStore new];
    assert([persisted.events[0][@"done"] boolValue]);
    if (getenv("RUPA_PREVIEW")) {
        [v layoutSubtreeIfNeeded];
        NSBitmapImageRep *image=[v bitmapImageRepForCachingDisplayInRect:v.bounds];
        [v cacheDisplayInRect:v.bounds toBitmapImageRep:image];
        assert([[image representationUsingType:NSBitmapImageFileTypePNG properties:@{}]
            writeToFile:@"target/glass.png" atomically:YES]);
    }
    CGFloat top=NSMaxY(window.frame);
    [control(v,@selector(switchTab:),GlassWeek) performClick:nil];
    assert(fabs(NSMaxY(window.frame)-top)<2);
    assert(v.mode==GlassWeek && !control(v,@selector(chooseDate:),7));
    [control(v,@selector(navigate:),1) performClick:nil];
    assert([dayKey(greg,v.selection) isEqual:@"2026-12-20"]);
    [control(v,@selector(chooseDate:),1) performClick:nil];
    assert(!control(v,@selector(toggleEvent:),0));
    [control(v,@selector(switchTab:),GlassAgenda) performClick:nil];
    GlassButton *entry=control(v,@selector(toggleEvent:),1);
    assert(entry && !control(v,@selector(chooseDate:),0));
    [v deleteEvent:[entry.menu itemAtIndex:0]];
    assert([AgendaStore new].events.count==2);
    [clock edit:nil];
    [row.style selectItemAtIndex:MonthGrid];
    [clock change:row.style];
    [clock done:nil];
    assert(preview(MonthView.class).ignoresMouseEvents && !preview(GlassCalendar.class));
}

int main(void) {
    @autoreleasepool {
        assert(strstr(getenv("HOME"),"/target/widget-test."));
        [NSApplication sharedApplication];
        [NSApp setActivationPolicy:NSApplicationActivationPolicyAccessory];
        checkBattery();
        checkMonth();
        Clock *c=[Clock new];
        [c applicationDidFinishLaunching:[NSNotification notificationWithName:NSApplicationDidFinishLaunchingNotification object:NSApp]];
        assert(preview(ClockView.class).ignoresMouseEvents && !preview(MonthView.class));
        [c edit:nil];
        NSArray<WidgetRow *> *rows=[c valueForKey:@"rows"];
        WidgetRow *clock=rows[ClockSlot], *calendar=rows[CalendarSlot], *battery=rows[BatterySlot];
        assert(clock.show.state && !calendar.show.state && !battery.show.state);
        assert(clock.style.numberOfItems==4 && calendar.style.numberOfItems==4 && battery.style.numberOfItems==3);
        assert(!calendar.style.enabled && !battery.style.enabled);
        [calendar.show performClick:nil];
        assert(preview(MonthView.class) && !preview(MonthView.class).ignoresMouseEvents);
        [calendar.style selectItemAtIndex:WeekStrip];
        [calendar.size selectItemAtIndex:2];
        [c change:calendar.style];
        [battery.show performClick:nil];
        [battery.style selectItemAtIndex:RingBattery];
        [battery.color selectItemAtIndex:1];
        [c change:battery.style];
        assert(preview(BatteryView.class));
        [c done:nil];
        Layout layout={0};
        assert(load_settings(&layout) && layout.visible==7);
        assert(layout.widgets[CalendarSlot].size==2 && layout.widgets[ClockSlot].face==3);
        assert(layout.widgets[CalendarSlot].face==WeekStrip && layout.widgets[BatterySlot].face==RingBattery);
        assert(preview(BatteryView.class).ignoresMouseEvents);
        [c edit:nil];
        [clock.show performClick:nil];
        assert(!preview(ClockView.class));
        NSTimer *midnight=[c valueForKey:@"timer"];
        assert(midnight && [midnight.fireDate isEqual:[c valueForKey:@"nextDay"]]);
        [calendar.show performClick:nil];
        assert(![c valueForKey:@"timer"]);
        [battery.show performClick:nil];
        assert(![[c valueForKey:@"doneButton"] isEnabled]);
        [c cancel:nil];
        assert(preview(ClockView.class) && preview(MonthView.class) && preview(BatteryView.class));
        for (unsigned mask=1;mask<=7;mask++) {
            [c edit:nil];
            for (int i=0;i<3;i++) {
                if (rows[i].show.state!=((mask>>i)&1)) [rows[i].show performClick:nil];
            }
            [c done:nil];
            assert(load_settings(&layout) && layout.visible==mask);
            assert(layout.widgets[ClockSlot].face==3 && layout.widgets[ClockSlot].size==1);
            assert(layout.widgets[CalendarSlot].face==WeekStrip && layout.widgets[CalendarSlot].size==2);
            assert(layout.widgets[BatterySlot].face==RingBattery && layout.widgets[BatterySlot].color==1);
            assert(!!preview(ClockView.class)==!!(mask&1));
            assert(!!preview(MonthView.class)==!!(mask&2));
            assert(!!preview(BatteryView.class)==!!(mask&4));
        }
        [c edit:nil];
        [calendar.style selectItemAtIndex:TodayCard];
        [c change:calendar.style];
        [battery.style selectItemAtIndex:CompactBattery];
        [c change:battery.style];
        assert(((MonthView *)preview(MonthView.class).contentView).style==TodayCard);
        assert(((BatteryView *)preview(BatteryView.class).contentView).style==CompactBattery);
        [c cancel:nil];
        [c edit:nil];
        assert(calendar.style.indexOfSelectedItem==WeekStrip);
        assert(battery.style.indexOfSelectedItem==RingBattery);
        [c cancel:nil];
        checkGlass(c,calendar);
        [c sleep:nil];
        assert(![c valueForKey:@"timer"]);
        [c wake:nil];
        assert([c valueForKey:@"timer"]);
        [c applicationWillTerminate:[NSNotification notificationWithName:NSApplicationWillTerminateNotification object:NSApp]];
        puts("PASS: glass calendar and local events, battery states, calendar, upgrade, visibility, save, cancel and scheduling");
    }
}
