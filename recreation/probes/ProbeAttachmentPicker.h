//
//  ProbeAttachmentPicker.h
//  MessagesRecreation
//
//  Recovered attachment path: Photos/Camera plugin selections are presented
//  through public PHPickerViewController / UIImagePickerController instances and
//  the chosen payload is appended to the ChatKit CKComposition via
//  CKMediaObjectManager and -compositionByAppendingMediaObject:.
//

#import <UIKit/UIKit.h>
#import <PhotosUI/PhotosUI.h>

NS_ASSUME_NONNULL_BEGIN

@interface ProbeAttachmentPicker : NSObject
    <PHPickerViewControllerDelegate, UIImagePickerControllerDelegate, UINavigationControllerDelegate>
+ (instancetype)shared;
@end

/// Presents the public Photos picker from the active ChatKit controller.
FOUNDATION_EXPORT void REPresentPhotosFromController(UIViewController * _Nullable controller);

/// Presents the public camera picker when the source type is available.
FOUNDATION_EXPORT void REPresentCameraFromController(UIViewController * _Nullable controller);

/// Recovered plus-button action sheet (Camera / Photos / Audio).
FOUNDATION_EXPORT void REPresentAttachmentSheetFromController(UIViewController * _Nullable controller);

NS_ASSUME_NONNULL_END
