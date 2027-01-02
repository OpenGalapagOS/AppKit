// SPDX-License-Identifier: Apache-2.0
//
// Colours that go around a point.
#import <Onyx2D/O2Paint_ramp.h>

@interface O2Paint_conicGradient : O2Paint_ramp {
    O2Float _angle;
}

- initWithShading: (O2Shading *) shading
        deviceTransform: (O2AffineTransform) deviceTransform;

@end
