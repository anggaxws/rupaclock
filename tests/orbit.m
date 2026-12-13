#import "../src/Orbit.h"
#include <assert.h>

int main(void) {
    @autoreleasepool {
        for (NSString *language in @[@"en_US", @"de_DE"]) {
            NSDateFormatter *formatter=[NSDateFormatter new];
            formatter.locale=[NSLocale localeWithLocaleIdentifier:language];
            for (NSString *day in formatter.weekdaySymbols)
                assert(orbitText(day.uppercaseString,36));
            for (NSString *month in formatter.monthSymbols)
                assert(orbitText(month.uppercaseString,16));
        }
        for (NSString *date in @[@"JULY 24, 2025", @"31. MÄRZ 2026", @"2026-12-13", @"12/13/2026"])
            assert(orbitText(date,16));
        for (NSString *time in @[@"· 12:58 AM ·", @"· 9:41\u202fPM ·", @"· 00:00 ·", @"· 23.59 ·"])
            assert(orbitText(time,12));
        CGFloat width=NSWidth(orbitText(@"· 00:00 ·",12).bounds);
        for (int digit=0;digit<10;digit++) {
            NSString *time=[NSString stringWithFormat:@"· 12:3%d ·",digit];
            assert(fabs(NSWidth(orbitText(time,12).bounds)-width)<0.001);
        }
        assert(!orbitText(@"月曜日",36));
    }
}
