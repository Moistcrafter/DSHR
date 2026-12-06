//
//  ProbeAttachmentPicker.m
//  MessagesRecreation
//

#import "ProbeAttachmentPicker.h"
#import "ChatKitBootstrap.h"

#import <Photos/Photos.h>
#import <PhotosUI/PhotosUI.h>
#import <UniformTypeIdentifiers/UniformTypeIdentifiers.h>

@implementation ProbeAttachmentPicker

+ (instancetype)shared {
    static ProbeAttachmentPicker *picker;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{ picker = [ProbeAttachmentPicker new]; });
    return picker;
}

/// RECOVERED PRIVATE API: CKMediaObjectManager -mediaObjectWithData:...
/// and CKComposition -compositionByAppendingMediaObject:.
- (void)attachData:(NSData *)data
                uti:(NSString *)uti
           filename:(NSString *)filename
       toController:(UIViewController *)controller {
    if (!data.length || !controller) return;
    dispatch_async(dispatch_get_main_queue(), ^{
        Class managerClass = REChatKitClass(@"CKMediaObjectManager");
        id manager = managerClass ? REClassSend0(managerClass, @selector(sharedInstance)) : nil;
        id mediaObject = [manager respondsToSelector:@selector(mediaObjectWithData:UTIType:filename:transcoderUserInfo:)] ?
            [manager mediaObjectWithData:data UTIType:uti filename:filename transcoderUserInfo:nil] : nil;
        if (!mediaObject) {
            REDiagLog(@"attachment skipped: CKMediaObjectManager returned nil");
            return;
        }
        id entryView = [controller respondsToSelector:@selector(entryView)] ? [controller entryView] : nil;
        if (![entryView respondsToSelector:@selector(composition)] ||
            ![entryView respondsToSelector:@selector(setComposition:)]) {
            REDiagLog(@"attachment skipped: CKMessageEntryView composition accessors unavailable");
            return;
        }
        id composition = [entryView composition];
        if (!composition) {
            Class compositionClass = REChatKitClass(@"CKComposition");
            if (compositionClass &&
                class_getInstanceMethod(compositionClass, @selector(initWithText:subject:))) {
                composition = [[compositionClass alloc]
                    initWithText:[[NSAttributedString alloc] initWithString:@""] subject:nil];
            }
        }
        id newComposition = [composition respondsToSelector:@selector(compositionByAppendingMediaObject:)] ?
            [composition compositionByAppendingMediaObject:mediaObject] : nil;
        if (newComposition) {
            [entryView setComposition:newComposition];
            REDiagLog(@"attachment appended filename=%@ uti=%@", filename, uti);
        } else {
            REDiagLog(@"attachment skipped: compositionByAppendingMediaObject: returned nil");
        }
    });
}

#pragma mark - PHPickerViewControllerDelegate

- (void)picker:(PHPickerViewController *)picker didFinishPicking:(NSArray<PHPickerResult *> *)results {
    UIViewController *controller = picker.presentingViewController;
    [picker dismissViewControllerAnimated:YES completion:nil];
    for (PHPickerResult *result in results) {
        NSItemProvider *provider = result.itemProvider;
        NSString *uti = provider.registeredTypeIdentifiers.firstObject ?: UTTypeImage.identifier;
        NSString *extension = [UTType typeWithIdentifier:uti].preferredFilenameExtension ?: @"dat";
        NSString *filename = [NSString stringWithFormat:@"%@.%@", NSUUID.UUID.UUIDString, extension];
        [provider loadDataRepresentationForTypeIdentifier:uti completionHandler:^(NSData *data, NSError *error) {
            if (data) [self attachData:data uti:uti filename:filename toController:controller];
        }];
    }
}

#pragma mark - UIImagePickerControllerDelegate

- (void)imagePickerController:(UIImagePickerController *)picker
    didFinishPickingMediaWithInfo:(NSDictionary<UIImagePickerControllerInfoKey, id> *)info {
    UIViewController *controller = picker.presentingViewController;
    [picker dismissViewControllerAnimated:YES completion:nil];
    UIImage *image = info[UIImagePickerControllerOriginalImage];
    if (!image) return;
    NSData *data = UIImageJPEGRepresentation(image, 0.9);
    if (data) [self attachData:data uti:UTTypeJPEG.identifier filename:@"camera.jpg" toController:controller];
}

- (void)imagePickerControllerDidCancel:(UIImagePickerController *)picker {
    [picker dismissViewControllerAnimated:YES completion:nil];
}

@end

void REPresentPhotosFromController(UIViewController *controller) {
    if (!controller) {
        REDiagLog(@"photos picker skipped: no active chat controller");
        return;
    }
    if (controller.presentedViewController) {
        [controller dismissViewControllerAnimated:YES completion:^{
            REPresentPhotosFromController(controller);
        }];
        return;
    }
    PHPickerConfiguration *configuration = [[PHPickerConfiguration alloc] init];
    configuration.selectionLimit = 0;
    PHPickerViewController *picker = [[PHPickerViewController alloc] initWithConfiguration:configuration];
    picker.delegate = [ProbeAttachmentPicker shared];
    [controller presentViewController:picker animated:YES completion:nil];
    REDiagLog(@"presented PHPickerViewController");
}

void REPresentCameraFromController(UIViewController *controller) {
    if (!controller) {
        REDiagLog(@"camera picker skipped: no active chat controller");
        return;
    }
    if (![UIImagePickerController isSourceTypeAvailable:UIImagePickerControllerSourceTypeCamera]) {
        REDiagLog(@"camera picker skipped: simulator has no camera source");
        return;
    }
    if (controller.presentedViewController) {
        [controller dismissViewControllerAnimated:YES completion:^{
            REPresentCameraFromController(controller);
        }];
        return;
    }
    UIImagePickerController *camera = [[UIImagePickerController alloc] init];
    camera.sourceType = UIImagePickerControllerSourceTypeCamera;
    camera.delegate = [ProbeAttachmentPicker shared];
    [controller presentViewController:camera animated:YES completion:nil];
    REDiagLog(@"presented UIImagePickerController(camera)");
}

void REPresentAttachmentSheetFromController(UIViewController *controller) {
    if (!controller) return;
    UIAlertController *sheet = [UIAlertController alertControllerWithTitle:nil
                                                                   message:nil
                                                            preferredStyle:UIAlertControllerStyleActionSheet];
    if ([UIImagePickerController isSourceTypeAvailable:UIImagePickerControllerSourceTypeCamera]) {
        [sheet addAction:[UIAlertAction actionWithTitle:@"Camera"
                                                  style:UIAlertActionStyleDefault
                                                handler:^(UIAlertAction *action) {
            REPresentCameraFromController(controller);
        }]];
    }
    [sheet addAction:[UIAlertAction actionWithTitle:@"Photos"
                                              style:UIAlertActionStyleDefault
                                            handler:^(UIAlertAction *action) {
        REPresentPhotosFromController(controller);
    }]];
    [sheet addAction:[UIAlertAction actionWithTitle:@"Audio"
                                              style:UIAlertActionStyleDefault
                                            handler:^(UIAlertAction *action) {
        id entryView = [controller respondsToSelector:@selector(entryView)] ? [controller entryView] : nil;
        if ([entryView respondsToSelector:@selector(audioButtonTappedInEntryView:)]) {
            [entryView audioButtonTappedInEntryView:entryView];
        }
    }]];
    [sheet addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];
    [controller presentViewController:sheet animated:YES completion:nil];
}
