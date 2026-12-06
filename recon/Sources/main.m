#import <UIKit/UIKit.h>
#import "RCAppDelegate.h"
#import "RCChatKit.h"
#import "RCChatSimulation.h"

int main(int argc, char *argv[]) {
    @autoreleasepool {
        [RCChatKit load];
        RCInstallProbeSceneClass();
        return UIApplicationMain(argc, argv, nil, NSStringFromClass([RCAppDelegate class]));
    }
}
