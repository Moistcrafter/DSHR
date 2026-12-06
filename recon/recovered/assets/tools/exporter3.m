#import <Foundation/Foundation.h>
#import <objc/runtime.h>
#import <objc/message.h>
#import <dlfcn.h>
#import <CoreGraphics/CoreGraphics.h>
#import <ImageIO/ImageIO.h>

typedef id (*Msg5)(id, SEL, id, double, long, long, id, id);
typedef id (*MsgN)(id, SEL, id);
typedef CGImageRef (*CGGetter)(id, SEL);
typedef double (*DGetter)(id, SEL);
typedef BOOL (*BGetter)(id, SEL);

static id catalog = nil;

static id lookupNamed(NSString *name, double scale, long gamut, NSString *appearance) {
    return ((Msg5)objc_msgSend)(catalog, @selector(imageWithName:scaleFactor:displayGamut:layoutDirection:appearanceName:locale:),
        name, scale, gamut, (long)0, appearance, (id)nil);
}
static id lookupVector(NSString *name, double scale, long gamut, NSString *appearance) {
    if (![catalog respondsToSelector:@selector(namedVectorImageWithName:scaleFactor:displayGamut:layoutDirection:appearanceName:locale:)]) return nil;
    return ((Msg5)objc_msgSend)(catalog, @selector(namedVectorImageWithName:scaleFactor:displayGamut:layoutDirection:appearanceName:locale:),
        name, scale, gamut, (long)0, appearance, (id)nil);
}
/* Fallback: imagesWithName: lists every raster rendition (all glyph weights / idioms).
   Select by exact expected pixel size, else by scale. Keeps a +1 on the chosen CGImage. */
static id pickFromImagesWithName(NSString *name, double scale, long expW, long expH, BOOL *vectorOut) {
    NSArray *alts = ((MsgN)objc_msgSend)(catalog, @selector(imagesWithName:), name);
    if (!alts) return nil;
    id byExact = nil, byScale = nil, any = nil;
    for (id cand in alts) {
        if (![cand respondsToSelector:@selector(image)]) continue;
        CGImageRef cg = ((CGGetter)objc_msgSend)(cand, @selector(image));
        if (!cg) continue;
        size_t w = CGImageGetWidth(cg), h = CGImageGetHeight(cg);
        BOOL scaleOK = YES;
        if ([cand respondsToSelector:@selector(scale)]) {
            double cs = ((DGetter)objc_msgSend)(cand, @selector(scale));
            scaleOK = fabs(cs - scale) < 0.01;
        }
        if (expW > 0 && expH > 0 && (long)w == expW && (long)h == expH) { byExact = cand; break; }
        if (scaleOK && !byScale) byScale = cand;
        if (!any) any = cand;
    }
    *vectorOut = NO;
    return byExact ? byExact : (byScale ? byScale : any);
}

int main(int argc, char **argv) {
    @autoreleasepool {
        dlopen("/System/Library/PrivateFrameworks/CoreUI.framework/CoreUI", RTLD_LAZY);
        Class cat = NSClassFromString(@"CUICatalog");
        NSString *carPath = [NSString stringWithUTF8String:argv[1]];
        NSString *jobsPath = [NSString stringWithUTF8String:argv[2]];
        NSString *outDir = [NSString stringWithUTF8String:argv[3]];
        NSString *resPath = [NSString stringWithUTF8String:argv[4]];
        long startSeq = argc > 5 ? atol(argv[5]) : 0;
        NSError *err = nil;
        catalog = ((id(*)(id,SEL,id,id*))objc_msgSend)([cat alloc], @selector(initWithURL:error:), [NSURL fileURLWithPath:carPath], &err);
        if (!catalog) { printf("FATAL catalog load: %s\n", err ? [[err description] UTF8String] : "?"); return 2; }
        NSString *jobs = [NSString stringWithContentsOfFile:jobsPath encoding:NSUTF8StringEncoding error:&err];
        if (!jobs) { printf("FATAL read jobs\n"); return 3; }
        NSArray *lines = [jobs componentsSeparatedByString:@"\n"];
        FILE *fp = fopen([resPath UTF8String], "a");
        if (!fp) { printf("FATAL open results\n"); return 4; }
        long done = 0, ok = 0, fail = 0;
        for (NSString *line in lines) {
            if ([line length] == 0) continue;
            @autoreleasepool {
                NSArray *f = [line componentsSeparatedByString:@"\t"];
                if ([f count] < 9) continue;
                long seq = [[f objectAtIndex:0] integerValue];
                if (seq < startSeq) continue;
                NSString *name = [f objectAtIndex:1];
                double scale = [[f objectAtIndex:2] doubleValue];
                long gamut = [[f objectAtIndex:3] integerValue];
                NSString *appear = [f objectAtIndex:4];
                NSString *idiomS = [f objectAtIndex:5];
                long expW = [[f objectAtIndex:6] integerValue];
                long expH = [[f objectAtIndex:7] integerValue];
                NSString *rel = [f objectAtIndex:8];
                if (gamut < 0) gamut = 0;
                if (scale <= 0) scale = 1;
                NSString *app = [appear length] ? appear : nil;
                id named = lookupNamed(name, scale, gamut, app);
                BOOL isVector = NO;
                if (!named) { named = lookupVector(name, scale, gamut, app); isVector = named != nil; }
                if (!named) { BOOL v = NO; named = pickFromImagesWithName(name, scale, expW, expH, &v); isVector = v; }
                if (!named || ![named respondsToSelector:@selector(image)]) {
                    fprintf(fp, "%ld\t%s\t%.0f\t%ld\t%s\t%s\t%ld\t%ld\tNIL\t\t\t\t\t\t\n", seq, [name UTF8String], scale, gamut, [appear UTF8String], [idiomS UTF8String], expW, expH);
                    fflush(fp); fail++; done++;
                    continue;
                }
                CGImageRef cg0 = ((CGGetter)objc_msgSend)(named, @selector(image));
                CGImageRef cg = cg0 ? (CGImageRef)CFRetain(cg0) : NULL;
                if (!cg) {
                    fprintf(fp, "%ld\t%s\t%.0f\t%ld\t%s\t%s\t%ld\t%ld\tNOIMG\t\t\t\t\t\t\n", seq, [name UTF8String], scale, gamut, [appear UTF8String], [idiomS UTF8String], expW, expH);
                    fflush(fp); fail++; done++;
                    continue;
                }
                BOOL tmpl = [named respondsToSelector:@selector(isTemplate)] ? ((BGetter)objc_msgSend)(named, @selector(isTemplate)) : NO;
                NSString *outRel = [[rel stringByDeletingPathExtension] stringByAppendingString:@".png"];
                NSString *outAbs = [outDir stringByAppendingPathComponent:outRel];
                [[NSFileManager defaultManager] createDirectoryAtPath:[outAbs stringByDeletingLastPathComponent] withIntermediateDirectories:YES attributes:nil error:nil];
                CGImageDestinationRef dst = CGImageDestinationCreateWithURL((__bridge CFURLRef)[NSURL fileURLWithPath:outAbs], (CFStringRef)@"public.png", 1, NULL);
                if (!dst) {
                    CGImageRelease(cg);
                    fprintf(fp, "%ld\t%s\t%.0f\t%ld\t%s\t%s\t%ld\t%ld\tNODEST\t\t\t\t\t\t\n", seq, [name UTF8String], scale, gamut, [appear UTF8String], [idiomS UTF8String], expW, expH);
                    fflush(fp); fail++; done++;
                    continue;
                }
                CGImageDestinationAddImage(dst, cg, NULL);
                BOOL good = CGImageDestinationFinalize(dst);
                CFRelease(dst);
                size_t w = CGImageGetWidth(cg), h = CGImageGetHeight(cg);
                CGImageRelease(cg);
                fprintf(fp, "%ld\t%s\t%.0f\t%ld\t%s\t%s\t%ld\t%ld\t%s\t%zu\t%zu\t%d\t%d\t%s\t\n",
                        seq, [name UTF8String], scale, gamut, [appear UTF8String], [idiomS UTF8String], expW, expH,
                        good ? "OK" : "WRITEFAIL", w, h, isVector, tmpl, [outRel UTF8String]);
                fflush(fp);
                if (good) ok++; else fail++;
                done++;
            }
        }
        fclose(fp);
        printf("DONE done=%ld ok=%ld fail=%ld\n", done, ok, fail);
    }
    return 0;
}
