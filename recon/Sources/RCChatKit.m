#import "RCChatKit.h"
#import <dlfcn.h>
#import <objc/runtime.h>
#import <objc/message.h>

static void *gChatKitHandle = NULL;

@implementation RCChatKit

+ (BOOL)load {
    if (gChatKitHandle) return YES;
    gChatKitHandle = dlopen("/System/Library/PrivateFrameworks/ChatKit.framework/ChatKit", RTLD_LAZY | RTLD_GLOBAL);
    if (!gChatKitHandle) {
        gChatKitHandle = dlopen("ChatKit", RTLD_LAZY | RTLD_GLOBAL);
    }
    NSLog(@"RC_BOOT dlopen %@", gChatKitHandle ? @"ok" : @"failed");
    return gChatKitHandle != NULL;
}

+ (BOOL)isLoaded { return gChatKitHandle != NULL; }
+ (Class)cls:(NSString *)name { if (!gChatKitHandle) [self load]; return NSClassFromString(name); }
+ (id)alloc:(NSString *)name { Class c = [self cls:name]; return c ? [c alloc] : nil; }

static BOOL RCNameInList(NSString *name, NSString *list) {
    if (name.length == 0) return NO;
    for (NSString *prefix in [list componentsSeparatedByString:@","]) {
        if ([name hasPrefix:prefix]) return YES;
    }
    return NO;
}

+ (void)dumpClassMetadataToPath:(NSString *)path {
    if (!gChatKitHandle) [self load];
    FILE *f = fopen(path.UTF8String, "w");
    if (!f) return;
    NSMutableSet<NSString *> *seen = [NSMutableSet set];
    Class *classes = NULL;
    int count = objc_getClassList(NULL, 0);
    classes = (Class *)malloc(sizeof(Class) * count);
    count = objc_getClassList(classes, count);
    for (int i = 0; i < count; i++) {
        Class cls = classes[i];
        NSString *name = NSStringFromClass(cls);
        if ([seen containsObject:name]) continue;
        [seen addObject:name];
        if (![name hasPrefix:@"CK"]) continue;
        fprintf(f, "@interface %s : %s\n", name.UTF8String,
                class_getSuperclass(cls) ? NSStringFromClass(class_getSuperclass(cls)).UTF8String : "nil");
        unsigned int ivarCount = 0;
        Ivar *ivars = class_copyIvarList(cls, &ivarCount);
        for (unsigned int j = 0; j < ivarCount; j++) {
            fprintf(f, "  ivar %s %s\n", ivar_getName(ivars[j]) ?: "", ivar_getTypeEncoding(ivars[j]) ?: "");
        }
        free(ivars);
        unsigned int methodCount = 0;
        Method *methods = class_copyMethodList(cls, &methodCount);
        for (unsigned int j = 0; j < methodCount; j++) {
            fprintf(f, "- %s %s\n", sel_getName(method_getName(methods[j])), method_getTypeEncoding(methods[j]));
        }
        free(methods);
        Class meta = objc_getMetaClass(name.UTF8String);
        methodCount = 0;
        methods = class_copyMethodList(meta, &methodCount);
        for (unsigned int j = 0; j < methodCount; j++) {
            fprintf(f, "+ %s %s\n", sel_getName(method_getName(methods[j])), method_getTypeEncoding(methods[j]));
        }
        free(methods);
        fprintf(f, "@end\n\n");
    }
    free(classes);
    fclose(f);
    NSLog(@"RC_BOOT metadata classes=%lu path=%@", (unsigned long)seen.count, path);
}

+ (void)dumpImageClassesToPath:(NSString *)path {
    if (!gChatKitHandle) [self load];
    FILE *f = fopen(path.UTF8String, "w");
    if (!f) return;
    Class *classes = NULL;
    int count = objc_getClassList(NULL, 0);
    classes = (Class *)malloc(sizeof(Class) * count);
    count = objc_getClassList(classes, count);
    NSMutableSet<NSString *> *seen = [NSMutableSet set];
    for (int i = 0; i < count; i++) {
        Class cls = classes[i];
        const char *image = class_getImageName(cls);
        if (!image) continue;
        NSString *imagePath = @(image);
        BOOL wanted = [imagePath containsString:@"ChatKit.framework"] ||
                      [imagePath containsString:@"IMCore.framework"] ||
                      [imagePath containsString:@"IMSharedUtilities.framework"] ||
                      [imagePath containsString:@"IMFoundation.framework"] ||
                      [imagePath containsString:@"IMDaemonCore.framework"] ||
                      [imagePath containsString:@"MobileSMS"];
        if (!wanted) continue;
        NSString *name = NSStringFromClass(cls);
        if ([seen containsObject:name]) continue;
        [seen addObject:name];
        fprintf(f, "@interface %s : %s image=%s\n", name.UTF8String,
                class_getSuperclass(cls) ? NSStringFromClass(class_getSuperclass(cls)).UTF8String : "nil",
                image);
        unsigned int ivarCount = 0;
        Ivar *ivars = class_copyIvarList(cls, &ivarCount);
        for (unsigned int j = 0; j < ivarCount; j++) {
            fprintf(f, "  ivar %s %s\n", ivar_getName(ivars[j]) ?: "", ivar_getTypeEncoding(ivars[j]) ?: "");
        }
        free(ivars);
        unsigned int methodCount = 0;
        Method *methods = class_copyMethodList(cls, &methodCount);
        for (unsigned int j = 0; j < methodCount; j++) {
            fprintf(f, "- %s %s\n", sel_getName(method_getName(methods[j])), method_getTypeEncoding(methods[j]));
        }
        free(methods);
        Class meta = objc_getMetaClass(name.UTF8String);
        methodCount = 0;
        methods = class_copyMethodList(meta, &methodCount);
        for (unsigned int j = 0; j < methodCount; j++) {
            fprintf(f, "+ %s %s\n", sel_getName(method_getName(methods[j])), method_getTypeEncoding(methods[j]));
        }
        free(methods);
        fprintf(f, "@end\n\n");
    }
    free(classes);
    fclose(f);
    NSLog(@"RC_BOOT image metadata classes=%lu path=%@", (unsigned long)seen.count, path);
}

@end
