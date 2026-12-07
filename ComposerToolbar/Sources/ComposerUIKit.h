#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

@interface UIKeyboardLayoutGuide (ComposerKeyboard)
@property (nonatomic) BOOL ignoresSafeArea;
@property (nonatomic) CGFloat keyboardDismissPadding;
- (void)followUndockedKeyboardOfTypes:(NSUInteger)types;
@end

@interface UIScrollView (ComposerKeyboard)
@property (nonatomic) BOOL updateInsetBottomDuringKeyboardDismiss;
@end

@interface UIFont (TranscriptDynamics)
- (CGFloat)_scaledValueForValue:(CGFloat)value;
@end

@interface UICollectionViewLayout (TranscriptDynamics)
- (UICollectionViewLayoutInvalidationContext *)_invalidationContextForRefreshingVisibleElementAttributes;
@end

@interface EMKTextView : UITextView
- (instancetype)initUsingTextLayoutManagerWithFrame:(CGRect)frame;
- (void)setAttributedPlaceholder:(NSAttributedString *)placeholder;
- (UILabel *)_placeholderLabel;
@end

@interface CKMessageEntryTextView : EMKTextView
@property (nonatomic) CGFloat placeHolderWidth;
@property (nonatomic) BOOL supportsBigEmojiTextStyles;
- (void)setPlaceholderText:(NSString *)text;
@end

@interface CKMessageEntryRichTextView : CKMessageEntryTextView
+ (instancetype)messageBodyEntryTextView;
@end

UIView * _Nullable CKMakeTextPortal(UIView *sourceView, CGRect frame);
UIView * _Nullable CKMakeFileAttachmentView(NSString *name, NSString *type, NSUInteger size);
void CKSetContinuousCornerRadius(UIView *view, CGFloat radius);
void CKSetSendPlaceholderBlur(CALayer *layer, BOOL enabled);
void CKConfigureEntryMicButton(UIButton *button);
UIView * _Nullable CKAddSendMenuKeyboardSnapshot(UIWindow *window);
void CKRemoveSendMenuKeyboardSnapshot(UIView *snapshot);
void CKConfigureClearPluginBackdrop(CALayer *layer);
void CKSetBalloonOutlineFilter(CALayer *layer, UIUserInterfaceStyle style);
UIColor *CKEntryFieldBorderColor(void);
UIFont *CKDefaultSendSymbolFont(void);
void CKApplySendMenuPopoverChrome(UIPopoverPresentationController *popover);
UIImage * _Nullable CKPluginIcon(NSString *identifier, CGFloat scale, UIUserInterfaceStyle style);
BOOL CKComposerKitImageIsLoaded(void);
NSString *CKHierarchy(UIView *view);

NS_ASSUME_NONNULL_END
