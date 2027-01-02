// SPDX-License-Identifier: Apache-2.0
//
// Finds the installed fonts, and the best of them for what is wanted. FreeType reads the files.
#include "fontconfig.h"

#import <Foundation/Foundation.h>
#include <ctype.h>
#include <dirent.h>
#include <limits.h>
#include <math.h>
#include <os/lock.h>
#include <pthread.h>
#include <stdatomic.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/stat.h>

#include <ft2build.h>
#include FT_FREETYPE_H
#include FT_MULTIPLE_MASTERS_H
#include FT_SFNT_NAMES_H
#include FT_TRUETYPE_IDS_H
#include FT_TRUETYPE_TABLES_H

// MARK: Sets of characters

// A page of 256 characters for each of the first 0x110000 that has one
enum { PAGES = 0x1100, WORDS = 4 };

struct _FcCharSet {
    _Atomic int references;
    uint64_t (*pages[PAGES])[WORDS];
};

FcCharSet *FcCharSetCreate(void)
{
    FcCharSet *set = calloc(1, sizeof(*set));
    if (set != NULL)
        set->references = 1;
    return set;
}

void FcCharSetDestroy(FcCharSet *set)
{
    if (set == NULL || --set->references > 0)
        return;
    for (int i = 0; i < PAGES; i++)
        free(set->pages[i]);
    free(set);
}

FcBool FcCharSetAddChar(FcCharSet *set, FcChar32 character)
{
    if (character >= PAGES * 256)
        return FcFalse;
    uint64_t (**page)[WORDS] = &set->pages[character >> 8];
    if (*page == NULL && (*page = calloc(1, sizeof(**page))) == NULL)
        return FcFalse;
    (**page)[(character & 255) >> 6] |= 1ull << (character & 63);
    return FcTrue;
}

FcBool FcCharSetHasChar(const FcCharSet *set, FcChar32 character)
{
    if (character >= PAGES * 256 || set->pages[character >> 8] == NULL)
        return FcFalse;
    return ((*set->pages[character >> 8])[(character & 255) >> 6] >> (character & 63)) & 1;
}

FcBool FcCharSetIsSubset(const FcCharSet *set, const FcCharSet *of)
{
    for (int i = 0; i < PAGES; i++) {
        for (int word = 0; set->pages[i] != NULL && word < WORDS; word++) {
            if ((*set->pages[i])[word] & ~(of->pages[i] != NULL ? (*of->pages[i])[word] : 0))
                return FcFalse;
        }
    }
    return FcTrue;
}

// MARK: Languages

// Which characters a font must have for a language: a few that fonts for its neighbours lack. It is told from
// them and not from a list of the whole alphabet. The Latin ones all need the plain letters too.
static const struct {
    const char *name, *characters;
} languages[] = {
    {"ar", "ابتثجحخدذرزسشصضطظعغفقكلمنهوي"}, {"az", "əğış"}, {"be", "ўіы"}, {"bg", "ъщю"}, {"bn", "কখগঘমািু"},
    {"ca", "àçïŀ"}, {"cs", "ěřůž"}, {"cy", "ŵŷ"}, {"da", "æøå"}, {"de", "äöüß"}, {"el", "αβγδωάέ"}, {"en", "aZ"},
    {"es", "ñ¿áü"}, {"et", "õäšž"}, {"eu", "ñ"}, {"fa", "پچژگی"}, {"fi", "äö"}, {"fr", "éèêçœ"}, {"ga", "áéí"},
    {"gu", "કખગમાિ"}, {"he", "אבגדהשת"}, {"hi", "कखगमािी्"}, {"hr", "čćđšž"}, {"hu", "őűáé"}, {"hy", "աբգդև"},
    {"id", "aZ"}, {"is", "þðæö"}, {"it", "àèìòù"}, {"ja", "あいうえおアイウエオ亜圧囲桜沢"}, {"ka", "აბგდევ"},
    {"kk", "әғқңө"}, {"km", "កខគឃា"}, {"kn", "ಕಖಗಮಾ"}, {"ko", "가각간갈감갑값강갖같한글힣"}, {"lo", "ກຂຄງາ"},
    {"lt", "ąčęėįšųūž"}, {"lv", "āčēģīķļņšūž"}, {"mk", "ѓѕјљњќџ"}, {"ml", "കഖഗമാ"}, {"mn", "өү"}, {"mr", "कखगमाळ"},
    {"ms", "aZ"}, {"my", "ကခဂဃာ"}, {"nb", "æøå"}, {"nl", "ëï"}, {"no", "æøå"}, {"pa", "ਕਖਗਮਾ"}, {"pl", "ąćęłńśźż"},
    {"pt", "ãõçáâ"}, {"ro", "ăâîșț"}, {"ru", "абвгдежзийыэюя"}, {"si", "කඛගමා"}, {"sk", "ľĺŕôž"}, {"sl", "čšž"},
    {"sq", "ëç"}, {"sr", "ђјљњћџ"}, {"sv", "åäö"}, {"sw", "aZ"}, {"ta", "கஙசமா"}, {"te", "కఖగమా"}, {"th", "กขคงาิีุู"},
    {"tr", "ğışİ"}, {"uk", "ґєії"}, {"ur", "ٹڈڑںے"}, {"vi", "ăâđêôơưạảấầẩ"},
    {"zh-cn", "们这来国说对时会过学为"}, {"zh-hk", "們這來國說對時會嘅咗喺"}, {"zh-mo", "們這來國說對時會嘅咗喺"},
    {"zh-sg", "们这来国说对时会过学为"}, {"zh-tw", "們這來國說對時會過學為"},
};
enum { LANGUAGES = sizeof(languages) / sizeof(languages[0]) };

struct _FcLangSet {
    bool has[LANGUAGES];
};

static const unsigned char *decoded(const unsigned char *text, FcChar32 *character)
{
    int more = *text < 0x80 ? 0 : *text < 0xE0 ? 1 : *text < 0xF0 ? 2 : 3;
    *character = more == 0 ? *text : *text & (0x3F >> more);
    for (text++; more > 0 && (*text & 0xC0) == 0x80; more--)
        *character = *character << 6 | (*text++ & 0x3F);
    return text;
}

static bool hasAll(const FcCharSet *set, const char *characters)
{
    FcChar32 character;
    for (const unsigned char *at = (const unsigned char *)characters; *at != 0;) {
        at = decoded(at, &character);
        if (!FcCharSetHasChar(set, character))
            return false;
    }
    return true;
}

static FcLangSet *languagesOf(const FcCharSet *set)
{
    FcLangSet *found = calloc(1, sizeof(*found));
    bool latin = hasAll(set, "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ");
    for (int i = 0; found != NULL && i < LANGUAGES; i++) {
        FcChar32 first;
        decoded((const unsigned char *)languages[i].characters, &first);
        found->has[i] = (latin || first >= 0x370) && hasAll(set, languages[i].characters);
    }
    return found;
}

FcLangResult FcLangSetHasLang(const FcLangSet *set, const FcChar8 *language)
{
    size_t main = strcspn((const char *)language, "-_");
    FcLangResult best = FcLangDifferentLang;
    for (int i = 0; i < LANGUAGES; i++) {
        const char *name = languages[i].name;
        if (!set->has[i] || strncasecmp(name, (const char *)language, main) != 0 ||
            (name[main] != 0 && name[main] != '-'))
            continue;
        if (strcasecmp(name, (const char *)language) == 0)
            return FcLangEqual;
        best = FcLangDifferentTerritory;
    }
    return best;
}

// MARK: Patterns

typedef enum { STRING, INTEGER, DOUBLE, BOOLEAN, CHARACTERS } Kind;

typedef struct {
    const char *object;
    Kind kind;
    union {
        char *string;
        int integer;
        double real;
        FcCharSet *characters;
    };
} Value;

struct _FcPattern {
    _Atomic int references;
    int count, room;
    Value *values;
    // What the file says of its characters, read when somebody asks. Another pattern can have that already: the one
    // this is a part of, or that of the whole variable font this is an instance of.
    FcPattern *font;
    pthread_mutex_t lock;
    FcCharSet *characters;
    FcLangSet *languages;
    bool serif;
};

// The names callers give are constants of the header, but nothing says so.
static const char *kept(const char *object)
{
    static const char *const known[] = {
        FC_FAMILY, FC_STYLE, FC_SLANT, FC_WEIGHT, FC_WIDTH, FC_SIZE, FC_SPACING, FC_FILE, FC_INDEX, FC_OUTLINE,
        FC_SCALABLE, FC_COLOR, FC_CHARSET, FC_LANG, FC_FULLNAME, FC_POSTSCRIPT_NAME, FC_VARIABLE,
    };
    for (size_t i = 0; i < sizeof(known) / sizeof(known[0]); i++) {
        if (strcmp(known[i], object) == 0)
            return known[i];
    }
    return NULL;
}

FcPattern *FcPatternCreate(void)
{
    FcPattern *pattern = calloc(1, sizeof(*pattern));
    if (pattern != NULL) {
        pattern->references = 1;
        pthread_mutex_init(&pattern->lock, NULL);
    }
    return pattern;
}

void FcPatternReference(FcPattern *pattern)
{
    pattern->references++;
}

void FcPatternDestroy(FcPattern *pattern)
{
    if (pattern == NULL || --pattern->references > 0)
        return;
    for (int i = 0; i < pattern->count; i++) {
        if (pattern->values[i].kind == STRING)
            free(pattern->values[i].string);
        else if (pattern->values[i].kind == CHARACTERS)
            FcCharSetDestroy(pattern->values[i].characters);
    }
    free(pattern->values);
    FcPatternDestroy(pattern->font);
    FcCharSetDestroy(pattern->characters);
    free(pattern->languages);
    pthread_mutex_destroy(&pattern->lock);
    free(pattern);
}

static FcBool add(FcPattern *pattern, const char *object, Value value)
{
    // An object this does not know is never asked for.
    if ((value.object = kept(object)) == NULL)
        return FcTrue;
    if (pattern->count == pattern->room) {
        int room = pattern->room * 2 + 8;
        Value *values = reallocf(pattern->values, room * sizeof(*values));
        if (values == NULL) {
            pattern->count = pattern->room = 0;
            pattern->values = NULL;
            return FcFalse;
        }
        pattern->values = values;
        pattern->room = room;
    }
    if (value.kind == STRING && (value.string = strdup(value.string)) == NULL)
        return FcFalse;
    if (value.kind == CHARACTERS)
        value.characters->references++;
    pattern->values[pattern->count++] = value;
    return FcTrue;
}

FcBool FcPatternAddString(FcPattern *pattern, const char *object, const FcChar8 *value)
{
    return value != NULL && add(pattern, object, (Value){.kind = STRING, .string = (char *)value});
}

FcBool FcPatternAddInteger(FcPattern *pattern, const char *object, int value)
{
    return add(pattern, object, (Value){.kind = INTEGER, .integer = value});
}

FcBool FcPatternAddDouble(FcPattern *pattern, const char *object, double value)
{
    return add(pattern, object, (Value){.kind = DOUBLE, .real = value});
}

FcBool FcPatternAddBool(FcPattern *pattern, const char *object, FcBool value)
{
    return add(pattern, object, (Value){.kind = BOOLEAN, .integer = value});
}

FcBool FcPatternAddCharSet(FcPattern *pattern, const char *object, const FcCharSet *value)
{
    return add(pattern, object, (Value){.kind = CHARACTERS, .characters = (FcCharSet *)value});
}

static const Value *valued(const FcPattern *pattern, const char *object, int n)
{
    for (int i = 0; i < pattern->count; i++) {
        if (strcmp(pattern->values[i].object, object) == 0 && n-- == 0)
            return &pattern->values[i];
    }
    return NULL;
}

FcResult FcPatternGetString(const FcPattern *pattern, const char *object, int n, FcChar8 **value)
{
    const Value *found = valued(pattern, object, n);
    if (found == NULL)
        return valued(pattern, object, 0) != NULL ? FcResultNoId : FcResultNoMatch;
    if (found->kind != STRING)
        return FcResultTypeMismatch;
    *value = (FcChar8 *)found->string;
    return FcResultMatch;
}

FcResult FcPatternGetDouble(const FcPattern *pattern, const char *object, int n, double *value)
{
    const Value *found = valued(pattern, object, n);
    if (found == NULL)
        return valued(pattern, object, 0) != NULL ? FcResultNoId : FcResultNoMatch;
    if (found->kind != DOUBLE && found->kind != INTEGER)
        return FcResultTypeMismatch;
    *value = found->kind == DOUBLE ? found->real : found->integer;
    return FcResultMatch;
}

FcResult FcPatternGetInteger(const FcPattern *pattern, const char *object, int n, int *value)
{
    double real;
    FcResult result = FcPatternGetDouble(pattern, object, n, &real);
    if (result == FcResultMatch)
        *value = (int)real;
    return result;
}

FcResult FcPatternGetBool(const FcPattern *pattern, const char *object, int n, FcBool *value)
{
    const Value *found = valued(pattern, object, n);
    if (found == NULL)
        return valued(pattern, object, 0) != NULL ? FcResultNoId : FcResultNoMatch;
    if (found->kind != BOOLEAN)
        return FcResultTypeMismatch;
    *value = found->integer;
    return FcResultMatch;
}

// MARK: What a file says

static pthread_mutex_t freeTypeLock = PTHREAD_MUTEX_INITIALIZER;
static FT_Library freeType;

static FT_Face opened(const char *path, FT_Long index)
{
    FT_Face face = NULL;
    pthread_mutex_lock(&freeTypeLock);
    if (freeType == NULL)
        FT_Init_FreeType(&freeType);
    if (freeType != NULL && FT_New_Face(freeType, path, index, &face) != 0)
        face = NULL;
    pthread_mutex_unlock(&freeTypeLock);
    return face;
}

static void closed(FT_Face face)
{
    pthread_mutex_lock(&freeTypeLock);
    FT_Done_Face(face);
    pthread_mutex_unlock(&freeTypeLock);
}

// Reading every character of every font takes long, and few are asked for.
static void readCharacters(FcPattern *font)
{
    if (font->characters != NULL)
        return;
    FcChar8 *path = NULL;
    int index = 0;
    FcPatternGetString(font, FC_FILE, 0, &path);
    FcPatternGetInteger(font, FC_INDEX, 0, &index);
    FcCharSet *set = FcCharSetCreate();
    FT_Face face = path != NULL ? opened((const char *)path, index) : NULL;
    if (face != NULL) {
        FT_UInt glyph;
        if (FT_Select_Charmap(face, FT_ENCODING_UNICODE) == 0) {
            for (FT_ULong at = FT_Get_First_Char(face, &glyph); glyph != 0; at = FT_Get_Next_Char(face, at, &glyph))
                FcCharSetAddChar(set, (FcChar32)at);
        }
        closed(face);
    }
    font->characters = set;
    font->languages = languagesOf(set);
}

static FcPattern *fontOf(const FcPattern *pattern)
{
    FcPattern *font = (FcPattern *)pattern;
    while (font->font != NULL)
        font = font->font;
    if (valued(font, FC_FILE, 0) == NULL)
        return NULL;
    pthread_mutex_lock(&font->lock);
    readCharacters(font);
    pthread_mutex_unlock(&font->lock);
    return font;
}

FcResult FcPatternGetCharSet(const FcPattern *pattern, const char *object, int n, FcCharSet **value)
{
    const Value *found = valued(pattern, object, n);
    if (found != NULL && found->kind == CHARACTERS) {
        *value = found->characters;
        return FcResultMatch;
    }
    FcPattern *font = n == 0 ? fontOf(pattern) : NULL;
    if (font == NULL || font->characters == NULL)
        return FcResultNoMatch;
    *value = font->characters;
    return FcResultMatch;
}

FcResult FcPatternGetLangSet(const FcPattern *pattern, const char *object, int n, FcLangSet **value)
{
    (void)object;
    FcPattern *font = n == 0 ? fontOf(pattern) : NULL;
    if (font == NULL || font->languages == NULL)
        return FcResultNoMatch;
    *value = font->languages;
    return FcResultMatch;
}

// Pairs of a weight in a font and the one patterns have for it
static const double weights[][2] = {
    {100, FC_WEIGHT_THIN}, {200, FC_WEIGHT_EXTRALIGHT}, {300, FC_WEIGHT_LIGHT}, {400, FC_WEIGHT_REGULAR},
    {500, FC_WEIGHT_MEDIUM}, {600, FC_WEIGHT_SEMIBOLD}, {700, FC_WEIGHT_BOLD}, {800, FC_WEIGHT_EXTRABOLD},
    {900, FC_WEIGHT_BLACK}, {1000, 215},
};
enum { STEPS = sizeof(weights) / sizeof(weights[0]) };

static double turned(double weight, int from)
{
    if (weight <= weights[0][from])
        return weights[0][1 - from];
    for (int i = 1; i < STEPS; i++) {
        if (weight <= weights[i][from]) {
            double part = (weight - weights[i - 1][from]) / (weights[i][from] - weights[i - 1][from]);
            return weights[i - 1][1 - from] + part * (weights[i][1 - from] - weights[i - 1][1 - from]);
        }
    }
    return weights[STEPS - 1][1 - from];
}

double FcWeightFromOpenTypeDouble(double weight)
{
    return turned(weight, 0);
}

double FcWeightToOpenTypeDouble(double weight)
{
    return turned(weight, 1);
}

int FcWeightFromOpenType(int weight)
{
    return (int)lround(turned(weight, 0));
}

// A name of the file in UTF-8, or nothing when it is in an encoding of its own.
static char *textOf(const FT_SfntName *name)
{
    CFStringEncoding encoding;
    if (name->platform_id == TT_PLATFORM_MICROSOFT || name->platform_id == TT_PLATFORM_APPLE_UNICODE)
        encoding = kCFStringEncodingUTF16BE;
    else if (name->platform_id == TT_PLATFORM_MACINTOSH && name->encoding_id == TT_MAC_ID_ROMAN)
        encoding = kCFStringEncodingMacRoman;
    else
        return NULL;
    CFStringRef string = CFStringCreateWithBytes(NULL, name->string, name->string_len, encoding, false);
    if (string == NULL)
        return NULL;
    CFIndex room = CFStringGetMaximumSizeForEncoding(CFStringGetLength(string), kCFStringEncodingUTF8) + 1;
    char *text = malloc(room);
    if (text != NULL && (!CFStringGetCString(string, text, room, kCFStringEncodingUTF8) || *text == 0)) {
        free(text);
        text = NULL;
    }
    CFRelease(string);
    return text;
}

static bool isEnglish(const FT_SfntName *name)
{
    switch (name->platform_id) {
    case TT_PLATFORM_MICROSOFT:
        return (name->language_id & 0x3FF) == 9;
    case TT_PLATFORM_MACINTOSH:
        return name->language_id == TT_MAC_LANGID_ENGLISH;
    default:
        return true;
    }
}

static void addOnce(FcPattern *pattern, const char *object, char *text)
{
    FcChar8 *there;
    for (int n = 0; FcPatternGetString(pattern, object, n, &there) == FcResultMatch; n++) {
        if (strcasecmp((const char *)there, text) == 0)
            return;
    }
    FcPatternAddString(pattern, object, (const FcChar8 *)text);
}

// The names with one of these numbers, the English ones first and then those in other languages: a font is asked
// for by either.
static void addNames(FcPattern *pattern, const char *object, FT_Face face, const int *numbers, int count)
{
    FT_UInt names = FT_Get_Sfnt_Name_Count(face);
    for (int english = 1; english >= 0; english--) {
        for (int i = 0; i < count; i++) {
            for (FT_UInt at = 0; at < names; at++) {
                FT_SfntName name;
                if (FT_Get_Sfnt_Name(face, at, &name) != 0 || name.name_id != numbers[i] ||
                    isEnglish(&name) != (english == 1))
                    continue;
                char *text = textOf(&name);
                if (text != NULL)
                    addOnce(pattern, object, text);
                free(text);
            }
        }
    }
}

static double widthOfClass(int number)
{
    static const int widths[] = {
        FC_WIDTH_ULTRACONDENSED, FC_WIDTH_EXTRACONDENSED, FC_WIDTH_CONDENSED, FC_WIDTH_SEMICONDENSED, FC_WIDTH_NORMAL,
        FC_WIDTH_SEMIEXPANDED, FC_WIDTH_EXPANDED, FC_WIDTH_EXTRAEXPANDED, FC_WIDTH_ULTRAEXPANDED,
    };
    return number >= 1 && number <= 9 ? widths[number - 1] : FC_WIDTH_NORMAL;
}

static bool endsWith(const char *text, const char *end)
{
    size_t length = strlen(text), tail = strlen(end);
    return length >= tail && strcasecmp(text + length - tail, end) == 0;
}

// The pattern of a face. That of a variable font with named instances is one of them, or `whole` all of them.
static FcPattern *patternOf(const char *path, FT_Long index, FT_Face face, bool whole)
{
    FcPattern *pattern = FcPatternCreate();
    if (pattern == NULL)
        return NULL;
    FcPatternAddString(pattern, FC_FILE, (const FcChar8 *)path);
    FcPatternAddInteger(pattern, FC_INDEX, (int)index);
    addNames(pattern, FC_FAMILY, face, (int[]){TT_NAME_ID_TYPOGRAPHIC_FAMILY, TT_NAME_ID_FONT_FAMILY}, 2);
    if (face->family_name != NULL)
        addOnce(pattern, FC_FAMILY, face->family_name);

    TT_OS2 *os2 = FT_Get_Sfnt_Table(face, FT_SFNT_OS2);
    double weight = os2 != NULL && os2->usWeightClass > 0 ? os2->usWeightClass
                    : face->style_flags & FT_STYLE_FLAG_BOLD ? 700 : 400;
    // Some old files have the class and not the weight.
    if (weight < 10)
        weight *= 100;
    double width = os2 != NULL ? widthOfClass(os2->usWidthClass) : FC_WIDTH_NORMAL;
    int slant = face->style_flags & FT_STYLE_FLAG_ITALIC ? FC_SLANT_ITALIC : FC_SLANT_ROMAN;
    bool instance = index >> 16 != 0;
    if (instance) {
        FT_MM_Var *axes;
        if (FT_Get_MM_Var(face, &axes) == 0) {
            const FT_Var_Named_Style *style = &axes->namedstyle[(index >> 16) - 1];
            for (FT_UInt i = 0; i < axes->num_axis; i++) {
                double at = style->coords[i] / 65536.0;
                if (axes->axis[i].tag == FT_MAKE_TAG('w', 'g', 'h', 't'))
                    weight = at;
                else if (axes->axis[i].tag == FT_MAKE_TAG('w', 'd', 't', 'h'))
                    width = at;
                else if (axes->axis[i].tag == FT_MAKE_TAG('s', 'l', 'n', 't') && at != 0)
                    slant = FC_SLANT_OBLIQUE;
                else if (axes->axis[i].tag == FT_MAKE_TAG('i', 't', 'a', 'l') && at > 0)
                    slant = FC_SLANT_ITALIC;
            }
            FT_Done_MM_Var(freeType, axes);
        }
    }
    if (whole) {
        FcPatternAddBool(pattern, FC_VARIABLE, FcTrue);
    } else {
        FcPatternAddBool(pattern, FC_VARIABLE, FcFalse);
        const char *style = face->style_name != NULL ? face->style_name : "Regular";
        if (!instance)
            addNames(pattern, FC_STYLE, face, (int[]){TT_NAME_ID_TYPOGRAPHIC_SUBFAMILY, TT_NAME_ID_FONT_SUBFAMILY}, 2);
        addOnce(pattern, FC_STYLE, (char *)style);
        if (!instance)
            addNames(pattern, FC_FULLNAME, face, (int[]){TT_NAME_ID_FULL_NAME}, 1);
        FcChar8 *family;
        if (valued(pattern, FC_FULLNAME, 0) == NULL &&
            FcPatternGetString(pattern, FC_FAMILY, 0, &family) == FcResultMatch) {
            char *full = NULL;
            asprintf(&full, "%s %s", family, style);
            if (full != NULL)
                FcPatternAddString(pattern, FC_FULLNAME, (const FcChar8 *)full);
            free(full);
        }
        const char *name = FT_Get_Postscript_Name(face);
        if (name != NULL)
            FcPatternAddString(pattern, FC_POSTSCRIPT_NAME, (const FcChar8 *)name);
    }
    FcPatternAddDouble(pattern, FC_WEIGHT, FcWeightFromOpenTypeDouble(weight));
    FcPatternAddDouble(pattern, FC_WIDTH, width);
    FcPatternAddInteger(pattern, FC_SLANT, slant);
    bool fixed = FT_IS_FIXED_WIDTH(face) ||
                 (os2 != NULL && os2->panose[0] == 2 && os2->panose[3] == 9);
    FcPatternAddInteger(pattern, FC_SPACING, fixed ? FC_MONO : FC_PROPORTIONAL);
    FcPatternAddBool(pattern, FC_OUTLINE, FT_IS_SCALABLE(face) != 0);
    FcPatternAddBool(pattern, FC_SCALABLE, FT_IS_SCALABLE(face) != 0);
    FcPatternAddBool(pattern, FC_COLOR, FT_HAS_COLOR(face) != 0);

    // The class of the shapes: from the font's own table, or else from its name
    int family = os2 != NULL ? os2->sFamilyClass >> 8 : 0;
    if (family != 0)
        pattern->serif = family <= 7;
    else if (os2 != NULL && os2->panose[0] == 2 && os2->panose[1] >= 2)
        pattern->serif = os2->panose[1] <= 10;
    FcChar8 *called;
    for (int n = 0; FcPatternGetString(pattern, FC_FAMILY, n, &called) == FcResultMatch; n++) {
        if (strcasestr((const char *)called, "serif") != NULL)
            pattern->serif = strcasestr((const char *)called, "sans") == NULL;
    }
    return pattern;
}

// MARK: The fonts there are

struct _FcConfig {
    FcFontSet sets[2];
};

static FcBool append(FcFontSet *set, FcPattern *pattern)
{
    if (set->nfont == set->sfont) {
        int room = set->sfont * 2 + 16;
        FcPattern **fonts = realloc(set->fonts, room * sizeof(*fonts));
        if (fonts == NULL)
            return FcFalse;
        set->fonts = fonts;
        set->sfont = room;
    }
    set->fonts[set->nfont++] = pattern;
    return FcTrue;
}

static bool sameFirstName(const FcPattern *a, const FcPattern *b)
{
    FcChar8 *name, *other;
    return FcPatternGetString(a, FC_FAMILY, 0, &name) == FcResultMatch &&
           FcPatternGetString(b, FC_FAMILY, 0, &other) == FcResultMatch && strcmp((char *)name, (char *)other) == 0;
}

// A font that does not say what its shapes are like is like the others of its family.
static void learnFromFamilies(FcFontSet *set)
{
    for (int i = 0; i < set->nfont; i++) {
        for (int j = 0; j < set->nfont && !set->fonts[i]->serif; j++)
            set->fonts[i]->serif = set->fonts[j]->serif && sameFirstName(set->fonts[i], set->fonts[j]);
    }
}

static void emptied(FcFontSet *set)
{
    for (int i = 0; i < set->nfont; i++)
        FcPatternDestroy(set->fonts[i]);
    free(set->fonts);
    *set = (FcFontSet){0};
}

void FcFontSetDestroy(FcFontSet *set)
{
    if (set != NULL)
        emptied(set);
    free(set);
}

static FcBool addFile(FcFontSet *set, const char *path)
{
    FcBool found = FcFalse;
    FT_Long faces = 1;
    for (FT_Long number = 0; number < faces; number++) {
        FT_Face face = opened(path, number);
        if (face == NULL)
            break;
        faces = face->num_faces;
        // Above the 16 bits of the face's number is that of the instance, from 1.
        FT_Long instances = face->style_flags >> 16;
        FcPattern *pattern = patternOf(path, number, face, instances > 0);
        closed(face);
        if (pattern == NULL || !append(set, pattern))
            continue;
        found = FcTrue;
        FcPattern *whole = pattern;
        for (FT_Long i = 1; i <= instances; i++) {
            FT_Long index = i << 16 | number;
            if ((face = opened(path, index)) == NULL)
                continue;
            if ((pattern = patternOf(path, index, face, false)) != NULL) {
                FcPatternReference(whole);
                pattern->font = whole;
                append(set, pattern);
            }
            closed(face);
        }
    }
    return found;
}

// A folder whose name begins with a dot has fonts that only the system asks for.
static FcBool addFolder(FcFontSet *set, const char *path, int depth)
{
    static const char *const ends[] = {".ttf", ".otf", ".ttc", ".otc", ".dfont", ".pfb", ".pfa", ".pcf", ".bdf"};
    struct dirent **entries;
    int count = depth < 8 ? scandir(path, &entries, NULL, alphasort) : -1;
    if (count < 0)
        return FcFalse;
    for (int i = 0; i < count; i++) {
        char *name = entries[i]->d_name, *full = NULL;
        struct stat info;
        if (name[0] != '.' && asprintf(&full, "%s/%s", path, name) > 0 && stat(full, &info) == 0) {
            bool font = false;
            for (size_t e = 0; e < sizeof(ends) / sizeof(ends[0]); e++)
                font = font || endsWith(name, ends[e]);
            if (S_ISDIR(info.st_mode))
                addFolder(set, full, depth + 1);
            else if (S_ISREG(info.st_mode) && font)
                addFile(set, full);
        }
        free(full);
        free(entries[i]);
    }
    free(entries);
    return FcTrue;
}

FcConfig *FcInitLoadConfigAndFonts(void)
{
    FcConfig *config = calloc(1, sizeof(*config));
    if (config == NULL)
        return NULL;
    addFolder(&config->sets[FcSetSystem], "/System/Library/Fonts", 0);
    addFolder(&config->sets[FcSetSystem], "/Library/Fonts", 0);
    @autoreleasepool {
        NSString *own = [NSHomeDirectory() stringByAppendingPathComponent:@"Library/Fonts"];
        addFolder(&config->sets[FcSetSystem], [own fileSystemRepresentation], 0);
    }
    learnFromFamilies(&config->sets[FcSetSystem]);
    return config;
}

FcFontSet *FcConfigGetFonts(FcConfig *config, FcSetName name)
{
    return &config->sets[name];
}

FcBool FcConfigAppFontAddFile(FcConfig *config, const FcChar8 *path)
{
    FcBool added = addFile(&config->sets[FcSetApplication], (const char *)path);
    learnFromFamilies(&config->sets[FcSetApplication]);
    return added;
}

FcBool FcConfigAppFontAddDir(FcConfig *config, const FcChar8 *path)
{
    FcBool added = addFolder(&config->sets[FcSetApplication], (const char *)path, 0);
    learnFromFamilies(&config->sets[FcSetApplication]);
    return added;
}

void FcConfigAppFontClear(FcConfig *config)
{
    emptied(&config->sets[FcSetApplication]);
}

// MARK: Names of fonts as text

static const struct {
    const char *name, *object;
    int value;
} constants[] = {
    {"thin", FC_WEIGHT, FC_WEIGHT_THIN}, {"extralight", FC_WEIGHT, FC_WEIGHT_EXTRALIGHT},
    {"ultralight", FC_WEIGHT, FC_WEIGHT_EXTRALIGHT}, {"light", FC_WEIGHT, FC_WEIGHT_LIGHT},
    {"regular", FC_WEIGHT, FC_WEIGHT_REGULAR}, {"medium", FC_WEIGHT, FC_WEIGHT_MEDIUM},
    {"semibold", FC_WEIGHT, FC_WEIGHT_SEMIBOLD}, {"demibold", FC_WEIGHT, FC_WEIGHT_SEMIBOLD},
    {"bold", FC_WEIGHT, FC_WEIGHT_BOLD}, {"extrabold", FC_WEIGHT, FC_WEIGHT_EXTRABOLD},
    {"black", FC_WEIGHT, FC_WEIGHT_BLACK}, {"heavy", FC_WEIGHT, FC_WEIGHT_BLACK},
    {"roman", FC_SLANT, FC_SLANT_ROMAN}, {"italic", FC_SLANT, FC_SLANT_ITALIC}, {"oblique", FC_SLANT, FC_SLANT_OBLIQUE},
    {"condensed", FC_WIDTH, FC_WIDTH_CONDENSED}, {"expanded", FC_WIDTH, FC_WIDTH_EXPANDED},
    {"mono", FC_SPACING, FC_MONO}, {"proportional", FC_SPACING, FC_PROPORTIONAL},
};
enum { CONSTANTS = sizeof(constants) / sizeof(constants[0]) };

// Up to one of `ends`, with what follows a backslash as it stands
static const char *word(const char *at, const char *ends, char *into, size_t room)
{
    size_t length = 0;
    for (; *at != 0 && strchr(ends, *at) == NULL; at++) {
        if (*at == '\\' && at[1] != 0)
            at++;
        if (length + 1 < room)
            into[length++] = *at;
    }
    into[length] = 0;
    return at;
}

static void addWritten(FcPattern *pattern, const char *object, const char *text)
{
    char *end;
    double number = strtod(text, &end);
    for (int i = 0; i < CONSTANTS; i++) {
        if (strcasecmp(text, constants[i].name) == 0 && strcmp(object, constants[i].object) == 0) {
            FcPatternAddInteger(pattern, object, constants[i].value);
            return;
        }
    }
    static const char *const truths[] = {FC_OUTLINE, FC_SCALABLE, FC_COLOR, FC_VARIABLE};
    for (size_t i = 0; i < sizeof(truths) / sizeof(truths[0]); i++) {
        if (strcmp(object, truths[i]) == 0) {
            FcPatternAddBool(pattern, object, strchr("tTyY1", text[0]) != NULL && text[0] != 0);
            return;
        }
    }
    static const char *const numbers[] = {FC_SLANT, FC_WEIGHT, FC_WIDTH, FC_SIZE, FC_SPACING, FC_INDEX};
    for (size_t i = 0; i < sizeof(numbers) / sizeof(numbers[0]); i++) {
        if (strcmp(object, numbers[i]) == 0) {
            if (end != text && *end == 0)
                FcPatternAddDouble(pattern, object, number);
            return;
        }
    }
    FcPatternAddString(pattern, object, (const FcChar8 *)text);
}

FcPattern *FcNameParse(const FcChar8 *name)
{
    FcPattern *pattern = FcPatternCreate();
    const char *at = (const char *)name;
    char text[1024], object[64];
    // A hyphen begins a size only with a number after it: names of faces have hyphens.
    do {
        at = word(at + (*at == ','), ",:", text, sizeof(text));
        char *hyphen = strrchr(text, '-'), *end;
        if (hyphen != NULL && isdigit((unsigned char)hyphen[1])) {
            double size = strtod(hyphen + 1, &end);
            if (*end == 0) {
                FcPatternAddDouble(pattern, FC_SIZE, size);
                *hyphen = 0;
            }
        }
        if (text[0] != 0)
            FcPatternAddString(pattern, FC_FAMILY, (const FcChar8 *)text);
    } while (*at == ',');
    while (*at == ':') {
        at = word(at + 1, "=:", object, sizeof(object));
        if (*at != '=') {
            for (int i = 0; i < CONSTANTS; i++) {
                if (strcasecmp(object, constants[i].name) == 0)
                    FcPatternAddInteger(pattern, constants[i].object, constants[i].value);
            }
            continue;
        }
        do {
            at = word(at + 1, ",:", text, sizeof(text));
            addWritten(pattern, object, text);
        } while (*at == ',');
    }
    return pattern;
}

static void written(FILE *into, const char *text, const char *marked)
{
    for (; *text != 0; text++) {
        if (strchr(marked, *text) != NULL)
            fputc('\\', into);
        fputc(*text, into);
    }
}

FcChar8 *FcNameUnparse(FcPattern *pattern)
{
    char *text = NULL;
    size_t length;
    FILE *into = open_memstream(&text, &length);
    if (into == NULL)
        return NULL;
    FcChar8 *family;
    for (int n = 0; FcPatternGetString(pattern, FC_FAMILY, n, &family) == FcResultMatch; n++) {
        if (n > 0)
            fputc(',', into);
        written(into, (const char *)family, "\\-:,");
    }
    for (int i = 0; i < pattern->count; i++) {
        const Value *value = &pattern->values[i];
        if (strcmp(value->object, FC_FAMILY) == 0 || value->kind == CHARACTERS)
            continue;
        bool first = valued(pattern, value->object, 0) == value;
        if (first)
            fprintf(into, ":%s=", value->object);
        else
            fputc(',', into);
        if (value->kind == STRING)
            written(into, value->string, "\\=_:,");
        else if (value->kind == BOOLEAN)
            fputs(value->integer ? "True" : "False", into);
        else
            fprintf(into, "%g", value->kind == DOUBLE ? value->real : value->integer);
    }
    fclose(into);
    return (FcChar8 *)text;
}

void FcStrFree(FcChar8 *text)
{
    free(text);
}

// MARK: Lists

FcObjectSet *FcObjectSetCreate(void)
{
    return calloc(1, sizeof(FcObjectSet));
}

FcBool FcObjectSetAdd(FcObjectSet *set, const char *object)
{
    for (int i = 0; i < set->nobject; i++) {
        if (strcmp(set->objects[i], object) == 0)
            return FcTrue;
    }
    if (set->nobject == set->sobject) {
        int room = set->sobject * 2 + 8;
        const char **objects = realloc(set->objects, room * sizeof(*objects));
        if (objects == NULL)
            return FcFalse;
        set->objects = objects;
        set->sobject = room;
    }
    const char *known = kept(object);
    if (known != NULL)
        set->objects[set->nobject++] = known;
    return FcTrue;
}

FcObjectSet *FcObjectSetBuild(const char *first, ...)
{
    FcObjectSet *set = FcObjectSetCreate();
    va_list more;
    va_start(more, first);
    for (const char *object = first; set != NULL && object != NULL; object = va_arg(more, const char *))
        FcObjectSetAdd(set, object);
    va_end(more);
    return set;
}

void FcObjectSetDestroy(FcObjectSet *set)
{
    if (set != NULL)
        free(set->objects);
    free(set);
}

// Names of families are the same with and without blanks and capital letters.
static bool sameFamily(const char *a, const char *b)
{
    for (;; a++, b++) {
        a += strspn(a, " ");
        b += strspn(b, " ");
        if (tolower((unsigned char)*a) != tolower((unsigned char)*b))
            return false;
        if (*a == 0)
            return true;
    }
}

static bool sameValue(const Value *a, const Value *b)
{
    if (a->kind == STRING || b->kind == STRING)
        return a->kind == b->kind && (strcmp(a->object, FC_FAMILY) == 0 ? sameFamily(a->string, b->string)
                                      : strcmp(a->object, FC_FILE) == 0 ? strcmp(a->string, b->string) == 0
                                                                        : strcasecmp(a->string, b->string) == 0);
    double x = a->kind == DOUBLE ? a->real : a->integer, y = b->kind == DOUBLE ? b->real : b->integer;
    return x == y;
}

static bool hasWanted(FcPattern *font, const Value *wanted)
{
    if (wanted->kind == CHARACTERS) {
        FcCharSet *there;
        return FcPatternGetCharSet(font, FC_CHARSET, 0, &there) == FcResultMatch &&
               FcCharSetIsSubset(wanted->characters, there);
    }
    if (strcmp(wanted->object, FC_LANG) == 0) {
        FcLangSet *there;
        return wanted->kind == STRING && FcPatternGetLangSet(font, FC_LANG, 0, &there) == FcResultMatch &&
               FcLangSetHasLang(there, (const FcChar8 *)wanted->string) != FcLangDifferentLang;
    }
    const Value *value;
    for (int n = 0; (value = valued(font, wanted->object, n)) != NULL; n++) {
        if (sameValue(value, wanted))
            return true;
    }
    return false;
}

static bool samePatterns(const FcPattern *a, const FcPattern *b)
{
    if (a->count != b->count)
        return false;
    for (int i = 0; i < a->count; i++) {
        if (a->values[i].object != b->values[i].object || !sameValue(&a->values[i], &b->values[i]))
            return false;
    }
    return true;
}

FcFontSet *FcFontList(FcConfig *config, FcPattern *pattern, FcObjectSet *objects)
{
    FcFontSet *list = calloc(1, sizeof(*list));
    if (list == NULL || config == NULL)
        return list;
    for (int s = 0; s < 2; s++) {
        for (int f = 0; f < config->sets[s].nfont; f++) {
            FcPattern *font = config->sets[s].fonts[f];
            bool all = true;
            for (int i = 0; all && i < pattern->count; i++)
                all = hasWanted(font, &pattern->values[i]);
            FcPattern *part = all ? FcPatternCreate() : NULL;
            if (part == NULL)
                continue;
            for (int i = 0; i < font->count; i++) {
                for (int o = 0; o < objects->nobject; o++) {
                    if (strcmp(objects->objects[o], font->values[i].object) == 0)
                        add(part, font->values[i].object, font->values[i]);
                }
            }
            for (int i = 0; part != NULL && i < list->nfont; i++) {
                if (samePatterns(list->fonts[i], part)) {
                    FcPatternDestroy(part);
                    part = NULL;
                }
            }
            if (part == NULL)
                continue;
            FcPatternReference(font);
            part->font = font;
            if (!append(list, part))
                FcPatternDestroy(part);
        }
    }
    return list;
}

// MARK: The best font

typedef enum { SANS, SERIF, FIXED, EMOJI, CLASSES } Class;
static const char *const classNames[CLASSES] = {"sans-serif", "serif", "monospace", "emoji"};

static int classNamed(const char *name)
{
    for (int i = 0; i < CLASSES; i++) {
        if (strcasecmp(name, classNames[i]) == 0)
            return i;
    }
    return strcasecmp(name, "sans") == 0 || strcasecmp(name, "system-ui") == 0 ? SANS
           : strcasecmp(name, "mono") == 0                                     ? FIXED
                                                                               : -1;
}

static bool isOfClass(const FcPattern *font, int class)
{
    int spacing = FC_PROPORTIONAL;
    FcBool color = FcFalse;
    FcPatternGetInteger(font, FC_SPACING, 0, &spacing);
    FcPatternGetBool(font, FC_COLOR, 0, &color);
    switch (class) {
    case EMOJI:
        return color;
    case FIXED:
        return !color && spacing == FC_MONO;
    default:
        return !color && spacing != FC_MONO && font->serif == (class == SERIF);
    }
}

FcBool FcConfigSubstitute(FcConfig *config, FcPattern *pattern, FcMatchKind kind)
{
    (void)config;
    if (kind != FcMatchPattern)
        return FcTrue;
    FcChar8 *family;
    for (int n = 0; FcPatternGetString(pattern, FC_FAMILY, n, &family) == FcResultMatch; n++) {
        if (classNamed((const char *)family) >= 0)
            return FcTrue;
    }
    int spacing = FC_PROPORTIONAL;
    FcPatternGetInteger(pattern, FC_SPACING, 0, &spacing);
    return FcPatternAddString(pattern, FC_FAMILY, (const FcChar8 *)classNames[spacing == FC_MONO ? FIXED : SANS]);
}

void FcDefaultSubstitute(FcPattern *pattern)
{
    if (valued(pattern, FC_WEIGHT, 0) == NULL)
        FcPatternAddInteger(pattern, FC_WEIGHT, FC_WEIGHT_REGULAR);
    if (valued(pattern, FC_SLANT, 0) == NULL)
        FcPatternAddInteger(pattern, FC_SLANT, FC_SLANT_ROMAN);
    if (valued(pattern, FC_WIDTH, 0) == NULL)
        FcPatternAddInteger(pattern, FC_WIDTH, FC_WIDTH_NORMAL);
    if (valued(pattern, FC_LANG, 0) != NULL)
        return;
    // What the user reads first: a Chinese character looks different in a Korean and in a Japanese font.
    CFArrayRef read = CFLocaleCopyPreferredLanguages();
    char name[64];
    if (read != NULL && CFArrayGetCount(read) > 0 &&
        CFStringGetCString(CFArrayGetValueAtIndex(read, 0), name, sizeof(name), kCFStringEncodingUTF8)) {
        bool chinese = strncasecmp(name, "zh", 2) == 0;
        if (chinese)
            strcpy(name, strcasestr(name, "hk") != NULL                                          ? "zh-hk"
                         : strcasestr(name, "hant") != NULL || strcasestr(name, "tw") != NULL ? "zh-tw"
                                                                                              : "zh-cn");
        else
            name[strcspn(name, "-_")] = 0;
        FcPatternAddString(pattern, FC_LANG, (const FcChar8 *)name);
    }
    if (read != NULL)
        CFRelease(read);
}

typedef struct {
    FcPattern *font;
    // In the order in which they count: less is better
    double far[9];
    // In the list of all fonts: its own, and that of the first font of its family
    int place, family;
} Candidate;

// How far a weight is from the one wanted. From a regular one a light one is nearer, and from a bold one a bolder one.
static double weightDistance(double wanted, double there)
{
    double far = fabs(FcWeightToOpenTypeDouble(wanted) - FcWeightToOpenTypeDouble(there));
    bool other = wanted >= FC_WEIGHT_SEMIBOLD ? there < wanted : there > wanted;
    return far * 2 + (other ? 1 : 0);
}

static void measure(const FcPattern *pattern, Candidate *candidate, const int *classes, int classCount)
{
    FcPattern *font = candidate->font;
    double *far = candidate->far;
    // The name that was asked for, or its place among those
    FcChar8 *family;
    far[0] = INFINITY;
    for (int n = 0; far[0] == INFINITY && FcPatternGetString(pattern, FC_FAMILY, n, &family) == FcResultMatch; n++) {
        Value wanted = {.object = FC_FAMILY, .kind = STRING, .string = (char *)family};
        if (hasWanted(font, &wanted))
            far[0] = n;
    }
    FcChar8 *language;
    FcLangSet *there;
    far[1] = 0;
    if (FcPatternGetString(pattern, FC_LANG, 0, &language) == FcResultMatch)
        far[1] = FcPatternGetLangSet(font, FC_LANG, 0, &there) == FcResultMatch ? FcLangSetHasLang(there, language)
                                                                                : FcLangDifferentLang;
    // Without its name, by the class of its shapes. Of two families of one class the first is taken, however well the
    // weights of the other fit: a light and a bold text are in one font.
    bool named = far[0] != INFINITY;
    far[2] = named ? 0 : classCount;
    for (int i = classCount - 1; i >= 0 && !named; i--) {
        if (isOfClass(font, classes[i]))
            far[2] = i;
    }
    int spacing = FC_PROPORTIONAL, wantedSpacing = FC_PROPORTIONAL, slant = 0, wantedSlant = 0;
    double weight = FC_WEIGHT_REGULAR, wantedWeight = FC_WEIGHT_REGULAR, width = 100, wantedWidth = 100;
    FcBool scalable = FcTrue;
    FcPatternGetInteger(font, FC_SPACING, 0, &spacing);
    far[3] = named ? 0 : candidate->family;
    far[4] = FcPatternGetInteger(pattern, FC_SPACING, 0, &wantedSpacing) == FcResultMatch && spacing != wantedSpacing;
    FcPatternGetBool(font, FC_SCALABLE, 0, &scalable);
    far[5] = !scalable;
    FcPatternGetInteger(font, FC_SLANT, 0, &slant);
    FcPatternGetInteger(pattern, FC_SLANT, 0, &wantedSlant);
    // Italic and oblique are near each other.
    far[6] = abs(slant - wantedSlant);
    FcPatternGetDouble(font, FC_WIDTH, 0, &width);
    FcPatternGetDouble(pattern, FC_WIDTH, 0, &wantedWidth);
    far[7] = fabs(width - wantedWidth);
    FcPatternGetDouble(font, FC_WEIGHT, 0, &weight);
    FcPatternGetDouble(pattern, FC_WEIGHT, 0, &wantedWeight);
    far[8] = weightDistance(wantedWeight, weight);
}

static int nearer(const void *a, const void *b)
{
    const Candidate *x = a, *y = b;
    for (size_t i = 0; i < sizeof(x->far) / sizeof(x->far[0]); i++) {
        if (x->far[i] != y->far[i])
            return x->far[i] < y->far[i] ? -1 : 1;
    }
    return x->place - y->place;
}

FcFontSet *FcFontSort(FcConfig *config, FcPattern *pattern, FcBool trim, FcCharSet **characters, FcResult *result)
{
    (void)trim;
    if (characters != NULL)
        *characters = NULL;
    *result = FcResultNoMatch;
    FcFontSet *sorted = calloc(1, sizeof(*sorted));
    if (sorted == NULL || config == NULL)
        return sorted;
    int count = 0, classes[16], classCount = 0;
    FcChar8 *family;
    for (int n = 0; FcPatternGetString(pattern, FC_FAMILY, n, &family) == FcResultMatch; n++) {
        int class = classNamed((const char *)family);
        if (class >= 0 && classCount < 16)
            classes[classCount++] = class;
    }
    Candidate *candidates = calloc(config->sets[0].nfont + config->sets[1].nfont + 1, sizeof(*candidates));
    for (int s = 0; candidates != NULL && s < 2; s++) {
        for (int i = 0; i < config->sets[s].nfont; i++) {
            FcPattern *font = config->sets[s].fonts[i];
            FcBool variable = FcFalse;
            FcPatternGetBool(font, FC_VARIABLE, 0, &variable);
            if (variable)
                continue;
            candidates[count] = (Candidate){.font = font, .place = count, .family = count};
            for (int c = 0; c < count && candidates[count].family == count; c++) {
                if (sameFirstName(font, candidates[c].font))
                    candidates[count].family = candidates[c].family;
            }
            measure(pattern, &candidates[count++], classes, classCount);
        }
    }
    if (candidates != NULL)
        qsort(candidates, count, sizeof(*candidates), nearer);
    for (int i = 0; i < count; i++) {
        FcPatternReference(candidates[i].font);
        if (!append(sorted, candidates[i].font))
            FcPatternDestroy(candidates[i].font);
    }
    free(candidates);
    if (sorted->nfont > 0)
        *result = FcResultMatch;
    return sorted;
}

FcPattern *FcFontMatch(FcConfig *config, FcPattern *pattern, FcResult *result)
{
    FcFontSet *sorted = FcFontSort(config, pattern, FcFalse, NULL, result);
    FcPattern *best = sorted != NULL && sorted->nfont > 0 ? sorted->fonts[0] : NULL;
    if (best != NULL)
        FcPatternReference(best);
    FcFontSetDestroy(sorted);
    return best;
}
