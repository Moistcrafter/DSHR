#import <Foundation/Foundation.h>
#import <objc/runtime.h>
#import <dlfcn.h>

static void dumpList(Class c, const char *label, BOOL instance) {
    unsigned int n = 0;
    Method *ms = instance ? class_copyMethodList(c, &n) : class_copyMethodList(object_getClass(c), &n);
    printf("--- %s %s (%u) ---\n", label, instance ? "instance" : "class", n);
    for (unsigned int i = 0; i < n; i++) {
        SEL s = method_getName(ms[i]);
        const char *t = method_getTypeEncoding(ms[i]);
        printf("  %s  %s\n", sel_getName(s), t ? t : "?");
    }
    free(ms);
}

int main(int argc, char **argv) {
    @autoreleasepool {
        void *h = dlopen("/System/Library/PrivateFrameworks/CoreUI.framework/CoreUI", RTLD_LAZY | RTLD_LOCAL);
        printf("dlopen CoreUI: %s\n", h ? "ok" : dlerror());
        Class cat = NSClassFromString(@"CUICatalog");
        printf("CUICatalog class: %p\n", (void*)cat);
        if (cat) {
            dumpList(cat, "CUICatalog", NO);
            dumpList(cat, "CUICatalog", YES);
        }
        Class img = NSClassFromString(@"CUINamedImage");
        printf("\nCUINamedImage class: %p\n", (void*)img);
        if (img) dumpList(img, "CUINamedImage", YES);
        Class col = NSClassFromString(@"CUINamedColor");
        printf("\nCUINamedColor class: %p\n", (void*)col);
        if (col) dumpList(col, "CUINamedColor", YES);
    }
    return 0;
}

