// SPDX-License-Identifier: Apache-2.0
// Lines of Hangul and Latin letters: which fonts they take, where each letter goes, and what is drawn.
#import <CoreText/CoreText.h>
#import <Foundation/Foundation.h>
#include <math.h>

#include "bench.h"

static bool near(double a, double b)
{
    return fabs(a - b) < 0.01;
}

static CTLineRef line_of(NSString *text, CTFontRef font)
{
    NSDictionary *attributes = @{(id)kCTFontAttributeName : (id)font,
                                 (id)kCTForegroundColorFromContextAttributeName : @YES};
    NSAttributedString *string = [[[NSAttributedString alloc] initWithString:text attributes:attributes] autorelease];
    return (CTLineRef)[(id)CTLineCreateWithAttributedString((CFAttributedStringRef)string) autorelease];
}

// In tens, since fonts round to steps of their own
static long width_of(NSString *text, NSString *name, double size)
{
    CTFontRef font = (CTFontRef)[(id)CTFontCreateWithName((CFStringRef)name, size, NULL) autorelease];
    return lround(CTLineGetTypographicBounds(line_of(text, font), NULL, NULL, NULL) / 10);
}

/* The name of the font of each run and how many glyphs it has */
static NSString *runs_of(CTLineRef line)
{
    NSMutableArray *said = [NSMutableArray array];
    for (id run in (NSArray *)CTLineGetGlyphRuns(line)) {
        CTFontRef font = CFDictionaryGetValue(CTRunGetAttributes((CTRunRef)run), kCTFontAttributeName);
        [said addObject:[NSString stringWithFormat:@"%@ %ld", [(id)CTFontCopyPostScriptName(font) autorelease],
                                                   CTRunGetGlyphCount((CTRunRef)run)]];
    }
    return [said componentsJoinedByString:@", "];
}

static int glyphs_of(CTLineRef line, CGGlyph *glyphs, CGPoint *places)
{
    int count = 0;
    for (id run in (NSArray *)CTLineGetGlyphRuns(line)) {
        CTRunGetGlyphs((CTRunRef)run, CFRangeMake(0, 0), glyphs + count);
        CTRunGetPositions((CTRunRef)run, CFRangeMake(0, 0), places + count);
        count += CTRunGetGlyphCount((CTRunRef)run);
    }
    return count;
}

static void fonts(CTFontRef system)
{
    // Words of the two scripts take a font each, and the syllables of a word one run together.
    CHECK([runs_of(line_of(@"GalapagOS는 한글", system)) isEqual:
              @".SFNS-Regular 9, NotoSansKR-Regular 1, .SFNS-Regular 1, NotoSansKR-Regular 2"]);
    CHECK([runs_of(line_of(@"가나다", system)) isEqual:@"NotoSansKR-Regular 3"]);
    // The weight is kept in the other font.
    CTFontRef bold = (CTFontRef)[(id)CTFontCreateWithName(CFSTR("Helvetica-Bold"), 20, NULL) autorelease];
    CHECK([runs_of(line_of(@"Ab 한글", bold)) hasSuffix:@"NotoSansKR-Bold 2"]);
    // A font is found by its name in Korean too, where it has one.
    NSArray *families = [(NSArray *)CTFontManagerCopyAvailableFontFamilyNames() autorelease];
    CHECK([families containsObject:@"Noto Sans KR"] && ![families containsObject:@"Inter"]);
}

static void places(CTFontRef system)
{
    CGGlyph glyphs[16], parts[16];
    CGPoint at[16];
    CTLineRef line = line_of(@"가나다", system);
    CHECK(glyphs_of(line, glyphs, at) == 3);
    // Each syllable is as wide as any other.
    CHECK(at[0].x == 0 && near(at[1].x, 18.4) && near(at[2].x, 36.8));
    CHECK(near(CTLineGetTypographicBounds(line, NULL, NULL, NULL), 55.2));
    CHECK(near(CTLineGetOffsetForStringIndex(line, 2, NULL), 36.8));
    CHECK(CTLineGetStringIndexForPosition(line, CGPointMake(20, 0)) == 1);

    // Syllables that are written as their letters, as the names of files are, look the same.
    glyphs_of(line_of(@"한글", system), glyphs, at);
    line = line_of([@"한글" decomposedStringWithCanonicalMapping], system);
    CHECK(glyphs_of(line, parts, at) == 2 && parts[0] == glyphs[0] && parts[1] == glyphs[1]);
    CHECK(near(CTLineGetTypographicBounds(line, NULL, NULL, NULL), 36.8));

    // Texts are as wide as in the fonts that macOS has under these names.
    CHECK(width_of(@"Hello", @"Helvetica", 1000) == 228);
    CHECK(width_of(@"Hello", @"Times New Roman", 1000) == 222);
    CHECK(width_of(@"Hello", @"Courier", 1000) == 300);
}

static void lines(CTFontRef system)
{
    NSString *text = @"한글 낱말을 줄에 맞게 나눈다";
    NSAttributedString *string =
        [[[NSAttributedString alloc] initWithString:text attributes:@{(id)kCTFontAttributeName : (id)system}] autorelease];
    CTFramesetterRef setter = CTFramesetterCreateWithAttributedString((CFAttributedStringRef)string);
    CGPathRef path = CGPathCreateWithRect(CGRectMake(0, 0, 110, 200), NULL);
    CTFrameRef frame = CTFramesetterCreateFrame(setter, CFRangeMake(0, 0), path, NULL);
    NSMutableArray *said = [NSMutableArray array];
    for (id line in (NSArray *)CTFrameGetLines(frame)) {
        CFRange range = CTLineGetStringRange((CTLineRef)line);
        [said addObject:[text substringWithRange:NSMakeRange(range.location, range.length)]];
    }
    // A line may end after any syllable, unless the style of the paragraph asks for whole words.
    CHECK([[said componentsJoinedByString:@"|"] isEqual:@"한글 낱말을 |줄에 맞게 나|눈다"]);
    CFRelease(frame);
    CGPathRelease(path);
    CFRelease(setter);
}

/* The letters as they are drawn: # for all of a pixel, a blank for nothing, and + for a part, which may be any */
static void drawn(CTFontRef system)
{
    enum { WIDE = 34, HIGH = 22 };
    static const char *const wanted[HIGH] = {
        "                                  ",
        "      +++     +++                 ",
        "      +#+     +#+                 ",
        "  +++++#+++++ +#+        +++      ",
        " +##########+ +#+       +##+      ",
        "      +++     +#+       +#+#+     ",
        "    ++###++   +#+       +++#+     ",
        "   +#+++++#+  +#+++    +#+ +#+    ",
        "   ++    +#+  +#+++    +#+ +#+    ",
        "   #+    +#+  +#+     +##  +#+    ",
        "   +#+   +#+  +#+     +#+   +#+   ",
        "   ++#+++#+   +#+     +#+   +#+   ",
        "     +++++    +#+    +###+++###   ",
        "    +++       +#+    +##+++++##+  ",
        "    +#+       +#+    +#+     +#+  ",
        "    +#+             +#+      +##+ ",
        "    +#+             +#+       +#+ ",
        "    +#+++++++++++   +#+       +#+ ",
        "    +############                 ",
        "     ++++++++++++                 ",
        "                                  ",
        "                                  ",
    };
    unsigned char pixels[HIGH][WIDE] = {{0}};
    CGColorSpaceRef gray = CGColorSpaceCreateDeviceGray();
    CGContextRef context = CGBitmapContextCreate(pixels, WIDE, HIGH, 8, WIDE, gray, kCGImageAlphaNone);
    CGContextSetGrayFillColor(context, 1, 1);
    CGContextSetTextPosition(context, 1, 4);
    CTLineDraw(line_of(@"한A", system), context);
    int wrong = 0;
    for (int y = 0; y < HIGH; y++) {
        for (int x = 0; x < WIDE; x++)
            wrong += (wanted[y][x] == '#' && pixels[y][x] < 200) || (wanted[y][x] == ' ' && pixels[y][x] > 40);
    }
    CHECK(wrong == 0);
    for (int y = 0; y < HIGH && wrong > 0; y++) {
        for (int x = 0; x < WIDE; x++)
            putchar(pixels[y][x] >= 245 ? '#' : pixels[y][x] <= 15 ? ' ' : '+');
        printf("|\n");
    }
    CGContextRelease(context);
    CGColorSpaceRelease(gray);
}

int bench_main(void)
{
    @autoreleasepool {
        CTFontRef system = CTFontCreateUIFontForLanguage(kCTFontSystemFontType, 20, NULL);
        fonts(system);
        places(system);
        lines(system);
        drawn(system);
        CFRelease(system);
    }
    fflush(stdout);
    return bench_wrong;
}
