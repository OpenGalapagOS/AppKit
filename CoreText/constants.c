// SPDX-License-Identifier: Apache-2.0
//
// The names and numbers that the headers promise and no other file here has
#include <CoreText/CoreText.h>

#include "CTFontSPI.h"

// Attributes of text. Those whose values are the same in AppKit have the names of AppKit's.
const CFStringRef kCTBackgroundColorAttributeName = CFSTR("CTBackgroundColor");
const CFStringRef kCTBaselineOffsetAttributeName = CFSTR("NSBaselineOffset");
const CFStringRef kCTFontAttributeName = CFSTR("NSFont");
const CFStringRef kCTForegroundColorAttributeName = CFSTR("CTForegroundColor");
const CFStringRef kCTForegroundColorFromContextAttributeName = CFSTR("CTForegroundColorFromContext");
const CFStringRef kCTGlyphInfoAttributeName = CFSTR("NSGlyphInfo");
const CFStringRef kCTHorizontalInVerticalFormsAttributeName = CFSTR("CTHorizontalInVerticalForms");
const CFStringRef kCTKernAttributeName = CFSTR("NSKern");
const CFStringRef kCTLanguageAttributeName = CFSTR("NSLanguage");
const CFStringRef kCTParagraphStyleAttributeName = CFSTR("NSParagraphStyle");
const CFStringRef kCTStrokeColorAttributeName = CFSTR("CTStrokeColor");
const CFStringRef kCTStrokeWidthAttributeName = CFSTR("NSStrokeWidth");
const CFStringRef kCTSuperscriptAttributeName = CFSTR("CTSuperscript");
const CFStringRef kCTTabColumnTerminatorsAttributeName = CFSTR("NSTabColumnTerminatorsAttributeName");
const CFStringRef kCTTextScaleRatioAttributeName = CFSTR("NSTextScaleRatio");
const CFStringRef kCTTrackingAttributeName = CFSTR("CTTracking");
const CFStringRef kCTUnderlineColorAttributeName = CFSTR("CTUnderlineColor");
const CFStringRef kCTVerticalFormsAttributeName = CFSTR("CTVerticalForms");
const CFStringRef kCTWritingDirectionAttributeName = CFSTR("NSWritingDirection");

// Attributes of frames, and options of typesetters
const CFStringRef kCTFrameClippingPathsAttributeName = CFSTR("CTFrameClippingPaths");
const CFStringRef kCTFrameMaximumNumberOfLinesAttributeName = CFSTR("CTFrameMaximumNumberOfLines");
const CFStringRef kCTFramePathClippingPathAttributeName = CFSTR("CTFramePathClippingPath");
const CFStringRef kCTFramePathFillRuleAttributeName = CFSTR("CTFramePathFillRule");
const CFStringRef kCTFramePathWidthAttributeName = CFSTR("CTFramePathWidth");
const CFStringRef kCTFrameProgressionAttributeName = CFSTR("CTFrameProgression");
const CFStringRef kCTTypesetterOptionAllowUnboundedLayout = CFSTR("CTTypesetterOptionAllowUnboundedLayout");
const CFStringRef kCTTypesetterOptionForcedEmbeddingLevel = CFSTR("CTTypesetterOptionForcedEmbeddingLevel");

// The traits of a font
const CFStringRef kCTFontGradeTrait = CFSTR("NSCTFontGradeTrait");
const CFStringRef kCTFontSlantTrait = CFSTR("NSCTFontSlantTrait");
const CFStringRef kCTFontSymbolicTrait = CFSTR("NSCTFontSymbolicTrait");
const CFStringRef kCTFontUIFontDesignTrait = CFSTR("NSCTFontUIFontDesignTrait");
const CFStringRef kCTFontWeightTrait = CFSTR("NSCTFontWeightTrait");
const CFStringRef kCTFontWidthTrait = CFSTR("NSCTFontWidthTrait");

// Attributes of font descriptors
const CFStringRef kCTFontCSSWeightAttribute = CFSTR("NSCTFontCSSWeightAttribute");
const CFStringRef kCTFontCSSWidthAttribute = CFSTR("NSCTFontCSSWidthAttribute");
const CFStringRef kCTFontDescriptorTextStyleAttribute = CFSTR("NSCTFontUIUsageAttribute");
const CFStringRef kCTFontFallbackOptionAttribute = CFSTR("NSCTFontFallbackOptionAttribute");
const CFStringRef kCTFontIgnoreLegibilityWeightAttribute = CFSTR("NSCTFontIgnoreLegibilityWeightAttribute");
const CFStringRef kCTFontLanguageAwareLineHeightRatioAttribute = CFSTR("CTFontLanguageAwareLineHeightRatioAttribute");
const CFStringRef kCTFontLegibilityWeightAttribute = CFSTR("CTFontLegibilityWeightAttribute");
const CFStringRef kCTFontOpticalSizeAttribute = CFSTR("NSCTFontOpticalSizeAttribute");
const CFStringRef kCTFontPaletteAttribute = CFSTR("NSCTFontPaletteAttribute");
const CFStringRef kCTFontPaletteColorsAttribute = CFSTR("NSCTFontPaletteColorsAttribute");
const CFStringRef kCTFontPostScriptNameAttribute = CFSTR("NSCTFontPostScriptNameAttribute");
const CFStringRef kCTFontReferenceURLAttribute = CFSTR("NSCTFontReferenceURLAttribute");
const CFStringRef kCTFontSizeCategoryAttribute = CFSTR("NSCTFontSizeCategoryAttribute");
const CFStringRef kCTFontTrackAttribute = CFSTR("NSCTFontTrackAttribute");
const CFStringRef kCTFontUnscaledTrackingAttribute = CFSTR("NSCTFontUnscaledTrackingAttribute");
const CFStringRef kCTFontUserInstalledAttribute = CFSTR("NSCTFontUserInstalledAttribute");

// The system font's designs
const CFStringRef kCTFontUIFontDesignCompact = CFSTR("NSCTFontUIFontDesignCompact");
const CFStringRef kCTFontUIFontDesignCompactRounded = CFSTR("NSCTFontUIFontDesignCompactRounded");
const CFStringRef kCTFontUIFontDesignCompactSoft = CFSTR("NSCTFontUIFontDesignCompactSoft");
const CFStringRef kCTFontUIFontDesignDefault = CFSTR("NSCTFontUIFontDesignDefault");
const CFStringRef kCTFontUIFontDesignMonospaced = CFSTR("NSCTFontUIFontDesignMonospaced");
const CFStringRef kCTFontUIFontDesignRounded = CFSTR("NSCTFontUIFontDesignRounded");
const CFStringRef kCTFontUIFontDesignSerif = CFSTR("NSCTFontUIFontDesignSerif");
const CFStringRef kCTFontUIFontDesignSoft = CFSTR("NSCTFontUIFontDesignSoft");

// What looking for fonts tells
const CFStringRef kCTFontDescriptorMatchingError = CFSTR("CTFontDescriptorMatchingError");
const CFStringRef kCTFontDescriptorMatchingPercentage = CFSTR("CTFontDescriptorMatchingPercentage");
const CFStringRef kCTFontDescriptorMatchingTotalAssetSize = CFSTR("CTFontDescriptorMatchingTotalAssetSize");
const CFStringRef kCTFontDescriptorMatchingTotalDownloadedSize = CFSTR("CTFontDescriptorMatchingTotalDownloadedSize");

// What a setting of a font feature is made of
const CFStringRef kCTFontOpenTypeFeatureTag = CFSTR("CTFeatureOpenTypeTag");
const CFStringRef kCTFontOpenTypeFeatureValue = CFSTR("CTFeatureOpenTypeValue");

// The families of CSS
const CFStringRef kCTFontCSSFamilyCursive = CFSTR("cursive");
const CFStringRef kCTFontCSSFamilyFantasy = CFSTR("fantasy");
const CFStringRef kCTFontCSSFamilyMonospace = CFSTR("monospace");
const CFStringRef kCTFontCSSFamilySansSerif = CFSTR("sans-serif");
const CFStringRef kCTFontCSSFamilySerif = CFSTR("serif");

// The styles of text of the system, and how large the user wants it
const CFStringRef kCTFontContentSizeCategoryAccessibilityL = CFSTR("UICTContentSizeCategoryAccessibilityL");
const CFStringRef kCTFontContentSizeCategoryAccessibilityM = CFSTR("UICTContentSizeCategoryAccessibilityM");
const CFStringRef kCTFontContentSizeCategoryAccessibilityXL = CFSTR("UICTContentSizeCategoryAccessibilityXL");
const CFStringRef kCTFontContentSizeCategoryAccessibilityXXL = CFSTR("UICTContentSizeCategoryAccessibilityXXL");
const CFStringRef kCTFontContentSizeCategoryAccessibilityXXXL = CFSTR("UICTContentSizeCategoryAccessibilityXXXL");
const CFStringRef kCTFontContentSizeCategoryL = CFSTR("UICTContentSizeCategoryL");
const CFStringRef kCTFontContentSizeCategoryM = CFSTR("UICTContentSizeCategoryM");
const CFStringRef kCTFontContentSizeCategoryS = CFSTR("UICTContentSizeCategoryS");
const CFStringRef kCTFontContentSizeCategoryXL = CFSTR("UICTContentSizeCategoryXL");
const CFStringRef kCTFontContentSizeCategoryXS = CFSTR("UICTContentSizeCategoryXS");
const CFStringRef kCTFontContentSizeCategoryXXL = CFSTR("UICTContentSizeCategoryXXL");
const CFStringRef kCTFontContentSizeCategoryXXXL = CFSTR("UICTContentSizeCategoryXXXL");
const CFStringRef kCTFontDescriptorTextStyleRegular = CFSTR("CTFontRegularUsage");
const CFStringRef kCTUIFontTextStyleBody = CFSTR("UICTFontTextStyleBody");
const CFStringRef kCTUIFontTextStyleCallout = CFSTR("UICTFontTextStyleCallout");
const CFStringRef kCTUIFontTextStyleCaption1 = CFSTR("UICTFontTextStyleCaption1");
const CFStringRef kCTUIFontTextStyleCaption2 = CFSTR("UICTFontTextStyleCaption2");
const CFStringRef kCTUIFontTextStyleCaption3 = CFSTR("UICTFontTextStyleCaption3");
const CFStringRef kCTUIFontTextStyleExtraLargeTitle = CFSTR("UICTFontTextStyleExtraLargeTitle");
const CFStringRef kCTUIFontTextStyleExtraLargeTitle2 = CFSTR("UICTFontTextStyleExtraLargeTitle2");
const CFStringRef kCTUIFontTextStyleFootnote = CFSTR("UICTFontTextStyleFootnote");
const CFStringRef kCTUIFontTextStyleFootnote2 = CFSTR("UICTFontTextStyleFootnote2");
const CFStringRef kCTUIFontTextStyleHeadline = CFSTR("UICTFontTextStyleHeadline");
const CFStringRef kCTUIFontTextStyleShortBody = CFSTR("UICTFontTextStyleShortBody");
const CFStringRef kCTUIFontTextStyleShortCaption1 = CFSTR("UICTFontTextStyleShortCaption1");
const CFStringRef kCTUIFontTextStyleShortFootnote = CFSTR("UICTFontTextStyleShortFootnote");
const CFStringRef kCTUIFontTextStyleShortHeadline = CFSTR("UICTFontTextStyleShortHeadline");
const CFStringRef kCTUIFontTextStyleShortSubhead = CFSTR("UICTFontTextStyleShortSubhead");
const CFStringRef kCTUIFontTextStyleSubhead = CFSTR("UICTFontTextStyleSubhead");
const CFStringRef kCTUIFontTextStyleTallBody = CFSTR("UICTFontTextStyleTallBody");
const CFStringRef kCTUIFontTextStyleTitle0 = CFSTR("UICTFontTextStyleTitle0");
const CFStringRef kCTUIFontTextStyleTitle1 = CFSTR("UICTFontTextStyleTitle1");
const CFStringRef kCTUIFontTextStyleTitle2 = CFSTR("UICTFontTextStyleTitle2");
const CFStringRef kCTUIFontTextStyleTitle3 = CFSTR("UICTFontTextStyleTitle3");
const CFStringRef kCTUIFontTextStyleTitle4 = CFSTR("UICTFontTextStyleTitle4");

// Weights and widths, on the scale of the traits: from -1 to 1, with 0 for a regular font
const CGFloat kCTFontWeightUltraLight = -0.8f;
const CGFloat kCTFontWeightThin = -0.6f;
const CGFloat kCTFontWeightLight = -0.4f;
const CGFloat kCTFontWeightRegular = 0;
const CGFloat kCTFontWeightMedium = 0.23f;
const CGFloat kCTFontWeightSemibold = 0.3f;
const CGFloat kCTFontWeightBold = 0.4f;
const CGFloat kCTFontWeightHeavy = 0.56f;
const CGFloat kCTFontWeightBlack = 0.62f;
const CGFloat kCTFontWidthUltraCompressed = -0.5f;
const CGFloat kCTFontWidthExtraCompressed = -0.4f;
const CGFloat kCTFontWidthCompressed = -0.3f;
const CGFloat kCTFontWidthExtraCondensed = -0.3f;
const CGFloat kCTFontWidthCondensed = -0.2f;
const CGFloat kCTFontWidthSemiCondensed = -0.1f;
const CGFloat kCTFontWidthStandard = 0;
const CGFloat kCTFontWidthSemiExpanded = 0.1f;
const CGFloat kCTFontWidthExpanded = 0.2f;
const CGFloat kCTFontWidthExtraExpanded = 0.4f;

// The same weights as a table: the named ones, lighter to bolder, and then steps that programs look up by number.
const double kCTFontDefaultWeights[23] = {
    -0.8f, -0.6f, -0.4f, 0, 0.23f, 0.3f, 0.4f, 0.56f, 0.62f, 0,
    -0.2, -0.8, -0.6, -0.4, 0.23, 0.3, 0.56, 0.62, 0.4, 0, 0.707107,
};
