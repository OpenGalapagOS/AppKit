// SPDX-License-Identifier: Apache-2.0
//
// A conversion between two colour spaces, made once and used for many colours.
#ifndef CGCOLORCONVERSIONINFO_H
#define CGCOLORCONVERSIONINFO_H

#include <CoreFoundation/CFDictionary.h>
#include <CoreGraphics/CGColorSpace.h>
#include <stdarg.h>

typedef const struct CF_BRIDGED_TYPE(id) CGColorConversionInfo *CGColorConversionInfoRef;

COREGRAPHICS_EXPORT CFTypeID CGColorConversionInfoGetTypeID(void);

// What a step of a conversion does with its colour space
typedef CF_ENUM(uint32_t, CGColorConversionInfoTransformType) {
    kCGColorConversionTransformFromSpace = 0,
    kCGColorConversionTransformToSpace = 1,
    kCGColorConversionTransformApplySpace = 2,
};

// NULL without a source. Without a target the colours stay as they are.
COREGRAPHICS_EXPORT CGColorConversionInfoRef CGColorConversionInfoCreate(CGColorSpaceRef source,
                                                                         CGColorSpaceRef target);
COREGRAPHICS_EXPORT CGColorConversionInfoRef CGColorConversionInfoCreateWithOptions(CGColorSpaceRef source,
                                                                                    CGColorSpaceRef target,
                                                                                    CFDictionaryRef options);
// Steps of a space, what is done with it and the intent, up to a space that is NULL
COREGRAPHICS_EXPORT CGColorConversionInfoRef CGColorConversionInfoCreateFromList(
    CFDictionaryRef options, CGColorSpaceRef space, CGColorConversionInfoTransformType transform,
    CGColorRenderingIntent intent, ...);
COREGRAPHICS_EXPORT CGColorConversionInfoRef CGColorConversionInfoCreateFromListWithArguments(
    CFDictionaryRef options, CGColorSpaceRef space, CGColorConversionInfoTransformType transform,
    CGColorRenderingIntent intent, va_list arguments);

COREGRAPHICS_EXPORT const CFStringRef kCGColorConversionBlackPointCompensation;
COREGRAPHICS_EXPORT const CFStringRef kCGColorConversionTRCSize;

#endif
