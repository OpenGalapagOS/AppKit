// SPDX-License-Identifier: Apache-2.0
//
// A context whose drawing becomes the pages of a PDF document.
#ifndef CGPDFCONTEXT_H
#define CGPDFCONTEXT_H

#include <CoreFoundation/CFDictionary.h>
#include <CoreFoundation/CFURL.h>
#include <CoreGraphics/CGContext.h>
#include <CoreGraphics/CGDataConsumer.h>

COREGRAPHICS_EXPORT CGContextRef CGPDFContextCreate(CGDataConsumerRef consumer, const CGRect *mediaBox,
                                                    CFDictionaryRef auxiliaryInfo);
COREGRAPHICS_EXPORT CGContextRef CGPDFContextCreateWithURL(CFURLRef url, const CGRect *mediaBox,
                                                           CFDictionaryRef auxiliaryInfo);
COREGRAPHICS_EXPORT void CGPDFContextClose(CGContextRef context);
COREGRAPHICS_EXPORT void CGPDFContextBeginPage(CGContextRef context, CFDictionaryRef pageInfo);
COREGRAPHICS_EXPORT void CGPDFContextEndPage(CGContextRef context);

COREGRAPHICS_EXPORT void CGPDFContextSetURLForRect(CGContextRef context, CFURLRef url, CGRect rect);
COREGRAPHICS_EXPORT void CGPDFContextAddDestinationAtPoint(CGContextRef context, CFStringRef name, CGPoint point);
COREGRAPHICS_EXPORT void CGPDFContextSetDestinationForRect(CGContextRef context, CFStringRef name, CGRect rect);
COREGRAPHICS_EXPORT void CGPDFContextSetOutline(CGContextRef context, CFDictionaryRef outline);

// What the dictionary for the document may have
COREGRAPHICS_EXPORT const CFStringRef kCGPDFContextTitle;
COREGRAPHICS_EXPORT const CFStringRef kCGPDFContextAuthor;
COREGRAPHICS_EXPORT const CFStringRef kCGPDFContextSubject;
COREGRAPHICS_EXPORT const CFStringRef kCGPDFContextKeywords;
COREGRAPHICS_EXPORT const CFStringRef kCGPDFContextCreator;
COREGRAPHICS_EXPORT const CFStringRef kCGPDFContextOwnerPassword;
COREGRAPHICS_EXPORT const CFStringRef kCGPDFContextUserPassword;
COREGRAPHICS_EXPORT const CFStringRef kCGPDFContextEncryptionKeyLength;
COREGRAPHICS_EXPORT const CFStringRef kCGPDFContextAccessPermissions;
COREGRAPHICS_EXPORT const CFStringRef kCGPDFContextCreatePDFA;
COREGRAPHICS_EXPORT const CFStringRef kCGPDFContextOutputIntent;
COREGRAPHICS_EXPORT const CFStringRef kCGPDFContextOutputIntents;

// What the dictionary for a page may have
COREGRAPHICS_EXPORT const CFStringRef kCGPDFContextMediaBox;
COREGRAPHICS_EXPORT const CFStringRef kCGPDFContextCropBox;
COREGRAPHICS_EXPORT const CFStringRef kCGPDFContextBleedBox;
COREGRAPHICS_EXPORT const CFStringRef kCGPDFContextTrimBox;
COREGRAPHICS_EXPORT const CFStringRef kCGPDFContextArtBox;

// What an output intent may have
COREGRAPHICS_EXPORT const CFStringRef kCGPDFXOutputIntentSubtype;
COREGRAPHICS_EXPORT const CFStringRef kCGPDFXOutputConditionIdentifier;
COREGRAPHICS_EXPORT const CFStringRef kCGPDFXOutputCondition;
COREGRAPHICS_EXPORT const CFStringRef kCGPDFXRegistryName;
COREGRAPHICS_EXPORT const CFStringRef kCGPDFXInfo;
COREGRAPHICS_EXPORT const CFStringRef kCGPDFXDestinationOutputProfile;

// What an entry of an outline may have
COREGRAPHICS_EXPORT const CFStringRef kCGPDFOutlineTitle;
COREGRAPHICS_EXPORT const CFStringRef kCGPDFOutlineChildren;
COREGRAPHICS_EXPORT const CFStringRef kCGPDFOutlineDestination;
COREGRAPHICS_EXPORT const CFStringRef kCGPDFOutlineDestinationRect;

// The structure of a page, for those who hear it read. The names are those of PDF 32000-1, 14.8.4.
typedef CF_ENUM(int32_t, CGPDFTagType) {
    CGPDFTagTypeDocument = 100,
    CGPDFTagTypePart,
    CGPDFTagTypeArt,
    CGPDFTagTypeSection,
    CGPDFTagTypeDiv,
    CGPDFTagTypeBlockQuote,
    CGPDFTagTypeCaption,
    CGPDFTagTypeTOC,
    CGPDFTagTypeTOCI,
    CGPDFTagTypeIndex,
    CGPDFTagTypeNonStructure,
    CGPDFTagTypePrivate,

    CGPDFTagTypeParagraph = 200,
    CGPDFTagTypeHeader,
    CGPDFTagTypeHeader1,
    CGPDFTagTypeHeader2,
    CGPDFTagTypeHeader3,
    CGPDFTagTypeHeader4,
    CGPDFTagTypeHeader5,
    CGPDFTagTypeHeader6,

    CGPDFTagTypeList = 300,
    CGPDFTagTypeListItem,
    CGPDFTagTypeLabel,
    CGPDFTagTypeListBody,

    CGPDFTagTypeTable = 400,
    CGPDFTagTypeTableRow,
    CGPDFTagTypeTableHeaderCell,
    CGPDFTagTypeTableDataCell,
    CGPDFTagTypeTableHeader,
    CGPDFTagTypeTableBody,
    CGPDFTagTypeTableFooter,

    CGPDFTagTypeSpan = 500,
    CGPDFTagTypeQuote,
    CGPDFTagTypeNote,
    CGPDFTagTypeReference,
    CGPDFTagTypeBibliography,
    CGPDFTagTypeCode,
    CGPDFTagTypeLink,
    CGPDFTagTypeAnnotation,

    CGPDFTagTypeRuby = 600,
    CGPDFTagTypeRubyBaseText,
    CGPDFTagTypeRubyAnnotationText,
    CGPDFTagTypeRubyPunctuation,
    CGPDFTagTypeWarichu,
    CGPDFTagTypeWarichuText,
    CGPDFTagTypeWarichuPunctiation,

    CGPDFTagTypeFigure = 700,
    CGPDFTagTypeFormula,
    CGPDFTagTypeForm,

    CGPDFTagTypeObject = 800,
};

typedef CFStringRef CGPDFTagProperty CF_TYPED_ENUM;

COREGRAPHICS_EXPORT const CGPDFTagProperty kCGPDFTagPropertyActualText;
COREGRAPHICS_EXPORT const CGPDFTagProperty kCGPDFTagPropertyAlternativeText;
COREGRAPHICS_EXPORT const CGPDFTagProperty kCGPDFTagPropertyTitleText;
COREGRAPHICS_EXPORT const CGPDFTagProperty kCGPDFTagPropertyLanguageText;

COREGRAPHICS_EXPORT const char *CGPDFTagTypeGetName(CGPDFTagType tagType);
COREGRAPHICS_EXPORT void CGPDFContextBeginTag(CGContextRef context, CGPDFTagType tagType,
                                              CFDictionaryRef tagProperties);
COREGRAPHICS_EXPORT void CGPDFContextEndTag(CGContextRef context);

#endif
