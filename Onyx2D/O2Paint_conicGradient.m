// SPDX-License-Identifier: Apache-2.0
#import <Onyx2D/O2Paint_conicGradient.h>
#import <Onyx2D/O2Shading.h>

#include <math.h>

@implementation O2Paint_conicGradient

// The colour at a point of the paint's own space. What a pixel has of the turn is what it is wide, from one
// side of the centre to the other at most.
static O2argb32f colorAtPoint(O2Paint_conicGradient *self, O2Point point, O2Float pixel)
{
    O2Float x = point.x - self->_startPoint.x, y = point.y - self->_startPoint.y;
    O2Float turn = (atan2(y, x) - self->_angle) / (2 * M_PI), around = 2 * M_PI * hypot(x, y);
    int skip = 0;

    turn -= floor(turn);
    return O2PaintColorRamp(self, turn, around > pixel ? pixel / around : 1, &skip);
}

static O2Float sizeOfPixel(const O2AffineTransform *surfaceToPaint)
{
    return sqrt(fabs(surfaceToPaint->a * surfaceToPaint->d - surfaceToPaint->b * surfaceToPaint->c));
}

static int span32f(O2Paint *paint, int x, int y, O2argb32f *span, int length)
{
    O2Paint_conicGradient *self = (O2Paint_conicGradient *) paint;
    O2Float pixel = sizeOfPixel(&paint->m_surfaceToPaintMatrix);

    for (int i = 0; i < length; i++)
        span[i] = colorAtPoint(self, O2PointApplyAffineTransform(O2PointMake(x + i + 0.5, y + 0.5),
                                                                 paint->m_surfaceToPaintMatrix), pixel);
    return length;
}

static int span8u(O2Paint *paint, int x, int y, O2argb8u *span, int length)
{
    O2Paint_conicGradient *self = (O2Paint_conicGradient *) paint;
    O2Float pixel = sizeOfPixel(&paint->m_surfaceToPaintMatrix);

    for (int i = 0; i < length; i++)
        span[i] = O2argb8uFromO2argb32f(colorAtPoint(
            self, O2PointApplyAffineTransform(O2PointMake(x + i + 0.5, y + 0.5), paint->m_surfaceToPaintMatrix),
            pixel));
    return length;
}

- initWithShading: (O2Shading *) shading
        deviceTransform: (O2AffineTransform) deviceTransform
{
    self = [super initWithShading: shading deviceTransform: deviceTransform numberOfSamples: 1024];
    if (self != nil) {
        _angle = [shading angle];
        _paint_largb32f_PRE = span32f;
        _paint_largb8u_PRE = span8u;
    }
    return self;
}

@end
