// SPDX-License-Identifier: Apache-2.0
// Colour spaces that are turned into each other, profiles as files have them, and colours that go around a point.
#include <ColorSync/ColorSync.h>
#include <CoreGraphics/CoreGraphics.h>
#include <bench.h>
#include <math.h>
#include <stdlib.h>

static bool near(double one, double other, double room) { return fabs(one - other) <= room; }

static void turned(CFStringRef from, const CGFloat *in, CFStringRef to, const CGFloat *wanted)
{
    CGColorSpaceRef source = CGColorSpaceCreateWithName(from), target = CGColorSpaceCreateWithName(to);
    CGColorRef color = CGColorCreate(source, in);
    CGColorRef got = CGColorCreateCopyByMatchingToColorSpace(target, kCGRenderingIntentDefault, color, NULL);
    const CGFloat *values = CGColorGetComponents(got);

    for (size_t at = 0; at < CGColorGetNumberOfComponents(got); at++)
        if (!near(values[at], wanted[at], 0.002))
            printf("%s: value %zu is %f and not %f\n", CFStringGetCStringPtr(to, kCFStringEncodingASCII), at,
                   values[at], wanted[at]);
    CGColorRelease(got);
    CGColorRelease(color);
    CGColorSpaceRelease(source);
    CGColorSpaceRelease(target);
}
#define LIST(...) (const CGFloat[]){__VA_ARGS__}

static void spaces(void)
{
    // IEC 61966-2-1: a half is 0.2140 of the light
    turned(kCGColorSpaceSRGB, LIST(0.5, 0, 1, 0.25), kCGColorSpaceLinearSRGB, LIST(0.2140, 0, 1, 0.25));
    // the red of sRGB in the space of a wider display
    turned(kCGColorSpaceSRGB, LIST(1, 0, 0, 1), kCGColorSpaceDisplayP3, LIST(0.9175, 0.2003, 0.1386, 1));
    turned(kCGColorSpaceDisplayP3, LIST(0.9175, 0.2003, 0.1386, 1), kCGColorSpaceSRGB, LIST(1, 0, 0, 1));
    // and the other way it is outside, which only an extended space can say
    turned(kCGColorSpaceDisplayP3, LIST(1, 0, 0, 1), kCGColorSpaceSRGB, LIST(1, 0, 0, 1));
    turned(kCGColorSpaceDisplayP3, LIST(1, 0, 0, 1), kCGColorSpaceExtendedSRGB, LIST(1.0930, -0.2267, -0.1501, 1));
    // white is white everywhere, and gray has no colour
    turned(kCGColorSpaceAdobeRGB1998, LIST(1, 1, 1, 1), kCGColorSpaceITUR_2020, LIST(1, 1, 1, 1));
    turned(kCGColorSpaceGenericGrayGamma2_2, LIST(0.5, 1), kCGColorSpaceLinearSRGB, LIST(0.2176, 0.2176, 0.2176, 1));
    turned(kCGColorSpaceLinearSRGB, LIST(0, 1, 0, 1), kCGColorSpaceLinearGray, LIST(0.7169, 1));
}

static void profiles(void)
{
    static const char *const names[] = {"SRGB", "LinearSRGB", "DisplayP3", "ITUR_709", "ITUR_2020", "AdobeRGB1998",
                                        "GenericRGB", "GenericGray", "GenericGrayGamma2_2", "LinearGray"};

    for (size_t at = 0; at < sizeof(names) / sizeof(names[0]); at++) {
        CFStringRef name = CFStringCreateWithFormat(NULL, NULL, CFSTR("kCGColorSpace%s"), names[at]);
        CGColorSpaceRef space = CGColorSpaceCreateWithName(name);
        CFDataRef data = CGColorSpaceCopyICCData(space);
        CGColorSpaceRef again = data ? CGColorSpaceCreateWithICCData(data) : NULL;
        ColorSyncProfileRef profile = data ? ColorSyncProfileCreate(data, NULL) : NULL;
        if (profile == NULL || again == NULL || !CFEqual(CGColorSpaceGetName(again) ?: CFSTR(""), name))
            printf("%s does not come back from its profile\n", names[at]);
        else {
            const unsigned char *bytes = CFDataGetBytePtr(data);
            CFStringRef says = ColorSyncProfileCopyDescriptionString(profile);
            CHECK(says != NULL && CFStringGetLength(says) > 3);
            CHECK(CFDataGetLength(data) % 4 == 0 && bytes[8] == 4 && !memcmp(bytes + 36, "acsp", 4));
            // each tag is inside the profile and begins on 4 bytes
            unsigned count = bytes[131];
            for (unsigned tag = 0; tag < count; tag++) {
                const unsigned char *entry = bytes + 132 + 12 * tag;
                unsigned place = entry[6] << 8 | entry[7], length = entry[10] << 8 | entry[11];
                CHECK(place % 4 == 0 && place >= 132 + 12 * count && place + length <= CFDataGetLength(data));
            }
            CFRelease(says);
        }
        if (profile) CFRelease(profile);
        CGColorSpaceRelease(again);
        if (data) CFRelease(data);
        CGColorSpaceRelease(space);
        CFRelease(name);
    }

    ColorSyncProfileRef one = ColorSyncProfileCreateWithName(kColorSyncSRGBProfile);
    ColorSyncProfileRef other = ColorSyncProfileCreateWithName(kColorSyncSRGBProfile);
    CHECK(one != other && CFEqual(one, other) && CFHash(one) == CFHash(other));
    CHECK(CFGetTypeID(one) == ColorSyncProfileGetTypeID());
    CFStringRef says = ColorSyncProfileCopyDescriptionString(one);
    CHECK(CFEqual(says, CFSTR("sRGB IEC61966-2.1")));
    CFRelease(says);
    CFRelease(one);
    CFRelease(other);
    CHECK(ColorSyncProfileCreateWithName(CFSTR("none")) == NULL);
    CFDataRef cut = CFDataCreate(NULL, (const UInt8 *)"acsp", 4);
    CHECK(ColorSyncProfileCreate(cut, NULL) == NULL);
    CFRelease(cut);
}

static void around(void)
{
    enum { SIDE = 40 };
    static unsigned char pixels[SIDE][SIDE][4];
    CGColorSpaceRef rgb = CGColorSpaceCreateDeviceRGB();
    CGContextRef context = CGBitmapContextCreate(pixels, SIDE, SIDE, 8, SIDE * 4, rgb, kCGImageAlphaPremultipliedLast);
    const CGFloat colors[] = {0, 0, 0, 1, 1, 1, 1, 1};
    CGGradientRef gradient = CGGradientCreateWithColorComponents(rgb, colors, NULL, 2);

    extern void CGContextDrawConicGradient(CGContextRef, CGGradientRef, CGPoint, CGFloat);
    CGContextDrawConicGradient(context, gradient, CGPointMake(20, 20), M_PI / 2);
    for (int y = 0; y < SIDE; y++)
        for (int x = 0; x < SIDE; x++) {
            // from up, counterclockwise
            double turn = atan2(20 - (y + 0.5), x + 0.5 - 20) / (2 * M_PI) - 0.25;
            turn -= floor(turn);
            double away = hypot(x + 0.5 - 20, y + 0.5 - 20);
            // near the centre a pixel has much of the turn, and at the beginning black meets white
            if (away > 4 && turn > 0.03 && turn < 0.97 && !near(pixels[y][x][0] / 255.0, turn, 0.02))
                printf("%d: at %d, %d it is %d and not %f\n", __LINE__, x, y, pixels[y][x][0], turn * 255);
            CHECK(pixels[y][x][3] == 255);
        }
    CGGradientRelease(gradient);
    CGContextRelease(context);
    CGColorSpaceRelease(rgb);
}

int bench_main(void)
{
    spaces();
    profiles();
    around();
    return 0;
}
