// SPDX-License-Identifier: Apache-2.0
#include <Onyx2D/O2ColorConversion.h>

#include <math.h>
#include <string.h>

// The white of the profile connection space: ICC.1:2022, 7.2.16
static const double D50[3] = {0.9642, 1.0, 0.8249};

typedef struct {
    double x, y;
} Chromaticity;

typedef struct {
    Chromaticity red, green, blue, white;
} Primaries;

#define WHITE_D65 {0.3127, 0.3290}
// ITU-R BT.709-6, item 1.3; sRGB (IEC 61966-2-1) has the same
static const Primaries primaries709 = {{0.640, 0.330}, {0.300, 0.600}, {0.150, 0.060}, WHITE_D65};
// SMPTE EG 432-1, with D65 for the white as the displays have it
static const Primaries primariesP3 = {{0.680, 0.320}, {0.265, 0.690}, {0.150, 0.060}, WHITE_D65};
// ITU-R BT.2020-2, table 3
static const Primaries primaries2020 = {{0.708, 0.292}, {0.170, 0.797}, {0.131, 0.046}, WHITE_D65};
// Adobe RGB (1998) Color Image Encoding, 4.3.1
static const Primaries primariesAdobe = {{0.6400, 0.3300}, {0.2100, 0.7100}, {0.1500, 0.0600}, WHITE_D65};
// The phosphors P22 of the displays that the generic space was made after
static const Primaries primariesGeneric = {{0.625, 0.340}, {0.280, 0.595}, {0.155, 0.070}, WHITE_D65};

static const O2TransferCurve linear = {1, 1, 0, 1, 0};
static const O2TransferCurve gamma18 = {1.8, 1, 0, 0, 0};
static const O2TransferCurve gamma22 = {2.2, 1, 0, 0, 0};
// Adobe RGB (1998) Color Image Encoding, 4.3.4.2: 2 and 51/256
static const O2TransferCurve gammaAdobe = {563.0 / 256, 1, 0, 0, 0};
// IEC 61966-2-1, 5.2
static const O2TransferCurve curveSRGB = {2.4, 1 / 1.055, 0.055 / 1.055, 1 / 12.92, 0.04045};
// ITU-R BT.709-6, item 1.2, and BT.2020-2, table 4, turned around
static const O2TransferCurve curve709 = {1 / 0.45, 1 / 1.099, 0.099 / 1.099, 1 / 4.5, 0.081};

static const struct {
    // after "kCGColorSpace" and, where there is one, "Extended"
    const char *name;
    // NULL for a gray space
    const Primaries *primaries;
    const O2TransferCurve *curve;
    bool plain, extended;
} spaces[] = {
    {"SRGB", &primaries709, &curveSRGB, true, true},
    {"LinearSRGB", &primaries709, &linear, true, true},
    {"DisplayP3", &primariesP3, &curveSRGB, true, true},
    {"LinearDisplayP3", &primariesP3, &linear, true, true},
    {"ITUR_709", &primaries709, &curve709, true, false},
    {"ITUR_2020", &primaries2020, &curve709, true, true},
    {"LinearITUR_2020", &primaries2020, &linear, true, true},
    {"ITUR_2020_sRGBGamma", &primaries2020, &curveSRGB, true, false},
    {"AdobeRGB1998", &primariesAdobe, &gammaAdobe, true, false},
    {"GenericRGB", &primariesGeneric, &gamma18, true, false},
    {"GenericRGBLinear", &primariesGeneric, &linear, true, false},
    {"GenericGray", NULL, &gamma18, true, false},
    {"GenericGrayGamma2_2", NULL, &gamma22, true, false},
    {"Gray", NULL, &gamma22, false, true},
    {"LinearGray", NULL, &linear, true, true},
};

static void multiply(const double a[3][3], const double b[3][3], double result[3][3])
{
    for (int row = 0; row < 3; row++)
        for (int column = 0; column < 3; column++)
            result[row][column] =
                a[row][0] * b[0][column] + a[row][1] * b[1][column] + a[row][2] * b[2][column];
}

static void apply(const double matrix[3][3], const double in[3], double out[3])
{
    for (int row = 0; row < 3; row++)
        out[row] = matrix[row][0] * in[0] + matrix[row][1] * in[1] + matrix[row][2] * in[2];
}

static void invert(const double m[3][3], double result[3][3])
{
    double cofactors[3][3];
    for (int row = 0; row < 3; row++) {
        int r1 = (row + 1) % 3, r2 = (row + 2) % 3;
        for (int column = 0; column < 3; column++) {
            int c1 = (column + 1) % 3, c2 = (column + 2) % 3;
            cofactors[row][column] = m[r1][c1] * m[r2][c2] - m[r1][c2] * m[r2][c1];
        }
    }
    double determinant = m[0][0] * cofactors[0][0] + m[0][1] * cofactors[0][1] + m[0][2] * cofactors[0][2];
    for (int row = 0; row < 3; row++)
        for (int column = 0; column < 3; column++)
            result[row][column] = cofactors[column][row] / determinant;
}

static void toXYZ(Chromaticity color, double result[3])
{
    result[0] = color.x / color.y;
    result[1] = 1;
    result[2] = (1 - color.x - color.y) / color.y;
}

// Red, green and blue at full are the white, which then is moved to D50 as ICC.1:2022, annex E has it, with
// Bradford's matrix.
static void matrixOfPrimaries(const Primaries *primaries, double result[3][3])
{
    static const double bradford[3][3] = {
        {0.8951, 0.2664, -0.1614}, {-0.7502, 1.7135, 0.0367}, {0.0389, -0.0685, 1.0296}};
    const Chromaticity colors[3] = {primaries->red, primaries->green, primaries->blue};
    double unscaled[3][3], inverse[3][3], white[3], amounts[3];

    for (int i = 0; i < 3; i++) {
        double color[3];
        toXYZ(colors[i], color);
        for (int row = 0; row < 3; row++)
            unscaled[row][i] = color[row];
    }
    toXYZ(primaries->white, white);
    invert(unscaled, inverse);
    apply(inverse, white, amounts);

    double coneWhite[3], coneD50[3], scale[3][3] = {{0}}, scaled[3][3], back[3][3], adapt[3][3];
    apply(bradford, white, coneWhite);
    apply(bradford, D50, coneD50);
    for (int i = 0; i < 3; i++)
        scale[i][i] = coneD50[i] / coneWhite[i];
    invert(bradford, back);
    multiply(scale, bradford, scaled);
    multiply(back, scaled, adapt);

    for (int row = 0; row < 3; row++)
        for (int column = 0; column < 3; column++)
            unscaled[row][column] *= amounts[column];
    multiply(adapt, unscaled, result);
}

bool O2ColorProfileForName(const char *name, O2ColorProfile *profile)
{
    static const char prefix[] = "kCGColorSpace", extended[] = "Extended";

    if (name == NULL || strncmp(name, prefix, sizeof(prefix) - 1) != 0)
        return false;
    name += sizeof(prefix) - 1;
    bool isExtended = strncmp(name, extended, sizeof(extended) - 1) == 0;
    if (isExtended)
        name += sizeof(extended) - 1;
    for (size_t i = 0; i < sizeof(spaces) / sizeof(spaces[0]); i++) {
        if (strcmp(name, spaces[i].name) != 0)
            continue;
        if (!(isExtended ? spaces[i].extended : spaces[i].plain))
            return false;
        memset(profile, 0, sizeof(*profile));
        profile->isGray = spaces[i].primaries == NULL;
        profile->isExtended = isExtended;
        profile->curve = *spaces[i].curve;
        if (profile->isGray)
            for (int row = 0; row < 3; row++)
                profile->toXYZ[row][0] = D50[row];
        else
            matrixOfPrimaries(spaces[i].primaries, profile->toXYZ);
        return true;
    }
    return false;
}

// Below 0 the curve is the same one turned around the origin.
static double lightOfValue(const O2TransferCurve *curve, double value)
{
    double size = fabs(value);
    double light = size >= curve->d ? pow(curve->a * size + curve->b, curve->g) : curve->c * size;
    return copysign(light, value);
}

static double valueOfLight(const O2TransferCurve *curve, double light)
{
    double size = fabs(light);
    double value = curve->c > 0 && size < curve->c * curve->d
                       ? size / curve->c
                       : (pow(size, 1 / curve->g) - curve->b) / curve->a;
    return copysign(value, light);
}

static double limited(double value, bool isExtended)
{
    return isExtended ? value : fmin(fmax(value, 0), 1);
}

void O2ColorProfileConvert(const O2ColorProfile *source, const O2ColorProfile *target, const double in[3],
                           double out[3])
{
    double light[3] = {0}, xyz[3], result[3] = {0}, inverse[3][3];

    for (int i = 0; i < (source->isGray ? 1 : 3); i++)
        light[i] = lightOfValue(&source->curve, limited(in[i], source->isExtended));
    if (source->isGray && !target->isGray) {
        // gray is the same amount of each, and no rounding may give it a colour
        result[0] = result[1] = result[2] = light[0];
    } else {
        apply(source->toXYZ, light, xyz);
        if (target->isGray) {
            result[0] = xyz[1];
        } else if (memcmp(source->toXYZ, target->toXYZ, sizeof(source->toXYZ)) == 0) {
            memcpy(result, light, sizeof(result));
        } else {
            invert(target->toXYZ, inverse);
            apply(inverse, xyz, result);
        }
    }
    for (int i = 0; i < 3; i++)
        out[i] = limited(valueOfLight(&target->curve, limited(result[i], target->isExtended)), target->isExtended);
}
