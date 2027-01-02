// SPDX-License-Identifier: Apache-2.0
//
// Colour profiles as objects: those the system knows by name, and those that are read from a file.
#ifndef COLORSYNC_H
#define COLORSYNC_H

#include <CoreFoundation/CoreFoundation.h>

CF_EXTERN_C_BEGIN
CF_ASSUME_NONNULL_BEGIN

typedef const struct CF_BRIDGED_TYPE(id) ColorSyncProfile *ColorSyncProfileRef;

CF_EXPORT CFStringRef kColorSyncGenericGrayProfile;
CF_EXPORT CFStringRef kColorSyncGenericGrayGamma22Profile;
CF_EXPORT CFStringRef kColorSyncGenericRGBProfile;
CF_EXPORT CFStringRef kColorSyncSRGBProfile;
CF_EXPORT CFStringRef kColorSyncDisplayP3Profile;
CF_EXPORT CFStringRef kColorSyncAdobeRGB1998Profile;
CF_EXPORT CFStringRef kColorSyncITUR709Profile;
CF_EXPORT CFStringRef kColorSyncITUR2020Profile;

CF_EXPORT CFTypeID ColorSyncProfileGetTypeID(void);

// NULL for what is not the data of a profile. Nobody is told why here: error is set to NULL.
CF_EXPORT ColorSyncProfileRef _Nullable ColorSyncProfileCreate(CFDataRef data,
                                                               CFErrorRef _Nullable *_Nullable error);
CF_EXPORT ColorSyncProfileRef _Nullable ColorSyncProfileCreateWithName(CFStringRef name);

CF_EXPORT CFDataRef _Nullable ColorSyncProfileCopyData(ColorSyncProfileRef profile,
                                                       CFErrorRef _Nullable *_Nullable error);
CF_EXPORT CFStringRef _Nullable ColorSyncProfileCopyDescriptionString(ColorSyncProfileRef profile);

CF_ASSUME_NONNULL_END
CF_EXTERN_C_END

#endif
