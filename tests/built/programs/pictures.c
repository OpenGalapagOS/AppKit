// SPDX-License-Identifier: Apache-2.0
// Lines, areas, pictures, clips and blends, drawn into a small bitmap and compared with the picture that is
// written here: a digit for each pixel, from . for nothing and 1 to 9 for a part, to # for all of it.
#include <CoreGraphics/CoreGraphics.h>
#include <bench.h>
#include <stdlib.h>
#include <string.h>

enum { SIDE = 16 };
static unsigned char pixels[SIDE][SIDE];

static CGContextRef paper(void)
{
    CGColorSpaceRef gray = CGColorSpaceCreateDeviceGray();
    memset(pixels, 0, sizeof(pixels));
    CGContextRef context = CGBitmapContextCreate(pixels, SIDE, SIDE, 8, SIDE, gray, kCGImageAlphaNone);
    CGColorSpaceRelease(gray);
    CGContextSetGrayFillColor(context, 1, 1);
    CGContextSetGrayStrokeColor(context, 1, 1);
    return context;
}

// A pixel may be one step beside what is written, since how much of it an edge covers is rounded.
static void compare(int line, CGContextRef context, const char *const *wanted)
{
    static const char steps[] = ".123456789#";
    int wrong = 0;

    for (int y = 0; y < SIDE; y++)
        for (int x = 0; x < SIDE; x++) {
            int step = (pixels[y][x] * 10 + 127) / 255, want = (int)(strchr(steps, wanted[y][x]) - steps);
            int room = want == 0 || want == 10 ? 0 : 1;
            wrong += abs(step - want) > room;
        }
    if (wrong != 0) {
        printf("%d: %d pixels are not as they should be\n", line, wrong);
        for (int y = 0; y < SIDE; y++) {
            for (int x = 0; x < SIDE; x++)
                putchar(steps[(pixels[y][x] * 10 + 127) / 255]);
            printf("   %s\n", wanted[y]);
        }
    }
    CGContextRelease(context);
}
#define SHOWS(context, ...) compare(__LINE__, context, (const char *const[SIDE]){__VA_ARGS__})

static void areas(void)
{
    CGContextRef context = paper();
    // the origin is at the bottom, and half a pixel is half of white
    CGContextFillRect(context, CGRectMake(1, 1, 4, 3));
    CGContextFillRect(context, CGRectMake(8.5, 2, 5, 2.5));
    CGContextMoveToPoint(context, 2, 6);
    CGContextAddLineToPoint(context, 10, 14);
    CGContextAddLineToPoint(context, 2, 14);
    CGContextFillPath(context);
    SHOWS(context,
        "................",
        "................",
        "..#######5......",
        "..######5.......",
        "..#####5........",
        "..####5.........",
        "..###5..........",
        "..##5...........",
        "..#5............",
        "..5.............",
        "................",
        "........255552..",
        ".####...5####5..",
        ".####...5####5..",
        ".####...........",
        "................");

    // where a path goes around twice, the two rules differ
    for (int even = 0; even < 2; even++) {
        context = paper();
        CGContextAddRect(context, CGRectMake(2, 2, 12, 12));
        CGContextAddRect(context, CGRectMake(5, 5, 6, 6));
        if (even) {
            CGContextEOFillPath(context);
            SHOWS(context,
                "................", "................",
                "..############..", "..############..", "..############..",
                "..###......###..", "..###......###..", "..###......###..",
                "..###......###..", "..###......###..", "..###......###..",
                "..############..", "..############..", "..############..",
                "................", "................");
        } else {
            CGContextFillPath(context);
            SHOWS(context,
                "................", "................",
                "..############..", "..############..", "..############..", "..############..",
                "..############..", "..############..", "..############..", "..############..",
                "..############..", "..############..", "..############..", "..############..",
                "................", "................");
        }
    }

    context = paper();
    CGContextFillEllipseInRect(context, CGRectMake(1, 1, 14, 14));
    double sum = 0;
    for (int at = 0; at < SIDE * SIDE; at++)
        sum += (&pixels[0][0])[at] / 255.0;
    // pi times 7 times 7
    CHECK(sum > 153.0 && sum < 154.9);
    CHECK(pixels[0][8] == 0 && pixels[1][8] > 200 && pixels[2][2] < 60 && pixels[8][8] == 255);
    CGContextRelease(context);
}

static void lines(void)
{
    CGContextRef context = paper();
    static const CGLineCap caps[] = {kCGLineCapButt, kCGLineCapSquare};
    for (int at = 0; at < 2; at++) {
        CGContextSetLineCap(context, caps[at]);
        CGContextSetLineWidth(context, 2);
        CGContextMoveToPoint(context, 3, 13 - 4 * at);
        CGContextAddLineToPoint(context, 9, 13 - 4 * at);
        CGContextStrokePath(context);
    }
    // a line of one pixel that runs between two rows is half of each
    CGContextSetLineCap(context, kCGLineCapButt);
    CGContextSetLineWidth(context, 1);
    CGContextMoveToPoint(context, 3, 5);
    CGContextAddLineToPoint(context, 9, 5);
    CGContextStrokePath(context);
    const CGFloat dashes[] = {2, 1};
    CGContextSetLineDash(context, 0, dashes, 2);
    CGContextMoveToPoint(context, 3, 1.5);
    CGContextAddLineToPoint(context, 11, 1.5);
    CGContextStrokePath(context);
    SHOWS(context,
        "................",
        "................",
        "...######.......",
        "...######.......",
        "................",
        "................",
        "..########......",
        "..########......",
        "................",
        "................",
        "...555555.......",
        "...555555.......",
        "................",
        "................",
        "...##.##.##.....",
        "................");

    context = paper();
    CGContextSetLineWidth(context, 4);
    CGContextSetLineJoin(context, kCGLineJoinMiter);
    CGContextMoveToPoint(context, 4, 1);
    CGContextAddLineToPoint(context, 4, 12);
    CGContextAddLineToPoint(context, 15, 12);
    CGContextStrokePath(context);
    SHOWS(context,
        "................", "................",
        "..#############.", "..#############.", "..#############.", "..#############.",
        "..####..........", "..####..........", "..####..........", "..####..........",
        "..####..........", "..####..........", "..####..........", "..####..........",
        "..####..........", "................");

    context = paper();
    CGContextSetLineWidth(context, 4);
    CGContextSetLineJoin(context, kCGLineJoinBevel);
    CGContextMoveToPoint(context, 4, 1);
    CGContextAddLineToPoint(context, 4, 12);
    CGContextAddLineToPoint(context, 15, 12);
    CGContextStrokePath(context);
    SHOWS(context,
        "................", "................",
        "...5###########.", "..5############.", "..#############.", "..#############.",
        "..####..........", "..####..........", "..####..........", "..####..........",
        "..####..........", "..####..........", "..####..........", "..####..........",
        "..####..........", "................");
}

static CGImageRef image(void)
{
    // the first row of an image is its top
    static const unsigned char bytes[] = {255, 128, 0, 0, 255, 128};
    CGColorSpaceRef gray = CGColorSpaceCreateDeviceGray();
    CGDataProviderRef provider = CGDataProviderCreateWithData(NULL, bytes, sizeof(bytes), NULL);
    CGImageRef made = CGImageCreate(3, 2, 8, 8, 3, gray, kCGImageAlphaNone, provider, NULL, false,
                                    kCGRenderingIntentDefault);
    CGDataProviderRelease(provider);
    CGColorSpaceRelease(gray);
    return made;
}

static void images(void)
{
    CGContextRef context = paper();
    CGImageRef small = image();

    CGContextSetInterpolationQuality(context, kCGInterpolationNone);
    CGContextDrawImage(context, CGRectMake(1, 9, 9, 6), small);
    // turned by a quarter to the left about its corner
    CGContextSaveGState(context);
    CGContextTranslateCTM(context, 14, 1);
    CGContextRotateCTM(context, 1.5707963267948966);
    CGContextDrawImage(context, CGRectMake(0, 0, 6, 4), small);
    CGContextRestoreGState(context);
    SHOWS(context,
        "................",
        ".###555.........",
        ".###555.........",
        ".###555.........",
        "....###555......",
        "....###555......",
        "....###555......",
        "................",
        "................",
        "............55..",
        "............55..",
        "..........55##..",
        "..........55##..",
        "..........##....",
        "..........##....",
        "................");
    CGImageRelease(small);
}

static void clips(void)
{
    CGContextRef context = paper();
    CGContextSaveGState(context);
    CGContextClipToRect(context, CGRectMake(2, 2, 8, 12));
    CGContextClipToRect(context, CGRectMake(5, 5, 9, 6));
    CGContextFillRect(context, CGRectMake(0, 0, SIDE, SIDE));
    CGContextRestoreGState(context);
    CGContextFillRect(context, CGRectMake(0, 0, SIDE, 1));
    SHOWS(context,
        "................", "................", "................", "................", "................",
        ".....#####......", ".....#####......", ".....#####......", ".....#####......", ".....#####......",
        ".....#####......",
        "................", "................", "................", "................",
        "################");

    context = paper();
    CGContextMoveToPoint(context, 0, 0);
    CGContextAddLineToPoint(context, 8, 8);
    CGContextAddLineToPoint(context, 16, 0);
    CGContextClip(context);
    CGContextFillRect(context, CGRectMake(2, 2, 12, 12));
    SHOWS(context,
        "................", "................", "................", "................",
        "................", "................", "................", "................",
        ".......55.......",
        "......5##5......",
        ".....5####5.....",
        "....5######5....",
        "...5########5...",
        "..5##########5..",
        "................", "................");
}

static void blends(void)
{
    static const struct {
        CGBlendMode mode;
        double source, alpha, over, wanted;
    } cases[] = {
        // what is drawn, how much of it, what is there, and what PDF 32000-1, 11.3.5 makes of them
        {kCGBlendModeNormal, 0.8, 1, 0.4, 0.8},
        {kCGBlendModeNormal, 0.8, 0.5, 0.4, 0.6},
        {kCGBlendModeMultiply, 0.5, 1, 0.4, 0.2},
        {kCGBlendModeScreen, 0.5, 1, 0.4, 0.7},
        {kCGBlendModeOverlay, 0.5, 1, 0.4, 0.4},
        {kCGBlendModeDarken, 0.8, 1, 0.4, 0.4},
        {kCGBlendModeLighten, 0.8, 1, 0.4, 0.8},
        {kCGBlendModeDifference, 0.9, 1, 0.4, 0.5},
        {kCGBlendModeExclusion, 0.5, 1, 0.4, 0.5},
        {kCGBlendModeHardLight, 0.25, 1, 0.4, 0.2},
        {kCGBlendModeColorDodge, 0.5, 1, 0.4, 0.8},
        {kCGBlendModeColorBurn, 0.8, 1, 0.4, 0.25},
        {kCGBlendModeMultiply, 0.5, 0.5, 0.4, 0.3},
    };
    CGColorSpaceRef rgb = CGColorSpaceCreateDeviceRGB();
    unsigned char pixel[4];

    for (unsigned at = 0; at < sizeof(cases) / sizeof(cases[0]); at++) {
        CGContextRef context = CGBitmapContextCreate(pixel, 1, 1, 8, 4, rgb, kCGImageAlphaPremultipliedLast);
        double value = cases[at].over, drawn = cases[at].source;
        CGContextSetRGBFillColor(context, value, value, value, 1);
        CGContextFillRect(context, CGRectMake(0, 0, 1, 1));
        CGContextSetBlendMode(context, cases[at].mode);
        CGContextSetRGBFillColor(context, drawn, drawn, drawn, cases[at].alpha);
        CGContextFillRect(context, CGRectMake(0, 0, 1, 1));
        if (abs(pixel[0] - (int)(cases[at].wanted * 255 + 0.5)) > 2 || pixel[3] != 255)
            printf("%d: blend %d of %g gives %d, %d\n", __LINE__, cases[at].mode, drawn, pixel[0], pixel[3]);
        CGContextRelease(context);
    }

    // a layer of a gray that has a name of its own keeps its values
    CGColorSpaceRef named = CGColorSpaceCreateWithName(kCGColorSpaceGenericGray);
    CGContextRef context = CGBitmapContextCreate(pixels, SIDE, SIDE, 8, SIDE, named, kCGImageAlphaNone);
    const CGFloat half[] = {0.5, 1};
    CGColorRef color = CGColorCreate(named, half);
    CGContextSetFillColorWithColor(context, color);
    CGContextBeginTransparencyLayer(context, NULL);
    CGContextFillRect(context, CGRectMake(0, 0, SIDE, SIDE));
    CGContextEndTransparencyLayer(context);
    CHECK(abs(pixels[4][4] - 128) <= 1);
    CGColorRelease(color);
    CGContextRelease(context);
    CGColorSpaceRelease(named);

    // the two halves of a layer do not add up where they overlap, as they do without it
    for (int layer = 0; layer < 2; layer++) {
        CGContextRef context = paper();
        CGContextSetAlpha(context, 0.5);
        if (layer)
            CGContextBeginTransparencyLayer(context, NULL);
        CGContextFillRect(context, CGRectMake(2, 2, 8, 8));
        CGContextFillRect(context, CGRectMake(6, 6, 8, 8));
        if (layer)
            CGContextEndTransparencyLayer(context);
        CHECK(pixels[SIDE - 4][3] == 127 || pixels[SIDE - 4][3] == 128);
        CHECK(layer ? pixels[SIDE - 8][7] <= 128 : abs(pixels[SIDE - 8][7] - 191) <= 1);
        CGContextRelease(context);
    }
    CGColorSpaceRelease(rgb);
}

int bench_main(void)
{
    areas();
    lines();
    images();
    clips();
    blends();
    return 0;
}
