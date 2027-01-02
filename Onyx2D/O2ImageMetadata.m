// SPDX-License-Identifier: Apache-2.0
#import <Onyx2D/O2Decoder_TIFF.h>
#import <Onyx2D/O2ImageMetadata.h>
#import <Onyx2D/O2ImageSource.h>

#include <png.h>

#include <math.h>

// TIFF 6.0, section 2, and the tags of section 8 that hold text
enum { ASCII = 2, SHORT = 3, LONG = 4, RATIONAL = 5 };

static void append(NSMutableData *data, uint32_t value, int size)
{
    for (int shift = 8 * (size - 1); shift >= 0; shift -= 8) {
        uint8_t byte = (uint8_t)(value >> shift);
        [data appendBytes: &byte length: 1];
    }
}

@implementation O2TIFFEntry

+ (instancetype) entryWithTag: (uint16_t) tag type: (uint16_t) type count: (uint32_t) count value: (NSData *) value
{
    O2TIFFEntry *entry = [[[self alloc] init] autorelease];
    entry->_tag = tag;
    entry->_type = type;
    entry->_count = count;
    entry->_value = [value copy];
    return entry;
}

+ (instancetype) shortEntryWithTag: (uint16_t) tag value: (uint16_t) value
{
    NSMutableData *data = [NSMutableData data];
    append(data, value, 2);
    return [self entryWithTag: tag type: SHORT count: 1 value: data];
}

+ (instancetype) longsEntryWithTag: (uint16_t) tag values: (const uint32_t *) values count: (uint32_t) count
{
    NSMutableData *data = [NSMutableData dataWithCapacity: 4 * (NSUInteger)count];
    for (uint32_t i = 0; i < count; i++)
        append(data, values[i], 4);
    return [self entryWithTag: tag type: LONG count: count value: data];
}

+ (instancetype) rationalEntryWithTag: (uint16_t) tag value: (double) value
{
    NSMutableData *data = [NSMutableData data];
    double denominator = value * 10000 <= UINT32_MAX ? 10000 : 1;
    append(data, (uint32_t)fmin(fmax(round(value * denominator), 0), UINT32_MAX), 4);
    append(data, (uint32_t)denominator, 4);
    return [self entryWithTag: tag type: RATIONAL count: 1 value: data];
}

+ (instancetype) stringEntryWithTag: (uint16_t) tag value: (NSString *) value
{
    NSMutableData *data = [[[value dataUsingEncoding: NSASCIIStringEncoding] mutableCopy] autorelease];
    if (data == nil)
        return nil;
    [data appendBytes: "" length: 1];
    return [self entryWithTag: tag type: ASCII count: (uint32_t)[data length] value: data];
}

- (void) dealloc
{
    [_value release];
    [super dealloc];
}

- (NSComparisonResult) compareByTag: (O2TIFFEntry *) other
{
    return _tag < other->_tag ? NSOrderedAscending : _tag > other->_tag ? NSOrderedDescending : NSOrderedSame;
}

@end

NSData *O2TIFFDirectoryData(NSArray *entries, uint32_t offset, uint32_t next)
{
    NSArray *sorted = [entries sortedArrayUsingSelector: @selector(compareByTag:)];
    NSMutableData *directory = [NSMutableData data], *values = [NSMutableData data];
    uint32_t after = offset + 2 + 12 * (uint32_t)[sorted count] + 4;

    append(directory, (uint32_t)[sorted count], 2);
    for (O2TIFFEntry *entry in sorted) {
        NSUInteger length = [entry->_value length];
        append(directory, entry->_tag, 2);
        append(directory, entry->_type, 2);
        append(directory, entry->_count, 4);
        if (length <= 4) {
            [directory appendData: entry->_value];
            [directory increaseLengthBy: 4 - length];
        } else {
            append(directory, after + (uint32_t)[values length], 4);
            [values appendData: entry->_value];
            // a value begins on a word
            [values increaseLengthBy: length % 2];
        }
    }
    append(directory, next, 4);
    [directory appendData: values];
    return directory;
}

static NSNumber *number(NSDictionary *properties, NSString *key)
{
    id value = [properties objectForKey: key];
    return [value isKindOfClass: [NSNumber class]] ? value : nil;
}

static NSDictionary *fieldsOfTIFF(NSDictionary *properties)
{
    id fields = [properties objectForKey: kO2ImagePropertyTIFFDictionary];
    return [fields isKindOfClass: [NSDictionary class]] ? fields : nil;
}

NSMutableArray *O2ImageMetadataEntries(NSDictionary *properties, size_t width, size_t height, BOOL exif)
{
    static const struct {
        NSString *key;
        uint16_t tag;
    } texts[] = {
        {@"ImageDescription", 270}, {@"Make", 271},   {@"Model", 272},      {@"Software", 305},
        {@"DateTime", 306},         {@"Artist", 315}, {@"Copyright", 33432},
    };
    NSMutableArray *entries = [NSMutableArray array];
    NSDictionary *fields = fieldsOfTIFF(properties);
    NSNumber *orientation = number(properties, kO2ImagePropertyOrientation);

    if (orientation == nil)
        orientation = number(fields, kO2ImagePropertyTIFFOrientation);
    if ([orientation intValue] >= 1 && [orientation intValue] <= 8)
        [entries addObject: [O2TIFFEntry shortEntryWithTag: NSTIFFTagOrientation value: [orientation intValue]]];
    for (size_t i = 0; i < sizeof(texts) / sizeof(texts[0]); i++) {
        id text = [fields objectForKey: texts[i].key];
        O2TIFFEntry *entry = [text isKindOfClass: [NSString class]]
                                 ? [O2TIFFEntry stringEntryWithTag: texts[i].tag value: text]
                                 : nil;
        if (entry != nil)
            [entries addObject: entry];
    }
    if (exif && [entries count] > 0) {
        const uint32_t size[2] = {(uint32_t)width, (uint32_t)height};
        double x, y;
        uint16_t unit;
        [entries addObject: [O2TIFFEntry longsEntryWithTag: NSTIFFTagImageWidth values: &size[0] count: 1]];
        [entries addObject: [O2TIFFEntry longsEntryWithTag: NSTIFFTagImageLength values: &size[1] count: 1]];
        if (O2ImageMetadataResolution(properties, NO, &x, &y, &unit)) {
            [entries addObject: [O2TIFFEntry rationalEntryWithTag: NSTIFFTagXResolution value: x]];
            [entries addObject: [O2TIFFEntry rationalEntryWithTag: NSTIFFTagYResolution value: y]];
            [entries addObject: [O2TIFFEntry shortEntryWithTag: NSTIFFTagResolutionUnit value: unit]];
        }
    }
    return entries;
}

NSData *O2ImageMetadataExifData(NSDictionary *properties, size_t width, size_t height)
{
    static const uint8_t header[8] = {'M', 'M', 0, 42, 0, 0, 0, sizeof(header)};
    NSArray *entries = O2ImageMetadataEntries(properties, width, height, YES);

    if ([entries count] == 0)
        return nil;
    NSMutableData *data = [NSMutableData dataWithBytes: header length: sizeof(header)];
    [data appendData: O2TIFFDirectoryData(entries, sizeof(header), 0)];
    return data;
}

BOOL O2ImageMetadataResolution(NSDictionary *properties, BOOL inInches, double *x, double *y, uint16_t *unit)
{
    enum { INCH = 2, CENTIMETRE = 3 };
    NSNumber *across = number(properties, kO2ImagePropertyDPIWidth);
    NSNumber *down = number(properties, kO2ImagePropertyDPIHeight);
    uint16_t found = INCH;

    if (across == nil && down == nil) {
        NSDictionary *fields = fieldsOfTIFF(properties);
        across = number(fields, kO2ImagePropertyTIFFXResolution);
        down = number(fields, kO2ImagePropertyTIFFYResolution);
        if ([number(fields, @"ResolutionUnit") intValue] == CENTIMETRE)
            found = CENTIMETRE;
    }
    double first = [across ?: down doubleValue], second = [down ?: across doubleValue];
    if (!(first > 0) || !(second > 0) || isinf(first) || isinf(second))
        return NO;
    double scale = found == CENTIMETRE && inInches ? 2.54 : 1;
    *x = first * scale;
    *y = second * scale;
    *unit = inInches ? INCH : found;
    return YES;
}

void O2PNGWriteInfo(png_structrp png, png_infop info, NSDictionary *properties, size_t width, size_t height)
{
    double x, y;
    uint16_t unit;
    NSData *exif = O2ImageMetadataExifData(properties, width, height);

    // the unit of pHYs is the metre
    if (O2ImageMetadataResolution(properties, YES, &x, &y, &unit))
        png_set_pHYs(png, info, (png_uint_32)lround(x / 0.0254), (png_uint_32)lround(y / 0.0254), PNG_RESOLUTION_METER);
    if (exif != nil)
        png_set_eXIf_1(png, info, (png_uint_32)[exif length], (png_bytep)[exif bytes]);
    png_write_info(png, info);
}
