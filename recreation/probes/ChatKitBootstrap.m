//
//  ChatKitBootstrap.m
//  MessagesRecreation
//
//  RECOVERED PRIVATE API bootstrap. Loads ChatKit/IMCore at runtime, resolves
//  ChatKit classes by name, and implements the -dumpRuntime / -dumpHierarchy
//  diagnostics. ChatKit is never linked.
//

#import "ChatKitBootstrap.h"

NSString *const REDiagPrefix = @"RECREATION_DIAG";

static void *sChatKitHandle = NULL;
static dispatch_once_t sChatKitLoadOnce;
static NSMutableSet<NSString *> *sLoggedMisses;

static void RELogMissingClass(NSString *name) {
    if (!name.length) return;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ sLoggedMisses = [NSMutableSet set]; });
    if ([sLoggedMisses containsObject:name]) return;
    [sLoggedMisses addObject:name];
    REDiagLog(@"miss class=%@ (NSClassFromString returned Nil)", name);
}

void REDiagLog(NSString *format, ...) {
    va_list args;
    va_start(args, format);
    NSString *message = [[NSString alloc] initWithFormat:format arguments:args];
    va_end(args);
    if (!message) return;
    for (NSString *line in [message componentsSeparatedByString:@"\n"]) {
        NSLog(@"%@ %@", REDiagPrefix, line);
    }
}

void REDiagLogSection(NSString *section, NSString * _Nullable text) {
    REDiagLog(@"--- %@ ---", section ?: @"dump");
    if (!text.length) {
        REDiagLog(@"(no content)");
        return;
    }
    for (NSString *line in [text componentsSeparatedByString:@"\n"]) {
        REDiagLog(@"%@", line);
    }
}

void * _Nullable REChatKitLoad(void) {
    dispatch_once(&sChatKitLoadOnce, ^{
        // RECOVERED PRIVATE API. ChatKit is intentionally not linked; dlopen is
        // the only load path. Its IM dependencies are opened first so classes
        // such as IMServiceImpl, IMChat, and IMBalloonPluginManager resolve.
        const char *privateFrameworks = "/System/Library/PrivateFrameworks/";
        const char *paths[] = {
            "/System/Library/PrivateFrameworks/IMFoundation.framework/IMFoundation",
            "/System/Library/PrivateFrameworks/IMCore.framework/IMCore",
            "/System/Library/PrivateFrameworks/IMSharedUtilities.framework/IMSharedUtilities",
            "/System/Library/PrivateFrameworks/StatusKit.framework/StatusKit",
            "/System/Library/PrivateFrameworks/ChatKit.framework/ChatKit",
        };
        (void)privateFrameworks;
        for (size_t i = 0; i < sizeof(paths) / sizeof(paths[0]); i++) {
            void *handle = dlopen(paths[i], RTLD_NOW | RTLD_LOCAL);
            if (!handle) {
                const char *error = dlerror();
                REDiagLog(@"dlopen failed path=%s error=%s", paths[i], error ?: "(unknown)");
            } else {
                REDiagLog(@"dlopen ok path=%s handle=%p", paths[i], handle);
            }
            if (i == sizeof(paths) / sizeof(paths[0]) - 1) {
                sChatKitHandle = handle;
            }
        }
        Class chatKitClass = NSClassFromString(@"CKChatController");
        REDiagLog(@"bootstrap ChatKit classes resolved=%@ CKChatController=%@",
                  chatKitClass ? @"YES" : @"NO", NSStringFromClass(chatKitClass));
    });
    return sChatKitHandle;
}

Class _Nullable REChatKitClass(NSString *name) {
    if (!name.length) return Nil;
    Class cls = NSClassFromString(name);
    if (!cls) RELogMissingClass(name);
    return cls;
}

BOOL REClassHasInstanceMethod(Class _Nullable cls, SEL sel) {
    return cls != Nil && class_getInstanceMethod(cls, sel) != NULL;
}

BOOL REClassHasClassMethod(Class _Nullable cls, SEL sel) {
    return cls != Nil && class_getClassMethod(cls, sel) != NULL;
}

id _Nullable REClassSend0(Class cls, SEL sel) {
    if (!REClassHasClassMethod(cls, sel)) {
        REDiagLog(@"skip class method %@ on %@ (absent)", NSStringFromSelector(sel),
                  NSStringFromClass(cls));
        return nil;
    }
    return ((id (*)(id, SEL))objc_msgSend)((id)cls, sel);
}

id _Nullable REClassSend1(Class cls, SEL sel, id _Nullable arg) {
    if (!REClassHasClassMethod(cls, sel)) {
        REDiagLog(@"skip class method %@ on %@ (absent)", NSStringFromSelector(sel),
                  NSStringFromClass(cls));
        return nil;
    }
    return ((id (*)(id, SEL, id))objc_msgSend)((id)cls, sel, arg);
}

IMP _Nullable REClassMethodImplementation(Class _Nullable cls, SEL sel) {
    if (!REClassHasInstanceMethod(cls, sel)) return NULL;
    return method_getImplementation(class_getInstanceMethod(cls, sel));
}

BOOL REPatchInstanceMethod(Class _Nullable cls, SEL sel, IMP replacement,
                           IMP _Nullable * _Nullable originalOut) {
    if (cls == Nil || replacement == NULL) return NO;
    Method method = class_getInstanceMethod(cls, sel);
    if (!method) return NO;
    IMP previous = method_setImplementation(method, replacement);
    if (originalOut) *originalOut = previous;
    return YES;
}

Class _Nullable REAllocateRuntimeSubclass(NSString *name, Class superclass) {
    if (!name.length || superclass == Nil) return Nil;
    Class existing = objc_lookUpClass(name.UTF8String);
    if (existing) {
        REDiagLog(@"runtime class %@ already registered; reusing", name);
        return existing;
    }
    Class cls = objc_allocateClassPair(superclass, name.UTF8String, 0);
    if (!cls) {
        REDiagLog(@"runtime subclass %@ allocation failed (superclass=%@)", name,
                  NSStringFromClass(superclass));
    }
    return cls;
}

NSString *REClassChainDescription(Class _Nullable cls) {
    if (cls == Nil) return @"(nil)";
    NSMutableArray<NSString *> *chain = [NSMutableArray array];
    Class current = cls;
    NSUInteger guard = 0;
    while (current != Nil && guard++ < 64) {
        [chain addObject:NSStringFromClass(current)];
        current = class_getSuperclass(current);
    }
    return [chain componentsJoinedByString:@" -> "];
}

NSUInteger RECountInstanceMethods(Class _Nullable cls) {
    if (cls == Nil) return 0;
    unsigned int count = 0;
    Method *methods = class_copyMethodList(cls, &count);
    if (methods) free(methods);
    return count;
}

NSUInteger RECountClassMethods(Class _Nullable cls) {
    if (cls == Nil) return 0;
    unsigned int count = 0;
    Method *methods = class_copyMethodList(object_getClass(cls), &count);
    if (methods) free(methods);
    return count;
}

NSString *REWindowRecursiveDescription(UIWindow *window) {
    if (!window) return @"(nil window)";
    if ([window respondsToSelector:@selector(recursiveDescription)]) {
        NSString *description = [window recursiveDescription];
        if (description.length) return description;
    }
    return [window description];
}

static void REAppendViewControllerForDiagnostics(UIViewController *vc,
                                                 NSUInteger depth,
                                                 NSMutableString *output,
                                                 NSMutableSet<NSValue *> *seen) {
    if (!vc) return;
    NSValue *key = [NSValue valueWithPointer:(__bridge const void * _Nonnull)vc];
    NSMutableString *indent = [NSMutableString string];
    for (NSUInteger i = 0; i < depth; i++) [indent appendString:@"  "];
    if ([seen containsObject:key]) {
        [output appendFormat:@"%@%@ (already listed)\n", indent, NSStringFromClass(vc.class)];
        return;
    }
    [seen addObject:key];

    NSString *viewState = vc.isViewLoaded ? NSStringFromCGRect(vc.view.frame) : @"(view not loaded)";
    [output appendFormat:@"%@%@ super=%@ view=%@ title=%@\n",
                         indent, NSStringFromClass(vc.class),
                         NSStringFromClass(class_getSuperclass(vc.class)),
                         viewState, vc.title ?: @"(none)"];

    if (vc.presentedViewController) {
        [output appendFormat:@"%@  presented:\n", indent];
        REAppendViewControllerForDiagnostics(vc.presentedViewController, depth + 2, output, seen);
    }
    for (UIViewController *child in vc.childViewControllers) {
        REAppendViewControllerForDiagnostics(child, depth + 1, output, seen);
    }
    if ([vc isKindOfClass:[UINavigationController class]]) {
        UIViewController *visible = ((UINavigationController *)vc).visibleViewController;
        if (visible && visible != vc.childViewControllers.firstObject) {
            [output appendFormat:@"%@  navigation visible:\n", indent];
            REAppendViewControllerForDiagnostics(visible, depth + 2, output, seen);
        }
    }
    if ([vc isKindOfClass:[UISplitViewController class]]) {
        for (UIViewController *child in ((UISplitViewController *)vc).viewControllers) {
            REAppendViewControllerForDiagnostics(child, depth + 1, output, seen);
        }
    }
}

NSString *REViewControllerTreeDescription(UIViewController * _Nullable root) {
    if (!root) return @"(no root view controller)";
    NSMutableString *output = [NSMutableString string];
    NSMutableSet<NSValue *> *seen = [NSMutableSet set];
    REAppendViewControllerForDiagnostics(root, 0, output, seen);
    return output;
}

void REProbeTypingMessageTypes(void) {
    Class itemClass = NSClassFromString(@"IMMessageItem");
    if (!itemClass) {
        REDiagLog(@"typing probe: IMMessageItem missing");
        return;
    }
    for (NSUInteger type = 0; type <= 6; type++) {
        @try {
            SEL initSelector = NSSelectorFromString(@"initWithSender:time:guid:type:");
            id item = ((id (*)(id, SEL, id, id, id, long))objc_msgSend)([itemClass alloc], initSelector,
                nil, [NSDate date], [NSString stringWithFormat:@"typing-probe-%lu", (unsigned long)type], (long)type);
            REDiagLog(@"typing probe type=%lu item=%@ isTyping=%d cancel=%d group=%d typingOrCancel=%d incomingTypingOrCancel=%d",
                      (unsigned long)type, NSStringFromClass([item class]),
                      [item isTypingMessage], [item isCancelTypingMessage],
                      [item isGroupTypingMessage], [item isTypingOrCancelTypingMessage],
                      [item isIncomingTypingOrCancelTypingMessage]);
            Class typingItemClass = NSClassFromString(@"IMTypingChatItem");
            SEL typingInit = NSSelectorFromString(@"_initWithItem:");
            id typingItem = ((id (*)(id, SEL, id))objc_msgSend)([typingItemClass alloc], typingInit, item);
            REDiagLog(@"typing probe type=%lu IM=%lu CK=%@",
                      (unsigned long)type, (unsigned long)type, NSStringFromClass([typingItem class]));
        } @catch (NSException *exception) {
            REDiagLog(@"typing probe type=%lu exception=%@", (unsigned long)type, exception.reason);
        }
    }
}

void REDumpClassesMatching(NSString *needle) {
    if (!needle.length) return;
    int count = objc_getClassList(NULL, 0);
    if (count <= 0) return;
    Class *classes = (__unsafe_unretained Class *)malloc(sizeof(Class) * (NSUInteger)count);
    if (!classes) return;
    objc_getClassList(classes, count);
    NSMutableArray<NSString *> *names = [NSMutableArray array];
    for (int i = 0; i < count; i++) {
        NSString *name = NSStringFromClass(classes[i]);
        if ([name rangeOfString:needle options:NSCaseInsensitiveSearch].location != NSNotFound) {
            [names addObject:name];
        }
    }
    free(classes);
    REDiagLog(@"class dump needle=%@ matches=%lu", needle, (unsigned long)names.count);
    for (NSString *name in [names sortedArrayUsingSelector:@selector(compare:)]) {
        Class cls = NSClassFromString(name);
        NSString *chain = REClassChainDescription(cls);
        NSUInteger methods = RECountInstanceMethods(cls);
        REDiagLog(@"CLASS %@ chain=%@ methods=%lu", name, chain, (unsigned long)methods);
        if ([cls respondsToSelector:NSSelectorFromString(@"_shortMethodDescription")]) {
            id description = ((id (*)(id, SEL))objc_msgSend)((id)cls, NSSelectorFromString(@"_shortMethodDescription"));
            if ([description isKindOfClass:[NSString class]]) {
                REDiagLog(@"METHODS %@\n%@", name, description);
            }
        }
    }
}

void REDumpRuntimeInfo(NSString *chatKitPath) {
    REDiagLog(@"runtime begin");
    NSProcessInfo *processInfo = NSProcessInfo.processInfo;
    NSOperatingSystemVersion version = processInfo.operatingSystemVersion;
    REDiagLog(@"runtime process=%@ OS=%@ version=%ld.%ld.%ld simulator=%@",
              processInfo.processName,
              processInfo.operatingSystemVersionString,
              (long)version.majorVersion, (long)version.minorVersion, (long)version.patchVersion,
              processInfo.environment[@"SIMULATOR_DEVICE_NAME"] ?: @"(unknown)");

    NSString *frameworkPath = chatKitPath ?: @"/System/Library/PrivateFrameworks/ChatKit.framework";
    NSString *infoPath = [frameworkPath stringByAppendingPathComponent:@"Info.plist"];
    NSDictionary *info = [NSDictionary dictionaryWithContentsOfFile:infoPath];
    if (!info) {
        NSBundle *bundle = [NSBundle bundleWithPath:frameworkPath];
        info = bundle.infoDictionary;
    }
    BOOL bundleExists = [[NSFileManager defaultManager] fileExistsAtPath:frameworkPath];
    NSString *binaryPath = [frameworkPath stringByAppendingPathComponent:@"ChatKit"];
    BOOL binaryOnDisk = [[NSFileManager defaultManager] fileExistsAtPath:binaryPath];
    REDiagLog(@"runtime ChatKit bundle=%@ version=%@ build=%@ bundleOnDisk=%@ binaryOnDisk=%@",
              frameworkPath,
              info[@"CFBundleShortVersionString"] ?: @"(unknown)",
              info[@"CFBundleVersion"] ?: @"(unknown)",
              bundleExists ? @"YES" : @"NO",
              binaryOnDisk ? @"YES" : @"NO");

    NSArray<NSString *> *classNames = @[
        @"CKChatController",
        @"CKCoreChatController",
        @"CKMessagesController",
        @"CKTranscriptCollectionViewController",
        @"CKMessageEntryView",
        @"CKMessageEntryViewInputController",
        @"CKSendMenuViewController",
        @"CKBalloonPluginManager",
        @"CKConversation",
        @"CKIMSimulatedChat",
        @"CKComposition",
        @"CKChatInputController",
        @"CKNavigationController",
        @"CKMessagesSceneDelegate",
        @"CKIMDaemonController",
        @"CKMediaObjectManager",
        @"CKTranscriptChatItemRules",
        @"CKMessageEntryViewInputController",
        @"IMServiceImpl",
        @"IMChat",
        @"IMChatRegistry",
        @"IMMessage",
        @"IMBalloonBrowserPlugin",
        @"IMBalloonPluginManager",
        @"IMMessageStatusChatItem",
        @"SKStatusSubscriptionService",
    ];
    for (NSString *name in classNames) {
        Class cls = REChatKitClass(name);
        if (!cls) {
            REDiagLog(@"runtime class %@ found=NO", name);
            continue;
        }
        REDiagLog(@"runtime class %@ found=YES chain=%@ instanceMethods=%lu classMethods=%lu",
                  name, REClassChainDescription(cls),
                  (unsigned long)RECountInstanceMethods(cls),
                  (unsigned long)RECountClassMethods(cls));
    }
    REDiagLog(@"runtime end");
}

void REDumpHierarchy(NSString *reason) {
    REDiagLog(@"hierarchy begin reason=%@", reason ?: @"(unspecified)");
    UIApplication *application = UIApplication.sharedApplication;
    NSSet<UIScene *> *connected = application.connectedScenes;
    if (!connected.count) {
        REDiagLog(@"hierarchy no connected scenes");
    }
    NSArray<UIScene *> *scenes = [connected.allObjects sortedArrayUsingComparator:^NSComparisonResult(UIScene *a, UIScene *b) {
        return [NSStringFromClass(a.class) compare:NSStringFromClass(b.class)];
    }];
    for (UIScene *scene in scenes) {
        REDiagLog(@"hierarchy scene class=%@ role=%@ activation=%ld",
                  NSStringFromClass(scene.class),
                  scene.session.role ?: @"(none)",
                  (long)scene.activationState);
        if (![scene isKindOfClass:[UIWindowScene class]]) {
            REDiagLog(@"hierarchy scene=%@ is not a UIWindowScene", NSStringFromClass(scene.class));
            continue;
        }
        UIWindowScene *windowScene = (UIWindowScene *)scene;
        NSUInteger index = 0;
        for (UIWindow *window in windowScene.windows) {
            REDiagLog(@"hierarchy window[%lu] class=%@ frame=%@ hidden=%d level=%.1f root=%@",
                      (unsigned long)index++,
                      NSStringFromClass(window.class),
                      NSStringFromCGRect(window.frame),
                      window.isHidden,
                      window.windowLevel,
                      window.rootViewController ? NSStringFromClass(window.rootViewController.class) : @"(none)");
            REDiagLogSection([NSString stringWithFormat:@"window recursiveDescription [%@]",
                              NSStringFromClass(window.class)],
                             REWindowRecursiveDescription(window));
            REDiagLogSection([NSString stringWithFormat:@"view controller tree [%@]",
                              window.rootViewController ? NSStringFromClass(window.rootViewController.class) : @"(none)"],
                             REViewControllerTreeDescription(window.rootViewController));
        }
        if (!windowScene.windows.count) {
            REDiagLog(@"hierarchy scene=%@ has no windows", NSStringFromClass(scene.class));
        }
    }
    REDiagLog(@"hierarchy end reason=%@", reason ?: @"(unspecified)");
}
