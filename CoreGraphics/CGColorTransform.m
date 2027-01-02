// SPDX-License-Identifier: Apache-2.0
//
// Colours of any space as colours of one.
#import <CoreGraphics/CoreGraphicsPrivate.h>
#import <Foundation/Foundation.h>

@interface __CGColorTransform : NSObject {
  @public
    CGColorSpaceRef _space;
}
@end

@implementation __CGColorTransform

- (void) dealloc
{
    CGColorSpaceRelease(_space);
    [super dealloc];
}

- (CFTypeID) _cfTypeID
{
    return CGColorTransformGetTypeID();
}

@end

CFTypeID CGColorTransformGetTypeID(void)
{
    return (CFTypeID) [__CGColorTransform self];
}

CGColorTransformRef CGColorTransformCreate(CGColorSpaceRef destination, CFDictionaryRef attributes)
{
    (void) attributes;
    if (destination == NULL)
        return NULL;
    __CGColorTransform *transform = [__CGColorTransform new];
    transform->_space = CGColorSpaceRetain(destination);
    return (CGColorTransformRef) transform;
}

CGColorRef CGColorTransformConvertColor(CGColorTransformRef transform, CGColorRef color, CGColorRenderingIntent intent)
{
    if (transform == NULL || color == NULL)
        return NULL;
    return CGColorCreateCopyByMatchingToColorSpace(((__CGColorTransform *) transform)->_space, intent, color, NULL);
}

bool CGColorTransformConvertColorComponents(CGColorTransformRef transform, CGColorSpaceRef source,
                                            CGColorRenderingIntent intent, const CGFloat sourceComponents[],
                                            CGFloat destinationComponents[])
{
    if (transform == NULL || source == NULL || sourceComponents == NULL || destinationComponents == NULL)
        return false;
    // a colour has its alpha after the components, and the caller's have none
    size_t count = CGColorSpaceGetNumberOfComponents(source);
    CGFloat components[count + 1];
    memcpy(components, sourceComponents, count * sizeof(CGFloat));
    components[count] = 1;
    CGColorRef color = CGColorCreate(source, components);
    CGColorRef converted = CGColorTransformConvertColor(transform, color, intent);
    if (converted != NULL)
        memcpy(destinationComponents, CGColorGetComponents(converted),
               (CGColorGetNumberOfComponents(converted) - 1) * sizeof(CGFloat));
    CGColorRelease(color);
    CGColorRelease(converted);
    return converted != NULL;
}

const CFStringRef kCGColorTransformBlackPointCompensation = CFSTR("kCGColorTransformBlackPointCompensation");
