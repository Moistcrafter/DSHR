#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

/// Bootstrap for the system ChatKit framework. ChatKit is never linked at build
/// time; it is resolved from the simulator dyld shared cache at runtime.
@interface RCChatKit : NSObject
+ (BOOL)load;
+ (BOOL)isLoaded;
+ (nullable Class)cls:(NSString *)name;
+ (nullable id)alloc:(NSString *)name;
+ (void)dumpClassMetadataToPath:(NSString *)path;
+ (void)dumpImageClassesToPath:(NSString *)path;
@end

NS_ASSUME_NONNULL_END
