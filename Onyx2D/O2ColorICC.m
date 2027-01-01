// SPDX-License-Identifier: Apache-2.0
#include <Onyx2D/O2ColorICC.h>

#include <math.h>
#include <string.h>

enum { HEADER = 128, TAG = 12, TAGS = 10 };

typedef struct {
    CFMutableDataRef data;
    UInt32 count;
    UInt8 table[TAGS * TAG];
    CFIndex start;
} Writer;

static void put32(UInt8 *to, UInt32 value)
{
    for (int i = 0; i < 4; i++)
        to[i] = (UInt8)(value >> (24 - 8 * i));
}

static UInt32 get32(const UInt8 *from)
{
    return (UInt32)from[0] << 24 | (UInt32)from[1] << 16 | (UInt32)from[2] << 8 | from[3];
}

static void add32(Writer *writer, UInt32 value)
{
    UInt8 bytes[4];
    put32(bytes, value);
    CFDataAppendBytes(writer->data, bytes, sizeof(bytes));
}

static void addFixed(Writer *writer, double value)
{
    add32(writer, (UInt32)(SInt32)lround(value * 65536));
}

// What is added between these two is the tag's.
static void begin(Writer *writer, UInt32 type)
{
    writer->start = CFDataGetLength(writer->data);
    add32(writer, type);
    add32(writer, 0);
}

static void name(Writer *writer, UInt32 signature)
{
    UInt8 *entry = writer->table + TAG * writer->count++;
    put32(entry, signature);
    put32(entry + 4, (UInt32)writer->start);
    put32(entry + 8, (UInt32)(CFDataGetLength(writer->data) - writer->start));
}

static void end(Writer *writer, UInt32 signature)
{
    name(writer, signature);
    while (CFDataGetLength(writer->data) % 4 != 0)
        CFDataIncreaseLength(writer->data, 1);
}

static void addText(Writer *writer, UInt32 signature, const char *text)
{
    begin(writer, 'mluc');
    add32(writer, 1);
    add32(writer, 12);
    add32(writer, 'enUS');
    add32(writer, 2 * (UInt32)strlen(text));
    add32(writer, 28);
    for (; *text != 0; text++) {
        const UInt8 unit[2] = {0, (UInt8)*text};
        CFDataAppendBytes(writer->data, unit, sizeof(unit));
    }
    end(writer, signature);
}

static void addXYZ(Writer *writer, UInt32 signature, double x, double y, double z)
{
    begin(writer, 'XYZ ');
    addFixed(writer, x);
    addFixed(writer, y);
    addFixed(writer, z);
    end(writer, signature);
}

static void addCurve(Writer *writer, const O2TransferCurve *curve, const UInt32 *signatures, int count)
{
    begin(writer, 'para');
    // function type 0 is a power alone, 3 has the straight part below
    add32(writer, curve->d > 0 ? 3u << 16 : 0);
    addFixed(writer, curve->g);
    if (curve->d > 0) {
        addFixed(writer, curve->a);
        addFixed(writer, curve->b);
        addFixed(writer, curve->c);
        addFixed(writer, curve->d);
    }
    for (int i = 0; i < count; i++)
        name(writer, signatures[i]);
}

CFDataRef O2ColorProfileCopyICCData(const O2ColorProfile *profile, const char *description)
{
    static const UInt32 colorants[3] = {'rXYZ', 'gXYZ', 'bXYZ'}, curves[3] = {'rTRC', 'gTRC', 'bTRC'},
                        gray[1] = {'kTRC'};
    const double white[3] = {0.9642, 1.0, 0.8249};
    UInt32 tags = profile->isGray ? 4 : 9;
    Writer writer = {CFDataCreateMutable(NULL, 0)};

    if (writer.data == NULL)
        return NULL;
    CFDataSetLength(writer.data, HEADER + 4 + tags * TAG);
    addText(&writer, 'desc', description);
    addText(&writer, 'cprt', "No copyright, use freely");
    addXYZ(&writer, 'wtpt', white[0], white[1], white[2]);
    for (int i = 0; i < 3 && !profile->isGray; i++)
        addXYZ(&writer, colorants[i], profile->toXYZ[0][i], profile->toXYZ[1][i], profile->toXYZ[2][i]);
    addCurve(&writer, &profile->curve, profile->isGray ? gray : curves, profile->isGray ? 1 : 3);

    UInt8 *bytes = CFDataGetMutableBytePtr(writer.data);
    put32(bytes, (UInt32)CFDataGetLength(writer.data));
    put32(bytes + 8, 0x04400000);
    put32(bytes + 12, 'mntr');
    put32(bytes + 16, profile->isGray ? 'GRAY' : 'RGB ');
    put32(bytes + 20, 'XYZ ');
    // the day is part of the header, and a day that moved would make two profiles of one space differ
    const UInt8 day[12] = {2027 >> 8, 2027 & 255, 0, 1, 0, 1};
    memcpy(bytes + 24, day, sizeof(day));
    put32(bytes + 36, 'acsp');
    for (int i = 0; i < 3; i++)
        put32(bytes + 68 + 4 * i, (UInt32)lround(white[i] * 65536));
    put32(bytes + HEADER, writer.count);
    memcpy(bytes + HEADER + 4, writer.table, writer.count * TAG);
    return writer.data;
}

bool O2ICCProfileIsValid(CFDataRef data)
{
    const UInt8 *bytes = CFDataGetBytePtr(data);
    CFIndex length = CFDataGetLength(data);

    return length >= HEADER + 4 && get32(bytes) == length && get32(bytes + 36) == 'acsp';
}

// What a tag holds and how long it is. NULL when the profile does not have the tag whole.
static const UInt8 *tagOfProfile(CFDataRef data, UInt32 signature, UInt32 *size)
{
    const UInt8 *bytes = CFDataGetBytePtr(data);
    CFIndex length = CFDataGetLength(data);

    if (length < HEADER + 4 || get32(bytes + 36) != 'acsp')
        return NULL;
    UInt32 count = get32(bytes + HEADER);
    for (CFIndex i = 0; i < count && HEADER + 4 + (i + 1) * TAG <= length; i++) {
        const UInt8 *entry = bytes + HEADER + 4 + i * TAG;
        UInt32 at = get32(entry + 4);
        *size = get32(entry + 8);
        if (get32(entry) == signature)
            return at <= length && *size <= length - at && *size >= 8 ? bytes + at : NULL;
    }
    return NULL;
}

CFStringRef O2ICCProfileCopyDescription(CFDataRef data)
{
    UInt32 size;
    const UInt8 *tag = data != NULL ? tagOfProfile(data, 'desc', &size) : NULL;

    if (tag != NULL && get32(tag) == 'mluc' && size >= 28) {
        UInt32 length = get32(tag + 20), at = get32(tag + 24);
        if (at <= size && length <= size - at)
            return CFStringCreateWithBytes(NULL, tag + at, length, kCFStringEncodingUTF16BE, false);
    }
    // version 2: the length, which counts a 0 at the end, and ASCII
    if (tag != NULL && get32(tag) == 'desc' && size > 12) {
        UInt32 length = get32(tag + 8);
        if (length > 0 && length <= size - 12)
            return CFStringCreateWithBytes(NULL, tag + 12, length - 1, kCFStringEncodingASCII, false);
    }
    return NULL;
}

// The place of a colorant on the plane of chromaticities. False when the profile does not have it.
static bool colorant(CFDataRef data, UInt32 signature, double *x, double *y)
{
    UInt32 size;
    const UInt8 *tag = tagOfProfile(data, signature, &size);
    double value[3], sum = 0;

    if (tag == NULL || size < 20 || get32(tag) != 'XYZ ')
        return false;
    for (int i = 0; i < 3; i++)
        sum += value[i] = (SInt32)get32(tag + 8 + 4 * i) / 65536.0;
    if (sum <= 0)
        return false;
    *x = value[0] / sum;
    *y = value[1] / sum;
    return true;
}

static double areaOfGamut(CFDataRef data)
{
    double x[3], y[3];

    if (CFDataGetLength(data) < HEADER || get32(CFDataGetBytePtr(data) + 16) != 'RGB ' ||
        !colorant(data, 'rXYZ', x, y) || !colorant(data, 'gXYZ', x + 1, y + 1) ||
        !colorant(data, 'bXYZ', x + 2, y + 2))
        return 0;
    return fabs((x[1] - x[0]) * (y[2] - y[0]) - (x[2] - x[0]) * (y[1] - y[0])) / 2;
}

bool O2ICCProfileIsWideGamutRGB(CFDataRef data)
{
    O2ColorProfile plain;

    if (data == NULL || !O2ColorProfileForName("kCGColorSpaceSRGB", &plain))
        return false;
    CFDataRef sRGB = O2ColorProfileCopyICCData(&plain, "");
    if (sRGB == NULL)
        return false;
    // a tenth more is beyond what rounding and the whites of old profiles make of sRGB
    bool wide = areaOfGamut(data) > 1.1 * areaOfGamut(sRGB);
    CFRelease(sRGB);
    return wide;
}
