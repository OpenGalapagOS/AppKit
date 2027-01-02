// SPDX-License-Identifier: Apache-2.0
//
// The installed fonts, asked for with the names of Fontconfig that Onyx2D and AppKit call. What answers is
// fonts.m beside this file, and not Fontconfig: there are no configuration files, and only what those two call
// is here. A pattern is a list of properties with their values, for a font that is there or for one that is
// wanted.
#pragma once

#include <stdarg.h>
#include <stdbool.h>
#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

#define FcPublic __attribute__((visibility("default")))

typedef unsigned char FcChar8;
typedef uint32_t FcChar32;
typedef int FcBool;

enum { FcFalse, FcTrue, FcDontCare };

#define FC_FAMILY "family"
#define FC_STYLE "style"
#define FC_SLANT "slant"
#define FC_WEIGHT "weight"
#define FC_WIDTH "width"
#define FC_SIZE "size"
#define FC_SPACING "spacing"
#define FC_FILE "file"
#define FC_INDEX "index"
#define FC_OUTLINE "outline"
#define FC_SCALABLE "scalable"
#define FC_COLOR "color"
#define FC_CHARSET "charset"
#define FC_LANG "lang"
#define FC_FULLNAME "fullname"
#define FC_POSTSCRIPT_NAME "postscriptname"
#define FC_VARIABLE "variable"

enum {
    FC_WEIGHT_THIN = 0,
    FC_WEIGHT_EXTRALIGHT = 40,
    FC_WEIGHT_LIGHT = 50,
    FC_WEIGHT_REGULAR = 80,
    FC_WEIGHT_MEDIUM = 100,
    FC_WEIGHT_SEMIBOLD = 180,
    FC_WEIGHT_BOLD = 200,
    FC_WEIGHT_EXTRABOLD = 205,
    FC_WEIGHT_BLACK = 210,
};

enum { FC_SLANT_ROMAN = 0, FC_SLANT_ITALIC = 100, FC_SLANT_OBLIQUE = 110 };

// In percent of the usual width
enum {
    FC_WIDTH_ULTRACONDENSED = 50,
    FC_WIDTH_EXTRACONDENSED = 63,
    FC_WIDTH_CONDENSED = 75,
    FC_WIDTH_SEMICONDENSED = 87,
    FC_WIDTH_NORMAL = 100,
    FC_WIDTH_SEMIEXPANDED = 113,
    FC_WIDTH_EXPANDED = 125,
    FC_WIDTH_EXTRAEXPANDED = 150,
    FC_WIDTH_ULTRAEXPANDED = 200,
};

enum { FC_PROPORTIONAL = 0, FC_DUAL = 90, FC_MONO = 100, FC_CHARCELL = 110 };

typedef enum {
    FcResultMatch,
    FcResultNoMatch,
    FcResultTypeMismatch,
    FcResultNoId,
    FcResultOutOfMemory,
} FcResult;

typedef enum { FcMatchPattern, FcMatchFont, FcMatchScan } FcMatchKind;
typedef enum { FcSetSystem, FcSetApplication } FcSetName;
typedef enum { FcLangEqual, FcLangDifferentCountry, FcLangDifferentTerritory = 1, FcLangDifferentLang } FcLangResult;

typedef struct _FcPattern FcPattern;
typedef struct _FcConfig FcConfig;
typedef struct _FcCharSet FcCharSet;
typedef struct _FcLangSet FcLangSet;

typedef struct {
    int nfont;
    int sfont;
    FcPattern **fonts;
} FcFontSet;

typedef struct {
    int nobject;
    int sobject;
    const char **objects;
} FcObjectSet;

FcPublic FcPattern *FcPatternCreate(void);
FcPublic void FcPatternReference(FcPattern *pattern);
FcPublic void FcPatternDestroy(FcPattern *pattern);
FcPublic FcBool FcPatternAddString(FcPattern *pattern, const char *object, const FcChar8 *value);
FcPublic FcBool FcPatternAddInteger(FcPattern *pattern, const char *object, int value);
FcPublic FcBool FcPatternAddDouble(FcPattern *pattern, const char *object, double value);
FcPublic FcBool FcPatternAddBool(FcPattern *pattern, const char *object, FcBool value);
FcPublic FcBool FcPatternAddCharSet(FcPattern *pattern, const char *object, const FcCharSet *value);
// What is given back belongs to the pattern.
FcPublic FcResult FcPatternGetString(const FcPattern *pattern, const char *object, int n, FcChar8 **value);
FcPublic FcResult FcPatternGetInteger(const FcPattern *pattern, const char *object, int n, int *value);
FcPublic FcResult FcPatternGetDouble(const FcPattern *pattern, const char *object, int n, double *value);
FcPublic FcResult FcPatternGetBool(const FcPattern *pattern, const char *object, int n, FcBool *value);
FcPublic FcResult FcPatternGetCharSet(const FcPattern *pattern, const char *object, int n, FcCharSet **value);
FcPublic FcResult FcPatternGetLangSet(const FcPattern *pattern, const char *object, int n, FcLangSet **value);
// "Family,other family:bold:lang=ko"
FcPublic FcPattern *FcNameParse(const FcChar8 *name);
FcPublic FcChar8 *FcNameUnparse(FcPattern *pattern);
FcPublic void FcStrFree(FcChar8 *text);

FcPublic FcObjectSet *FcObjectSetCreate(void);
FcPublic FcBool FcObjectSetAdd(FcObjectSet *set, const char *object);
FcPublic FcObjectSet *FcObjectSetBuild(const char *first, ...) __attribute__((sentinel));
FcPublic void FcObjectSetDestroy(FcObjectSet *set);
FcPublic void FcFontSetDestroy(FcFontSet *set);

FcPublic FcCharSet *FcCharSetCreate(void);
FcPublic void FcCharSetDestroy(FcCharSet *set);
FcPublic FcBool FcCharSetAddChar(FcCharSet *set, FcChar32 character);
FcPublic FcBool FcCharSetHasChar(const FcCharSet *set, FcChar32 character);
FcPublic FcBool FcCharSetIsSubset(const FcCharSet *set, const FcCharSet *of);
FcPublic FcLangResult FcLangSetHasLang(const FcLangSet *set, const FcChar8 *language);

// Weights as fonts have them, from 1 to 1000, and as patterns have them
FcPublic int FcWeightFromOpenType(int weight);
FcPublic double FcWeightFromOpenTypeDouble(double weight);
FcPublic double FcWeightToOpenTypeDouble(double weight);

// With the fonts of the system, of the computer and of the user
FcPublic FcConfig *FcInitLoadConfigAndFonts(void);
FcPublic FcFontSet *FcConfigGetFonts(FcConfig *config, FcSetName name);
FcPublic FcBool FcConfigAppFontAddFile(FcConfig *config, const FcChar8 *path);
FcPublic FcBool FcConfigAppFontAddDir(FcConfig *config, const FcChar8 *path);
FcPublic void FcConfigAppFontClear(FcConfig *config);
// What a pattern leaves open is filled in, so that the best font for it can be told.
FcPublic FcBool FcConfigSubstitute(FcConfig *config, FcPattern *pattern, FcMatchKind kind);
FcPublic void FcDefaultSubstitute(FcPattern *pattern);
// The fonts that have all that the pattern says
FcPublic FcFontSet *FcFontList(FcConfig *config, FcPattern *pattern, FcObjectSet *objects);
// Every font, the best for the pattern first
FcPublic FcFontSet *FcFontSort(FcConfig *config, FcPattern *pattern, FcBool trim, FcCharSet **characters,
                               FcResult *result);
FcPublic FcPattern *FcFontMatch(FcConfig *config, FcPattern *pattern, FcResult *result);

#ifdef __cplusplus
}
#endif
