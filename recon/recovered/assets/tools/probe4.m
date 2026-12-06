#import <Foundation/Foundation.h>
#import <objc/runtime.h>
#import <objc/message.h>
#import <dlfcn.h>
#import <CoreGraphics/CoreGraphics.h>
#import <ImageIO/ImageIO.h>

typedef id (*Msg5)(id, SEL, id, double, long, long, id, id);
typedef CGImageRef (*CGGetter)(id, SEL);

int main(int argc, char **argv) {
    @autoreleasepool {
        dlopen("/System/Library/PrivateFrameworks/CoreUI.framework/CoreUI", RTLD_LAZY);
        Class cat = NSClassFromString(@"CUICatalog");
        NSError *err = nil;
        id catalog = ((id(*)(id,SEL,id,id*))objc_msgSend)([cat alloc], @selector(initWithURL:error:), [NSURL fileURLWithPath:[NSString stringWithUTF8String:argv[1]]], &err);
        if (!catalog) { printf("load fail\n"); return 2; }
        NSString *name = [NSString stringWithUTF8String:argv[2]];
        double scale = atof(argv[3]);
        id named = ((Msg5)objc_msgSend)(catalog, @selector(imageWithName:scaleFactor:displayGamut:layoutDirection:appearanceName:locale:),
                                        name, scale, (long)0, (long)0, nil, nil);
        printf("imageWithName -> %s\n", named ? class_getName(object_getClass(named)) : "(nil)");
        if (named) {
            printf("  responds image=%d isTemplate=%d scale=%d size=%d\n",
                   [named respondsToSelector:@selector(image)],
                   [named respondsToSelector:@selector(isTemplate)],
                   [named respondsToSelector:@selector(scale)],
                   [named respondsToSelector:@selector(size)]);
            if ([named respondsToSelector:@selector(scale)]) printf("  scale=%.2f\n", ((double(*)(id,SEL))objc_msgSend)(named, @selector(scale)));
            if ([named respondsToSelector:@selector(size)]) { CGSize s = ((CGSize(*)(id,SEL))objc_msgSend)(named, @selector(size)); printf("  size=%.1fx%.1f\n", s.width, s.height); }
            if ([named respondsToSelector:@selector(image)]) {
                CGImageRef cg = ((CGGetter)objc_msgSend)(named, @selector(image));
                printf("  image=%p\n", (void*)cg);
                if (cg) {
                    printf("   w=%zu h=%zu bpc=%zu bpp=%zu alpha=%u\n", CGImageGetWidth(cg), CGImageGetHeight(cg), CGImageGetBitsPerComponent(cg), CGImageGetBitsPerPixel(cg), (unsigned)CGImageGetAlphaInfo(cg));
                    CGImageDestinationRef dst = CGImageDestinationCreateWithURL((__bridge CFURLRef)[NSURL fileURLWithPath:@"/tmp/probe_out.png"], (CFStringRef)@"public.png", 1, NULL);
                    printf("   dst=%p\n", (void*)dst);
                    if (dst) {
                        CGImageDestinationAddImage(dst, cg, NULL);
                        BOOL good = CGImageDestinationFinalize(dst);
                        printf("   finalize=%d\n", good);
                        CFRelease(dst);
                    }
                }
            }
        }
        id vec = nil;
        if ([catalog respondsToSelector:@selector(namedVectorImageWithName:scaleFactor:displayGamut:layoutDirection:appearanceName:locale:)])
            vec = ((Msg5)objc_msgSend)(catalog, @selector(namedVectorImageWithName:scaleFactor:displayGamut:layoutDirection:appearanceName:locale:), name, scale, (long)0, (long)0, nil, nil);
        printf("namedVectorImage -> %s\n", vec ? class_getName(object_getClass(vec)) : "(nil)");
        if (vec && [vec respondsToSelector:@selector(image)]) {
            CGImageRef cg = ((CGGetter)objc_msgSend)(vec, @selector(image));
            printf("  vector image=%p w=%zu h=%zu\n", (void*)cg, cg?CGImageGetWidth(cg):0, cg?CGImageGetHeight(cg):0);
        }
        fflush(stdout);
    }
    return 0;
}
