#import <AppKit/AppKit.h>

// Render at each native icon size without a GUI session or external artwork.
static BOOL render(int points, int scale) {
    int pixels=points*scale;
    NSBitmapImageRep *image=[[NSBitmapImageRep alloc] initWithBitmapDataPlanes:NULL
        pixelsWide:pixels pixelsHigh:pixels bitsPerSample:8 samplesPerPixel:4 hasAlpha:YES
        isPlanar:NO colorSpaceName:NSDeviceRGBColorSpace bytesPerRow:0 bitsPerPixel:0];
    NSGraphicsContext.currentContext=[NSGraphicsContext graphicsContextWithBitmapImageRep:image];
    CGContextRef ctx=NSGraphicsContext.currentContext.CGContext;
    CGContextScaleCTM(ctx,pixels/1024.,pixels/1024.);
    NSBezierPath *tile=[NSBezierPath bezierPathWithRoundedRect:NSMakeRect(100,100,824,824)
        xRadius:186 yRadius:186];
    NSGradient *sky=[[NSGradient alloc] initWithStartingColor:
        [NSColor colorWithSRGBRed:0.06 green:0.09 blue:0.23 alpha:1]
        endingColor:[NSColor colorWithSRGBRed:0.22 green:0.32 blue:0.71 alpha:1]];
    [sky drawInBezierPath:tile angle:65];
    CGContextTranslateCTM(ctx,512,512);
    CGContextSetLineCap(ctx,kCGLineCapRound);
    CGContextSetRGBStrokeColor(ctx,1,1,1,1);
    CGContextSetLineWidth(ctx,48);
    CGContextAddArc(ctx,0,0,291,0.48,2*M_PI+0.12,0);
    CGContextStrokePath(ctx);
    CGContextSetLineWidth(ctx,55);
    CGContextMoveToPoint(ctx,-137,83);
    CGContextAddLineToPoint(ctx,0,0);
    CGContextAddLineToPoint(ctx,119,166);
    CGContextStrokePath(ctx);
    CGContextSetRGBFillColor(ctx,1,0.57,0.35,1);
    CGContextFillEllipseInRect(ctx,CGRectMake(236,46,84,84));
    CGContextFillEllipseInRect(ctx,CGRectMake(-42,-42,84,84));
    NSString *file=[NSString stringWithFormat:@"target/Clock.iconset/icon_%dx%d%@.png",
                    points,points,scale==2?@"@2x":@""];
    return [[image representationUsingType:NSBitmapImageFileTypePNG properties:@{}]
            writeToFile:file atomically:YES];
}
int main(void) {
    for (int points=16;points<=512;points*=2) {
        if (points==64) continue;
        @autoreleasepool {
            if (!render(points,1) || !render(points,2)) return 1;
        }
    }
}
