// SPDX-License-Identifier: Apache-2.0
//
// A context may hand its drawing to functions of an app's own in place of drawing. None can be made here yet,
// so no context has any, and each of these says that the drawing is still to be done.
#ifndef CGCONTEXTINTERNAL_H
#define CGCONTEXTINTERNAL_H

#include <CoreGraphics/CGContext.h>
#import <Onyx2D/O2BitmapContext.h>
#import <Onyx2D/O2PDFContext.h>
#include <stdbool.h>

// What a context draws into. The numbers are ours.
typedef enum {
    kCGContextTypeUnknown,
    kCGContextTypePDF,
    kCGContextTypeBitmap,
    kCGContextTypeIOSurface,
} CGContextType;

static inline CGContextType CGContextGetType(CGContextRef context)
{
    if ([(id)context isKindOfClass: [O2BitmapContext class]])
        return kCGContextTypeBitmap;
    return [(id)context isKindOfClass: [O2PDFContext class]] ? kCGContextTypePDF : kCGContextTypeUnknown;
}

static inline bool _CGContextDelegateBeginLayer(CGContextRef context, CGRect rect, CFDictionaryRef information)
{
    (void)context, (void)rect, (void)information;
    return false;
}

static inline bool _CGContextDelegateShowGlyphsAtPositions(CGContextRef context, const CGGlyph *glyphs,
                                                           const CGPoint *positions, size_t count)
{
    (void)context, (void)glyphs, (void)positions, (void)count;
    return false;
}

#endif
