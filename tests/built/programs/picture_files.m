// SPDX-License-Identifier: Apache-2.0
// Pictures that are written as files and read again, with what is said of them beside the pixels.
#import <CoreGraphics/CoreGraphics.h>
#import <Foundation/Foundation.h>
#import <Onyx2D/O2ImageDestination.h>
#import <Onyx2D/O2ImageMetadata.h>
#import <Onyx2D/O2ImageSource.h>
#include <bench.h>

static CGImageRef picture(void)
{
    static unsigned char pixels[24][24][4];
    CGColorSpaceRef rgb = CGColorSpaceCreateDeviceRGB();
    CGContextRef context = CGBitmapContextCreate(pixels, 24, 24, 8, 96, rgb, kCGImageAlphaPremultipliedLast);
    CGContextSetRGBFillColor(context, 1, 0, 0, 1);
    CGContextFillRect(context, CGRectMake(0, 0, 24, 24));
    CGContextSetRGBFillColor(context, 0, 0, 1, 1);
    CGContextFillRect(context, CGRectMake(0, 16, 16, 8));
    CGImageRef image = CGBitmapContextCreateImage(context);
    CGContextRelease(context);
    CGColorSpaceRelease(rgb);
    return image;
}

static NSData *written(NSString *type, NSDictionary *properties)
{
    NSMutableData *data = [NSMutableData data];
    O2DataConsumerRef consumer = O2DataConsumerCreateWithCFData((CFMutableDataRef) data);
    O2ImageDestinationRef destination =
        O2ImageDestinationCreateWithDataConsumer(consumer, (CFStringRef) type, 1, NULL);
    CGImageRef image = picture();
    O2ImageDestinationAddImage(destination, (O2ImageRef) image, (CFDictionaryRef) properties);
    CHECK(O2ImageDestinationFinalize(destination));
    CGImageRelease(image);
    [(id) destination release];
    [(id) consumer release];
    return data;
}

static void looks(int line, CGImageRef image)
{
    unsigned char pixels[24][24][4] = {0};
    CGColorSpaceRef rgb = CGColorSpaceCreateDeviceRGB();
    CGContextRef context = CGBitmapContextCreate(pixels, 24, 24, 8, 96, rgb, kCGImageAlphaPremultipliedLast);
    CGContextDrawImage(context, CGRectMake(0, 0, 24, 24), image);
    unsigned char *blue = pixels[4][4], *red = pixels[20][20];
    // a JPEG file is only about right
    if (!(blue[2] > 245 && blue[0] < 10 && red[0] > 245 && red[2] < 10))
        printf("%d: blue is %d %d %d and red %d %d %d\n", line, blue[0], blue[1], blue[2], red[0], red[1], red[2]);
    CGContextRelease(context);
    CGColorSpaceRelease(rgb);
}

static void written_and_read(void)
{
    NSDictionary *properties = @{
        @"DPIWidth" : @144, @"DPIHeight" : @144, @"Orientation" : @6,
        @"{TIFF}" : @{@"Artist" : @"Darwin", @"ResolutionUnit" : @2}
    };
    for (NSString *type in @[ @"public.png", @"public.jpeg" ]) {
        NSData *data = written(type, properties);
        CGDataProviderRef provider = CGDataProviderCreateWithCFData((CFDataRef) data);
        CGImageRef image = [type hasSuffix: @"png"]
            ? CGImageCreateWithPNGDataProvider(provider, NULL, false, kCGRenderingIntentDefault)
            : CGImageCreateWithJPEGDataProvider(provider, NULL, false, kCGRenderingIntentDefault);
        CHECK(image != NULL && CGImageGetWidth(image) == 24);
        looks(__LINE__, image);
        CGImageRelease(image);

        // each has the fields of TIFF in it, in a chunk of its own
        NSRange fields = [data rangeOfData: [NSData dataWithBytes: "MM\0*\0\0\0\10" length: 8] options: 0
                                     range: NSMakeRange(0, data.length)];
        CHECK(fields.location != NSNotFound);
        CHECK([data rangeOfData: [NSData dataWithBytes: "Darwin" length: 7] options: 0
                          range: NSMakeRange(0, data.length)].location > fields.location);
        O2ImageSource *source =
            [O2ImageSource newImageSourceWithDataProvider: (O2DataProvider *) provider options: NULL];
        NSDictionary *read = [(NSDictionary *) [source copyPropertiesAtIndex: 0 options: NULL] autorelease];
        CHECK([read[@"PixelWidth"] intValue] == 24);
        if ([type hasSuffix: @"png"])
            CHECK(fabs([read[@"DPIWidth"] doubleValue] - 144) < 0.1);
        [source release];
        CGDataProviderRelease(provider);
    }
}

static void directories(void)
{
    NSArray *entries = @[ [O2TIFFEntry rationalEntryWithTag: 282 value: 72.5],
                          [O2TIFFEntry shortEntryWithTag: 274 value: 3],
                          [O2TIFFEntry stringEntryWithTag: 315 value: @"ab"] ];
    NSData *data = O2TIFFDirectoryData(entries, 8, 0x01020304);
    static const unsigned char wanted[] = {
        0, 3,                                       // three, in the order of their tags
        1, 18, 0, 3, 0, 0, 0, 1, 0, 3, 0, 0,        // 3, at the beginning of its four bytes
        1, 26, 0, 5, 0, 0, 0, 1, 0, 0, 0, 50,       // a fraction, which is after the directory
        1, 59, 0, 2, 0, 0, 0, 3, 'a', 'b', 0, 0,
        1, 2, 3, 4,
        0, 11, 16, 8, 0, 0, 39, 16};                // 725000 of 10000
    CHECK(data.length == sizeof(wanted) && !memcmp(data.bytes, wanted, sizeof(wanted)));

    double x = 1, y = 2;
    uint16_t unit = 9;
    CHECK(!O2ImageMetadataResolution(@{}, YES, &x, &y, &unit) && x == 1 && y == 2 && unit == 9);
    NSDictionary *metric = @{@"{TIFF}" : @{@"XResolution" : @100, @"YResolution" : @200, @"ResolutionUnit" : @3}};
    CHECK(O2ImageMetadataResolution(metric, YES, &x, &y, &unit));
    CHECK(fabs(x - 254) < 1e-9 && fabs(y - 508) < 1e-9 && unit == 2);
    CHECK(O2ImageMetadataResolution(metric, NO, &x, &y, &unit) && x == 100 && y == 200 && unit == 3);
    CHECK(O2ImageMetadataExifData(@{}, 1, 1) == nil);
}

int bench_main(void)
{
    @autoreleasepool {
        written_and_read();
        directories();
    }
    return 0;
}
