// SPDX-License-Identifier: Apache-2.0
//
// In the place of what reads fonts and draws text, until that is built: no font is found, and a bitmap is drawn
// into by what draws everything else.
#import <Onyx2D/O2BitmapContext.h>
#import <Onyx2D/O2Context_builtin.h>
#import <Onyx2D/O2Font.h>

@implementation O2Context (O2BitmapContext)

+ (O2Context *) createWithBytes: (void *) bytes
                          width: (size_t) width
                         height: (size_t) height
               bitsPerComponent: (size_t) bitsPerComponent
                    bytesPerRow: (size_t) bytesPerRow
                     colorSpace: (O2ColorSpaceRef) colorSpace
                     bitmapInfo: (O2BitmapInfo) bitmapInfo
                releaseCallback: (O2BitmapContextReleaseDataCallback) releaseCallback
                    releaseInfo: (void *) releaseInfo
{
    return [[O2Context_builtin alloc] initWithBytes: bytes
                                              width: width
                                             height: height
                                   bitsPerComponent: bitsPerComponent
                                        bytesPerRow: bytesPerRow
                                         colorSpace: colorSpace
                                         bitmapInfo: bitmapInfo
                                    releaseCallback: releaseCallback
                                        releaseInfo: releaseInfo];
}

@end

O2FontRef O2FontCreateWithFontName_platform(NSString *name)
{
    (void)name;
    return nil;
}

O2FontRef O2FontCreateWithDataProvider_platform(O2DataProviderRef provider)
{
    (void)provider;
    return nil;
}
