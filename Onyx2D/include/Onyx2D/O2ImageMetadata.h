// SPDX-License-Identifier: Apache-2.0
//
// What the properties of an image say beside its pixels, as the fields of TIFF 6.0, which Exif has too.
#import <Foundation/Foundation.h>

@interface O2TIFFEntry : NSObject {
  @public
    uint16_t _tag;
    uint16_t _type;
    uint32_t _count;
    // big endian, as it goes into the file
    NSData *_value;
}

+ (instancetype) entryWithTag: (uint16_t) tag
                         type: (uint16_t) type
                        count: (uint32_t) count
                        value: (NSData *) value;
+ (instancetype) shortEntryWithTag: (uint16_t) tag value: (uint16_t) value;
+ (instancetype) longsEntryWithTag: (uint16_t) tag values: (const uint32_t *) values count: (uint32_t) count;
// The closest fraction whose denominator is 10000, or the whole number for what is too large for that
+ (instancetype) rationalEntryWithTag: (uint16_t) tag value: (double) value;
// ASCII, as TIFF has it. nil for a string that is not
+ (instancetype) stringEntryWithTag: (uint16_t) tag value: (NSString *) value;

@end

// A directory in the order of its tags, and after it the values that do not fit in it. offset is where the
// directory begins in the file. The length does not depend on any of the offsets.
NSData *O2TIFFDirectoryData(NSArray *entries, uint32_t offset, uint32_t next);

// What the properties say of the image that the encoder does not write by itself: how it is turned, and the
// texts of {TIFF}. With exif also the resolution and the size, which are the encoder's own in a TIFF file.
NSMutableArray *O2ImageMetadataEntries(NSDictionary *properties, size_t width, size_t height, BOOL exif);

// A whole TIFF file of these fields and no image, which is what Exif is in a JPEG file. nil when the
// properties say nothing.
NSData *O2ImageMetadataExifData(NSDictionary *properties, size_t width, size_t height);

// The pixels per unit that the properties ask for, in inches where the format knows no other unit. NO, with
// nothing changed, when they do not say.
BOOL O2ImageMetadataResolution(NSDictionary *properties, BOOL inInches, double *x, double *y, uint16_t *unit);

// png_write_info() of libpng, with the resolution and the fields of the properties in their chunks before it
struct png_struct_def;
struct png_info_def;
void O2PNGWriteInfo(struct png_struct_def *png, struct png_info_def *info, NSDictionary *properties, size_t width,
                    size_t height);
