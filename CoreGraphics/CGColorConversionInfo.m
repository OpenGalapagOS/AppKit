// SPDX-License-Identifier: Apache-2.0
#import <CoreGraphics/CoreGraphics.h>
#import <Foundation/Foundation.h>

// QUIRK: the first is not spelt like its name. Test: tests/cg-color-conversion-info.c
const CFStringRef kCGColorConversionBlackPointCompensation = CFSTR("kCGColorTransformBlackPointCompensation");
const CFStringRef kCGColorConversionTRCSize = CFSTR("kCGColorConversionTRCSize");

// One step: a colour space and what is done with it.
@interface __CGColorConversionStep : NSObject {
  @public
    CGColorSpaceRef _space;
    CGColorConversionInfoTransformType _transform;
    CGColorRenderingIntent _intent;
}
@end

@implementation __CGColorConversionStep

- (void) dealloc
{
    CGColorSpaceRelease(_space);
    [super dealloc];
}

@end

@interface __CGColorConversionInfo : NSObject {
  @public
    NSMutableArray *_steps;
    NSDictionary *_options;
}
@end

@implementation __CGColorConversionInfo

- (instancetype) initWithOptions: (CFDictionaryRef) options
{
    if ((self = [super init]) != nil) {
        _steps = [NSMutableArray new];
        _options = [(NSDictionary *) options copy];
    }
    return self;
}

- (void) dealloc
{
    [_steps release];
    [_options release];
    [super dealloc];
}

- (CFTypeID) _cfTypeID
{
    return CGColorConversionInfoGetTypeID();
}

- (void) addSpace: (CGColorSpaceRef) space
        transform: (CGColorConversionInfoTransformType) transform
           intent: (CGColorRenderingIntent) intent
{
    __CGColorConversionStep *step = [__CGColorConversionStep new];
    step->_space = CGColorSpaceRetain(space);
    step->_transform = transform;
    step->_intent = intent;
    [_steps addObject: step];
    [step release];
}

@end

CFTypeID CGColorConversionInfoGetTypeID(void)
{
    return (CFTypeID) [__CGColorConversionInfo self];
}

CGColorConversionInfoRef CGColorConversionInfoCreateFromListWithArguments(
    CFDictionaryRef options, CGColorSpaceRef space, CGColorConversionInfoTransformType transform,
    CGColorRenderingIntent intent, va_list arguments)
{
    if (space == NULL)
        return NULL;
    __CGColorConversionInfo *info = [[__CGColorConversionInfo alloc] initWithOptions: options];
    while (space != NULL) {
        if (transform > kCGColorConversionTransformApplySpace) {
            [info release];
            return NULL;
        }
        [info addSpace: space transform: transform intent: intent];
        space = va_arg(arguments, CGColorSpaceRef);
        if (space != NULL) {
            transform = va_arg(arguments, CGColorConversionInfoTransformType);
            intent = va_arg(arguments, CGColorRenderingIntent);
        }
    }
    return (CGColorConversionInfoRef) info;
}

CGColorConversionInfoRef CGColorConversionInfoCreateFromList(CFDictionaryRef options, CGColorSpaceRef space,
                                                             CGColorConversionInfoTransformType transform,
                                                             CGColorRenderingIntent intent, ...)
{
    va_list arguments;
    va_start(arguments, intent);
    CGColorConversionInfoRef info =
        CGColorConversionInfoCreateFromListWithArguments(options, space, transform, intent, arguments);
    va_end(arguments);
    return info;
}

CGColorConversionInfoRef CGColorConversionInfoCreateWithOptions(CGColorSpaceRef source, CGColorSpaceRef target,
                                                                CFDictionaryRef options)
{
    return CGColorConversionInfoCreateFromList(options, source, kCGColorConversionTransformFromSpace,
                                               kCGRenderingIntentDefault, target, kCGColorConversionTransformToSpace,
                                               kCGRenderingIntentDefault, NULL);
}

CGColorConversionInfoRef CGColorConversionInfoCreate(CGColorSpaceRef source, CGColorSpaceRef target)
{
    return CGColorConversionInfoCreateWithOptions(source, target, NULL);
}
