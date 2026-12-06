#import <Foundation/Foundation.h>
#import <objc/runtime.h>
#import <objc/message.h>
#import <dlfcn.h>
#import <CoreGraphics/CoreGraphics.h>

typedef id (*InitWithURLErr)(id, SEL, NSURL*, NSError**);
typedef id (*ImagesWithName)(id, SEL, NSString*);
typedef CGImageRef (*ImageGetter)(id, SEL);
typedef double (*ScaleGetter)(id, SEL);
typedef CGSize (*SizeGetter)(id, SEL);
typedef id (*DescGetter)(id, SEL);

int main(int argc, char **argv) {
    @autoreleasepool {
        dlopen("/System/Library/PrivateFrameworks/CoreUI.framework/CoreUI", RTLD_LAZY);
        Class cat = NSClassFromString(@"CUICatalog");
        if (!cat) { printf("no CUICatalog\n"); return 1; }
        NSString *car = [NSString stringWithUTF8String:argv[1]];
        NSError *err = nil;
        id catalog = ((InitWithURLErr)objc_msgSend)([cat alloc], @selector(initWithURL:error:), [NSURL fileURLWithPath:car], &err);
        printf("catalog: %p err: %s\n", catalog, err ? [[err description] UTF8String] : "nil");
        if (!catalog) return 2;
        NSArray *names = ((id(*)(id,SEL))objc_msgSend)(catalog, @selector(allImageNames));
        printf("allImageNames count: %lu\n", (unsigned long)[names count]);
        for (int i = 0; i < 15 && i < (int)[names count]; i++)
            printf("  name[%d]=%s\n", i, [names[i] UTF8String]);
        NSArray *apps = ((id(*)(id,SEL))objc_msgSend)(catalog, @selector(appearanceNames));
        printf("appearanceNames (%lu): %s\n", (unsigned long)[apps count], [[apps description] UTF8String]);
        for (int a = 1; a < argc; a++) {
            NSString *n = [NSString stringWithUTF8String:argv[a]];
            NSArray *imgs = ((ImagesWithName)objc_msgSend)(catalog, @selector(imagesWithName:), n);
            printf("\n== imagesWithName(%s) -> %lu\n", argv[a], (unsigned long)[imgs count]);
            for (id im in imgs) {
                CGImageRef cg = ((ImageGetter)objc_msgSend)(im, @selector(image));
                double sc = ((ScaleGetter)objc_msgSend)(im, @selector(scale));
                CGSize sz = ((SizeGetter)objc_msgSend)(im, @selector(size));
                id d = ((DescGetter)objc_msgSend)(im, @selector(description));
                printf("   desc=%s scale=%.1f size=%.1fx%.1f cg=%s bytes=%zu\n",
                    [[d description] UTF8String], sc, sz.width, sz.height, cg?"ok":"NULL",
                    cg ? CGImageGetBytesPerRow(cg)*CGImageGetHeight(cg) : 0);
            }
        }
    }
    return 0;
}

