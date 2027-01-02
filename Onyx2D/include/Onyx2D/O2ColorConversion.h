// SPDX-License-Identifier: Apache-2.0
//
// Colours of one named space as colours of another, by way of CIE XYZ. What a space is made of comes from
// the document that defines it, and is named where it is written down (O2ColorConversion.m).
#ifndef O2COLORCONVERSION_H
#define O2COLORCONVERSION_H

#include <stdbool.h>

#ifdef __cplusplus
extern "C" {
#endif

// The curve from a stored value to light, as type 3 of ICC.1's parametricCurveType has it:
// (a x + b) ^ g from d upwards, and c x below it.
typedef struct {
    double g, a, b, c, d;
} O2TransferCurve;

typedef struct {
    bool isGray;
    // values below 0 and above 1 are colours too
    bool isExtended;
    O2TransferCurve curve;
    // light in red, green and blue to XYZ under D50, a row for each of X, Y and Z. A gray space has the
    // white point in the first column and nothing else.
    double toXYZ[3][3];
} O2ColorProfile;

// The profile of a name such as "kCGColorSpaceSRGB". False for a name that has none here: the spaces for
// high dynamic range with the curves PQ and HLG, whose white is not the white of the others.
bool O2ColorProfileForName(const char *name, O2ColorProfile *profile);

// Three values each, of which a gray space uses the first. The colours that the target cannot show are
// brought to its edge one value at a time, unless the target is an extended one.
void O2ColorProfileConvert(const O2ColorProfile *source, const O2ColorProfile *target, const double in[3],
                           double out[3]);

#ifdef __cplusplus
}
#endif

#endif
