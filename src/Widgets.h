#import <IOKit/ps/IOPowerSources.h>
#import <IOKit/ps/IOPSKeys.h>

// All widget views draw into the same transparent, flipped coordinate system.
@interface WidgetView : NSView
@property NSSize natural;
@property(copy) void (^moveCenter)(NSPoint);
@property(copy) void (^selectWidget)(void);
@property NSPoint offset;
@property(strong) NSColor *ink;
- (void)prepare:(Settings)s date:(NSDate *)date;
@end

@implementation WidgetView
- (BOOL)isFlipped { return YES; }
- (BOOL)acceptsFirstResponder { return YES; }
- (BOOL)acceptsFirstMouse:(NSEvent *)event { return YES; }
- (void)mouseDown:(NSEvent *)event {
    self.selectWidget();
    [self.window makeKeyAndOrderFront:nil];
    NSPoint p=NSEvent.mouseLocation;
    self.offset=NSMakePoint(p.x-NSMidX(self.window.frame),p.y-NSMidY(self.window.frame));
}
- (void)mouseDragged:(NSEvent *)event {
    NSPoint p=NSEvent.mouseLocation;
    self.moveCenter(NSMakePoint(p.x-self.offset.x,p.y-self.offset.y));
}
- (void)prepare:(Settings)s date:(NSDate *)date {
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

@interface MonthView : WidgetView
@property(copy) NSString *title;
@property(copy) NSArray<NSString *> *labels;
@property NSInteger firstColumn, days, today;
@end

@implementation MonthView
- (void)prepare:(Settings)s date:(NSDate *)date {
    [super prepare:s date:date];
    NSCalendar *calendar=NSCalendar.currentCalendar;
    NSDate *first=nil;
    [calendar rangeOfUnit:NSCalendarUnitMonth startDate:&first interval:NULL forDate:date];
    self.firstColumn=([calendar component:NSCalendarUnitWeekday fromDate:first]+7-calendar.firstWeekday)%7;
    self.days=[calendar rangeOfUnit:NSCalendarUnitDay inUnit:NSCalendarUnitMonth forDate:date].length;
    self.today=[calendar component:NSCalendarUnitDay fromDate:date];
    self.title=formatted(date,@"yMMMM");
    NSArray *symbols=calendar.veryShortStandaloneWeekdaySymbols;
    NSMutableArray *labels=[NSMutableArray array];
    for (NSInteger i=0;i<7;i++) [labels addObject:symbols[(calendar.firstWeekday-1+i)%7]];
    for (NSInteger day=1;day<=self.days;day++)
        [labels addObject:[NSNumberFormatter localizedStringFromNumber:@(day) numberStyle:NSNumberFormatterNoStyle]];
    self.labels=labels;
    self.natural=NSMakeSize(252,238);
    [self setAccessibilityLabel:[@"Calendar, " stringByAppendingString:formatted(date,@"EEEEyMMMMd")]];
}
- (void)drawRect:(NSRect)dirty {
    [self startDrawing];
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
    self.natural=NSMakeSize(184,68);
    [self readPower:internalBattery()];
}
- (void)drawRect:(NSRect)dirty {
    [self startDrawing];
    if (self.percent>=0) {
        [self.ink setStroke];
        [self.ink setFill];
        NSBezierPath *outline=[NSBezierPath bezierPathWithRoundedRect:NSMakeRect(17,12,56,26) xRadius:6 yRadius:6];
        outline.lineWidth=2;
        [outline stroke];
        [[NSBezierPath bezierPathWithRoundedRect:NSMakeRect(76,20,3,10) xRadius:1.5 yRadius:1.5] fill];
        if (self.percent>0)
            [[NSBezierPath bezierPathWithRoundedRect:NSMakeRect(21,16,48*self.percent/100.,18) xRadius:3 yRadius:3] fill];
        drawLabel([NSString stringWithFormat:@"%ld%%",(long)self.percent],NSMakePoint(129,24),85,
            [NSFont monospacedDigitSystemFontOfSize:30 weight:NSFontWeightSemibold],self.ink);
    }
    drawLabel(self.state,NSMakePoint(92,self.percent<0?34:54),178,
        [NSFont systemFontOfSize:14 weight:NSFontWeightMedium],self.ink);
}
@end
