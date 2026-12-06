#import <Foundation/Foundation.h>
#import <objc/runtime.h>
#import <objc/message.h>
#import <dlfcn.h>
#import <CoreGraphics/CoreGraphics.h>
#import <ImageIO/ImageIO.h>

typedef CGImageRef (*CGGetter)(id, SEL);
typedef double (*DGetter)(id, SEL);

int main(int argc, char **argv) {
    @autoreleasepool {
        dlopen("/System/Library/PrivateFrameworks/CoreUI.framework/CoreUI", RTLD_LAZY);
        Class cat = NSClassFromString(@"CUICatalog");
        NSError *err = nil;
        id catalog = ((id(*)(id,SEL,id,id*))objc_msgSend)([cat alloc], @selector(initWithURL:error:), [NSURL fileURLWithPath:[NSString stringWithUTF8String:argv[1]]], &err);
        NSString *name = [NSString stringWithUTF8String:argv[2]];
        NSArray *imgs = ((id(*)(id,SEL,id))objc_msgSend)(catalog, @selector(imagesWithName:), name);
        printf("imagesWithName(%s) -> %lu\n", argv[2], (unsigned long)[imgs count]);
        int i = 0;
        for (id im in imgs) {
            @autoreleasepool {
                const char *cls = class_getName(object_getClass(im));
                double sc = [im respondsToSelector:@selector(scale)] ? ((DGetter)objc_msgSend)(im, @selector(scale)) : -1;
                CGSize sz = [im respondsToSelector:@selector(size)] ? ((CGSize(*)(id,SEL))objc_msgSend)(im, @selector(size)) : CGSizeMake(-1,-1);
                printf(" [%d] %s scale=%.2f size=%.1fx%.1f imageSel=%d tmplSel=%d\n", i, cls, sc, sz.width, sz.height,
                       [im respondsToSelector:@selector(image)], [im respondsToSelector:@selector(isTemplate)]);
                if ([im respondsToSelector:@selector(image)]) {
                    CGImageRef cg = ((CGGetter)objc_msgSend)(im, @selector(image));
                    printf("      cg=%p", (void*)cg);
                    if (cg) {
                        printf(" w=%zu h=%zu alpha=%u", CGImageGetWidth(cg), CGImageGetHeight(cg), (unsigned)CGImageGetAlphaInfo(cg));
                        NSString *p = [NSString stringWithFormat:@"/tmp/iname_%d.png", i];
                        CGImageDestinationRef dst = CGImageDestinationCreateWithURL((__bridge CFURLRef)[NSURL fileURLWithPath:p], (CFStringRef)@"public.png", 1, NULL);
                        if (dst) { CGImageDestinationAddImage(dst, cg, NULL); BOOL ok = CGImageDestinationFinalize(dst); printf(" write=%d", ok); CFRelease(dst); }
                    }
                    printf("\n");
                }
                i++;
                fflush(stdout);
            }
        }
    }
    return 0;
}
