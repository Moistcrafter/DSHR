#import <Foundation/Foundation.h>
#import <objc/runtime.h>
#import <objc/message.h>
#import <dlfcn.h>
#import <CoreGraphics/CoreGraphics.h>
#import <ImageIO/ImageIO.h>

typedef id   (*Msg1)(id, SEL, id);
typedef id   (*Msg2)(id, SEL, id, double);
typedef id   (*Msg5)(id, SEL, id, double, long, long, id, id);
typedef id   (*MsgVec)(id, SEL, id, double, long, long, id, id);
typedef CGImageRef (*CGGetter)(id, SEL);
typedef double (*DGetter)(id, SEL);
typedef BOOL (*BGetter)(id, SEL);

static id catalog = nil;

static id lookup(NSString *name, double scale, long gamut, NSString *appearance) {
    id img = ((Msg5)objc_msgSend)(catalog, @selector(imageWithName:scaleFactor:displayGamut:layoutDirection:appearanceName:locale:),
        name, scale, gamut, (long)0, appearance, (id)nil);
    return img;
}
static id lookupVector(NSString *name, double scale, long gamut, NSString *appearance) {
    if (![catalog respondsToSelector:@selector(namedVectorImageWithName:scaleFactor:displayGamut:layoutDirection:appearanceName:locale:)]) return nil;
    return ((Msg5)objc_msgSend)(catalog, @selector(namedVectorImageWithName:scaleFactor:displayGamut:layoutDirection:appearanceName:locale:),
        name, scale, gamut, (long)0, appearance, (id)nil);
}
static id lookupGlyph(NSString *name, double scale, long gamut, NSString *appearance) {
    if (![catalog respondsToSelector:@selector(namedVectorGlyphWithName:scaleFactor:deviceIdiom:layoutDirection:glyphSize:glyphWeight:glyphPointSize:appearanceName:)]) return nil;
    // glyphSize=0 (small?) glyphWeight=0 glyphPointSize=scale*base
    id g = ((id(*)(id,SEL,id,double,long,long,long,long,double,id))objc_msgSend)(catalog,
        @selector(namedVectorGlyphWithName:scaleFactor:deviceIdiom:layoutDirection:glyphSize:glyphWeight:glyphPointSize:appearanceName:),
        name, scale, (long)0, (long)0, (long)0, (long)0, 17.0*scale, appearance);
    return g;
}

static NSString *sanitize(NSString *name) {
    NSMutableString *s = [NSMutableString string];
    for (NSUInteger i = 0; i < [name length]; i++) {
        unichar c = [name characterAtIndex:i];
        if ((c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') || (c >= '0' && c <= '9') || c == '-' || c == '_' || c == '.')
            [s appendFormat:@"%C", c];
        else if (c == '/' || c == ' ')
            [s appendString:@"__"];
        else
            [s appendString:@"-"];
    }
    if ([s length] > 140) s = [NSMutableString stringWithString:[s substringToIndex:140]];
    return s;
}

int main(int argc, char **argv) {
    @autoreleasepool {
        dlopen("/System/Library/PrivateFrameworks/CoreUI.framework/CoreUI", RTLD_LAZY);
        Class cat = NSClassFromString(@"CUICatalog");
        NSString *carPath = [NSString stringWithUTF8String:argv[1]];
        NSString *jobsPath = [NSString stringWithUTF8String:argv[2]];
        NSString *outDir = [NSString stringWithUTF8String:argv[3]];
        NSString *resPath = [NSString stringWithUTF8String:argv[4]];
        long limit = argc > 5 ? atol(argv[5]) : 0;
        NSError *err = nil;
        catalog = ((id(*)(id,SEL,id,id*))objc_msgSend)([cat alloc], @selector(initWithURL:error:), [NSURL fileURLWithPath:carPath], &err);
        if (!catalog) { printf("FATAL catalog load: %s\n", err?[[err description] UTF8String]:"?"); return 2; }
        NSString *jobs = [NSString stringWithContentsOfFile:jobsPath encoding:NSUTF8StringEncoding error:&err];
        if (!jobs) { printf("FATAL read jobs\n"); return 3; }
        NSArray *lines = [jobs componentsSeparatedByString:@"\n"];
        NSMutableString *res = [NSMutableString string];
        [res appendString:@"seq\tname\tscale\tgamut\tappearance\tidiom\texpW\texpH\tstatus\tactualW\tactualH\tvector\ttemplate\toutfile\tsha1\n"];
        long done = 0, ok = 0, fail = 0;
        for (NSString *line in lines) {
            if ([line length] == 0) continue;
            if (limit > 0 && done >= limit) break;
            @autoreleasepool {
                NSArray *f = [line componentsSeparatedByString:@"\t"];
                if ([f count] < 9) continue;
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
                    [res appendFormat:@"%@\t%@\t%.0f\t%ld\t%@\t%@\t%@\t%@\tNIL\t\t\t\t\t\t\n",
                        [f objectAtIndex:0], name, scale, gamut, appear, idiomS, [f objectAtIndex:6], [f objectAtIndex:7]];
                    fail++; done++;
                    continue;
                }
                CGImageRef cg = nil;
                @try { cg = ((CGGetter)objc_msgSend)(named, @selector(image)); } @catch (NSException *e) { cg = nil; }
                if (!cg) {
                    [res appendFormat:@"%@\t%@\t%.0f\t%ld\t%@\t%@\t%@\t%@\tNOIMG\t\t\t\t\t\t\n",
                        [f objectAtIndex:0], name, scale, gamut, appear, idiomS, [f objectAtIndex:6], [f objectAtIndex:7]];
                    fail++; done++;
                    continue;
                }
                BOOL tmpl = NO;
                @try { tmpl = ((BGetter)objc_msgSend)(named, @selector(isTemplate)); } @catch (NSException *e) {}
                NSString *outRel = [rel stringByDeletingPathExtension];
                outRel = [outRel stringByAppendingString:@".png"];
                NSString *outAbs = [outDir stringByAppendingPathComponent:outRel];
                NSString *dir = [outAbs stringByDeletingLastPathComponent];
                [[NSFileManager defaultManager] createDirectoryAtPath:dir withIntermediateDirectories:YES attributes:nil error:nil];
                NSURL *url = [NSURL fileURLWithPath:outAbs];
                CGImageDestinationRef dst = CGImageDestinationCreateWithURL((__bridge CFURLRef)url, (CFStringRef)@"public.png", 1, NULL);
                if (!dst) {
                    CGImageRelease(cg);
                    [res appendFormat:@"%@\t%@\t%.0f\t%ld\t%@\t%@\t%@\t%@\tNODEST\t\t\t\t\t\t\n", [f objectAtIndex:0], name, scale, gamut, appear, idiomS, [f objectAtIndex:6], [f objectAtIndex:7]];
                    fail++; done++;
                    continue;
                }
                CGImageDestinationAddImage(dst, cg, NULL);
                BOOL good = CGImageDestinationFinalize(dst);
                CFRelease(dst);
                size_t w = CGImageGetWidth(cg), h = CGImageGetHeight(cg);
                CGImageRelease(cg);
                if (!good) {
                    [res appendFormat:@"%@\t%@\t%.0f\t%ld\t%@\t%@\t%@\t%@\tWRITEFAIL\t%zu\t%zu\t%d\t%d\t%@\t\n", [f objectAtIndex:0], name, scale, gamut, appear, idiomS, [f objectAtIndex:6], [f objectAtIndex:7], w, h, isVector, tmpl, outRel];
                    fail++; done++;
                    continue;
                }
                [res appendFormat:@"%@\t%@\t%.0f\t%ld\t%@\t%@\t%@\t%@\tOK\t%zu\t%zu\t%d\t%d\t%@\t\n",
                    [f objectAtIndex:0], name, scale, gamut, appear, idiomS, [f objectAtIndex:6], [f objectAtIndex:7], w, h, isVector, tmpl, outRel];
                ok++; done++;
                if (done % 500 == 0) { printf("... %ld done (ok=%ld fail=%ld)\n", done, ok, fail); fflush(stdout); }
            }
        }
        [res writeToFile:resPath atomically:YES encoding:NSUTF8StringEncoding error:nil];
        printf("DONE done=%ld ok=%ld fail=%ld\n", done, ok, fail);
    }
    return 0;
}

