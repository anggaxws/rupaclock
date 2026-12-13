#import <AppKit/AppKit.h>

// Orbit uses a 36-point cap height and a six-point stroke. Draw in flipped coordinates.
static void polygon(NSBezierPath *path, const NSPoint *points, NSInteger count) {
    [path moveToPoint:points[0]];
    for (NSInteger i=1;i<count;i++) [path lineToPoint:points[i]];
    [path closePath];
}

static CGFloat orbitGlyph(NSBezierPath *path, unichar c) {
#define SHAPE(...) polygon(path,(NSPoint[]){__VA_ARGS__},sizeof((NSPoint[]){__VA_ARGS__})/sizeof(NSPoint))
#define CURVE(x1,y1,x2,y2,x,y) [path curveToPoint:NSMakePoint(x,y) controlPoint1:NSMakePoint(x1,y1) controlPoint2:NSMakePoint(x2,y2)]
    switch (c) {
        case 'T':
            SHAPE({0,0},{19,0},{19,6},{6,6},{6,36},{0,36});
            return 19;
        case 'H':
            SHAPE({0,21},{6,15},{24,15},{24,0},{30,0},{30,36},{24,36},{24,21},{6,21},{6,36},{0,36});
            return 30;
        case 'U':
            [path moveToPoint:NSMakePoint(0,0)];
            [path lineToPoint:NSMakePoint(6,0)];
            [path lineToPoint:NSMakePoint(6,21)];
            CURVE(6,33,24,33,24,21);
            [path lineToPoint:NSMakePoint(30,21)];
            CURVE(30,41,0,41,0,21);
            [path closePath];
            return 30;
        case 'R':
            [path moveToPoint:NSMakePoint(0,0)];
            [path lineToPoint:NSMakePoint(16,0)];
            CURVE(30,0,33,18,21,23);
            [path lineToPoint:NSMakePoint(28,36)];
            [path lineToPoint:NSMakePoint(21,36)];
            [path lineToPoint:NSMakePoint(10,18)];
            [path lineToPoint:NSMakePoint(16,18)];
            CURVE(24,18,24,6,16,6);
            [path lineToPoint:NSMakePoint(4,6)];
            [path closePath];
            return 28;
        case 'S':
            [path moveToPoint:NSMakePoint(11,0)];
            [path lineToPoint:NSMakePoint(11,6)];
            CURVE(5,6,5,15,11,15);
            [path lineToPoint:NSMakePoint(20,15)];
            CURVE(34,15,34,36,20,36);
            [path lineToPoint:NSMakePoint(20,30)];
            CURVE(26,30,26,21,20,21);
            [path lineToPoint:NSMakePoint(11,21)];
            CURVE(-3,21,-3,0,11,0);
            [path closePath];
            return 31;
        case 'D':
            [path moveToPoint:NSMakePoint(0,0)];
            [path lineToPoint:NSMakePoint(13,0)];
            CURVE(37,0,37,36,13,36);
            [path lineToPoint:NSMakePoint(0,36)];
            [path lineToPoint:NSMakePoint(6,30)];
            [path lineToPoint:NSMakePoint(13,30)];
            CURVE(29,30,29,6,13,6);
            [path lineToPoint:NSMakePoint(6,6)];
            [path closePath];
            return 31;
        case 'A':
            SHAPE({0,36},{18,0},{30,24},{23,24},{18,14},{7,36});
            SHAPE({26,30},{33,30},{36,36},{29,36});
            return 36;
        case 'Y':
            SHAPE({0,0},{8,0},{17,12},{13,17});
            SHAPE({29,0},{37,0},{8,36},{0,36});
            return 37;
        case 'M':
            SHAPE({0,36},{0,0},{18,18},{36,0},{36,36},{30,36},{30,15},{18,27},{6,15},{6,36});
            return 36;
        case 'O':
            [path appendBezierPathWithOvalInRect:NSMakeRect(0,0,36,36)];
            [path appendBezierPathWithOvalInRect:NSMakeRect(6,6,24,24)];
            return 36;
        case 'C':
        case 'G':
            [path moveToPoint:NSMakePoint(31,5)];
            CURVE(20,-6,0,2,0,18);
            CURVE(0,34,20,42,31,31);
            [path lineToPoint:NSMakePoint(27,27)];
            CURVE(19,34,6,29,6,18);
            CURVE(6,7,19,2,27,9);
            [path closePath];
            if (c=='G') SHAPE({18,15},{34,15},{34,27},{28,23},{28,21},{18,21});
            return 34;
        case 'N':
            SHAPE({0,36},{0,0},{24,22},{24,0},{30,0},{30,36},{6,14},{6,36});
            return 30;
        case 'W':
            SHAPE({0,0},{6,0},{6,21},{18,9},{30,21},{30,0},{36,0},{36,36},{18,18},{0,36});
            return 36;
        case 'E':
            SHAPE({0,0},{27,0},{21,6},{0,6});
            SHAPE({0,21},{6,15},{23,15},{23,21},{6,21},{6,30},{21,30},{27,36},{0,36});
            return 27;
        case 'F':
            SHAPE({0,0},{27,0},{21,6},{0,6});
            SHAPE({0,21},{6,15},{23,15},{23,21},{6,21},{6,36},{0,36});
            return 27;
        case 'I':
            SHAPE({0,0},{6,0},{6,36},{0,36});
            return 6;
        default: return 0;
    }
#undef CURVE
#undef SHAPE
}

// Fall back to the full localized label if any character is missing.
static NSBezierPath *orbitWeekday(NSString *word) {
    NSBezierPath *result=[NSBezierPath bezierPath];
    result.windingRule=NSWindingRuleEvenOdd;
    CGFloat x=0;
    for (NSUInteger i=0;i<word.length;i++) {
        unichar c=[word characterAtIndex:i];
        NSBezierPath *glyph=[NSBezierPath bezierPath];
        CGFloat width=orbitGlyph(glyph,c);
        if (!width) return nil;
        if (i) x+=(c=='Y' && [word characterAtIndex:i-1]=='A') ? 7 : 10.5;
        NSAffineTransform *shift=[NSAffineTransform transform];
        [shift translateXBy:x yBy:0];
        [glyph transformUsingAffineTransform:shift];
        [result appendBezierPath:glyph];
        x+=width;
    }
    return result;
}
