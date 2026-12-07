#import <UIKit/UIKit.h>
#import <Contacts/Contacts.h>
#import <dlfcn.h>
#import <objc/runtime.h>
#import <objc/message.h>

#if !TARGET_OS_SIMULATOR
#error TraceProbe is simulator-only
#endif

/*
 Reference runtime probe: mounts ChatKit's stock Messages scene delegate and a
 CKIMSimulatedChat conversation. Used only to capture runtime evidence with LLDB.
 */

@interface NSObject (TraceConversation)
- (id)messagesController;
- (id)conversation;
- (void)showConversation:(id)conversation animate:(BOOL)animated;
+ (void)beginSimulatingDaemon;
+ (id)serviceWithInternalName:(NSString *)name;
- (instancetype)initWithIncomingIDs:(NSArray *)ids outgoingID:(NSString *)outgoing
                   messageIDOffset:(NSUInteger)offset service:(id)service;
- (NSArray *)incomingHandles;
- (NSArray *)chatItems;
- (BOOL)_handleIncomingItem:(id)item;
- (id)_imMessageItem;
- (instancetype)initWithSender:(id)sender time:(NSDate *)time text:(NSAttributedString *)text
             fileTransferGUIDs:(NSArray *)transfers flags:(NSUInteger)flags error:(id)error
                          guid:(NSString *)guid subject:(id)subject;
- (NSArray *)orderedContactsWithMaxCount:(NSUInteger)count keysToFetch:(id)keys;
+ (id)sharedRegistry;
+ (void)setChatItemRulesClass:(Class)rules;
- (void)_setSimulatedChats:(NSArray *)chats;
- (instancetype)initWithChat:(id)chat;
- (NSArray *)layoutAttributes;
- (BOOL)_dynamicsAreEnabled;
- (BOOL)isResting;
- (id)entryView;
- (id)composition;
- (void)setComposition:(id)composition;
- (id)compositionByAppendingMediaObject:(id)mediaObject;
- (id)mediaObjectWithData:(NSData *)data UTIType:(NSString *)uti filename:(NSString *)name transcoderUserInfo:(id)info;
- (instancetype)initWithText:(NSAttributedString *)text subject:(id)subject;
+ (id)sharedInstance;
+ (id)linkMetadataFromMediaObject:(id)media withThumbnailPreview:(BOOL)thumbnail forSnapshot:(BOOL)snapshot;
+ (id)sharedBehaviors;
- (UIEdgeInsets)pluginBalloonInsetsForMessageFromMe:(BOOL)fromMe;
- (signed char)attachmentBalloonFillColor;
- (void)configureForMediaObject:(id)media previewWidth:(double)width orientation:(char)orientation forSnapshot:(BOOL)snapshot;
- (void)prepareForDisplayIfNeeded;
- (id)attachmentView;
- (UIColor *)_dominantBackgroundColor;
+ (UIColor *)resolvedBackgroundColorFor:(id)view;
- (double)balloonCornerRadius;
@end

static id traceChat;
static id traceConversation;
static IMP originalShouldDismissAfterSend;
static IMP originalPrepareLayout;
static FILE *scrollTrace;

static void tracePrepareLayout(UICollectionViewLayout *layout, SEL selector) {
    ((void (*)(id, SEL))originalPrepareLayout)(layout, selector);
    UICollectionView *collection = layout.collectionView;
    if (!collection.window || !scrollTrace) return;
    double timestamp = CACurrentMediaTime();
    const char *state = collection.isTracking ? "drag" : collection.isDecelerating ? "decelerate" : "idle";
    for (UICollectionViewLayoutAttributes *attributes in [layout layoutAttributes]) {
        CGRect frame = attributes.frame;
        if (CGRectGetMaxY(frame) < CGRectGetMinY(collection.bounds)
            || CGRectGetMinY(frame) > CGRectGetMaxY(collection.bounds)) continue;
        const unsigned char *bytes = (__bridge const void *)attributes;
        fprintf(scrollTrace, "%.6f,%s,%d,%d,%.6f,%ld,%.6f,%.6f,%.6f,%.6f\n", timestamp, state,
                [(id)layout _dynamicsAreEnabled], [(id)layout isResting], collection.bounds.origin.y,
                (long)attributes.indexPath.item, *(const double *)(bytes + 368),
                *(const double *)(bytes + 400), *(const double *)(bytes + 416),
                *(const double *)(bytes + 424));
    }
    fflush(scrollTrace);
}

static BOOL traceShouldDismissAfterSend(id controller, SEL selector) {
    if (traceConversation && [controller conversation] == traceConversation) return NO;
    return ((BOOL (*)(id, SEL))originalShouldDismissAfterSend)(controller, selector);
}

static void traceSeedMessage(void) {
    NSArray *args = NSProcessInfo.processInfo.arguments;
    BOOL seedScroll = [args containsObject:@"-traceScrollDynamics"];
    if (!seedScroll && ![args containsObject:@"-seedProbeMessage"]) return;
    id sender = [[traceChat incomingHandles] firstObject];
    NSCAssert(sender, @"CKIMSimulatedChat has no incoming handle");
    NSDate *now = [NSDate date];
    NSInteger count = seedScroll ? 46 : 1;
    for (NSInteger i = 0; i < count; i++) {
        NSString *body = seedScroll ? [NSString stringWithFormat:@"Scroll fixture %02ld", (long)i] : @"Trace probe bubble";
        NSAttributedString *text = [[NSAttributedString alloc] initWithString:body];
        NSString *guid = NSUUID.UUID.UUIDString;
        id message = [[NSClassFromString(@"IMMessage") alloc]
            initWithSender:sender time:[now dateByAddingTimeInterval:i - count] text:text fileTransferGUIDs:@[]
            flags:1 error:nil guid:guid subject:nil];
        NSCAssert(message, @"IMMessage construction failed");
        [traceChat _handleIncomingItem:[message _imMessageItem]];
    }
}

static void tracePatch(Class cls, SEL sel, IMP imp, BOOL classMethod) {
    if (!cls) return;
    Method method = classMethod ? class_getClassMethod(cls, sel) : class_getInstanceMethod(cls, sel);
    if (method) method_setImplementation(method, imp);
}

static IMP origOrderedContacts;
static NSArray *traceOrderedContacts(id self, SEL cmd, NSUInteger count, id keys) {
    if (self == traceConversation) {
        CNMutableContact *contact = [CNMutableContact new];
        contact.givenName = @"Trace Contact";
        return @[[contact copy]];
    }
    return ((NSArray *(*)(id, SEL, NSUInteger, id))origOrderedContacts)(self, cmd, count, keys);
}

static NSString *traceConversationName(id self, SEL cmd) {
    return self == traceConversation ? @"Trace Contact" : nil;
}

static long long traceAuthorizationStatus(id self, SEL cmd, long long entityType) {
    return CNAuthorizationStatusAuthorized;
}

static void traceRequestAccess(id self, SEL cmd, long long entityType,
                               void (^completion)(BOOL, NSError *)) {
    if (completion) completion(YES, nil);
}

@interface TraceDelegate : UIResponder <UIApplicationDelegate>
@end

@implementation TraceDelegate

- (BOOL)application:(UIApplication *)application willFinishLaunchingWithOptions:(NSDictionary *)options {
    void *chatKit = dlopen("/System/Library/PrivateFrameworks/ChatKit.framework/ChatKit", RTLD_NOW | RTLD_LOCAL);
    NSCAssert(chatKit, @"ChatKit unavailable");
    dlopen("/System/Library/PrivateFrameworks/IMCore.framework/IMCore", RTLD_NOW | RTLD_LOCAL);

    [NSClassFromString(@"CKIMDaemonController") beginSimulatingDaemon];
    NSString *__unsafe_unretained *name =
        (NSString *__unsafe_unretained *)dlsym(RTLD_DEFAULT, "IMServiceNameiMessage");
    NSCAssert(name && *name, @"IMServiceNameiMessage unavailable");
    id service = [NSClassFromString(@"IMServiceImpl") serviceWithInternalName:*name];
    traceChat = [[NSClassFromString(@"CKIMSimulatedChat") alloc] initWithIncomingIDs:@[@"+12025550101"]
        outgoingID:@"+12025550102" messageIDOffset:1000 service:service];
    [NSClassFromString(@"IMChat") setChatItemRulesClass:NSClassFromString(@"CKTranscriptChatItemRules")];
    [[NSClassFromString(@"IMChatRegistry") sharedRegistry] _setSimulatedChats:@[traceChat]];
    traceSeedMessage();

    // Keep the simulated conversation open long enough for ChatKit's native send throw.
    if (![NSProcessInfo.processInfo.environment[@"TRACE_PROBE_ENABLE_SEND_ANIMATION"] isEqualToString:@"0"]) {
        Class controller = NSClassFromString(@"CKChatController");
        SEL selector = NSSelectorFromString(@"shouldDismissAfterSend");
        Method method = class_getInstanceMethod(controller, selector);
        NSCAssert(method, @"Chat controller dismissal predicate unavailable");
        originalShouldDismissAfterSend = method_getImplementation(method);
        class_replaceMethod(controller, selector, (IMP)traceShouldDismissAfterSend, method_getTypeEncoding(method));
    }

    // Avoid the simulator Contacts authorization overlay: the trace only needs a
    // deterministic display name, not the device address book.
    Class contactStore = NSClassFromString(@"CNContactStore");
    tracePatch(contactStore, @selector(authorizationStatusForEntityType:),
               (IMP)traceAuthorizationStatus, YES);
    tracePatch(contactStore, @selector(requestAccessForEntityType:completionHandler:),
               (IMP)traceRequestAccess, NO);

    Class conversation = NSClassFromString(@"CKConversation");
    Method ordered = class_getInstanceMethod(conversation, @selector(orderedContactsWithMaxCount:keysToFetch:));
    if (ordered) origOrderedContacts = method_setImplementation(ordered, (IMP)traceOrderedContacts);
    tracePatch(conversation, @selector(name), (IMP)traceConversationName, NO);
    tracePatch(conversation, @selector(displayName), (IMP)traceConversationName, NO);

    NSArray<NSString *> *args = NSProcessInfo.processInfo.arguments;
    if ([args containsObject:@"-traceScrollDynamics"]) {
        NSString *path = [NSHomeDirectory() stringByAppendingPathComponent:@"Documents/native-scroll.csv"];
        scrollTrace = fopen(path.fileSystemRepresentation, "w");
        NSCAssert(scrollTrace, @"Could not open scroll trace");
        fputs("time,state,enabled,resting,offset,item,target,current,height,easing\n", scrollTrace);
        Method prepare = class_getInstanceMethod(NSClassFromString(@"CKTranscriptCompositionalLayout"), @selector(prepareLayout));
        originalPrepareLayout = method_setImplementation(prepare, (IMP)tracePrepareLayout);
    }
    NSUInteger delayIndex = [args indexOfObject:@"-traceDelay"];
    if (delayIndex != NSNotFound && delayIndex + 1 < args.count) {
        sleep((unsigned int)[args[delayIndex + 1] intValue]);
    }
    NSLog(@"TRACE_PROBE ready");
    return YES;
}

@end

static void connectScene(id delegate, SEL callback, UIScene *scene,
                         UISceneSession *session, UISceneConnectionOptions *options) {
    struct objc_super superCall = {delegate, class_getSuperclass(object_getClass(delegate))};
    ((void (*)(struct objc_super *, SEL, UIScene *, UISceneSession *, UISceneConnectionOptions *))
        objc_msgSendSuper)(&superCall, callback, scene, session, options);

    id root = [delegate messagesController];
    id conversation = [[NSClassFromString(@"CKConversation") alloc] initWithChat:traceChat];
    traceConversation = conversation;
    dispatch_async(dispatch_get_main_queue(), ^{
        [root showConversation:conversation animate:YES];
        NSLog(@"TRACE_PROBE conversation shown");
        if ([NSProcessInfo.processInfo.arguments containsObject:@"-stageReferenceFile"] || [NSProcessInfo.processInfo.arguments containsObject:@"-stageReferencePhoto"] || [NSProcessInfo.processInfo.arguments containsObject:@"-stageReferenceMixed"]) {
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(2.0 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
                id navigation = [[root childViewControllers] firstObject];
                id child = [navigation topViewController];
                if ([child isKindOfClass:UINavigationController.class]) child = [child topViewController];
                id entry = [child entryView];
                BOOL mixed = [NSProcessInfo.processInfo.arguments containsObject:@"-stageReferenceMixed"];
                BOOL photo = mixed || [NSProcessInfo.processInfo.arguments containsObject:@"-stageReferencePhoto"];
                UIGraphicsImageRenderer *renderer = [[UIGraphicsImageRenderer alloc] initWithSize:CGSizeMake(320, 200)];
                UIImage *fixture = [renderer imageWithActions:^(UIGraphicsImageRendererContext *context) {
                    [UIColor.systemBlueColor setFill];
                    UIRectFill(CGRectMake(0, 0, 320, 200));
                }];
                NSData *data = photo ? UIImageJPEGRepresentation(fixture, 0.9) : [@"reference attachment" dataUsingEncoding:NSUTF8StringEncoding];
                id manager = [NSClassFromString(@"CKMediaObjectManager") sharedInstance];
                id media = [manager mediaObjectWithData:data UTIType:photo ? @"public.jpeg" : @"public.zip-archive" filename:photo ? @"reference.jpg" : @"sloplang-reference.zip" transcoderUserInfo:nil];
                if (photo) {
                    id composition = [entry composition] ?: [[NSClassFromString(@"CKComposition") alloc] initWithText:[[NSAttributedString alloc] initWithString:@""] subject:nil];
                    if (mixed) {
                        NSData *zip = [@"reference attachment" dataUsingEncoding:NSUTF8StringEncoding];
                        id file = [manager mediaObjectWithData:zip UTIType:@"public.zip-archive" filename:@"sloplang-reference.zip" transcoderUserInfo:nil];
                        composition = [composition compositionByAppendingMediaObject:file];
                    }
                    [entry setComposition:[composition compositionByAppendingMediaObject:media]];
                    return;
                }
                id metadata = [NSClassFromString(@"CKAttachmentBalloonView") linkMetadataFromMediaObject:media withThumbnailPreview:NO forSnapshot:YES];
                id specialization = [metadata valueForKey:@"specialization"];
                id file = [specialization valueForKey:@"specialization"];
                id behavior = [NSClassFromString(@"CKUIBehavior") sharedBehaviors];
                UIEdgeInsets insets = [behavior pluginBalloonInsetsForMessageFromMe:YES];
                id balloon = [[NSClassFromString(@"CKAttachmentBalloonView") alloc] initWithFrame:CGRectZero];
                [balloon configureForMediaObject:media previewWidth:226 orientation:1 forSnapshot:YES];
                [balloon prepareForDisplayIfNeeded];
                id link = [balloon attachmentView];
                UIColor *resolved = [NSClassFromString(@"CKMessagesCarouselView") resolvedBackgroundColorFor:link];
                NSString *metadataInfo = [NSString stringWithFormat:@"metadata=%@ specialization=%@ file=%@ insets=%@ fill=%d link=%@ background=%@ dominant=%@ resolved=%@ radius=%g size=%@\n", metadata, specialization, file, NSStringFromUIEdgeInsets(insets), [behavior attachmentBalloonFillColor], link, [balloon backgroundColor], [link _dominantBackgroundColor], resolved, [behavior balloonCornerRadius], NSStringFromCGSize([balloon sizeThatFits:CGSizeMake(226, CGFLOAT_MAX)])];
                [metadataInfo writeToFile:[NSHomeDirectory() stringByAppendingPathComponent:@"Documents/reference-file-metadata.txt"] atomically:YES encoding:NSUTF8StringEncoding error:nil];
                id composition = [entry composition] ?: [[NSClassFromString(@"CKComposition") alloc] initWithText:[[NSAttributedString alloc] initWithString:@""] subject:nil];
                [entry setComposition:[composition compositionByAppendingMediaObject:media]];
                NSLog(@"TRACE_PROBE staged reference entry=%@ media=%@", entry, media);
            });
        }
        if ([NSProcessInfo.processInfo.arguments containsObject:@"-traceExit"]) {
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(6.0 * NSEC_PER_SEC)),
                           dispatch_get_main_queue(), ^{
                NSLog(@"TRACE_PROBE exiting");
                exit(0);
            });
        }
    });
}

int main(int argc, char *argv[]) {
    @autoreleasepool {
        void *chatKit = dlopen("/System/Library/PrivateFrameworks/ChatKit.framework/ChatKit", RTLD_NOW | RTLD_LOCAL);
        NSCAssert(chatKit, @"ChatKit unavailable");
        dlopen("/System/Library/PrivateFrameworks/IMCore.framework/IMCore", RTLD_NOW | RTLD_LOCAL);
        Class stockDelegate = NSClassFromString(@"CKMessagesSceneDelegate");
        SEL connect = @selector(scene:willConnectToSession:options:);
        Method method = class_getInstanceMethod(stockDelegate, connect);
        NSCAssert(method, @"Stock scene callback unavailable");
        Class sceneDelegate = objc_allocateClassPair(stockDelegate, "TraceScene", 0);
        NSCAssert(sceneDelegate, @"Trace scene delegate already registered");
        BOOL installed = class_addMethod(sceneDelegate, connect, (IMP)connectScene,
                                         method_getTypeEncoding(method));
        NSCAssert(installed, @"Could not install trace scene callback");
        objc_registerClassPair(sceneDelegate);
        return UIApplicationMain(argc, argv, nil, NSStringFromClass(TraceDelegate.class));
    }
}
