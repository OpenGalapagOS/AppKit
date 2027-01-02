// SPDX-License-Identifier: Apache-2.0
#include <ColorSync/ColorSync.h>

#include <CoreFoundation/CFRuntime.h>
#include <Onyx2D/O2ColorICC.h>
#include <dispatch/dispatch.h>

CFStringRef kColorSyncGenericGrayProfile = CFSTR("com.apple.ColorSync.GenericGray");
CFStringRef kColorSyncGenericGrayGamma22Profile = CFSTR("com.apple.ColorSync.GenericGrayGamma2.2");
CFStringRef kColorSyncGenericRGBProfile = CFSTR("com.apple.ColorSync.GenericRGB");
CFStringRef kColorSyncSRGBProfile = CFSTR("com.apple.ColorSync.sRGB");
CFStringRef kColorSyncDisplayP3Profile = CFSTR("com.apple.ColorSync.DisplayP3");
CFStringRef kColorSyncAdobeRGB1998Profile = CFSTR("com.apple.ColorSync.AdobeRGB1998");
CFStringRef kColorSyncITUR709Profile = CFSTR("com.apple.ColorSync.ITUR709");
CFStringRef kColorSyncITUR2020Profile = CFSTR("com.apple.ColorSync.ITUR2020");

struct ColorSyncProfile {
    CFRuntimeBase base;
    CFDataRef data;
};

static void finalize(CFTypeRef object)
{
    CFRelease(((ColorSyncProfileRef)object)->data);
}

static Boolean equal(CFTypeRef one, CFTypeRef other)
{
    return CFEqual(((ColorSyncProfileRef)one)->data, ((ColorSyncProfileRef)other)->data);
}

static CFHashCode hash(CFTypeRef object)
{
    return CFHash(((ColorSyncProfileRef)object)->data);
}

CFTypeID ColorSyncProfileGetTypeID(void)
{
    static const CFRuntimeClass class = {
        .className = "ColorSyncProfile", .finalize = finalize, .equal = equal, .hash = hash};
    static CFTypeID type;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        type = _CFRuntimeRegisterClass(&class);
    });
    return type;
}

static ColorSyncProfileRef profileWithData(CFDataRef data)
{
    struct ColorSyncProfile *profile = (struct ColorSyncProfile *)_CFRuntimeCreateInstance(
        NULL, ColorSyncProfileGetTypeID(), sizeof(*profile) - sizeof(profile->base), NULL);
    if (profile != NULL)
        profile->data = CFRetain(data);
    return profile;
}

ColorSyncProfileRef ColorSyncProfileCreate(CFDataRef data, CFErrorRef *error)
{
    if (error != NULL)
        *error = NULL;
    if (data == NULL || !O2ICCProfileIsValid(data))
        return NULL;
    // the caller's data may change
    CFDataRef copy = CFDataCreateCopy(NULL, data);
    ColorSyncProfileRef profile = copy != NULL ? profileWithData(copy) : NULL;
    if (copy != NULL)
        CFRelease(copy);
    return profile;
}

ColorSyncProfileRef ColorSyncProfileCreateWithName(CFStringRef name)
{
    const struct {
        CFStringRef name;
        const char *space, *description;
    } known[] = {
        {kColorSyncGenericGrayProfile, "kCGColorSpaceGenericGray", "Generic Gray"},
        {kColorSyncGenericGrayGamma22Profile, "kCGColorSpaceGenericGrayGamma2_2", "Generic Gray Gamma 2.2"},
        {kColorSyncGenericRGBProfile, "kCGColorSpaceGenericRGB", "Generic RGB"},
        {kColorSyncSRGBProfile, "kCGColorSpaceSRGB", "sRGB IEC61966-2.1"},
        {kColorSyncDisplayP3Profile, "kCGColorSpaceDisplayP3", "Display P3"},
        {kColorSyncAdobeRGB1998Profile, "kCGColorSpaceAdobeRGB1998", "Adobe RGB (1998)"},
        {kColorSyncITUR709Profile, "kCGColorSpaceITUR_709", "Rec. ITU-R BT.709"},
        {kColorSyncITUR2020Profile, "kCGColorSpaceITUR_2020", "Rec. ITU-R BT.2020"},
    };
    O2ColorProfile values;

    for (size_t i = 0; name != NULL && i < sizeof(known) / sizeof(known[0]); i++) {
        if (!CFEqual(name, known[i].name) || !O2ColorProfileForName(known[i].space, &values))
            continue;
        CFDataRef data = O2ColorProfileCopyICCData(&values, known[i].description);
        ColorSyncProfileRef profile = data != NULL ? profileWithData(data) : NULL;
        if (data != NULL)
            CFRelease(data);
        return profile;
    }
    return NULL;
}

CFDataRef ColorSyncProfileCopyData(ColorSyncProfileRef profile, CFErrorRef *error)
{
    if (error != NULL)
        *error = NULL;
    return profile != NULL ? CFRetain(profile->data) : NULL;
}

CFStringRef ColorSyncProfileCopyDescriptionString(ColorSyncProfileRef profile)
{
    return profile != NULL ? O2ICCProfileCopyDescription(profile->data) : NULL;
}
