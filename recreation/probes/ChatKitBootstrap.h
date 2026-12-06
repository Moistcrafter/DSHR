//
//  ChatKitBootstrap.h
//  MessagesRecreation
//
//  Single shared bootstrap for the recovered ChatKit conversation harness.
//  All ChatKit access goes through dlopen + NSClassFromString; ChatKit is never
//  linked directly. Declarations are kept in this one header so the private-API
//  surface is shared by the harness, attachments, diagnostics, and main().
//
//  RECOVERED PRIVATE API. Every selector in the category below was recovered
//  from research/messages/device-chat.m (itself checked against the iOS 27.3
//  runtime / ChatKit build 1491.300.74).
//

#import <UIKit/UIKit.h>
#import <Foundation/Foundation.h>
#import <Contacts/Contacts.h>
#import <dlfcn.h>
#import <objc/message.h>
#import <objc/runtime.h>

NS_ASSUME_NONNULL_BEGIN

/// Stable prefix used by every diagnostic log line. Required by the task.
FOUNDATION_EXPORT NSString *const REDiagPrefix;

#pragma mark - ChatKit loading / runtime helpers

/// dlopen()s ChatKit and its IM dependencies. Returns the ChatKit handle or NULL.
/// Never crashes and never links ChatKit directly.
FOUNDATION_EXPORT void * _Nullable REChatKitLoad(void);

/// NSClassFromString wrapper that logs a single RECREATION_DIAG miss per name.
FOUNDATION_EXPORT Class _Nullable REChatKitClass(NSString *name);

FOUNDATION_EXPORT BOOL REClassHasInstanceMethod(Class _Nullable cls, SEL sel);
FOUNDATION_EXPORT BOOL REClassHasClassMethod(Class _Nullable cls, SEL sel);

/// Class-method invocation without a typed interface (for recovered class
/// methods such as +[CKIMDaemonController beginSimulatingDaemon]).
FOUNDATION_EXPORT id _Nullable REClassSend0(Class cls, SEL sel);
FOUNDATION_EXPORT id _Nullable REClassSend1(Class cls, SEL sel, id _Nullable arg);

FOUNDATION_EXPORT IMP _Nullable REClassMethodImplementation(Class _Nullable cls, SEL sel);

/// Replaces an existing instance method. Returns NO (and does nothing) when the
/// class or selector is absent. Optionally hands back the original IMP.
FOUNDATION_EXPORT BOOL REPatchInstanceMethod(Class _Nullable cls, SEL sel,
                                             IMP replacement,
                                             IMP _Nullable * _Nullable originalOut);

/// Allocates a runtime subclass. Returns Nil and logs when allocation fails.
FOUNDATION_EXPORT Class _Nullable REAllocateRuntimeSubclass(NSString *name, Class superclass);

#pragma mark - Diagnostics

FOUNDATION_EXPORT void REDiagLog(NSString *format, ...) NS_FORMAT_FUNCTION(1, 2);
FOUNDATION_EXPORT void REDiagLogSection(NSString *section, NSString * _Nullable text);

FOUNDATION_EXPORT NSString *REClassChainDescription(Class _Nullable cls);
FOUNDATION_EXPORT NSUInteger RECountInstanceMethods(Class _Nullable cls);
FOUNDATION_EXPORT NSUInteger RECountClassMethods(Class _Nullable cls);

FOUNDATION_EXPORT NSString *REWindowRecursiveDescription(UIWindow *window);
FOUNDATION_EXPORT NSString *REViewControllerTreeDescription(UIViewController * _Nullable root);

/// -dumpRuntime implementation.
FOUNDATION_EXPORT void REDumpRuntimeInfo(NSString *chatKitPath);
/// -dumpClasses implementation: log matching runtime classes and their methods.
FOUNDATION_EXPORT void REDumpClassesMatching(NSString *needle);
/// -probeTypingModel implementation: classify the IMMessage type values.
FOUNDATION_EXPORT void REProbeTypingMessageTypes(void);
/// -dumpHierarchy implementation.
FOUNDATION_EXPORT void REDumpHierarchy(NSString *reason);

NS_ASSUME_NONNULL_END

#pragma mark - Recovered private selectors

/// RECOVERED PRIVATE API. Declared once here; used by the harness, attachment
/// picker, and diagnostics. Every call site is respondsToSelector:-guarded.
@interface NSObject (ChatKitPrivateAPI)

+ (void)beginSimulatingDaemon;
+ (id)serviceWithInternalName:(NSString *)name;
+ (id)sharedRegistry;
+ (id)sharedInstance;
+ (void)setChatItemRulesClass:(Class)rules;

- (void)_setSimulatedChats:(NSArray *)chats;
- (instancetype)initWithIncomingIDs:(NSArray *)ids
                        outgoingID:(NSString *)outgoing
                   messageIDOffset:(NSUInteger)offset
                           service:(id)service;
- (instancetype)initWithChat:(id)chat;
- (id)messagesController;
- (void)showConversation:(id)conversation animate:(BOOL)animated;
- (NSArray *)incomingHandles;
- (BOOL)_handleIncomingItem:(id)item;
- (id)_imMessageItem;
- (void)setHasHadSuccessfulQuery:(BOOL)hasQuery;
- (id)chatController;
- (id)transcriptCollectionViewController;
- (id)chat;
- (id)entryView;
- (id)glassSendButton;
- (BOOL)isSendButtonEnabled;
- (BOOL)messageEntryViewShouldBeDisabled:(id)entryView;
- (BOOL)_conversationCanSendComposition:(id)comp error:(NSError **)err;
- (id)presentedViewController;
- (id)contentView;
- (id)textView;
- (BOOL)isEnabled;
- (BOOL)isEditable;
- (BOOL)shouldPresentBlockingDowntimeViewController;
- (BOOL)isConversationBlockedByCommunicationLimits;
- (BOOL)shouldUseThrowAnimationForComposition:(id)comp;
- (id)sendMenuDelegate;
- (id)repliesCapability;
- (NSArray *)visiblePlugins;
- (NSArray *)visibleDrawerPlugins;
- (NSArray *)allPlugins;
- (BOOL)isPluginVisible:(id)plugin;
- (BOOL)isBalloonPluginVisible:(id)plugin;
- (BOOL)isPluginHiddenFromSendMenuAndStickers:(id)plugin;
- (BOOL)isCameraAllowed;
- (id)pluginForExtensionIdentifier:(NSString *)ident;

- (instancetype)initWithText:(NSAttributedString *)text subject:(NSAttributedString *)subject;
- (id)composition;
- (void)setComposition:(id)comp;
- (id)compositionByAppendingMediaObject:(id)mediaObject;
- (id)mediaObjectWithData:(NSData *)data
                 UTIType:(NSString *)uti
                filename:(NSString *)filename
      transcoderUserInfo:(id)info;
- (void)audioButtonTappedInEntryView:(id)sender;
- (void)messageEntryViewPlusButtonHit:(id)sender;
- (void)messageEntryViewSendButtonHit:(id)entryView;

- (instancetype)initWithIdentifier:(NSString *)ident browserDisplayName:(NSString *)name;
- (instancetype)initWithIdentifier:(NSString *)ident
                 browserDisplayName:(NSString *)name
                  browserImageName:(NSString *)img
                      browserClass:(Class)cls
               presentationContext:(NSUInteger)ctx;
- (NSString *)identifier;
- (void)insertPlugin:(id)plugin;
- (void)setPluginEnabled:(BOOL)enabled identifier:(NSString *)ident;
- (id)balloonPluginForBundleID:(NSString *)bundleID;

- (void)setCompletedInitialChatMessagesLoad:(BOOL)complete;
- (void)setLoadedMessageCount:(NSUInteger)count loadImmediately:(BOOL)load;
- (NSUInteger)numberOfMessagesToKeepLoaded;
- (void)setNumberOfMessagesToKeepLoaded:(NSUInteger)count;
- (void)setPreferredDisplayMode:(UISplitViewControllerDisplayMode)mode;

- (NSString *)guid;
- (NSAttributedString *)text;
- (NSString *)associatedMessageGUID;
- (id)_messageWithGUID:(NSString *)guid;
- (id)_copyPreservingDeliveryFlags;
- (unsigned long long)flags;
- (void)setFlags:(unsigned long long)flags;
- (void)setTimeRead:(NSDate *)date;
- (NSDate *)timeRead;
- (id)messageItem;
- (long long)messageID;
- (void)setMessageID:(long long)mid;
- (void)_setMessageID:(long long)mid;
- (void)sendMessage:(id)msg;
- (id)messageWithComposition:(id)comp;
- (void)sendMessage:(id)msg newComposition:(BOOL)isNew;
- (NSArray *)chatItems;

- (instancetype)initWithSender:(id)sender
                          time:(NSDate *)time
                          text:(NSAttributedString *)text
             fileTransferGUIDs:(NSArray *)transfers
                         flags:(NSUInteger)flags
                         error:(id)error
                          guid:(NSString *)guid
                       subject:(id)subject;

- (instancetype)initWithSender:(id)sender
                         time:(NSDate *)time
                         guid:(NSString *)guid
                         type:(long)type;
- (BOOL)isTypingMessage;
- (BOOL)isCancelTypingMessage;
- (BOOL)isGroupTypingMessage;
- (BOOL)isTypingOrCancelTypingMessage;
- (BOOL)isIncomingTypingOrCancelTypingMessage;
- (id)_imMessageItem;
- (void)setLocalUserIsComposing:(BOOL)composing
              withPluginBundleID:(NSString *)bundleID
             typingIndicatorData:(id)data;
- (void)showMediaPicker:(id)picker animated:(BOOL)animated;
- (void)setImagePickerController:(id)picker;
- (void)showPhotosBrowser;
- (void)showPhotosBrowserCollapsingEntryField:(BOOL)collapse;

// RECOVERED PRIVATE API: send-menu ("balloon") presentation stack, iOS 27.3.
- (id)inputController;
- (instancetype)initWithChatInputController:(id)inputController
                      initialTraitCollection:(UITraitCollection *)traits;
- (instancetype)initWithPresentationContext:(id)context;
- (void)setSendMenuViewControllerDelegate:(id)delegate;
- (instancetype)initWithOverlayPresentationContext:(id)context
                          presentingViewController:(UIViewController *)presenting
                            sendMenuViewController:(UIViewController *)sendMenu
                                          delegate:(id)delegate;
- (void)beginPresentationWithCompletion:(void (^ _Nullable)(BOOL success))completion;

/// UIView private diagnostic used by -dumpHierarchy.
- (NSString *)recursiveDescription;

@end
