#import <QuartzCore/QuartzCore.h>

// Local calendar dates are stored as civil dates, so a change of time zone
// cannot move a personal reminder to a different day.
static NSString *dayKey(NSCalendar *calendar, NSDate *date) {
    NSDateComponents *c=[calendar components:NSCalendarUnitYear|NSCalendarUnitMonth|NSCalendarUnitDay fromDate:date];
    return [NSString stringWithFormat:@"%04ld-%02ld-%02ld",(long)c.year,(long)c.month,(long)c.day];
}

@interface AgendaStore : NSObject
@property(copy) NSArray<NSDictionary *> *events;
@property(copy) NSURL *file;
@property BOOL unreadable;
@end

@implementation AgendaStore
- (instancetype)init {
    if ((self=[super init])) {
        NSString *home=NSProcessInfo.processInfo.environment[@"HOME"] ?: NSHomeDirectory();
        _file=[NSURL fileURLWithPath:[home stringByAppendingPathComponent:@"Library/Application Support/RupaClock/events.plist"]];
        _events=@[];
        if ([NSFileManager.defaultManager fileExistsAtPath:_file.path]) {
            NSArray *items=[NSArray arrayWithContentsOfURL:_file];
            _unreadable=items==nil;
            for (NSDictionary *item in items) {
                if (![item isKindOfClass:NSDictionary.class] ||
                    ![item[@"date"] isKindOfClass:NSString.class] || [item[@"date"] length]!=10 ||
                    ![item[@"time"] isKindOfClass:NSString.class] ||
                    ![item[@"title"] isKindOfClass:NSString.class] ||
                    ![item[@"done"] isKindOfClass:NSNumber.class]) {
                    _unreadable=YES;
                    break;
                }
            }
            if (!_unreadable) _events=items;
        }
    }
    return self;
}
- (BOOL)save:(NSArray *)items {
    if (self.unreadable) return NO;
    NSArray *sorted=[items sortedArrayUsingDescriptors:@[
        [NSSortDescriptor sortDescriptorWithKey:@"date" ascending:YES],
        [NSSortDescriptor sortDescriptorWithKey:@"time" ascending:YES]]];
    if (![NSFileManager.defaultManager createDirectoryAtURL:self.file.URLByDeletingLastPathComponent
        withIntermediateDirectories:YES attributes:nil error:NULL]) return NO;
    if (![sorted writeToURL:self.file atomically:YES]) return NO;
    self.events=sorted;
    return YES;
}
@end

@interface GlassCanvas : NSView
@property BOOL highlight;
@end
@implementation GlassCanvas
- (BOOL)isFlipped { return YES; }
- (void)drawRect:(NSRect)dirty {
    if (!self.highlight) return;
    NSGradient *shine=[[NSGradient alloc] initWithColorsAndLocations:
        [NSColor colorWithWhite:1 alpha:0.16],0.0,
        [NSColor colorWithWhite:1 alpha:0.05],0.38,
        [NSColor colorWithWhite:1 alpha:0.01],1.0,nil];
    [shine drawInRect:self.bounds angle:55];
}
@end

// Borderless buttons retain native keyboard focus, accessibility and hit testing.
@interface GlassButton : NSButton
@property BOOL hovered, selectedDate, today, dot, event, done, accent;
@property(copy) NSString *trailing;
@property(strong) NSDate *date;
@property(strong) NSColor *ink;
@property(strong) NSTrackingArea *tracking;
@end
static NSColor *coral(void) {
    return [NSColor colorWithSRGBRed:1 green:69./255 blue:58./255 alpha:1];
}
static void rounded(NSRect frame, CGFloat radius, NSColor *fill) {
    [fill setFill];
    [[NSBezierPath bezierPathWithRoundedRect:frame xRadius:radius yRadius:radius] fill];
}
@implementation GlassButton
- (BOOL)acceptsFirstMouse:(NSEvent *)event { return YES; }
- (void)updateTrackingAreas {
    [super updateTrackingAreas];
    if (self.tracking) [self removeTrackingArea:self.tracking];
    self.tracking=[[NSTrackingArea alloc] initWithRect:NSZeroRect
        options:NSTrackingMouseEnteredAndExited|NSTrackingActiveAlways|NSTrackingInVisibleRect
        owner:self userInfo:nil];
    [self addTrackingArea:self.tracking];
}
- (void)mouseEntered:(NSEvent *)event { self.hovered=YES; self.needsDisplay=YES; }
- (void)mouseExited:(NSEvent *)event { self.hovered=NO; self.needsDisplay=YES; }
- (BOOL)isFlipped { return YES; }
- (void)drawRect:(NSRect)dirty {
    CGFloat w=NSWidth(self.bounds), h=NSHeight(self.bounds);
    NSColor *ink=self.ink;
    BOOL hover=self.hovered || self.highlighted;
    if (self.event) {
        if (hover) rounded(self.bounds,6,[ink colorWithAlphaComponent:0.08]);
        rounded(NSMakeRect(5,9,2,13),1,self.done?[ink colorWithAlphaComponent:0.22]:coral());
        NSMutableParagraphStyle *style=[NSMutableParagraphStyle new];
        style.lineBreakMode=NSLineBreakByTruncatingTail;
        NSDictionary *attrs=@{NSFontAttributeName:[NSFont systemFontOfSize:11 weight:NSFontWeightMedium],
            NSForegroundColorAttributeName:[ink colorWithAlphaComponent:0.56]};
        CGFloat width=ceil([self.trailing sizeWithAttributes:attrs].width);
        [self.trailing drawAtPoint:NSMakePoint(w-width-8,8) withAttributes:attrs];
        [self.title drawInRect:NSMakeRect(16,7,w-width-34,18) withAttributes:@{
            NSFontAttributeName:[NSFont systemFontOfSize:12 weight:NSFontWeightMedium],
            NSForegroundColorAttributeName:[ink colorWithAlphaComponent:self.done?0.42:0.95],
            NSParagraphStyleAttributeName:style,
            NSStrikethroughStyleAttributeName:@(self.done?NSUnderlineStyleSingle:0)}];
        return;
    }
    NSPoint center=NSMakePoint(w/2,self.action==@selector(chooseDate:)?17:h/2);
    if (self.today && self.selectedDate) {
        rounded(NSMakeRect(center.x-17.5,center.y-17.5,35,35),17.5,[ink colorWithAlphaComponent:0.8]);
        rounded(NSMakeRect(center.x-16,center.y-16,32,32),16,NSColor.darkGrayColor);
    }
    if (self.accent) rounded(self.bounds,8,coral());
    else if (hover && self.action==@selector(switchTab:)) rounded(self.bounds,6,[ink colorWithAlphaComponent:0.1]);
    else if (self.today || self.selectedDate || hover)
        rounded(NSMakeRect(center.x-14,center.y-14,28,28),14,
            self.today?coral():[ink colorWithAlphaComponent:self.selectedDate?0.2:0.10]);
    if (self.dot) rounded(NSMakeRect(center.x-2,35,4,4),2,self.today?coral():[ink colorWithAlphaComponent:0.64]);
    drawLabel(self.title,center,w-2,self.font,(self.today||self.accent)?NSColor.whiteColor:ink);
}
@end

enum { GlassMonth, GlassWeek, GlassAgenda };

@interface GlassCalendar : WidgetView <NSTextFieldDelegate>
@property(strong) NSVisualEffectView *backdrop;
@property(strong) GlassCanvas *canvas;
@property(strong) NSCalendar *calendar;
@property(strong) NSDate *selection,*today;
@property(strong) AgendaStore *store;
@property NSInteger mode;
@property BOOL adding;
@property(strong) NSTextField *titleField;
@property(strong) NSDatePicker *timeField;
@property(copy) void (^resizeWidget)(void);
@end

@implementation GlassCalendar
- (instancetype)initWithFrame:(NSRect)frame {
    if ((self=[super initWithFrame:frame])) {
        _store=[AgendaStore new];
        _backdrop=[NSVisualEffectView new];
        _backdrop.blendingMode=NSVisualEffectBlendingModeBehindWindow;
        _backdrop.material=NSVisualEffectMaterialHUDWindow;
        _backdrop.state=NSVisualEffectStateActive;
        _backdrop.wantsLayer=YES;
        _backdrop.layer.masksToBounds=YES;
        [self addSubview:_backdrop];
        _canvas=[GlassCanvas new];
        _canvas.highlight=YES;
        _canvas.wantsLayer=YES;
        _canvas.layer.masksToBounds=YES;
        _canvas.layer.cornerRadius=24;
        _canvas.layer.borderWidth=1;
        _canvas.layer.borderColor=[NSColor colorWithWhite:1 alpha:0.24].CGColor;
        [self addSubview:_canvas];
        _titleField=[NSTextField textFieldWithString:@""];
        _titleField.placeholderString=@"New event…";
        _titleField.delegate=self;
        _titleField.target=self;
        _titleField.action=@selector(addEvent:);
        [_titleField setAccessibilityLabel:@"Event title"];
        _timeField=[NSDatePicker new];
        _timeField.datePickerStyle=NSDatePickerStyleTextField;
        _timeField.datePickerElements=NSDatePickerElementFlagHourMinute;
        _timeField.font=[NSFont systemFontOfSize:12];
        [_timeField setAccessibilityLabel:@"Event time"];
    }
    return self;
}
- (void)setFrameSize:(NSSize)size {
    [super setFrameSize:size];
    if (!self.natural.width) return;
    self.backdrop.frame=self.bounds;
    self.backdrop.layer.cornerRadius=24*size.width/self.natural.width;
    if (!size.width || !size.height) return;
    self.canvas.frame=self.bounds;
    self.canvas.bounds=NSMakeRect(0,0,self.natural.width,self.natural.height);
}
- (NSView *)hitTest:(NSPoint)point {
    NSView *hit=[super hitTest:point];
    if (hit==self.canvas || hit==self.backdrop ||
        ([hit isKindOfClass:NSTextField.class] && ![(NSTextField *)hit isEditable])) return self;
    return hit;
}
- (void)prepare:(Settings)s date:(NSDate *)date {
    [super prepare:s date:date];
    [self setAccessibilityElement:NO];
    self.calendar=[NSCalendar calendarWithIdentifier:NSCalendarIdentifierGregorian];
    self.calendar.locale=NSLocale.currentLocale;
    self.calendar.firstWeekday=NSCalendar.currentCalendar.firstWeekday;
    if (!self.selection || (!self.adding && [self.calendar isDate:self.selection inSameDayAsDate:self.today]))
        self.selection=date;
    self.today=date;
    BOOL light=s.color==1;
    self.appearance=[NSAppearance appearanceNamed:light?NSAppearanceNameAqua:NSAppearanceNameDarkAqua];
    self.backdrop.material=light?NSVisualEffectMaterialPopover:NSVisualEffectMaterialHUDWindow;
    self.canvas.layer.backgroundColor=light?[NSColor colorWithWhite:1 alpha:0.68].CGColor:
        [NSColor colorWithSRGBRed:0.08 green:0.09 blue:0.13 alpha:0.56].CGColor;
    [self rebuild];
}
- (GlassButton *)button:(NSString *)title frame:(NSRect)rect action:(SEL)action tag:(NSInteger)tag {
    GlassButton *b=[[GlassButton alloc] initWithFrame:rect];
    b.title=title;
    b.bordered=NO;
    b.target=self;
    b.action=action;
    b.tag=tag;
    b.ink=self.ink;
    b.font=[NSFont systemFontOfSize:12 weight:NSFontWeightMedium];
    if (action!=@selector(toggleEvent:)) [self.canvas addSubview:b];
    return b;
}
- (void)label:(NSString *)text frame:(NSRect)rect font:(NSFont *)font alpha:(CGFloat)alpha {
    NSTextField *label=[NSTextField labelWithString:text];
    label.font=font;
    label.alignment=NSTextAlignmentCenter;
    label.textColor=[self.ink colorWithAlphaComponent:alpha];
    label.frame=rect;
    [self.canvas addSubview:label];
}
- (void)divider:(CGFloat)y {
    NSBox *rule=[[NSBox alloc] initWithFrame:NSMakeRect(16,y,310,1)];
    rule.boxType=NSBoxSeparator;
    [self.canvas addSubview:rule];
}
- (void)rebuild {
    for (NSView *child in self.canvas.subviews.copy) [child removeFromSuperview];
    NSString *month=[formatted(self.selection,@"LLLL") uppercaseStringWithLocale:NSLocale.currentLocale];
    NSFont *font=[NSFont fontWithName:@"AvenirNext-Bold" size:13] ?: [NSFont boldSystemFontOfSize:13];
    NSTextField *heading=[NSTextField labelWithString:@""];
    heading.attributedStringValue=[[NSAttributedString alloc] initWithString:month attributes:@{
        NSFontAttributeName:font,NSKernAttributeName:@2.4,NSForegroundColorAttributeName:self.ink}];
    heading.frame=NSMakeRect(16,20,MIN(171,ceil(heading.fittingSize.width)),21);
    [self.canvas addSubview:heading];
    [self label:formatted(self.selection,@"y") frame:NSMakeRect(NSMaxX(heading.frame)+4,22,48,17)
        font:[NSFont systemFontOfSize:11 weight:NSFontWeightMedium] alpha:0.6];
    NSArray *icons=@[@"‹",@"›",self.adding?@"×":@"+"];
    for (NSInteger i=0;i<3;i++) {
        GlassButton *b=[self button:icons[i] frame:NSMakeRect(237+i*30,12,28,28)
            action:i==2?@selector(toggleAdd:):@selector(navigate:) tag:i?1:-1];
        b.font=[NSFont systemFontOfSize:i==2?21:25 weight:NSFontWeightLight];
        [b setAccessibilityLabel:i==2?(self.adding?@"Close form":@"Add event"):(i?@"Next":@"Previous")];
    }
    NSArray *tabs=@[@"Month",@"Week",@"Agenda",@"Today"];
    CGFloat x[]={14,74,126,283};
    for (NSInteger i=0;i<4;i++) {
        GlassButton *tab=[self button:tabs[i] frame:NSMakeRect(x[i],48,46,24)
            action:@selector(switchTab:) tag:i];
        tab.font=[NSFont systemFontOfSize:11 weight:NSFontWeightSemibold];
        tab.ink=[self.ink colorWithAlphaComponent:i==self.mode?1:0.52];
    }
    [self divider:77];
    CGFloat y=88;
    if (self.adding) {
        [self label:formatted(self.selection,@"EEEEyMMMMd") frame:NSMakeRect(16,y,310,17)
            font:[NSFont systemFontOfSize:11 weight:NSFontWeightMedium] alpha:0.75];
        y+=20;
        self.titleField.frame=NSMakeRect(16,y,153,26);
        self.timeField.frame=NSMakeRect(176,y,96,26);
        [self.canvas addSubview:self.titleField];
        [self.canvas addSubview:self.timeField];
        [self button:@"Add" frame:NSMakeRect(279,y,47,26) action:@selector(addEvent:) tag:0].accent=YES;
        y+=38;
    }
    if (self.mode!=GlassAgenda) {
        y=[self drawDaysFrom:y];
        [self divider:y];
        y+=9;
    }
    y+=[self buildListAt:y];
    self.natural=NSMakeSize(342,y+14);
    [self setFrameSize:self.frame.size];
}
- (CGFloat)drawDaysFrom:(CGFloat)y {
    NSCalendar *cal=self.calendar;
    NSDate *first=self.selection;
    BOOL week=self.mode==GlassWeek;
    if (!week) [cal rangeOfUnit:NSCalendarUnitMonth startDate:&first interval:NULL forDate:self.selection];
    NSInteger offset=([cal component:NSCalendarUnitWeekday fromDate:first]+7-cal.firstWeekday)%7;
    NSInteger count=week?7:(([cal rangeOfUnit:NSCalendarUnitDay inUnit:NSCalendarUnitMonth forDate:first].length+offset+6)/7)*7;
    NSDate *start=[cal dateByAddingUnit:NSCalendarUnitDay value:-offset toDate:first options:0];
    NSSet *keys=[NSSet setWithArray:[self.store.events valueForKey:@"date"]];
    NSArray *symbols=cal.veryShortStandaloneWeekdaySymbols;
    for (NSInteger i=0;i<7;i++)
        [self label:symbols[(cal.firstWeekday-1+i)%7] frame:NSMakeRect(17+i*44,y,44,16)
            font:[NSFont systemFontOfSize:10 weight:NSFontWeightMedium] alpha:0.48];
    y+=18;
    for (NSInteger i=0;i<count;i++) {
        NSDate *day=[cal dateByAddingUnit:NSCalendarUnitDay value:i toDate:start options:0];
        BOOL outside=!week && ![cal isDate:day equalToDate:self.selection toUnitGranularity:NSCalendarUnitMonth];
        NSInteger n=[cal component:NSCalendarUnitDay fromDate:day];
        GlassButton *b=[self button:[@(n) stringValue] frame:NSMakeRect(18+i%7*44,y+i/7*40,42,40)
            action:@selector(chooseDate:) tag:i];
        b.today=[cal isDate:day inSameDayAsDate:self.today];
        b.selectedDate=[cal isDate:day inSameDayAsDate:self.selection];
        b.dot=[keys containsObject:dayKey(cal,day)];
        b.ink=[self.ink colorWithAlphaComponent:outside?0.34:0.93];
        b.font=[NSFont monospacedDigitSystemFontOfSize:12 weight:b.today?NSFontWeightSemibold:NSFontWeightMedium];
        b.date=day;
        [b setAccessibilityLabel:[NSDateFormatter localizedStringFromDate:day dateStyle:NSDateFormatterFullStyle timeStyle:NSDateFormatterNoStyle]];
    }
    return y+count/7*40+8;
}
- (CGFloat)buildListAt:(CGFloat)y {
    NSString *key=dayKey(self.calendar,self.selection);
    BOOL agenda=self.mode==GlassAgenda;
    GlassCanvas *list=[GlassCanvas new];
    CGFloat height=0;
    for (NSUInteger i=0;i<self.store.events.count;i++) {
        NSDictionary *event=self.store.events[i];
        if (!agenda && ![event[@"date"] isEqual:key]) continue;
        GlassButton *b=[self button:event[@"title"] frame:NSMakeRect(0,height,306,31)
            action:@selector(toggleEvent:) tag:i];
        b.event=YES;
        b.done=[event[@"done"] boolValue];
        b.trailing=agenda?[NSString stringWithFormat:@"%@ · %@",event[@"date"],event[@"time"]]:event[@"time"];
        b.toolTip=[NSString stringWithFormat:@"%@ — %@",event[@"title"],b.trailing];
        [b setAccessibilityLabel:b.toolTip];
        NSMenu *menu=[NSMenu new];
        NSMenuItem *remove=[menu addItemWithTitle:@"Delete Event" action:@selector(deleteEvent:) keyEquivalent:@""];
        remove.tag=i;
        remove.target=self;
        b.menu=menu;
        [list addSubview:b];
        height+=33;
    }
    if (!height) {
        [self label:self.store.unreadable?@"Couldn’t read events":@"No events" frame:NSMakeRect(16,y+7,310,19)
             font:[NSFont systemFontOfSize:12] alpha:0.52];
        return 32;
    }
    list.frame=NSMakeRect(0,0,310,height);
    NSScrollView *scroll=[[NSScrollView alloc] initWithFrame:NSMakeRect(16,y,310,MIN(height,144))];
    scroll.drawsBackground=NO;
    scroll.hasVerticalScroller=YES;
    scroll.scrollerStyle=NSScrollerStyleOverlay;
    scroll.autohidesScrollers=YES;
    scroll.documentView=list;
    [self.canvas addSubview:scroll];
    return NSHeight(scroll.frame);
}
- (void)redraw {
    [self rebuild];
    if (self.resizeWidget) self.resizeWidget();
}
- (void)chooseDate:(GlassButton *)sender {
    self.selection=sender.date;
    [self redraw];
}
- (void)switchTab:(GlassButton *)sender {
    if (sender.tag==3) {
        self.selection=self.today;
        if (self.mode==GlassAgenda) self.mode=GlassMonth;
    }
    else self.mode=sender.tag;
    [self redraw];
}
- (void)navigate:(GlassButton *)sender {
    BOOL week=self.mode==GlassWeek;
    self.selection=[self.calendar dateByAddingUnit:week?NSCalendarUnitDay:NSCalendarUnitMonth
        value:sender.tag*(week?7:1) toDate:self.selection options:0];
    [self redraw];
}
- (void)toggleAdd:(id)sender {
    self.adding=!self.adding;
    if (self.adding)
        self.timeField.dateValue=[self.calendar dateBySettingHour:16 minute:0 second:0 ofDate:self.selection options:0];
    [self redraw];
    if (self.adding) {
        [NSApp activateIgnoringOtherApps:YES];
        [self.window makeKeyWindow];
        [self.window makeFirstResponder:self.titleField];
    }
}
- (BOOL)commit:(NSArray *)events {
    if ([self.store save:events]) return YES;
    NSAlert *alert=[NSAlert new];
    alert.messageText=@"Couldn’t save the event.";
    alert.informativeText=@"Check the RupaClock folder in Application Support. Your existing events have been preserved.";
    [alert beginSheetModalForWindow:self.window completionHandler:nil];
    return NO;
}
- (void)addEvent:(id)sender {
    NSString *title=[self.titleField.stringValue stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
    if (!title.length) { [self.window makeFirstResponder:self.titleField]; return; }
    NSDateComponents *t=[self.calendar components:NSCalendarUnitHour|NSCalendarUnitMinute fromDate:self.timeField.dateValue];
    NSString *time=[NSString stringWithFormat:@"%02ld:%02ld",(long)t.hour,(long)t.minute];
    NSDictionary *event=@{@"date":dayKey(self.calendar,self.selection),@"time":time,@"title":title,@"done":@NO};
    if (![self commit:[self.store.events arrayByAddingObject:event]]) return;
    self.titleField.stringValue=@"";
    self.adding=NO;
    [self redraw];
}
- (void)toggleEvent:(GlassButton *)sender {
    NSMutableArray *events=self.store.events.mutableCopy;
    NSMutableDictionary *item=[events[sender.tag] mutableCopy];
    item[@"done"]=@(!sender.done);
    events[sender.tag]=item;
    if ([self commit:events]) [self redraw];
}
- (void)deleteEvent:(NSMenuItem *)sender {
    NSMutableArray *events=self.store.events.mutableCopy;
    [events removeObjectAtIndex:sender.tag];
    if ([self commit:events]) [self redraw];
}
@end
