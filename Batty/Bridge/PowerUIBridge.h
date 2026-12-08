#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

@interface PowerUIBridge : NSObject

+ (BOOL)isAvailable;
+ (BOOL)isMCLSupported;
/// Returns 0 = disabled/unlimited, 1 = active limit, 3 = temporary override, -1 = error.
+ (NSInteger)mclState:(NSError * _Nullable * _Nullable)error;
/// Returns the active MCL limit (1..100), or -1 on error.
+ (NSInteger)mclLimit:(NSError * _Nullable * _Nullable)error;
/// Sets the Manual Charge Limit (1..99 to limit, 100 to clear).
+ (BOOL)setMCLLimit:(uint8_t)limit error:(NSError * _Nullable * _Nullable)error;
/// Enables MCL (restores prior limit after temporary disable).
+ (BOOL)enableMCL:(NSError * _Nullable * _Nullable)error;
/// Disables MCL.
+ (BOOL)disableMCL:(NSError * _Nullable * _Nullable)error;
/// Temporarily disables MCL (e.g. "Charge to 100% Now").
+ (BOOL)temporarilyDisableMCL:(NSError * _Nullable * _Nullable)error;

@end

NS_ASSUME_NONNULL_END
