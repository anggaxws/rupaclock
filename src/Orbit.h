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
        case 0x00C4: // Ä
            [path appendBezierPathWithOvalInRect:NSMakeRect(9,-7,6,6)];
            [path appendBezierPathWithOvalInRect:NSMakeRect(21,-7,6,6)];
            return orbitGlyph(path,'A');
        case 'J':
            [path moveToPoint:NSMakePoint(22,0)];
            [path lineToPoint:NSMakePoint(28,0)];
            [path lineToPoint:NSMakePoint(28,22)];
            CURVE(28,41,0,41,0,22);
            [path lineToPoint:NSMakePoint(6,22)];
            CURVE(6,33,22,33,22,22);
            [path closePath];
            return 28;
        case 'K':
            SHAPE({0,0},{6,0},{6,36},{0,36});
            SHAPE({23,0},{31,0},{16,18},{31,36},{23,36},{8,18});
            return 31;
        case 'L':
            SHAPE({0,0},{6,0},{6,30},{27,30},{21,36},{0,36});
            return 27;
        case 'P':
            [path moveToPoint:NSMakePoint(0,0)];
            [path lineToPoint:NSMakePoint(16,0)];
            CURVE(32,0,32,24,16,24);
            [path lineToPoint:NSMakePoint(6,24)];
            [path lineToPoint:NSMakePoint(6,36)];
            [path lineToPoint:NSMakePoint(0,36)];
            [path lineToPoint:NSMakePoint(0,18)];
            [path lineToPoint:NSMakePoint(16,18)];
            CURVE(24,18,24,6,16,6);
            [path lineToPoint:NSMakePoint(5,6)];
            [path closePath];
            return 28;
        case 'B':
            [path moveToPoint:NSMakePoint(0,0)];
            [path lineToPoint:NSMakePoint(16,0)];
            CURVE(26,0,29,12,23,17);
            CURVE(32,22,28,36,17,36);
            [path lineToPoint:NSMakePoint(0,36)];
            [path lineToPoint:NSMakePoint(0,15)];
            [path lineToPoint:NSMakePoint(16,15)];
            CURVE(22,15,22,6,16,6);
            [path lineToPoint:NSMakePoint(5,6)];
            [path closePath];
            [path moveToPoint:NSMakePoint(6,21)];
            [path lineToPoint:NSMakePoint(17,21)];
            CURVE(23,21,23,30,17,30);
            [path lineToPoint:NSMakePoint(6,30)];
            [path closePath];
            return 28;
        case 'V':
            SHAPE({0,0},{7,0},{18,22},{29,0},{36,0},{18,36});
            return 36;
        case 'Z':
            SHAPE({0,0},{31,0},{11,30},{31,30},{27,36},{0,36},{20,6},{4,6});
            return 31;
        // Tabular digits share the same advance so minute changes keep the time centered.
        case '0':
            [path appendBezierPathWithRoundedRect:NSMakeRect(0,0,26,36) xRadius:13 yRadius:13];
            [path appendBezierPathWithRoundedRect:NSMakeRect(6,6,14,24) xRadius:7 yRadius:7];
            return 26;
        case '1':
            SHAPE({3,9},{13,0},{17,0},{17,36},{11,36},{11,10},{6,14});
            return 26;
        case '2':
            [path moveToPoint:NSMakePoint(0,12)];
            CURVE(0,-5,26,-4,26,11);
            CURVE(26,18,20,21,10,30);
            [path lineToPoint:NSMakePoint(26,30)];
            [path lineToPoint:NSMakePoint(22,36)];
            [path lineToPoint:NSMakePoint(0,36)];
            [path lineToPoint:NSMakePoint(0,31)];
            CURVE(12,20,20,15,20,11);
            CURVE(20,4,6,3,6,12);
            [path closePath];
            return 26;
        case '3':
            [path moveToPoint:NSMakePoint(0,0)];
            [path lineToPoint:NSMakePoint(25,0)];
            [path lineToPoint:NSMakePoint(15,14)];
            CURVE(30,14,30,36,15,36);
            [path lineToPoint:NSMakePoint(0,36)];
            [path lineToPoint:NSMakePoint(4,30)];
            [path lineToPoint:NSMakePoint(15,30)];
            CURVE(22,30,22,20,15,20);
            [path lineToPoint:NSMakePoint(4,20)];
            [path lineToPoint:NSMakePoint(14,6)];
            [path lineToPoint:NSMakePoint(4,6)];
            [path closePath];
            return 26;
        case '4':
            SHAPE({12,0},{19,0},{8,21},{17,21},{17,12},{23,12},{23,21},{27,21},{27,27},{23,27},{23,36},{17,36},{17,27},{0,27});
            return 26;
        case '5':
            [path moveToPoint:NSMakePoint(2,0)];
            [path lineToPoint:NSMakePoint(26,0)];
            [path lineToPoint:NSMakePoint(22,6)];
            [path lineToPoint:NSMakePoint(8,6)];
            [path lineToPoint:NSMakePoint(8,14)];
            [path lineToPoint:NSMakePoint(15,14)];
            CURVE(30,14,30,36,15,36);
            [path lineToPoint:NSMakePoint(0,36)];
            [path lineToPoint:NSMakePoint(4,30)];
            [path lineToPoint:NSMakePoint(15,30)];
            CURVE(22,30,22,20,15,20);
            [path lineToPoint:NSMakePoint(2,20)];
            [path closePath];
            return 26;
        case '6':
        case '9': {
            [path moveToPoint:NSMakePoint(15,0)];
            [path lineToPoint:NSMakePoint(23,0)];
            [path lineToPoint:NSMakePoint(13,11)];
            CURVE(31,11,30,36,13,36);
            CURVE(0,36,-4,22,5,12);
            [path closePath];
            [path appendBezierPathWithOvalInRect:NSMakeRect(6,17,14,13)];
            if (c=='9') {
                NSAffineTransform *turn=[NSAffineTransform transform];
                [turn translateXBy:26 yBy:36];
                [turn rotateByDegrees:180];
                [path transformUsingAffineTransform:turn];
            }
            return 26;
        }
        case '7':
            SHAPE({0,0},{26,0},{11,36},{4,36},{17,6},{4,6});
            return 26;
        case '8':
            [path moveToPoint:NSMakePoint(5,17)];
            CURVE(-4,10,3,0,13,0);
            CURVE(23,0,30,10,21,17);
            CURVE(32,25,24,36,13,36);
            CURVE(2,36,-6,25,5,17);
            [path closePath];
            [path appendBezierPathWithOvalInRect:NSMakeRect(7,6,12,9)];
            [path appendBezierPathWithOvalInRect:NSMakeRect(6,20,14,10)];
            return 26;
        case ':':
            [path appendBezierPathWithOvalInRect:NSMakeRect(0,7,7,7)];
            [path appendBezierPathWithOvalInRect:NSMakeRect(0,22,7,7)];
            return 7;
        case 0x00B7: // middle dot
            [path appendBezierPathWithOvalInRect:NSMakeRect(0,15,6,6)];
            return 6;
        case '.':
            [path appendBezierPathWithOvalInRect:NSMakeRect(0,29,7,7)];
            return 7;
        case ',':
            SHAPE({1,29},{8,29},{4,41},{0,41});
            return 8;
        case '/':
            SHAPE({16,0},{22,0},{6,36},{0,36});
            return 22;
        case '-':
            SHAPE({0,15},{16,15},{16,21},{0,21});
            return 16;
        default: return 0;
    }
#undef CURVE
#undef SHAPE
}

// Fall back to the full localized label if any character is missing.
static NSBezierPath *orbitText(NSString *word, CGFloat capHeight) {
    NSBezierPath *result=[NSBezierPath bezierPath];
    result.windingRule=NSWindingRuleEvenOdd;
    CGFloat x=0;
    for (NSUInteger i=0;i<word.length;i++) {
        unichar c=[word characterAtIndex:i];
        if ([NSCharacterSet.whitespaceCharacterSet characterIsMember:c]) {
            x+=13;
            continue;
        }
        NSBezierPath *glyph=[NSBezierPath bezierPath];
        CGFloat width=orbitGlyph(glyph,c);
        if (!width) return nil;
        if (i) {
            CGFloat spacing=capHeight==36 ? 10.5 : 6;
            if (c==',' || c=='.') spacing=2;
            if (c=='Y' && [word characterAtIndex:i-1]=='A') spacing=7;
            x+=spacing;
        }
        NSAffineTransform *shift=[NSAffineTransform transform];
        [shift translateXBy:x yBy:0];
        [glyph transformUsingAffineTransform:shift];
        [result appendBezierPath:glyph];
        x+=width;
    }
    NSAffineTransform *scale=[NSAffineTransform transform];
    [scale scaleBy:capHeight/36];
    [result transformUsingAffineTransform:scale];
    return result;
}
