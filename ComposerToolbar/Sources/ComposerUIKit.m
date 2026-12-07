#import "ComposerUIKit.h"
#import <dlfcn.h>
#import <objc/message.h>

@interface UIView (ComposerUIKitMaterial)
- (void)_setContinuousCornerRadius:(CGFloat)radius;
- (NSString *)recursiveDescription;
@end

@interface UIFont (ComposerUIKitDefault)
+ (UIFont *)defaultFontForTextStyle:(UIFontTextStyle)style;
@end

@interface UIFontDescriptor (ComposerShortFont)
+ (instancetype)preferredFontDescriptorWithTextStyle:(UIFontTextStyle)style
                               addingSymbolicTraits:(UIFontDescriptorSymbolicTraits)traits
                                            options:(NSUInteger)options;
@end

@interface NSObject (ComposerLayerSPI)
+ (instancetype)filterWithType:(NSString *)type;
- (instancetype)initWithType:(NSString *)type;
- (void)setScale:(CGFloat)scale;
@end

@interface NSObject (ComposerFilePreviewSPI)
- (void)setSpecialization:(id)value;
- (void)setName:(NSString *)name;
- (void)setType:(NSString *)type;
- (void)setMetadata:(id)metadata;
- (void)setContentInset:(UIEdgeInsets)insets;
- (void)_setDisableAnimations:(BOOL)value;
- (void)_setUsesDeferredLayout:(BOOL)value;
- (void)_setApplyCornerRadius:(BOOL)value;
- (void)_setDisableTapGesture:(BOOL)value;
- (void)_setAllowsTapToLoad:(BOOL)value;
- (void)_setOverrideBackgroundColor:(UIColor *)color;
- (void)_setBytesLoaded:(NSUInteger)bytes;
@end

UIView *CKMakeFileAttachmentView(NSString *name, NSString *type, NSUInteger size) {
    dlopen("/System/Library/Frameworks/LinkPresentation.framework/LinkPresentation", RTLD_LAZY | RTLD_LOCAL);
    id metadata = [NSClassFromString(@"LPLinkMetadata") new];
    id shared = [NSClassFromString(@"LPSharedObjectMetadata") new];
    id file = [NSClassFromString(@"LPFileMetadata") new];
    UIView *link = [NSClassFromString(@"LPLinkView") new];
    if (!metadata || !shared || !file || !link) return nil;
    [file setName:name];
    [file setType:type];
    ((void (*)(id, SEL, NSUInteger))objc_msgSend)(file, @selector(setSize:), size);
    [shared setSpecialization:file];
    [metadata setSpecialization:shared];
    [(id)link _setDisableAnimations:YES];
    [(id)link _setUsesDeferredLayout:NO];
    [(id)link _setApplyCornerRadius:NO];
    [(id)link _setDisableTapGesture:YES];
    [(id)link _setAllowsTapToLoad:NO];
    [(id)link _setOverrideBackgroundColor:UIColor.clearColor];
    [(id)link setContentInset:UIEdgeInsetsMake(0, 0, 6.276125, 0)];
    [(id)link setMetadata:metadata];
    [(id)link _setBytesLoaded:size];
    link.backgroundColor = [UIColor colorWithDynamicProvider:^UIColor *(UITraitCollection *traits) {
        UIColor *background = [UIColor.systemBackgroundColor resolvedColorWithTraitCollection:traits];
        UIColor *fill = [UIColor.secondarySystemFillColor resolvedColorWithTraitCollection:traits];
        CGFloat br = 0, bg = 0, bb = 0, ba = 0, fr = 0, fg = 0, fb = 0, fa = 0;
        [background getRed:&br green:&bg blue:&bb alpha:&ba];
        [fill getRed:&fr green:&fg blue:&fb alpha:&fa];
        return [UIColor colorWithRed:(1 - fa) * br * ba + fr * fa
                              green:(1 - fa) * bg * ba + fg * fa
                               blue:(1 - fa) * bb * ba + fb * fa
                              alpha:fa + ba * (1 - fa)];
    }];
    link.userInteractionEnabled = NO;
    [link _setContinuousCornerRadius:18.5];
    link.clipsToBounds = YES;
    return link;
}

@interface CALayer (ComposerPlaceholderBlending)
- (void)setAllowsGroupBlending:(BOOL)allowed;
@end

@interface NSObject (ComposerAccessibilityPlaceholder)
+ (instancetype)axAttributedStringWithString:(NSString *)string;
- (void)setAttribute:(id)value forKey:(NSString *)key;
@end

@interface UITextView (ComposerAccessibilityPlaceholder)
- (id)accessibilityPlaceholderValue;
@end

@implementation CKMessageEntryTextView {
    NSString *_placeholderText;
}

- (id)accessibilityPlaceholderValue {
    Class attributedString = NSClassFromString(@"AXAttributedString");
    if (!attributedString || !_placeholderText) {
        return [super accessibilityPlaceholderValue];
    }
    id value = [attributedString axAttributedStringWithString:_placeholderText];
    [value setAttribute:@YES forKey:@"UIAccessibilityTokenPlaceholder"];
    return value;
}

- (UIAccessibilityTraits)accessibilityTraits {
    // ChatKitFramework clears AXRuntime's kAXTextAreaTrait for the composer.
    const UIAccessibilityTraits textAreaTrait = 1ULL << 47;
    return [super accessibilityTraits] & ~textAreaTrait;
}

- (instancetype)initUsingTextLayoutManagerWithFrame:(CGRect)frame {
    self = [super initUsingTextLayoutManagerWithFrame:frame];
    if (self) {
        [self.layer setAllowsGroupBlending:NO];
        [self updatePlaceholderBlendingTreatment];
        [self registerForTraitChanges:@[UITraitUserInterfaceStyle.class]
                          withHandler:^(id<UITraitEnvironment> view, UITraitCollection *previous) {
            [(CKMessageEntryTextView *)view updatePlaceholderBlendingTreatment];
        }];
    }
    return self;
}

- (void)updatePlaceholderBlendingTreatment {
    UILabel *label = [self _placeholderLabel];
    NSString *filterType = self.traitCollection.userInterfaceStyle == UIUserInterfaceStyleDark ? @"plusL" : @"plusD";
    label.layer.compositingFilter = [NSClassFromString(@"CAFilter") filterWithType:filterType];
    [label.traitOverrides setNSIntegerValue:1
                                   forTrait:(UINSIntegerTrait)NSClassFromString(@"UITraitUserInterfaceRenderingMode")];
}

- (CGSize)sizeThatFits:(CGSize)size {
    CGSize measured = [super sizeThatFits:size];
    CGFloat scale = self.traitCollection.displayScale ?: 1;
    return CGSizeMake(ceil(measured.width * scale) / scale, ceil(measured.height * scale) / scale);
}

- (void)setFont:(UIFont *)font {
    [super setFont:font];
    if (font && _placeholderText) {
        [self setPlaceholderText:_placeholderText];
    }
}

- (void)setPlaceholderText:(NSString *)text {
    _placeholderText = [text copy];
    UIFont *font = self.font ?: [UIFont preferredFontForTextStyle:UIFontTextStyleBody];
    NSAttributedString *placeholder = [[NSAttributedString alloc] initWithString:text
        attributes:@{NSFontAttributeName: font, NSForegroundColorAttributeName: UIColor.tertiaryLabelColor}];
    [self setAttributedPlaceholder:placeholder];
    [self updatePlaceholderBlendingTreatment];
    [self setNeedsLayout];
}

- (void)layoutSubviews {
    [super layoutSubviews];
    UILabel *label = [self _placeholderLabel];
    if (UIContentSizeCategoryIsAccessibilityCategory(self.traitCollection.preferredContentSizeCategory)) {
        label.adjustsFontSizeToFitWidth = YES;
        label.baselineAdjustment = UIBaselineAdjustmentAlignCenters;
        label.minimumScaleFactor = 0.01;
    }

}

@end

@implementation CKMessageEntryRichTextView
+ (instancetype)messageBodyEntryTextView {
    CKMessageEntryRichTextView *view = [[self alloc] initUsingTextLayoutManagerWithFrame:CGRectZero];
    UIFontDescriptor *descriptor = [UIFontDescriptor preferredFontDescriptorWithTextStyle:UIFontTextStyleBody
                                                                     addingSymbolicTraits:0x8000 options:0];
    view.font = [UIFont fontWithDescriptor:descriptor size:0];
    view.adjustsFontForContentSizeCategory = YES;
    [view setPlaceholderText:@"iMessage"];
    [view setSupportsBigEmojiTextStyles:YES];
    view.backgroundColor = UIColor.clearColor;
    view.textColor = UIColor.labelColor;
    view.opaque = NO;
    view.scrollEnabled = NO;
    view.showsHorizontalScrollIndicator = YES;
    view.clipsToBounds = NO;
    view.contentInsetAdjustmentBehavior = UIScrollViewContentInsetAdjustmentNever;
    view.textContainerInset = UIEdgeInsetsMake(10, 0, 10, 0);
    view.textContainer.widthTracksTextView = YES;
    view.textContainer.heightTracksTextView = YES;
    view.accessibilityIdentifier = @"messageBodyField";
    view.accessibilityLabel = @"Message";
    return view;
}
@end

UIView *CKMakeTextPortal(UIView *sourceView, CGRect frame) {
    Class portalClass = NSClassFromString(@"_UIPortalView");
    UIView *portal = [[portalClass alloc] initWithFrame:frame];
    if (![portal respondsToSelector:NSSelectorFromString(@"setSourceView:")] ||
        ![portal respondsToSelector:NSSelectorFromString(@"setMatchesPosition:")] ||
        ![portal respondsToSelector:NSSelectorFromString(@"setMatchesTransform:")] ||
        ![portal respondsToSelector:NSSelectorFromString(@"setMatchesAlpha:")] ||
        ![portal respondsToSelector:NSSelectorFromString(@"setHidesSourceView:")]) {
        return nil;
    }
    [portal setValue:@NO forKey:@"matchesPosition"];
    [portal setValue:@NO forKey:@"matchesTransform"];
    [portal setValue:@NO forKey:@"matchesAlpha"];
    [portal setValue:sourceView forKey:@"sourceView"];
    [portal setValue:@YES forKey:@"hidesSourceView"];
    portal.userInteractionEnabled = NO;
    portal.accessibilityElementsHidden = YES;
    return portal;
}

void CKSetContinuousCornerRadius(UIView *view, CGFloat radius) {
    [view _setContinuousCornerRadius:radius];
}

void CKSetSendPlaceholderBlur(CALayer *layer, BOOL enabled) {
    NSMutableArray *filters = [NSMutableArray arrayWithArray:layer.filters ?: @[]];
    for (id filter in [filters copy]) {
        if ([[filter valueForKey:@"name"] isEqual:@"ckSendPlaceholderBlur"]) {
            [filters removeObjectIdenticalTo:filter];
        }
    }
    if (enabled) {
        id blur = [[NSClassFromString(@"CAFilter") alloc] initWithType:@"gaussianBlur"];
        if (!blur) return;
        [blur setValue:@"ckSendPlaceholderBlur" forKey:@"name"];
        [blur setValue:@0 forKey:@"inputRadius"];
        [filters addObject:blur];
    }
    layer.filters = filters.count ? filters : nil;
}

typedef struct { float values[20]; } CAColorMatrix;

@interface NSValue (ComposerColorMatrix)
+ (instancetype)valueWithCAColorMatrix:(CAColorMatrix)matrix;
@end

void CKConfigureClearPluginBackdrop(CALayer *layer) {
    Class filterClass = NSClassFromString(@"CAFilter");
    id blur = [[filterClass alloc] initWithType:@"gaussianBlur"];
    [blur setValue:@(UIAccessibilityIsReduceTransparencyEnabled() ? 40.0 : 12.0) forKey:@"inputRadius"];
    [blur setValue:@YES forKey:@"inputNormalizeEdges"];
    [blur setValue:@"low" forKey:@"inputQuality"];

    id curve = [[filterClass alloc] initWithType:@"luminanceCurveMap"];
    [curve setValue:@[@0.0, @((double)0.33f), @((double)0.67f), @1.0] forKey:@"inputValues"];
    [curve setValue:@0.0 forKey:@"inputAmount"];

    // Opaque RGB (100, 100, 101) takes the full tint-matrix branch at 0x218dd5250.
    const CAColorMatrix matrix = {{
        0x1.5c52ep-4f, 0x1.24f228p-2f, 0x1.d92b8p-6f, 0, 0x1.c6fa24p-3f,
        0x1.5c52e6p-4f, 0x1.24f228p-2f, 0x1.d92b8p-6f, 0, 0x1.c6fa2cp-3f,
        0x1.5c52e6p-4f, 0x1.24f228p-2f, 0x1.d92b8p-6f, 0, 0x1.cf022cp-3f,
        0, 0, 0, 1, 0
    }};
    id tint = [[filterClass alloc] initWithType:@"colorMatrix"];
    [tint setValue:[NSValue valueWithCAColorMatrix:matrix] forKey:@"inputColorMatrix"];
    layer.filters = @[blur, curve, tint];
    [layer setScale:0.25];
}

void CKSetBalloonOutlineFilter(CALayer *layer, UIUserInterfaceStyle style) {
    const CAColorMatrix dark = {{
        1, 0, 0, 0, 1,
        0, 1, 0, 0, 1,
        0, 0, 1, 0, 1,
        -1.0f/3, -1.0f/3, -1.0f/3, 0.375f, 0
    }};
    const CAColorMatrix light = {{
        1, 0, 0, 0, -1,
        0, 1, 0, 0, -1,
        0, 0, 1, 0, -1,
        1.0f/3, 1.0f/3, 1.0f/3, -0.8f, 0
    }};
    id filter = [NSClassFromString(@"CAFilter") filterWithType:@"vibrantColorMatrix"];
    CAColorMatrix matrix = style == UIUserInterfaceStyleLight ? light : dark;
    [filter setValue:[NSValue valueWithCAColorMatrix:matrix] forKey:@"inputColorMatrix"];
    layer.filters = @[filter];
}

UIColor *CKEntryFieldBorderColor(void) {
    UIColor *light = [UIColor colorWithRed:29.0/255 green:30.0/255 blue:31.0/255 alpha:0.14];
    UIColor *dark = [UIColor colorWithRed:240.0/255 green:248.0/255 blue:1 alpha:0.14];
    return [UIColor colorWithDynamicProvider:^UIColor *(UITraitCollection *traits) {
        return traits.userInterfaceStyle == UIUserInterfaceStyleDark ? dark : light;
    }];
}

UIFont *CKDefaultSendSymbolFont(void) {
    return [UIFont defaultFontForTextStyle:UIFontTextStyleBody];
}

NSString *CKHierarchy(UIView *view) {
    return [view recursiveDescription];
}

@interface NSObject (ComposerPopoverGlass)
- (instancetype)initWithVariant:(NSInteger)variant;
- (void)setSubvariant:(NSString *)subvariant;
- (void)setFlexible:(BOOL)flexible;
@end

@interface UIGlassEffect (ComposerPopoverGlass)
+ (instancetype)effectWithGlass:(id)glass;
@end

@interface UIPopoverPresentationController (ComposerPopoverGlass)
- (void)_setShouldHideArrow:(BOOL)hidden;
- (void)_setIgnoresKeyboardNotifications:(BOOL)ignores;
- (void)setBackgroundEffect:(UIVisualEffect *)effect;
@end

@interface UIView (ComposerSendMenuKeyboard)
+ (UIView *)activeKeyboard;
+ (BOOL)usesInputSystemUI;
+ (void)setKeyboardAlpha:(CGFloat)alpha;
@end

UIView *CKAddSendMenuKeyboardSnapshot(UIWindow *window) {
    Class keyboard = NSClassFromString(@"UIKeyboard");
    if (![keyboard respondsToSelector:@selector(activeKeyboard)] ||
        ![keyboard respondsToSelector:@selector(usesInputSystemUI)] ||
        ![keyboard respondsToSelector:@selector(setKeyboardAlpha:)] ||
        [keyboard usesInputSystemUI]) return nil;

    UIView *target = [keyboard activeKeyboard].superview.superview;
    if (!target.window || CGRectIsEmpty(target.bounds)) return nil;
    // Capture the keyboard host in-process, then bottom-align it in the menu's window.
    UIView *snapshot = [target snapshotViewAfterScreenUpdates:NO];
    if (!snapshot) return nil;
    snapshot.userInteractionEnabled = NO;
    snapshot.frame = CGRectOffset(snapshot.bounds, 0, CGRectGetHeight(window.bounds) - CGRectGetHeight(snapshot.bounds));
    [keyboard setKeyboardAlpha:0];
    [window addSubview:snapshot];
    return snapshot;
}

void CKRemoveSendMenuKeyboardSnapshot(UIView *snapshot) {
    [NSClassFromString(@"UIKeyboard") setKeyboardAlpha:1];
    [snapshot removeFromSuperview];
}

void CKApplySendMenuPopoverChrome(UIPopoverPresentationController *popover) {
    [popover _setShouldHideArrow:YES];
    // CKChatSceneDelegate and CKMessagesController return YES for this setting.
    [popover _setIgnoresKeyboardNotifications:YES];
    if ([popover respondsToSelector:@selector(setBackgroundEffect:)]) {
        id glass = [[NSClassFromString(@"_UIViewGlass") alloc] initWithVariant:0];
        [glass setSubvariant:@"messagesTapback"];
        [glass setFlexible:YES];
        [popover setBackgroundEffect:[UIGlassEffect effectWithGlass:glass]];
    }
}

#import <mach-o/dyld.h>

@interface NSObject (ComposerPluginIcon)
+ (id)pluginKitProxyForIdentifier:(NSString *)identifier;
- (NSData *)iconDataForVariant:(NSUInteger)variant withOptions:(NSUInteger)options;
@end

@interface UIImage (ComposerPluginIcon)
+ (NSUInteger)_iconVariantForUIApplicationIconFormat:(NSInteger)format scale:(CGFloat *)scale;
@end

extern void CGImageSetProperty(CGImageRef image, CFStringRef key, CFTypeRef value);

static void CKReleaseIconData(void *context, const void *bytes, size_t size) {
    CFRelease(context);
}

static CGImageRef CKCreateExtensionIcon(NSData *data) CF_RETURNS_RETAINED {
    struct {
        uint32_t version, bitmapSize, layerSize, scale;
        float bounds[4], width, height;
        uint32_t pixelFormat;
        float headroom;
    } header;
    _Static_assert(sizeof(header) == 48, "Version 9 icon header size");
    if (data.length < sizeof(header)) return NULL;
    [data getBytes:&header length:sizeof(header)];
    if (header.version != 9 || header.pixelFormat != 0x00200000 ||
        (uint64_t)header.bitmapSize + header.layerSize > data.length - sizeof(header)) return NULL;

    double pixelWidth = (double)header.width * header.scale;
    double pixelHeight = (double)header.height * header.scale;
    if (!(pixelWidth >= 1 && pixelWidth <= UINT32_MAX && pixelHeight >= 1 && pixelHeight <= UINT32_MAX)) return NULL;
    size_t width = (size_t)pixelWidth;
    size_t height = (size_t)pixelHeight;
    size_t bytesPerRow = width * 4;
    if (height > header.bitmapSize / bytesPerRow) return NULL;

    CFDataRef retainedData = CFBridgingRetain(data);
    const uint8_t *bytes = (const uint8_t *)data.bytes + sizeof(header);
    CGDataProviderRef provider = CGDataProviderCreateWithData((void *)retainedData, bytes, header.bitmapSize, CKReleaseIconData);
    if (!provider) {
        CFRelease(retainedData);
        return NULL;
    }
    CGColorSpaceRef space = CGColorSpaceCreateDeviceRGB();
    CGImageRef image = CGImageCreate(width, height, 8, 32, bytesPerRow, space, (CGBitmapInfo)kCGImageAlphaPremultipliedLast,
                                     provider, NULL, true, kCGRenderingIntentDefault);
    CGColorSpaceRelease(space);
    CGDataProviderRelease(provider);
    if (image) CGImageSetProperty(image, CFSTR("com.apple.iconservices.bitmap"), (__bridge CFDataRef)data);
    return image;
}

UIImage *CKPluginIcon(NSString *identifier, CGFloat scale, UIUserInterfaceStyle style) {
    Class proxyType = NSClassFromString(@"LSPlugInKitProxy");
    id proxy = [proxyType pluginKitProxyForIdentifier:identifier];
    NSUInteger variant = [UIImage _iconVariantForUIApplicationIconFormat:14 scale:&scale];
    NSData *data = [proxy iconDataForVariant:variant withOptions:style == UIUserInterfaceStyleDark ? 0x10000 : 0];
    if (!data) return nil;
    CGImageRef image = CKCreateExtensionIcon(data);
    UIImage *result = image ? [UIImage imageWithCGImage:image] : nil;
    if (image) CGImageRelease(image);
    return result;
}

BOOL CKComposerKitImageIsLoaded(void) {
    for (uint32_t index = 0; index < _dyld_image_count(); index++) {
        const char *name = _dyld_get_image_name(index);
        if (name && (strstr(name, "/ChatKit.framework/ChatKit") || strstr(name, "/BubbleKit.framework/BubbleKit"))) {
            return YES;
        }
    }
    return NO;
}

@interface UIButton (ComposerMicButton)
- (void)setDisabledDimsImage:(BOOL)enabled;
- (void)_setIsMicButton:(BOOL)isMicButton;
@end

void CKConfigureEntryMicButton(UIButton *button) {
    [button setDisabledDimsImage:YES];
    if ([button respondsToSelector:@selector(_setIsMicButton:)]) {
        [button _setIsMicButton:YES];
    }
}
