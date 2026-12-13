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
static void checkMarkers(void) {
    NSCalendar *cal=[NSCalendar calendarWithIdentifier:NSCalendarIdentifierGregorian];
    cal.timeZone=[NSTimeZone timeZoneWithName:@"Europe/Berlin"];
    NSDate *first=[cal dateWithEra:1 year:2026 month:3 day:29 hour:0 minute:0 second:0 nanosecond:0];
    NSDate *next=[cal dateByAddingUnit:NSCalendarUnitDay value:1 toDate:first options:0];
    NSDate *limit=[cal dateByAddingUnit:NSCalendarUnitDay value:2 toDate:first options:0];
    NSMutableSet *days=[NSMutableSet set];
    markDays(days,cal,first,limit,[first dateByAddingTimeInterval:-60],next);
    assert(days.count==1 && [days containsObject:first]);
    markDays(days,cal,first,limit,first,[limit dateByAddingTimeInterval:60]);
    assert(days.count==2 && [days containsObject:next]);
    [days removeAllObjects];
    markDays(days,cal,first,limit,limit,limit);
    assert(!days.count);
    markDays(days,cal,first,limit,next,next);
    assert(days.count==1 && [days containsObject:next]);
}

static void checkToday(void) {
    NSCalendar *cal=NSCalendar.currentCalendar;
    NSDate *now=NSDate.date;
    NSDate *morning=briefingTime(cal,now,nil);
    assert([cal component:NSCalendarUnitHour fromDate:morning]==9);
    assert(!briefingTime(cal,now,morning));
    NSDate *tomorrow=[cal dateByAddingUnit:NSCalendarUnitDay value:1 toDate:now options:0];
    assert([cal isDate:briefingTime(cal,tomorrow,morning) inSameDayAsDate:tomorrow]);
    NSDate *end=[now dateByAddingTimeInterval:3600];
    assert([agendaTime(now,end,NO,now) isEqual:@"Now"]);
    assert([agendaTime(now,end,YES,now) isEqual:@"All day"]);
    assert(![agendaTime(now,end,NO,end) isEqual:@"Now"]);
    TodayPopup *popup=[TodayPopup new];
    NSMutableArray *rows=[NSMutableArray array];
    for (NSString *title in @[@"Anniversary",@"Team check-in",@"Lunch with Mia",@"Project review",
                              @"Dentist",@"Dinner with friends"]) {
        NSDate *start=[now dateByAddingTimeInterval:((NSInteger)rows.count-1)*3600];
        [rows addObject:@{@"title":title,@"allDay":@(!rows.count),@"start":start,
                          @"end":[start dateByAddingTimeInterval:3600]}];
    }
    NSScreen *screen=NSScreen.screens.firstObject;
    [popup present:rows message:nil screen:screen light:NO];
    assert(popup.panel.visible && !popup.panel.keyWindow && popup.timeout.valid);
    assert(NSContainsRect(screen.visibleFrame,popup.panel.frame));
    NSScrollView *list=(NSScrollView *)popup.panel.contentView.subviews.lastObject;
    assert(list.documentView.subviews.count==12 && NSHeight(list.documentView.frame)>NSHeight(list.frame));
    [popup present:nil message:@"Nothing scheduled today." screen:screen light:YES];
    assert(NSHeight(popup.panel.frame)<100);
    [popup.timeout fire];
    assert(!popup.panel && !popup.timeout);
}

int main(void) {
    @autoreleasepool {
        assert(strstr(getenv("HOME"),"/target/widget-test."));
        [NSApplication sharedApplication];
        [NSApp setActivationPolicy:NSApplicationActivationPolicyAccessory];
        checkBattery();
        checkMonth();
        checkMarkers();
        checkToday();
        Clock *c=[Clock new];
        [c applicationDidFinishLaunching:[NSNotification notificationWithName:NSApplicationDidFinishLaunchingNotification object:NSApp]];
        assert(preview(ClockView.class).ignoresMouseEvents && !preview(MonthView.class));
        [c edit:nil];
        NSArray<WidgetRow *> *rows=[c valueForKey:@"rows"];
        WidgetRow *clock=rows[ClockSlot], *calendar=rows[CalendarSlot], *battery=rows[BatterySlot];
        assert(clock.show.state && !calendar.show.state && !battery.show.state);
        assert(clock.style.numberOfItems==4 && calendar.style.numberOfItems==3 && battery.style.numberOfItems==3);
        NSButton *syncButton=[c valueForKey:@"calendarSyncButton"];
        assert(syncButton && !syncButton.enabled);
        assert(!calendar.style.enabled && !battery.style.enabled);
        [calendar.show performClick:nil];
        assert(syncButton.enabled && !c.sync.store);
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

        [c sleep:nil];
        assert(![c valueForKey:@"timer"]);
        [c wake:nil];
        assert([c valueForKey:@"timer"]);
        [c applicationWillTerminate:[NSNotification notificationWithName:NSApplicationWillTerminateNotification object:NSApp]];
        puts("PASS: today popup, calendar markers, battery states, calendar, upgrade, visibility, save, cancel and scheduling");
    }
}
