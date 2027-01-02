// SPDX-License-Identifier: Apache-2.0
#import <CoreText/CTFontDescriptor.h>
#import <Foundation/NSObject.h>

@class NSData, NSDictionary;

/* What a CTFontDescriptorRef is. It can hold the data of a font that is not installed, and which face of it. */
@interface KTFontDescriptor : NSObject <NSCopying> {
    NSDictionary *_attributes;
    NSData *_fontData;
    int _faceIndex;
    uint32_t _options;
}

- (instancetype) initWithAttributes: (NSDictionary *) attributes fontData: (NSData *) data;
- (instancetype) initWithAttributes: (NSDictionary *) attributes fontData: (NSData *) data faceIndex: (int) faceIndex;
- (instancetype) initWithAttributes: (NSDictionary *) attributes
                           fontData: (NSData *) data
                          faceIndex: (int) faceIndex
                            options: (uint32_t) options;

- (NSDictionary *) attributes;
- (NSData *) fontData;
- (int) faceIndex;
/* CTFontDescriptorOptions */
- (uint32_t) options;

@end

CF_EXTERN_C_BEGIN

CTFontDescriptorRef KTFontDescriptorCreateWithFontData(CFDictionaryRef attributes, CFDataRef data);
CTFontDescriptorRef KTFontDescriptorCreateWithFontDataAndFaceIndex(CFDictionaryRef attributes, CFDataRef data,
                                                                   int faceIndex);
CFDataRef KTFontDescriptorGetFontData(CTFontDescriptorRef descriptor);
int KTFontDescriptorGetFaceIndex(CTFontDescriptorRef descriptor);


/* In the attributes of the descriptor of a system font: that it is one, and its CTFontUIFontType */
extern const CFStringRef KTFontSystemUIAttribute;
extern const CFStringRef KTFontUIFontTypeAttribute;

/* A weight or width trait, from -1 to 1, on the scale of CSS. The weights of the system font have steps of their
 * own. */
CGFloat KTFontCSSWeightForWeightTrait(CGFloat weight, BOOL system);
CGFloat KTFontCSSWidthForWidthTrait(CGFloat width);

CF_EXTERN_C_END
