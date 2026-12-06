#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

@interface RCChatSimulation : NSObject
+ (instancetype)shared;
@property (nonatomic, readonly) BOOL ready;
@property (nonatomic, readonly, nullable) NSString *failureReason;
@property (nonatomic, readonly, nullable) id simulatedChat;
@property (nonatomic, readonly, nullable) id conversation;
@property (nonatomic, readonly, nullable) id messagesController;
@property (nonatomic, readonly, nullable) id chatController;
- (BOOL)prepare;
- (void)handleScene:(UIScene *)scene delegate:(id)delegate;
- (void)seedText:(NSString *)text;
- (void)dumpHierarchy:(NSString *)label;
@end

FOUNDATION_EXPORT void RCInstallProbeSceneClass(void);

NS_ASSUME_NONNULL_END
