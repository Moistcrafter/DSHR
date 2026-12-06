#import "RCChatSimulation.h"
#import "RCChatKit.h"
#import <objc/runtime.h>
#import <objc/message.h>
#import <dlfcn.h>

static void RCLog(NSString *format, ...) {
    va_list args; va_start(args, format);
    NSString *message = [[NSString alloc] initWithFormat:format arguments:args];
    va_end(args);
    NSLog(@"RC_DIAG %@", message);
}

static id RCSend0(id t, SEL s) { return ((id (*)(id, SEL))objc_msgSend)(t, s); }
static id RCSend1(id t, SEL s, id a) { return ((id (*)(id, SEL, id))objc_msgSend)(t, s, a); }
static id RCSend2(id t, SEL s, id a, id b) { return ((id (*)(id, SEL, id, id))objc_msgSend)(t, s, a, b); }
static void RCSendV1(id t, SEL s, id a) { ((void (*)(id, SEL, id))objc_msgSend)(t, s, a); }
static void RCSendVB(id t, SEL s, BOOL a) { ((void (*)(id, SEL, BOOL))objc_msgSend)(t, s, a); }
static void RCSendVQ(id t, SEL s, unsigned long long a) { ((void (*)(id, SEL, unsigned long long))objc_msgSend)(t, s, a); }

static void RCPatch(Class cls, SEL sel, IMP impl) {
    if (!cls) return;
    Method m = class_getInstanceMethod(cls, sel);
    if (m) method_setImplementation(m, impl);
}
static BOOL RCYes(id s, SEL c) { return YES; }
static BOOL RCNo(id s, SEL c) { return NO; }
static void RCNoop(id s, SEL c, id a) {}
static id RCNil(id s, SEL c) { return nil; }
static BOOL RCCanSend(id s, SEL c, id comp, id *err) { return YES; }
static BOOL RCCanSendST(id s, SEL c, id comp, BOOL allowed, id *err) { return YES; }
static BOOL RCCanSendCaps(id s, SEL c, id comp, unsigned long long caps, id *err) { return YES; }

@implementation RCChatSimulation {
    BOOL _preparationAttempted;
    NSString *_failureReason;
    id _simulatedChat;
    id _conversation;
    id _messagesController;
    id _chatController;
    id _service;
    void *_seedCompositionRaw;
    void *_seedMessageRaw;
}

+ (instancetype)shared {
    static RCChatSimulation *instance; static dispatch_once_t once;
    dispatch_once(&once, ^{ instance = [RCChatSimulation new]; });
    return instance;
}
- (BOOL)ready { return _simulatedChat != nil; }
- (NSString *)failureReason { return _failureReason; }
- (id)simulatedChat { return _simulatedChat; }
- (id)conversation { return _conversation; }
- (id)messagesController { return _messagesController; }
- (id)chatController { return _chatController; }

- (BOOL)fail:(NSString *)reason {
    _failureReason = [reason copy];
    RCLog(@"simulation unavailable: %@", reason);
    return NO;
}

- (BOOL)prepare {
    if (_simulatedChat) return YES;
    if (_preparationAttempted) return NO;
    _preparationAttempted = YES;
    [RCChatKit load];

    Class daemonClass = [RCChatKit cls:@"CKIMDaemonController"];
    SEL begin = NSSelectorFromString(@"beginSimulatingDaemon");
    if (!daemonClass || !class_getClassMethod(daemonClass, begin)) return [self fail:@"CKIMDaemonController beginSimulatingDaemon missing"];
    ((void (*)(id, SEL))objc_msgSend)((id)daemonClass, begin);

    NSString *__unsafe_unretained *namePtr = (NSString *__unsafe_unretained *)dlsym(RTLD_DEFAULT, "IMServiceNameiMessage");
    if (!namePtr || !*namePtr) return [self fail:@"IMServiceNameiMessage missing"];
    Class serviceClass = [RCChatKit cls:@"IMServiceImpl"];
    if (!serviceClass) return [self fail:@"IMServiceImpl missing"];
    _service = RCSend1((id)serviceClass, NSSelectorFromString(@"serviceWithInternalName:"), *namePtr);
    if (!_service) return [self fail:@"IMServiceImpl nil"];

    [self installPatches];

    Class chatBase = [RCChatKit cls:@"CKIMSimulatedChat"];
    SEL chatInit = NSSelectorFromString(@"initWithIncomingIDs:outgoingID:messageIDOffset:service:");
    if (!chatBase || !class_getInstanceMethod(chatBase, chatInit)) return [self fail:@"CKIMSimulatedChat initializer missing"];
    _simulatedChat = ((id (*)(id, SEL, id, id, unsigned long long, id))objc_msgSend)(
        [chatBase alloc], chatInit, @[@"+18885551212"], @"+15555648583", 1000ULL, _service);
    if (!_simulatedChat) return [self fail:@"CKIMSimulatedChat nil"];

    Class imChat = [RCChatKit cls:@"IMChat"];
    Class rules = [RCChatKit cls:@"CKTranscriptChatItemRules"];
    SEL rulesSel = NSSelectorFromString(@"setChatItemRulesClass:");
    if (imChat && rules && class_getClassMethod(imChat, rulesSel)) {
        ((void (*)(id, SEL, Class))objc_msgSend)((id)imChat, rulesSel, rules);
    }

    Class registryClass = [RCChatKit cls:@"IMChatRegistry"];
    if (registryClass) {
        id registry = RCSend0((id)registryClass, NSSelectorFromString(@"sharedRegistry"));
        if ([registry respondsToSelector:NSSelectorFromString(@"_setSimulatedChats:")]) {
            RCSendV1(registry, NSSelectorFromString(@"_setSimulatedChats:"), @[_simulatedChat]);
        }
    }

    RCLog(@"simulation ready chat=%@ service=%@", NSStringFromClass([_simulatedChat class]), NSStringFromClass([_service class]));
    return YES;
}

- (void)installPatches {
    Class statusService = [RCChatKit cls:@"SKStatusSubscriptionService"];
    RCPatch(statusService, NSSelectorFromString(@"_registerForDelegateCallbacksIfNecessary"), (IMP)RCNoop);
    RCPatch(statusService, NSSelectorFromString(@"statusSubscriptionForHandle:"), (IMP)RCNil);
    RCPatch(statusService, NSSelectorFromString(@"personalStatusSubscription"), (IMP)RCNil);

    Class coreChat = [RCChatKit cls:@"CKCoreChatController"];
    RCPatch(coreChat, NSSelectorFromString(@"_statusDaemonDisconnectedNotification:"), (IMP)RCNoop);
    Class chatController = [RCChatKit cls:@"CKChatController"];
    RCPatch(chatController, NSSelectorFromString(@"shouldPresentBlockingDowntimeViewController"), (IMP)RCYes);
    RCPatch(chatController, NSSelectorFromString(@"shouldUseThrowAnimationForComposition:"), (IMP)RCYes);

    Class conversation = [RCChatKit cls:@"CKConversation"];
    RCPatch(conversation, NSSelectorFromString(@"canSendComposition:error:"), (IMP)RCCanSend);
    RCPatch(conversation, NSSelectorFromString(@"canSendComposition:allowedByScreenTime:error:"), (IMP)RCCanSendST);
    RCPatch(conversation, NSSelectorFromString(@"canSendComposition:forCapabilities:error:"), (IMP)RCCanSendCaps);
    RCPatch(conversation, NSSelectorFromString(@"isSatelliteSendingService"), (IMP)RCNo);
    RCPatch(conversation, NSSelectorFromString(@"isSatelliteEmergencyConversation"), (IMP)RCNo);
    RCPatch(conversation, NSSelectorFromString(@"shouldShowSatelliteSummary"), (IMP)RCNo);
    RCPatch(conversation, NSSelectorFromString(@"shouldShowSatelliteServiceUnavailableIndicator"), (IMP)RCNo);
    RCPatch(conversation, NSSelectorFromString(@"shouldSendReadReceipts"), (IMP)RCYes);

    Class imChat = [RCChatKit cls:@"IMChat"];
    RCPatch(imChat, NSSelectorFromString(@"_isSMSSatelliteService"), (IMP)RCNil);
    RCPatch(imChat, NSSelectorFromString(@"_isSatelliteServiceActive"), (IMP)RCNil);
    RCPatch(imChat, NSSelectorFromString(@"canSend"), (IMP)RCYes);
    RCPatch(imChat, NSSelectorFromString(@"canSendMessage:"), (IMP)RCYes);
    RCPatch(imChat, NSSelectorFromString(@"canSendTransfer:"), (IMP)RCYes);

    Class entryView = [RCChatKit cls:@"CKMessageEntryView"];
    RCPatch(entryView, NSSelectorFromString(@"_shouldEnablePlusButton"), (IMP)RCYes);
    RCPatch(entryView, NSSelectorFromString(@"pluginButtonsEnabled"), (IMP)RCYes);
}

- (void)handleScene:(UIScene *)scene delegate:(id)delegate {
    if (![self prepare]) return;
    id root = [delegate respondsToSelector:NSSelectorFromString(@"messagesController")]
        ? RCSend0(delegate, NSSelectorFromString(@"messagesController")) : nil;
    if (![root isKindOfClass:[UIViewController class]]) { RCLog(@"mount failed root=%@", root); return; }
    _messagesController = root;

    Class conversationClass = [RCChatKit cls:@"CKConversation"];
    SEL initSel = NSSelectorFromString(@"initWithChat:");
    if (!conversationClass || !class_getInstanceMethod(conversationClass, initSel)) { RCLog(@"mount failed conversation class"); return; }
    _conversation = RCSend1([conversationClass alloc], initSel, _simulatedChat);
    if (!_conversation) { RCLog(@"mount failed conversation nil"); return; }
    RCSendVB(_conversation, NSSelectorFromString(@"setCompletedInitialChatMessagesLoad:"), YES);
    ((void (*)(id, SEL, unsigned long long, BOOL))objc_msgSend)(
        _conversation, NSSelectorFromString(@"setLoadedMessageCount:loadImmediately:"), 10000ULL, YES);
    RCSendVQ(_simulatedChat, NSSelectorFromString(@"setNumberOfMessagesToKeepLoaded:"), 10000ULL);

    __weak __typeof__(self) weakSelf = self;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(3.0 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        RCLog(@"heartbeat +3s");
    });
    dispatch_async(dispatch_get_main_queue(), ^{
        __typeof__(self) strongSelf = weakSelf;
        if (!strongSelf) return;
        ((void (*)(id, SEL, id, BOOL))objc_msgSend)(root, NSSelectorFromString(@"showConversation:animate:"),
                                                    strongSelf->_conversation, YES);
        strongSelf->_chatController = RCSend0(root, NSSelectorFromString(@"chatController"));
        RCLog(@"mounted root=%@ chat=%@", NSStringFromClass([root class]), NSStringFromClass([strongSelf->_chatController class]));
        NSArray<NSString *> *args = NSProcessInfo.processInfo.arguments;
        if ([args containsObject:@"-seedDemo"]) {
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.0 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
                [strongSelf seedText:@"Hello from the ChatKit reconstruction."];
            });
        }
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.2 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            [strongSelf runScenario];
        });
        if ([args containsObject:@"-dumpHierarchy"]) {
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(2.5 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
                [strongSelf dumpHierarchy:@"mount"];
            });
        }
    });
}

- (void)seedText:(NSString *)text {
    RCLog(@"seedText begin conversation=%d chat=%@", _conversation != nil, NSStringFromClass([_chatController class]));
    if (!_conversation || !_chatController) return;
    id entryView = [_chatController valueForKey:@"entryView"];
    if (!entryView) { RCLog(@"seed: no entryView"); return; }
    RCLog(@"seedText entryView=%@", NSStringFromClass([entryView class]));
    id composition = RCSend0(entryView, NSSelectorFromString(@"composition"));
    RCLog(@"seedText composition=%@", NSStringFromClass([composition class]));
    if (!composition) {
        Class compositionClass = [RCChatKit cls:@"CKComposition"];
        if (compositionClass && class_getClassMethod(compositionClass, NSSelectorFromString(@"composition"))) {
            composition = RCSend0((id)compositionClass, NSSelectorFromString(@"composition"));
        }
    }
    if (!composition) { RCLog(@"seed: no composition object"); return; }
    NSAttributedString *attributed = [[NSAttributedString alloc] initWithString:text];
    SEL append = NSSelectorFromString(@"compositionByAppendingText:");
    id appended = [composition respondsToSelector:append] ? RCSend1(composition, append, attributed) : nil;
    RCLog(@"seedText appended=%@", NSStringFromClass([appended class]));
    if (!appended || ![entryView respondsToSelector:NSSelectorFromString(@"setComposition:")]) { RCLog(@"seed: append failed"); return; }
    RCSendV1(entryView, NSSelectorFromString(@"setComposition:"), appended);
    RCLog(@"seedText composition set textLength=%lu", (unsigned long)[attributed length]);
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.6 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        if ([_chatController respondsToSelector:NSSelectorFromString(@"messageEntryViewSendButtonHit:")]) {
            RCSendV1(_chatController, NSSelectorFromString(@"messageEntryViewSendButtonHit:"), entryView);
            RCLog(@"seedText send button hit");
        }
    });
}

#pragma mark - Scenario drivers

- (UIViewController *)transcriptController {
    UIViewController *root = (UIViewController *)_chatController;
    if (!root) return nil;
    NSMutableArray<UIViewController *> *stack = [NSMutableArray arrayWithObject:root];
    while (stack.count) {
        UIViewController *vc = stack.firstObject;
        [stack removeObjectAtIndex:0];
        if ([NSStringFromClass([vc class]) isEqualToString:@"CKTranscriptCollectionViewController"]) return vc;
        for (UIViewController *child in vc.childViewControllers) [stack addObject:child];
        if (vc.presentedViewController) [stack addObject:vc.presentedViewController];
    }
    return nil;
}

- (NSArray *)currentChatItems {
    UIViewController *transcript = [self transcriptController];
    SEL sel = NSSelectorFromString(@"chatItems");
    if (transcript && [transcript respondsToSelector:sel]) return RCSend0(transcript, sel);
    id controller = [transcript respondsToSelector:NSSelectorFromString(@"chatItemController")]
        ? RCSend0(transcript, NSSelectorFromString(@"chatItemController")) : nil;
    return (controller && [controller respondsToSelector:sel]) ? RCSend0(controller, sel) : @[];
}

- (id)lastTextChatItem {
    for (id item in [self currentChatItems]) {
        if ([NSStringFromClass([item class]) containsString:@"TextMessagePartChatItem"]) return item;
    }
    return nil;
}

- (id)entryView {
    return _chatController ? [_chatController valueForKey:@"entryView"] : nil;
}

- (BOOL)sendEntryViewText:(NSString *)text {
    id entry = [self entryView];
    if (!entry) { RCLog(@"scenario: no entry view"); return NO; }
    id composition = RCSend0(entry, NSSelectorFromString(@"composition"));
    NSAttributedString *attributed = [[NSAttributedString alloc] initWithString:text];
    SEL append = NSSelectorFromString(@"compositionByAppendingText:");
    id appended = composition && [composition respondsToSelector:append] ? RCSend1(composition, append, attributed) : nil;
    if (!appended) { RCLog(@"scenario: append composition failed"); return NO; }
    RCSendV1(entry, NSSelectorFromString(@"setComposition:"), appended);
    if (![_chatController respondsToSelector:NSSelectorFromString(@"messageEntryViewSendButtonHit:")]) return NO;
    RCSendV1(_chatController, NSSelectorFromString(@"messageEntryViewSendButtonHit:"), entry);
    return YES;
}

- (void)seedIncomingText:(NSString *)text {
    Class messageClass = [RCChatKit cls:@"IMMessageItem"];
    Class itemClass = NSClassFromString(@"IMMessageItem");
    if (!_simulatedChat || !messageClass || !itemClass) { RCLog(@"incoming: classes missing"); return; }
    SEL initSel = NSSelectorFromString(@"initWithSender:time:guid:type:");
    if (!class_getInstanceMethod(messageClass, initSel)) { RCLog(@"incoming: initializer missing"); return; }
    id message = ((id (*)(id, SEL, id, id, id, long))objc_msgSend)(
        [messageClass alloc], initSel, @"+18885551212", [NSDate date], NSUUID.UUID.UUIDString, 0L);
    NSAttributedString *attributed = [[NSAttributedString alloc] initWithString:text];
    SEL bodySel = NSSelectorFromString(@"setBody:");
    if ([message respondsToSelector:bodySel]) RCSendV1(message, bodySel, attributed);
    @try { [message setValue:text forKey:@"plainBody"]; } @catch (NSException *e) {}
    BOOL handled = NO;
    SEL incomingSel = NSSelectorFromString(@"_handleIncomingItem:");
    if ([_simulatedChat respondsToSelector:incomingSel]) {
        handled = ((BOOL (*)(id, SEL, id))objc_msgSend)(_simulatedChat, incomingSel, message);
    }
    RCLog(@"incoming: handled=%d class=%@ text=%@", handled, NSStringFromClass([message class]), text);
    UIViewController *transcript = [self transcriptController];
    if (!handled && transcript) {
        Class imPartClass = [RCChatKit cls:@"IMTextMessagePartChatItem"];
        Class ckPartClass = [RCChatKit cls:@"CKTextMessagePartChatItem"];
        SEL textInit = NSSelectorFromString(@"_initWithItem:text:translationSecondaryText:index:messagePartRange:subject:isShowingEditHistory:showTranslationAlternateText:");
        id imPart = nil;
        if (imPartClass && class_getInstanceMethod(imPartClass, textInit)) {
            imPart = ((id (*)(id, SEL, id, id, id, long, NSRange, id, BOOL, BOOL))objc_msgSend)(
                [imPartClass alloc], textInit, message, attributed, nil, 0L,
                NSMakeRange(0, attributed.length), nil, NO, NO);
        } else if (imPartClass) {
            imPart = ((id (*)(id, SEL, id))objc_msgSend)([imPartClass alloc], NSSelectorFromString(@"_initWithItem:"), message);
        }
        id ckPart = (imPart && ckPartClass) ? ((id (*)(id, SEL, id, double))objc_msgSend)(
            [ckPartClass alloc], NSSelectorFromString(@"initWithIMChatItem:maxWidth:"), imPart, 274.0) : nil;
        id controller = [transcript respondsToSelector:NSSelectorFromString(@"chatItemController")]
            ? RCSend0(transcript, NSSelectorFromString(@"chatItemController")) : nil;
        if (ckPart && controller && [controller respondsToSelector:NSSelectorFromString(@"setChatItems:")]) {
            NSMutableArray *items = [NSMutableArray arrayWithArray:RCSend0(controller, NSSelectorFromString(@"chatItems")) ?: @[]];
            [items addObject:ckPart];
            RCSendV1(controller, NSSelectorFromString(@"setChatItems:"), items);
            if ([transcript respondsToSelector:NSSelectorFromString(@"collectionView")]) {
                id cv = RCSend0(transcript, NSSelectorFromString(@"collectionView"));
                if ([cv respondsToSelector:@selector(reloadData)]) [(UICollectionView *)cv reloadData];
            }
            RCLog(@"incoming: injected CK part items=%lu", (unsigned long)items.count);
        }
    }
}

- (void)showTimestamps {
    if ([_chatController respondsToSelector:NSSelectorFromString(@"_showTimestampsAction")]) {
        RCSend0(_chatController, NSSelectorFromString(@"_showTimestampsAction"));
    }
    UIViewController *transcript = [self transcriptController];
    if ([transcript respondsToSelector:NSSelectorFromString(@"showTranscriptTimestamps")]) {
        RCSend0(transcript, NSSelectorFromString(@"showTranscriptTimestamps"));
    }
    BOOL showing = NO;
    if ([transcript respondsToSelector:NSSelectorFromString(@"isShowingTranscriptTimestamps")]) {
        showing = ((BOOL (*)(id, SEL))objc_msgSend)(transcript, NSSelectorFromString(@"isShowingTranscriptTimestamps"));
    }
    RCLog(@"timestamps showing=%d transcript=%@", showing, NSStringFromClass([transcript class]));
}

- (void)showInlineReply {
    id item = [self lastTextChatItem];
    SEL sel = NSSelectorFromString(@"showInlineReplyControllerForChatItem:presentKeyboard:");
    if (item && [_chatController respondsToSelector:sel]) {
        ((void (*)(id, SEL, id, BOOL))objc_msgSend)(_chatController, sel, item, NO);
        RCLog(@"inline reply requested item=%@", NSStringFromClass([item class]));
    } else {
        RCLog(@"inline reply skipped item=%@", NSStringFromClass([item class]));
    }
}

- (void)showEditor {
    id item = [self lastTextChatItem];
    SEL sel = NSSelectorFromString(@"showMessageEditingViewControllerForChatItem:presentKeyboard:");
    if (item && [_chatController respondsToSelector:sel]) {
        ((void (*)(id, SEL, id, BOOL))objc_msgSend)(_chatController, sel, item, NO);
        RCLog(@"editor requested item=%@", NSStringFromClass([item class]));
    } else {
        RCLog(@"editor skipped item=%@", NSStringFromClass([item class]));
    }
}

- (void)unsendLastMessage {
    id item = [self lastTextChatItem];
    SEL sel = NSSelectorFromString(@"actionRetractIsTappedForChatItem:");
    if (item && [_chatController respondsToSelector:sel]) {
        RCSendV1(_chatController, sel, item);
        RCLog(@"unsend requested item=%@", NSStringFromClass([item class]));
    } else {
        RCLog(@"unsend skipped item=%@", NSStringFromClass([item class]));
    }
}

- (void)showReadReceipt {
    UIViewController *transcript = [self transcriptController];
    NSArray *items = [self currentChatItems];
    Class messageClass = NSClassFromString(@"IMMessageItem");
    Class statusIMClass = NSClassFromString(@"IMMessageStatusChatItem");
    Class statusCKClass = NSClassFromString(@"CKMessageStatusChatItem");
    if (!transcript || !messageClass || !statusIMClass || !statusCKClass) { RCLog(@"read receipt: classes missing"); return; }
    id message = ((id (*)(id, SEL, id, id, id, long))objc_msgSend)(
        [messageClass alloc], NSSelectorFromString(@"initWithSender:time:guid:type:"),
        @"+15555648583", [NSDate date], NSUUID.UUID.UUIDString, 1L);
    @try { [message setValue:[NSDate date] forKey:@"timeRead"]; } @catch (NSException *e) {}
    SEL imInit = NSSelectorFromString(@"_initWithItem:statusType:time:count:expireStatusType:statusItemSequenceNumber:");
    id imStatus = ((id (*)(id, SEL, id, long, id, unsigned long, long, unsigned long))objc_msgSend)(
        [statusIMClass alloc], imInit, message, 1L, nil, 1UL, 0L, 1UL);
    id ckStatus = ((id (*)(id, SEL, id, double))objc_msgSend)(
        [statusCKClass alloc], NSSelectorFromString(@"initWithIMChatItem:maxWidth:"), imStatus, 274.0);
    if (!ckStatus) { RCLog(@"read receipt: status build failed"); return; }
    SEL loadText = NSSelectorFromString(@"loadTranscriptText");
    id text = [ckStatus respondsToSelector:loadText] ? RCSend0(ckStatus, loadText) : nil;
    SEL setText = NSSelectorFromString(@"setTranscriptText:");
    if (text && [ckStatus respondsToSelector:setText]) RCSendV1(ckStatus, setText, text);
    BOOL replaced = NO;
    for (id existing in items) {
        if ([NSStringFromClass([existing class]) containsString:@"CKMessageStatusChatItem"] && [existing respondsToSelector:setText]) {
            RCSendV1(existing, setText, text ?: @"Read");
            replaced = YES;
            break;
        }
    }
    if (replaced) {
        id cv = [transcript respondsToSelector:NSSelectorFromString(@"collectionView")] ? RCSend0(transcript, NSSelectorFromString(@"collectionView")) : nil;
        if ([cv respondsToSelector:@selector(reloadData)]) [(UICollectionView *)cv reloadData];
        RCLog(@"read receipt applied text=%@", text);
    } else {
        RCLog(@"read receipt: no existing status item");
    }
}

- (void)seedBulk:(NSUInteger)count {
    for (NSUInteger i = 0; i < count; i++) {
        [self sendEntryViewText:[NSString stringWithFormat:@"Bulk message %lu", (unsigned long)(i + 1)]];
    }
    RCLog(@"bulk seeded %lu", (unsigned long)count);
}

- (void)showSendMenu {
    id inputController = [_chatController respondsToSelector:NSSelectorFromString(@"inputController")]
        ? RCSend0(_chatController, NSSelectorFromString(@"inputController")) : nil;
    Class contextClass = [RCChatKit cls:@"CKDefaultSceneOverlayPresentationContext"];
    Class menuClass = [RCChatKit cls:@"CKSendMenuViewController"];
    Class presentationClass = [RCChatKit cls:@"CKSendMenuPresentation"];
    if (!contextClass || !menuClass || !presentationClass || !inputController) {
        RCLog(@"send menu: classes missing context=%d menu=%d presentation=%d input=%@", contextClass != Nil, menuClass != Nil, presentationClass != Nil, inputController);
        return;
    }
    id context = ((id (*)(id, SEL, id, id))objc_msgSend)([contextClass alloc],
        NSSelectorFromString(@"initWithChatInputController:initialTraitCollection:"), inputController, [(UIViewController *)_chatController traitCollection]);
    id menu = context ? ((id (*)(id, SEL, id))objc_msgSend)([menuClass alloc], NSSelectorFromString(@"initWithPresentationContext:"), context) : nil;
    if (!menu) { RCLog(@"send menu: construction failed"); return; }
    if ([menu respondsToSelector:NSSelectorFromString(@"setSendMenuViewControllerDelegate:")]) {
        RCSendV1(menu, NSSelectorFromString(@"setSendMenuViewControllerDelegate:"), inputController);
    }
    SEL requestSel = NSSelectorFromString(@"chatController:requestPresentSendMenu:currentlyPresentedViewController:");
    if ([_chatController respondsToSelector:requestSel]) {
        ((void (*)(id, SEL, id, id, id))objc_msgSend)(_chatController, requestSel, _chatController, menu, nil);
        RCLog(@"send menu request invoked menu=%@", NSStringFromClass([menu class]));
        return;
    }
    id presentation = ((id (*)(id, SEL, id, id, id, id))objc_msgSend)([presentationClass alloc],
        NSSelectorFromString(@"initWithOverlayPresentationContext:presentingViewController:sendMenuViewController:delegate:"),
        context, (UIViewController *)_chatController, (UIViewController *)menu, _messagesController);
    if (presentation && [presentation respondsToSelector:NSSelectorFromString(@"beginPresentationWithCompletion:")]) {
        ((void (*)(id, SEL, id))objc_msgSend)(presentation, NSSelectorFromString(@"beginPresentationWithCompletion:"), ^(BOOL success) {
            RCLog(@"send menu presentation success=%d", success);
            if (success) return;
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.4 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
                UIViewController *presenting = (UIViewController *)_chatController;
                if (!presenting.presentedViewController) [presenting presentViewController:(UIViewController *)menu animated:YES completion:nil];
            });
        });
        RCLog(@"send menu presentation begun");
    } else {
        [(UIViewController *)_chatController presentViewController:(UIViewController *)menu animated:YES completion:nil];
        RCLog(@"send menu modal fallback");
    }
}

- (void)showPhotoPicker {
    Class pickerClass = [RCChatKit cls:@"CKUIImagePickerController"];
    id picker = pickerClass ? [[pickerClass alloc] init] : nil;
    if (!picker) { RCLog(@"photo picker: class missing"); return; }
    if ([picker respondsToSelector:NSSelectorFromString(@"setSourceType:")]) {
        ((void (*)(id, SEL, long))objc_msgSend)(picker, NSSelectorFromString(@"setSourceType:"), 0L);
    }
    SEL sel = NSSelectorFromString(@"showMediaPicker:animated:");
    if ([_chatController respondsToSelector:sel]) {
        ((void (*)(id, SEL, id, BOOL))objc_msgSend)(_chatController, sel, picker, YES);
        RCLog(@"photo picker requested picker=%@", NSStringFromClass([picker class]));
    } else {
        [(UIViewController *)_chatController presentViewController:(UIViewController *)picker animated:YES completion:nil];
        RCLog(@"photo picker modal fallback");
    }
}

- (void)setTyping:(BOOL)typing {
    SEL sel = NSSelectorFromString(@"setLocalUserIsComposing:withPluginBundleID:typingIndicatorData:");
    if ([_chatController respondsToSelector:sel]) {
        ((void (*)(id, SEL, BOOL, id, id))objc_msgSend)(_chatController, sel, typing, nil, nil);
        RCLog(@"typing set=%d", typing);
    }
}

- (void)seedCollage:(NSUInteger)count {
    id entry = [self entryView];
    Class managerClass = [RCChatKit cls:@"CKMediaObjectManager"];
    if (!entry || !managerClass) { RCLog(@"collage: missing"); return; }
    id manager = RCSend0((id)managerClass, NSSelectorFromString(@"sharedInstance"));
    SEL mediaSel = NSSelectorFromString(@"mediaObjectWithData:UTIType:filename:transcoderUserInfo:");
    id composition = RCSend0(entry, NSSelectorFromString(@"composition"));
    for (NSUInteger i = 0; i < count; i++) {
        UIGraphicsImageRenderer *renderer = [[UIGraphicsImageRenderer alloc] initWithSize:CGSizeMake(480, 480)];
        UIImage *image = [renderer imageWithActions:^(UIGraphicsImageRendererContext *ctx) {
            UIColor *colors[3] = { UIColor.systemRedColor, UIColor.systemGreenColor, UIColor.systemBlueColor };
            [colors[i % 3] setFill];
            [ctx fillRect:CGRectMake(0, 0, 480, 480)];
            [[UIColor whiteColor] setFill];
            [ctx fillRect:CGRectMake(40, 40 + i * 60, 400, 40)];
        }];
        NSData *data = UIImageJPEGRepresentation(image, 0.9);
        id media = manager && [manager respondsToSelector:mediaSel]
            ? ((id (*)(id, SEL, id, id, id, id))objc_msgSend)(manager, mediaSel, data, @"public.jpeg",
                [NSString stringWithFormat:@"collage-%lu.jpg", (unsigned long)i], nil) : nil;
        if (media && [composition respondsToSelector:NSSelectorFromString(@"compositionByAppendingMediaObject:")]) {
            composition = RCSend1(composition, NSSelectorFromString(@"compositionByAppendingMediaObject:"), media);
        }
    }
    if (composition) {
        RCSendV1(entry, NSSelectorFromString(@"setComposition:"), composition);
        RCLog(@"collage composition set");
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.6 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            if ([_chatController respondsToSelector:NSSelectorFromString(@"messageEntryViewSendButtonHit:")]) {
                RCSendV1(_chatController, NSSelectorFromString(@"messageEntryViewSendButtonHit:"), entry);
                RCLog(@"collage send button hit");
            }
        });
    }
}

- (void)runScenario {
    NSArray<NSString *> *args = NSProcessInfo.processInfo.arguments;
    if ([args containsObject:@"-seedIncoming"]) [self seedIncomingText:@"Hello from John"];
    if ([args containsObject:@"-seedBulk"]) [self seedBulk:24];
    if ([args containsObject:@"-showTimestamps"]) [self showTimestamps];
    if ([args containsObject:@"-showInlineReply"]) [self showInlineReply];
    if ([args containsObject:@"-showEditor"]) [self showEditor];
    if ([args containsObject:@"-unsend"]) [self unsendLastMessage];
    if ([args containsObject:@"-showReadReceipt"]) [self showReadReceipt];
    if ([args containsObject:@"-showSendMenu"]) [self showSendMenu];
    if ([args containsObject:@"-showPhotoPicker"]) [self showPhotoPicker];
    if ([args containsObject:@"-typing"]) [self setTyping:YES];
    if ([args containsObject:@"-seedCollage"]) [self seedCollage:3];
    NSArray<NSString *> *dumpArgs = args;
    if ([dumpArgs containsObject:@"-autoDump"]) {
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(2.0 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            [self dumpHierarchy:@"scenario"];
        });
    }
}

- (void)dumpHierarchy:(NSString *)label {
    NSMutableString *out = [NSMutableString stringWithFormat:@"==== RC_HIERARCHY %@ ====\n", label];
    for (UIScene *scene in UIApplication.sharedApplication.connectedScenes) {
        if (![scene isKindOfClass:[UIWindowScene class]]) continue;
        for (UIWindow *window in ((UIWindowScene *)scene).windows) {
            [out appendFormat:@"WINDOW %@ frame=%@ hidden=%d\n", NSStringFromClass([window class]), NSStringFromCGRect(window.frame), window.hidden];
            id desc = [window respondsToSelector:NSSelectorFromString(@"recursiveDescription")]
                ? [window performSelector:NSSelectorFromString(@"recursiveDescription")] : nil;
            [out appendFormat:@"%@\n", desc ?: @"(no recursiveDescription)"];
            [self appendVC:(UIViewController *)window.rootViewController depth:0 to:out];
        }
    }
    NSString *dir = [NSSearchPathForDirectoriesInDomains(NSDocumentDirectory, NSUserDomainMask, YES) firstObject];
    NSString *path = [dir stringByAppendingPathComponent:[NSString stringWithFormat:@"hierarchy-%@.txt", label]];
    [out writeToFile:path atomically:YES encoding:NSUTF8StringEncoding error:nil];
    NSLog(@"RC_DIAG hierarchy path=%@ bytes=%lu", path, (unsigned long)out.length);
}

- (void)appendVC:(UIViewController *)controller depth:(NSInteger)depth to:(NSMutableString *)out {
    if (!controller) return;
    NSMutableString *indent = [NSMutableString string];
    for (NSInteger i = 0; i < depth; i++) [indent appendString:@"  "];
    [out appendFormat:@"%@VC %@ view=%@ frame=%@\n", indent, NSStringFromClass([controller class]),
                      NSStringFromClass([controller.view class]), NSStringFromCGRect(controller.view.frame)];
    for (UIViewController *child in controller.childViewControllers) [self appendVC:child depth:depth + 1 to:out];
    [self appendVC:controller.presentedViewController depth:depth + 1 to:out];
}

@end

static void RCProbeSceneWillConnect(id self, SEL _cmd, UIScene *scene, UISceneSession *session, UISceneConnectionOptions *options) {
    Class superclass = class_getSuperclass(object_getClass(self));
    Method m = superclass ? class_getInstanceMethod(superclass, _cmd) : NULL;
    if (m) {
        struct objc_super info = { self, superclass };
        ((void (*)(struct objc_super *, SEL, UIScene *, UISceneSession *, UISceneConnectionOptions *))objc_msgSendSuper)(
            &info, _cmd, scene, session, options);
    }
    [[RCChatSimulation shared] handleScene:scene delegate:self];
}

static void RCProbeSceneDidBecomeActive(id self, SEL _cmd, UIScene *scene) {
    Class superclass = class_getSuperclass(object_getClass(self));
    Method m = superclass ? class_getInstanceMethod(superclass, _cmd) : NULL;
    if (m) {
        struct objc_super info = { self, superclass };
        ((void (*)(struct objc_super *, SEL, UIScene *))objc_msgSendSuper)(&info, _cmd, scene);
    }
    RCLog(@"scene active");
}

void RCInstallProbeSceneClass(void) {
    Class base = NSClassFromString(@"CKMessagesSceneDelegate");
    if (!base) { RCLog(@"RCProbeScene: base missing"); return; }
    Class probe = objc_allocateClassPair(base, "RCProbeScene", 0);
    if (!probe) { RCLog(@"RCProbeScene: allocation failed"); return; }
    SEL connect = NSSelectorFromString(@"scene:willConnectToSession:options:");
    SEL active = NSSelectorFromString(@"sceneDidBecomeActive:");
    Method em = class_getInstanceMethod(base, connect);
    Method am = class_getInstanceMethod(base, active);
    if (em) class_addMethod(probe, connect, (IMP)RCProbeSceneWillConnect, method_getTypeEncoding(em));
    if (am) class_addMethod(probe, active, (IMP)RCProbeSceneDidBecomeActive, method_getTypeEncoding(am));
    objc_registerClassPair(probe);
    RCLog(@"RCProbeScene registered base=%@", NSStringFromClass(base));
}
