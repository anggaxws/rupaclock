#import "CalendarSync.h"
#import <IOKit/ps/IOPowerSources.h>
#import <IOKit/ps/IOPSKeys.h>

// All widget views draw into the same transparent, flipped coordinate system.
@interface WidgetView : NSView
@property NSSize natural;
@property(copy) void (^moveCenter)(NSPoint);
@property uint32_t style;
@property NSPoint offset;
@property(strong) NSColor *ink;
- (void)prepare:(Settings)s date:(NSDate *)date;
@end

@implementation WidgetView
- (BOOL)isFlipped { return YES; }
- (BOOL)acceptsFirstResponder { return YES; }
- (BOOL)acceptsFirstMouse:(NSEvent *)event { return YES; }
- (void)mouseDown:(NSEvent *)event {
    [self.window makeKeyAndOrderFront:nil];
    NSPoint p=NSEvent.mouseLocation;
    self.offset=NSMakePoint(p.x-NSMidX(self.window.frame),p.y-NSMidY(self.window.frame));
}
- (void)mouseDragged:(NSEvent *)event {
    NSPoint p=NSEvent.mouseLocation;
    self.moveCenter(NSMakePoint(p.x-self.offset.x,p.y-self.offset.y));
}
- (void)prepare:(Settings)s date:(NSDate *)date {
    self.style=s.face;
    self.ink=s.color?NSColor.blackColor:NSColor.whiteColor;
    [self setAccessibilityElement:YES];
    [self setAccessibilityRole:NSAccessibilityStaticTextRole];
}
- (void)startDrawing {
    NSRectFillUsingOperation(self.bounds,NSCompositingOperationClear);
    CGFloat scale=NSWidth(self.bounds)/self.natural.width;
    CGContextScaleCTM(NSGraphicsContext.currentContext.CGContext,scale,scale);
}
@end

static void drawLabel(NSString *text, NSPoint center, CGFloat maxWidth, NSFont *font, NSColor *ink) {
    NSDictionary *attrs=@{NSFontAttributeName:font, NSForegroundColorAttributeName:ink};
    NSSize size=[text sizeWithAttributes:attrs];
    CGFloat scale=MIN(1,maxWidth/MAX(1,size.width));
    CGContextRef ctx=NSGraphicsContext.currentContext.CGContext;
    CGContextSaveGState(ctx);
    CGContextTranslateCTM(ctx,center.x,center.y);
    CGContextScaleCTM(ctx,scale,scale);
    [text drawAtPoint:NSMakePoint(-size.width/2,-size.height/2) withAttributes:attrs];
    CGContextRestoreGState(ctx);
}

enum { MonthGrid, WeekStrip, TodayCard };
enum { ClassicBattery, RingBattery, CompactBattery };

@interface MonthView : WidgetView
@property(strong) CalendarSync *sync;
@property(copy) NSString *title, *weekday;
@property(copy) NSArray<NSString *> *labels;
@property NSInteger firstColumn, days, today;
@end

@implementation MonthView
- (void)prepare:(Settings)s date:(NSDate *)date {
    [super prepare:s date:date];
    NSCalendar *calendar=NSCalendar.currentCalendar;
    if (!self.sync) {
        self.sync=[CalendarSync new];
        __weak MonthView *owner=self;
        self.sync.changed=^{ owner.needsDisplay=YES; };
    }
    self.title=formatted(date,@"yMMMM");
    [self setAccessibilityLabel:[@"Calendar, " stringByAppendingString:formatted(date,@"EEEEyMMMMd")]];
    if (self.style==TodayCard) {
        [self.sync showFrom:date count:1 calendar:calendar];
        self.weekday=formatted(date,@"EEEE");
        self.labels=@[formatted(date,@"d")];
        self.natural=NSMakeSize(190,138);
        return;
    }
    NSDate *first=nil;
    if (self.style==WeekStrip) {
        NSInteger column=([calendar component:NSCalendarUnitWeekday fromDate:date]+7-calendar.firstWeekday)%7;
        first=[calendar dateByAddingUnit:NSCalendarUnitDay value:-column toDate:date options:0];
        self.firstColumn=0;
        self.days=7;
        self.today=column+1;
        self.title=formatted(date,@"EEEEMMMd");
        self.natural=NSMakeSize(252,96);
    } else {
        [calendar rangeOfUnit:NSCalendarUnitMonth startDate:&first interval:NULL forDate:date];
        self.firstColumn=([calendar component:NSCalendarUnitWeekday fromDate:first]+7-calendar.firstWeekday)%7;
        self.days=[calendar rangeOfUnit:NSCalendarUnitDay inUnit:NSCalendarUnitMonth forDate:date].length;
        self.today=[calendar component:NSCalendarUnitDay fromDate:date];
        self.natural=NSMakeSize(252,238);
    }
    [self.sync showFrom:first count:self.days calendar:calendar];
    NSArray *symbols=calendar.veryShortStandaloneWeekdaySymbols;
    NSMutableArray *labels=[NSMutableArray array];
    for (NSInteger i=0;i<7;i++) [labels addObject:symbols[(calendar.firstWeekday-1+i)%7]];
    for (NSInteger day=1;day<=self.days;day++) {
        NSInteger number=day;
        if (self.style==WeekStrip) {
            NSDate *cell=[calendar dateByAddingUnit:NSCalendarUnitDay value:day-1 toDate:first options:0];
            number=[calendar component:NSCalendarUnitDay fromDate:cell];
        }
        [labels addObject:[NSNumberFormatter localizedStringFromNumber:@(number) numberStyle:NSNumberFormatterNoStyle]];
    }
    self.labels=labels;
}
- (void)drawRect:(NSRect)dirty {
    [self startDrawing];
    if (self.style==TodayCard) {
        if (self.sync.days.count) {
            [self.ink setFill];
            [[NSBezierPath bezierPathWithOvalInRect:NSMakeRect(92.5,99,5,5)] fill];
        }
        drawLabel(self.weekday,NSMakePoint(95,16),178,[NSFont systemFontOfSize:17 weight:NSFontWeightSemibold],self.ink);
        drawLabel(self.labels.firstObject,NSMakePoint(95,65),178,[NSFont systemFontOfSize:72 weight:NSFontWeightBold],self.ink);
        drawLabel(self.title,NSMakePoint(95,119),178,[NSFont systemFontOfSize:16 weight:NSFontWeightMedium],self.ink);
        return;
    }
    drawLabel(self.title,NSMakePoint(126,19),236,[NSFont systemFontOfSize:20 weight:NSFontWeightBold],self.ink);
    NSFont *small=[NSFont systemFontOfSize:12 weight:NSFontWeightSemibold];
    NSFont *numbers=[NSFont monospacedDigitSystemFontOfSize:15 weight:NSFontWeightMedium];
    for (NSInteger i=0;i<7;i++)
        drawLabel(self.labels[i],NSMakePoint(24+i*34,48),30,small,[self.ink colorWithAlphaComponent:0.76]);
    for (NSInteger day=1;day<=self.days;day++) {
        NSInteger slot=self.firstColumn+day-1;
        NSPoint center=NSMakePoint(24+slot%7*34,75+slot/7*29);
        NSColor *ink=self.ink;
        if (day==self.today) {
            [ink setFill];
            [[NSBezierPath bezierPathWithOvalInRect:NSMakeRect(center.x-13,center.y-13,26,26)] fill];
            ink=[ink isEqual:NSColor.whiteColor]?NSColor.blackColor:NSColor.whiteColor;
        }
        drawLabel(self.labels[day+6],center,26,numbers,ink);
        if (self.sync.days.count) {
            NSDate *date=[self.sync.calendar dateByAddingUnit:NSCalendarUnitDay value:day-1
                toDate:self.sync.first options:0];
            if ([self.sync.days containsObject:date]) {
                [ink setFill];
                [[NSBezierPath bezierPathWithOvalInRect:NSMakeRect(center.x-1.5,center.y+8,3,3)] fill];
            }
        }
    }
}
@end

static NSDictionary *internalBattery(void) {
    CFTypeRef info=IOPSCopyPowerSourcesInfo();
    if (!info) return nil;
    NSArray *sources=CFBridgingRelease(IOPSCopyPowerSourcesList(info));
    NSDictionary *battery=nil;
    for (id source in sources) {
        NSDictionary *description=(__bridge NSDictionary *)IOPSGetPowerSourceDescription(info,(__bridge CFTypeRef)source);
        if ([description[@kIOPSTypeKey] isEqual:@kIOPSInternalBatteryType]) {
            battery=[description copy];
            break;
        }
    }
    CFRelease(info);
    return battery;
}

@interface BatteryView : WidgetView
@property NSInteger percent;
@property(copy) NSString *state;
@end

@implementation BatteryView
- (void)readPower:(NSDictionary *)battery {
    NSNumber *capacity=battery[@kIOPSCurrentCapacityKey];
    double maximum=[battery[@kIOPSMaxCapacityKey] doubleValue];
    self.percent=-1;
    if (!battery) self.state=@"No internal battery";
    else if (!capacity || maximum<=0 || capacity.doubleValue<0) self.state=@"Battery unavailable";
    else {
        self.percent=lround(MIN(100,capacity.doubleValue*100/maximum));
        if ([battery[@kIOPSIsChargingKey] boolValue]) self.state=@"Charging";
        else if ([battery[@kIOPSPowerSourceStateKey] isEqual:@kIOPSACPowerValue])
            self.state=self.percent==100?@"Fully charged":@"Plugged in";
        else self.state=@"On battery";
    }
    [self setAccessibilityLabel:self.percent<0?self.state:
        [NSString stringWithFormat:@"Battery %ld%%, %@",(long)self.percent,self.state]];
}
- (void)prepare:(Settings)s date:(NSDate *)date {
    [super prepare:s date:date];
    [self readPower:internalBattery()];
    if (self.percent<0) self.natural=NSMakeSize(184,40);
    else if (self.style==RingBattery) self.natural=NSMakeSize(144,144);
    else if (self.style==CompactBattery) self.natural=NSMakeSize(204,38);
    else self.natural=NSMakeSize(184,68);
}
- (void)drawRect:(NSRect)dirty {
    [self startDrawing];
    NSString *level=[NSString stringWithFormat:@"%ld%%",(long)self.percent];
    if (self.percent<0) {
        drawLabel(self.state,NSMakePoint(92,20),178,[NSFont systemFontOfSize:14 weight:NSFontWeightMedium],self.ink);
        return;
    }
    if (self.style==RingBattery) {
        CGContextRef ctx=NSGraphicsContext.currentContext.CGContext;
        CGContextSetLineWidth(ctx,8);
        CGContextSetLineCap(ctx,kCGLineCapRound);
        [[self.ink colorWithAlphaComponent:0.22] setStroke];
        CGContextStrokeEllipseInRect(ctx,CGRectMake(10,10,124,124));
        if (self.percent>0) {
            [self.ink setStroke];
            CGContextAddArc(ctx,72,72,62,-M_PI_2,2*M_PI*self.percent/100.-M_PI_2,0);
            CGContextStrokePath(ctx);
        }
        drawLabel(level,NSMakePoint(72,63),106,[NSFont monospacedDigitSystemFontOfSize:33 weight:NSFontWeightBold],self.ink);
        drawLabel(self.state,NSMakePoint(72,91),100,[NSFont systemFontOfSize:13 weight:NSFontWeightMedium],self.ink);
        return;
    }
    if (self.style==CompactBattery) {
        NSString *summary=[NSString stringWithFormat:@"%@  ·  %@",level,self.state];
        drawLabel(summary,NSMakePoint(102,19),194,[NSFont systemFontOfSize:18 weight:NSFontWeightSemibold],self.ink);
        return;
    }

    [self.ink setStroke];
    [self.ink setFill];
    NSBezierPath *outline=[NSBezierPath bezierPathWithRoundedRect:NSMakeRect(17,12,56,26) xRadius:6 yRadius:6];
    outline.lineWidth=2;
    [outline stroke];
    [[NSBezierPath bezierPathWithRoundedRect:NSMakeRect(76,20,3,10) xRadius:1.5 yRadius:1.5] fill];
    if (self.percent>0)
        [[NSBezierPath bezierPathWithRoundedRect:NSMakeRect(21,16,48*self.percent/100.,18) xRadius:3 yRadius:3] fill];
    drawLabel(level,NSMakePoint(129,24),85,
        [NSFont monospacedDigitSystemFontOfSize:30 weight:NSFontWeightSemibold],self.ink);
    drawLabel(self.state,NSMakePoint(92,54),178,
        [NSFont systemFontOfSize:14 weight:NSFontWeightMedium],self.ink);
}
@end
