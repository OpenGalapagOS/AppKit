// SPDX-License-Identifier: Apache-2.0
//
// Colour profiles as files have them: ICC.1:2022.
#ifndef O2COLORICC_H
#define O2COLORICC_H

#include <CoreFoundation/CFData.h>
#include <CoreFoundation/CFString.h>
#include <Onyx2D/O2ColorConversion.h>

#ifdef __cplusplus
extern "C" {
#endif

// A display profile of version 4 that says what the profile says, with the description for its name. An
// extended space gives the same bytes as the one it extends.
CFDataRef O2ColorProfileCopyICCData(const O2ColorProfile *profile, const char *description);

// Whether the data begins as a profile does and is as long as it says.
bool O2ICCProfileIsValid(CFDataRef data);

// What the profile calls itself: its first description. NULL when it has none that can be read.
CFStringRef O2ICCProfileCopyDescription(CFDataRef data);

// Whether red, green and blue of an RGB profile span clearly more than those of sRGB do. False for what is
// no such profile.
bool O2ICCProfileIsWideGamutRGB(CFDataRef data);

#ifdef __cplusplus
}
#endif

#endif
