#import <Foundation/Foundation.h>
#import <objc/runtime.h>
#import <objc/message.h>
#import <dlfcn.h>
#import <CoreGraphics/CoreGraphics.h>
#import <ImageIO/ImageIO.h>

typedef id   (*Msg5)(id, SEL, id, double, long, long, id, id);
typedef CGImageRef (*CGGetter)(id, SEL);
typedef BOOL (*BGetter)(id, SEL);

static id catalog = nil;

static id lookup(NSString *name, double scale, long gamut, NSString *appearance) {
    return ((Msg5)objc_msgSend)(catalog, @selector(imageWithName:scaleFactor:displayGamut:layoutDirection:appearanceName:locale:),
        name, scale, gamut, (long)0, appearance, (id)nil);
}
static id lookupVector(NSString *name, double scale, long gamut, NSString *appearance) {
    if (![catalog respondsToSelector:@selector(namedVectorImageWithName:scaleFactor:displayGamut:layoutDirection:appearanceName:locale:)]) return nil;
    return ((Msg5)objc_msgSend)(catalog, @selector(namedVectorImageWithName:scaleFactor:displayGamut:layoutDirection:appearanceName:locale:),
        name, scale, gamut, (long)0, appearance, (id)nil);
}
static id lookupGlyph(NSString *name, double scale, long gamut, NSString *appearance) {
    if (![catalog respondsToSelector:@selector(namedVectorGlyphWithName:scaleFactor:deviceIdiom:layoutDirection:glyphSize:glyphWeight:glyphPointSize:appearanceName:)]) return nil;
    return ((id(*)(id,SEL,id,double,long,long,long,long,double,id))objc_msgSend)(catalog,
        @selector(namedVectorGlyphWithName:scaleFactor:deviceIdiom:layoutDirection:glyphSize:glyphWeight:glyphPointSize:appearanceName:),
        name, scale, (long)0, (long)0, (long)0, (long)0, 17.0*scale, appearance);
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
        if (!catalog) { printf("FATAL catalog load: %s\n", err?[[err description] UTF8String]:"?"); return 2; }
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
                NSString *rel = [f objectAtIndex:8];
                if (gamut < 0) gamut = 0;
                if (scale <= 0) scale = 1;
                NSString *app = [appear length] ? appear : nil;
                id named = lookup(name, scale, gamut, app);
                BOOL isVector = NO;
                if (!named) { named = lookupVector(name, scale, gamut, app); isVector = named != nil; }
                if (!named) { named = lookupGlyph(name, scale, gamut, app); isVector = named != nil; }
                if (!named) {
                    fprintf(fp, "%ld\t%s\t%.0f\t%ld\t%s\t%s\t%s\t%s\tNIL\t\t\t\t\t\t\n", seq, [name UTF8String], scale, gamut, [appear UTF8String], [idiomS UTF8String], [[f objectAtIndex:6] UTF8String], [[f objectAtIndex:7] UTF8String]);
                    fflush(fp); fail++; done++;
                    continue;
                }
                CGImageRef cg = ((CGGetter)objc_msgSend)(named, @selector(image));
                if (!cg) {
                    fprintf(fp, "%ld\t%s\t%.0f\t%ld\t%s\t%s\t%s\t%s\tNOIMG\t\t\t\t\t\t\n", seq, [name UTF8String], scale, gamut, [appear UTF8String], [idiomS UTF8String], [[f objectAtIndex:6] UTF8String], [[f objectAtIndex:7] UTF8String]);
                    fflush(fp); fail++; done++;
                    continue;
                }
                BOOL tmpl = [named respondsToSelector:@selector(isTemplate)] ? ((BGetter)objc_msgSend)(named, @selector(isTemplate)) : NO;
                NSString *outRel = [[rel stringByDeletingPathExtension] stringByAppendingString:@".png"];
                NSString *outAbs = [outDir stringByAppendingPathComponent:outRel];
                NSString *dir = [outAbs stringByDeletingLastPathComponent];
                [[NSFileManager defaultManager] createDirectoryAtPath:dir withIntermediateDirectories:YES attributes:nil error:nil];
                NSURL *url = [NSURL fileURLWithPath:outAbs];
                CGImageDestinationRef dst = CGImageDestinationCreateWithURL((__bridge CFURLRef)url, (CFStringRef)@"public.png", 1, NULL);
                if (!dst) {
                    CGImageRelease(cg);
                    fprintf(fp, "%ld\t%s\t%.0f\t%ld\t%s\t%s\t%s\t%s\tNODEST\t\t\t\t\t\t\n", seq, [name UTF8String], scale, gamut, [appear UTF8String], [idiomS UTF8String], [[f objectAtIndex:6] UTF8String], [[f objectAtIndex:7] UTF8String]);
                    fflush(fp); fail++; done++;
                    continue;
                }
                CGImageDestinationAddImage(dst, cg, NULL);
                BOOL good = CGImageDestinationFinalize(dst);
                CFRelease(dst);
                size_t w = CGImageGetWidth(cg), h = CGImageGetHeight(cg);
                CGImageRelease(cg);
                if (!good) {
                    fprintf(fp, "%ld\t%s\t%.0f\t%ld\t%s\t%s\t%s\t%s\tWRITEFAIL\t%zu\t%zu\t%d\t%d\t%s\t\n", seq, [name UTF8String], scale, gamut, [appear UTF8String], [idiomS UTF8String], [[f objectAtIndex:6] UTF8String], [[f objectAtIndex:7] UTF8String], w, h, isVector, tmpl, [outRel UTF8String]);
                    fflush(fp); fail++; done++;
                    continue;
                }
                fprintf(fp, "%ld\t%s\t%.0f\t%ld\t%s\t%s\t%s\t%s\tOK\t%zu\t%zu\t%d\t%d\t%s\t\n", seq, [name UTF8String], scale, gamut, [appear UTF8String], [idiomS UTF8String], [[f objectAtIndex:6] UTF8String], [[f objectAtIndex:7] UTF8String], w, h, isVector, tmpl, [outRel UTF8String]);
                fflush(fp); ok++; done++;
                if (done % 500 == 0) { printf("... %ld done (ok=%ld fail=%ld)\n", done, ok, fail); fflush(stdout); }
            }
        }
        fclose(fp);
        printf("DONE done=%ld ok=%ld fail=%ld\n", done, ok, fail);
    }
    return 0;
}
