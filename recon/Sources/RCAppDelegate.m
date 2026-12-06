#import "RCAppDelegate.h"
#import "RCChatKit.h"
#import "RCChatSimulation.h"

@implementation RCAppDelegate

- (BOOL)application:(UIApplication *)application willFinishLaunchingWithOptions:(NSDictionary *)launchOptions {
    [[RCChatSimulation shared] prepare];
    return YES;
}

- (BOOL)application:(UIApplication *)application didFinishLaunchingWithOptions:(NSDictionary *)launchOptions {
    NSArray<NSString *> *args = NSProcessInfo.processInfo.arguments;
    NSLog(@"RC_BOOT app=%@ os=%@ chatkitLoaded=%d args=%@", NSBundle.mainBundle.bundleIdentifier,
          NSProcessInfo.processInfo.operatingSystemVersionString, [RCChatKit isLoaded], args);
    NSString *dir = [NSSearchPathForDirectoriesInDomains(NSDocumentDirectory, NSUserDomainMask, YES) firstObject];
    if ([args containsObject:@"-dumpMetadata"]) {
        [RCChatKit dumpClassMetadataToPath:[dir stringByAppendingPathComponent:@"chatkit-metadata.txt"]];
    }
    if ([args containsObject:@"-dumpImageMetadata"]) {
        [RCChatKit dumpImageClassesToPath:[dir stringByAppendingPathComponent:@"image-metadata.txt"]];
    }
    return YES;
}

@end
