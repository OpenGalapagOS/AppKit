// SPDX-License-Identifier: Apache-2.0
//
// Keys, and what is told when the screen changes.
#ifndef CGREMOTEOPERATION_H
#define CGREMOTEOPERATION_H

#include <CoreGraphics/CGBase.h>
#include <CoreGraphics/CGError.h>
#include <CoreGraphics/CGGeometry.h>
#include <stdint.h>

typedef uint32_t CGButtonCount;
typedef uint32_t CGWheelCount;
typedef uint16_t CGCharCode;
typedef uint16_t CGKeyCode;
typedef int32_t CGEventErr;

struct CGScreenUpdateMoveDelta {
    int32_t dX, dY;
};
typedef struct CGScreenUpdateMoveDelta CGScreenUpdateMoveDelta;

typedef void (*CGScreenRefreshCallback)(uint32_t count, const CGRect *rects, void *userInfo);
typedef void (*CGScreenUpdateMoveCallback)(CGScreenUpdateMoveDelta delta, size_t count, const CGRect *rects,
                                           void *userInfo);

COREGRAPHICS_EXPORT CGError CGScreenRegisterMoveCallback(CGScreenUpdateMoveCallback callback, void *userInfo);
COREGRAPHICS_EXPORT void CGScreenUnregisterMoveCallback(CGScreenUpdateMoveCallback callback, void *userInfo);

#endif
