#import <QuartzCore/QuartzCore.h>
// One local morning briefing. A late launch or wake catches up on the same day.
static NSDate *briefingTime(NSCalendar *calendar, NSDate *now, NSDate *last) {
    if (last && [calendar isDate:last inSameDayAsDate:now]) return nil;
    return [calendar dateBySettingHour:9 minute:0 second:0 ofDate:now options:0];
}

static NSString *agendaTime(NSDate *start, NSDate *end, BOOL allDay, NSDate *now) {
    if (allDay) return @"All day";
    if ([start compare:now]!=NSOrderedDescending && [end compare:now]==NSOrderedDescending) return @"Now";
    if ([start compare:[NSCalendar.currentCalendar startOfDayForDate:now]]==NSOrderedAscending)
        return [@"Until " stringByAppendingString:formatted(end,nil)];
    return formatted(start,nil);
}

@interface AgendaList : NSView
@end
@implementation AgendaList
- (BOOL)isFlipped { return YES; }
@end

@interface TodayPopup : NSObject
@property(strong) NSPanel *panel;
@property(strong) NSTimer *timeout;
@property NSUInteger request;
@end

@implementation TodayPopup
- (void)dismiss:(id)sender {
    self.request++;
    [self.timeout invalidate];
    self.timeout=nil;
    [self.panel orderOut:nil];
    self.panel=nil;
}
- (void)label:(NSString *)text in:(NSView *)view frame:(NSRect)frame
         size:(CGFloat)size weight:(NSFontWeight)weight color:(NSColor *)color {
    NSTextField *label=[NSTextField labelWithString:text];
    label.font=[NSFont systemFontOfSize:size weight:weight];
    label.textColor=color;
    label.lineBreakMode=NSLineBreakByTruncatingTail;
    label.toolTip=text;
    label.frame=frame;
    [view addSubview:label];
}
- (void)present:(NSArray *)rows message:(NSString *)message screen:(NSScreen *)screen light:(BOOL)light {
    [self dismiss:nil];
    CGFloat height=62+MAX(1,MIN(5,(NSInteger)rows.count))*32;
    NSRect area=screen.visibleFrame;
    NSRect frame=NSMakeRect(NSMaxX(area)-362,NSMaxY(area)-height-18,344,height);
    NSPanel *panel=[[NSPanel alloc] initWithContentRect:frame
        styleMask:NSWindowStyleMaskBorderless|NSWindowStyleMaskNonactivatingPanel
        backing:NSBackingStoreBuffered defer:NO];
    self.panel=panel;
    panel.opaque=NO;
    panel.backgroundColor=NSColor.clearColor;
    panel.hasShadow=YES;
    panel.hidesOnDeactivate=NO;
    panel.level=NSFloatingWindowLevel;
    panel.collectionBehavior=NSWindowCollectionBehaviorMoveToActiveSpace|NSWindowCollectionBehaviorTransient;
    panel.appearance=[NSAppearance appearanceNamed:light?NSAppearanceNameAqua:NSAppearanceNameDarkAqua];
    AgendaList *card=[[AgendaList alloc] initWithFrame:NSMakeRect(0,0,344,height)];
    panel.contentView=card;
    card.wantsLayer=YES;
    card.layer.cornerRadius=17;
    card.layer.backgroundColor=[NSColor colorWithWhite:light?0.98:0.09 alpha:0.97].CGColor;
    NSColor *ink=light?NSColor.blackColor:NSColor.whiteColor;
    NSColor *muted=[ink colorWithAlphaComponent:0.68];
    [self label:@"Today" in:card frame:NSMakeRect(18,14,66,23) size:17 weight:NSFontWeightBold color:ink];
    [self label:formatted(NSDate.date,@"EEEMMMd") in:card frame:NSMakeRect(86,18,202,18)
        size:12 weight:NSFontWeightMedium color:muted];
    NSButton *close=[NSButton buttonWithImage:[NSImage imageWithSystemSymbolName:@"xmark" accessibilityDescription:@"Dismiss"]
        target:self action:@selector(dismiss:)];
    close.bordered=NO;
    close.frame=NSMakeRect(303,10,30,30);
    [card addSubview:close];
    if (!rows.count) {
        [self label:message in:card frame:NSMakeRect(18,51,310,21) size:13 weight:NSFontWeightRegular color:muted];
    } else {
        NSScrollView *scroll=[[NSScrollView alloc] initWithFrame:NSMakeRect(0,46,344,height-59)];
        scroll.drawsBackground=NO;
        scroll.hasVerticalScroller=YES;
        scroll.autohidesScrollers=YES;
        scroll.scrollerStyle=NSScrollerStyleOverlay;
        AgendaList *list=[[AgendaList alloc] initWithFrame:NSMakeRect(0,0,344,32*rows.count)];
        scroll.documentView=list;
        [card addSubview:scroll];
        CGFloat y=6;
        for (NSDictionary *row in rows) {
            NSString *time=agendaTime(row[@"start"],row[@"end"],[row[@"allDay"] boolValue],NSDate.date);
            [self label:time in:list frame:NSMakeRect(18,y+1,89,18) size:12 weight:NSFontWeightMedium
                color:[time isEqual:@"Now"]?ink:muted];
            [self label:row[@"title"] in:list frame:NSMakeRect(109,y,217,20) size:14 weight:NSFontWeightSemibold color:ink];
            y+=32;
        }
    }
    [panel orderFrontRegardless];
    self.timeout=[NSTimer scheduledTimerWithTimeInterval:20 target:self selector:@selector(dismiss:) userInfo:nil repeats:NO];
}
@end
