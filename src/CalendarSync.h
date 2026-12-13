#import <EventKit/EventKit.h>

// Clip to the visible range before expanding multi-day events. Midnight
// belongs to the next day only when the event continues past it.
static void markDays(NSMutableSet *days, NSCalendar *cal, NSDate *first, NSDate *limit,
                     NSDate *start, NSDate *end) {
    if ([start compare:limit]!=NSOrderedAscending || [end compare:start]==NSOrderedAscending) return;
    if ([start isEqual:end] && [start compare:first]!=NSOrderedAscending) {
        [days addObject:[cal startOfDayForDate:start]];
        return;
    }
    NSDate *day=[cal startOfDayForDate:[first laterDate:start]];
    NSDate *stop=[limit earlierDate:end];
    while (day && [day compare:stop]==NSOrderedAscending) {
        [days addObject:day];
        day=[cal dateByAddingUnit:NSCalendarUnitDay value:1 toDate:day options:0];
    }
}

@interface CalendarSync : NSObject
@property(strong) EKEventStore *store;
@property(copy) NSArray<NSString *> *ids;
@property(copy) NSSet<NSDate *> *days;
@property(copy) void (^changed)(void);
@property(strong) NSDate *first,*limit;
@property(strong) NSCalendar *calendar;
@property(strong) NSOperationQueue *queue;
@property NSUInteger revision;
@end

@implementation CalendarSync
- (BOOL)authorized {
    EKAuthorizationStatus status=[EKEventStore authorizationStatusForEntityType:EKEntityTypeEvent];
    if (@available(macOS 14.0,*)) return status==EKAuthorizationStatusFullAccess;
    return status==EKAuthorizationStatusAuthorized;
}
- (instancetype)init {
    if ((self=[super init])) {
        _ids=[NSUserDefaults.standardUserDefaults stringArrayForKey:@"GlassCalendars"] ?: @[];
        _days=[NSSet set];
        [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(active:)
            name:NSApplicationDidBecomeActiveNotification object:nil];
    }
    return self;
}
- (void)active:(NSNotification *)note {
    if (self.ids.count && (self.store!=nil)!=self.authorized) [self reload];
}
- (void)openStore {
    if (self.store) return;
    self.store=[EKEventStore new];
    [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(storeChanged:)
        name:EKEventStoreChangedNotification object:self.store];
}
- (void)storeChanged:(NSNotification *)note {
    dispatch_async(dispatch_get_main_queue(), ^{
        if (note.object==self.store && self.ids.count) [self reload];
    });
}
- (void)connect:(void (^)(BOOL))completion {
    [self openStore];
    if (self.authorized) { completion(YES); return; }
    void (^reply)(BOOL,NSError *)=^(BOOL granted,NSError *error) {
        dispatch_async(dispatch_get_main_queue(), ^{
            if (!granted || self.ids.count) [self reload];
            completion(granted && self.authorized);
        });
    };
    if (@available(macOS 14.0,*)) [self.store requestFullAccessToEventsWithCompletion:reply];
    else [self.store requestAccessToEntityType:EKEntityTypeEvent completion:reply];
}
- (NSArray<EKCalendar *> *)choices {
    if (!self.store || !self.authorized) return @[];
    return [self.store calendarsForEntityType:EKEntityTypeEvent];
}
- (void)selectIDs:(NSArray *)ids {
    self.ids=ids;
    [NSUserDefaults.standardUserDefaults setObject:ids forKey:@"GlassCalendars"];
    [self reload];
}
- (void)showFrom:(NSDate *)date count:(NSInteger)count calendar:(NSCalendar *)cal {
    NSDate *first=[cal startOfDayForDate:date];
    NSDate *limit=[cal dateByAddingUnit:NSCalendarUnitDay value:count toDate:first options:0];
    if ([self.first isEqual:first] && [self.limit isEqual:limit] &&
        [self.calendar.timeZone isEqual:cal.timeZone]) return;
    self.first=first;
    self.limit=limit;
    self.calendar=cal.copy;
    [self reload];
}
- (NSArray *)selectedCalendars {
    NSMutableArray *selected=[NSMutableArray array];
    for (EKCalendar *c in self.choices)
        if ([self.ids containsObject:c.calendarIdentifier]) [selected addObject:c];
    return selected;
}
// Only materialize titles on a user request or an enabled daily reminder.
- (void)today:(NSDate *)now completion:(void (^)(NSArray *))completion {
    NSArray *selected=self.selectedCalendars;
    if (!selected.count || !self.queue) { completion(nil); return; }
    NSCalendar *cal=NSCalendar.currentCalendar;
    NSDate *first=[cal startOfDayForDate:now];
    NSDate *limit=[cal dateByAddingUnit:NSCalendarUnitDay value:1 toDate:first options:0];
    EKEventStore *store=self.store;
    NSUInteger revision=self.revision;
    __weak CalendarSync *owner=self;
    [self.queue addOperationWithBlock:^{
        NSPredicate *query=[store predicateForEventsWithStartDate:first endDate:limit calendars:selected];
        NSMutableArray *rows=[NSMutableArray array];
        for (EKEvent *e in [store eventsMatchingPredicate:query]) {
            if (e.status==EKEventStatusCanceled || !e.startDate || !e.endDate) continue;
            [rows addObject:@{@"start":e.startDate,@"end":e.endDate,@"allDay":@(e.isAllDay),
                @"title":e.title.length?e.title:@"Untitled"}];
        }
        [rows sortUsingDescriptors:@[[NSSortDescriptor sortDescriptorWithKey:@"allDay" ascending:NO],
                                    [NSSortDescriptor sortDescriptorWithKey:@"start" ascending:YES]]];
        dispatch_async(dispatch_get_main_queue(), ^{
            CalendarSync *sync=owner;
            if (sync && sync.revision==revision && sync.authorized) completion(rows);
        });
    }];
}
- (void)reload {
    NSUInteger revision=++self.revision;
    [self.queue cancelAllOperations];
    self.days=[NSSet set];
    if (self.changed) self.changed();
    if (!self.ids.count || !self.authorized) {
        if (self.store) [NSNotificationCenter.defaultCenter removeObserver:self
            name:EKEventStoreChangedNotification object:self.store];
        self.store=nil;
        return;
    }
    [self openStore];
    NSArray *selected=self.selectedCalendars;
    if (!selected.count || !self.first) return;
    NSCalendar *cal=self.calendar.copy;
    NSDate *start=self.first,*end=self.limit;
    if (!self.queue) {
        self.queue=[NSOperationQueue new];
        self.queue.maxConcurrentOperationCount=1;
        self.queue.qualityOfService=NSQualityOfServiceUtility;
    }
    EKEventStore *store=self.store;
    __weak CalendarSync *owner=self;
    [self.queue addOperationWithBlock:^{
        NSPredicate *query=[store predicateForEventsWithStartDate:start endDate:end calendars:selected];
        NSMutableSet *days=[NSMutableSet set];
        for (EKEvent *e in [store eventsMatchingPredicate:query]) {
            if (e.status==EKEventStatusCanceled || !e.startDate || !e.endDate) continue;
            markDays(days,cal,start,end,e.startDate,e.endDate);
        }
        dispatch_async(dispatch_get_main_queue(), ^{
            CalendarSync *sync=owner;
            if (!sync || revision!=sync.revision) return;
            sync.days=sync.authorized?days:[NSSet set];
            if (sync.changed) sync.changed();
        });
    }];
}
@end
