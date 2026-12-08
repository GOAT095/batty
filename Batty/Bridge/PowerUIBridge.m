#import "PowerUIBridge.h"
#import <dlfcn.h>
#import <objc/message.h>
#import <objc/runtime.h>

static id _Nullable createClient(void) {
    static dispatch_once_t onceToken;
    static Class clientClass = Nil;
    dispatch_once(&onceToken, ^{
        void *handle = dlopen("/System/Library/PrivateFrameworks/PowerUI.framework/PowerUI", RTLD_NOW);
        if (handle != NULL) {
            clientClass = NSClassFromString(@"PowerUISmartChargeClient");
        }
    });
    if (clientClass == Nil) {
        return nil;
    }
    SEL initSel = NSSelectorFromString(@"initWithClientName:");
    id instance = [clientClass alloc];
    if ([instance respondsToSelector:initSel]) {
        typedef id (*InitFn)(id, SEL, NSString *);
        InitFn fn = (InitFn)objc_msgSend;
        return fn(instance, initSel, @"com.otman.Batty");
    }
    return [instance init];
}

static NSError *unavailableError(NSString *message) {
    return [NSError errorWithDomain:@"com.otman.Batty.PowerUI"
                               code:-1
                           userInfo:@{NSLocalizedDescriptionKey: message}];
}

@implementation PowerUIBridge

+ (BOOL)isAvailable {
    return createClient() != nil;
}

+ (BOOL)isMCLSupported {
    id client = createClient();
    if (!client) return NO;
    SEL sel = NSSelectorFromString(@"isMCLSupported");
    if (![client respondsToSelector:sel]) return NO;
    typedef BOOL (*Fn)(id, SEL);
    return ((Fn)objc_msgSend)(client, sel);
}

+ (NSInteger)mclState:(NSError * _Nullable * _Nullable)error {
    id client = createClient();
    if (!client) {
        if (error) *error = unavailableError(@"PowerUISmartChargeClient unavailable.");
        return -1;
    }
    SEL sel = NSSelectorFromString(@"isMCLCurrentlyEnabled:");
    if (![client respondsToSelector:sel]) {
        if (error) *error = unavailableError(@"Selector isMCLCurrentlyEnabled: unavailable.");
        return -1;
    }
    typedef NSUInteger (*Fn)(id, SEL, NSError * _Nullable __autoreleasing * _Nullable);
    NSError *localErr = nil;
    NSUInteger state = ((Fn)objc_msgSend)(client, sel, &localErr);
    if (localErr) {
        if (error) *error = localErr;
        return -1;
    }
    return (NSInteger)state;
}

+ (NSInteger)mclLimit:(NSError * _Nullable * _Nullable)error {
    id client = createClient();
    if (!client) {
        if (error) *error = unavailableError(@"PowerUISmartChargeClient unavailable.");
        return -1;
    }
    SEL sel = NSSelectorFromString(@"getMCLLimitWithError:");
    if (![client respondsToSelector:sel]) {
        if (error) *error = unavailableError(@"Selector getMCLLimitWithError: unavailable.");
        return -1;
    }
    typedef uint8_t (*Fn)(id, SEL, NSError * _Nullable __autoreleasing * _Nullable);
    NSError *localErr = nil;
    uint8_t limit = ((Fn)objc_msgSend)(client, sel, &localErr);
    if (localErr) {
        if (error) *error = localErr;
        return -1;
    }
    return (NSInteger)limit;
}

+ (BOOL)setMCLLimit:(uint8_t)limit error:(NSError * _Nullable * _Nullable)error {
    id client = createClient();
    if (!client) {
        if (error) *error = unavailableError(@"PowerUISmartChargeClient unavailable.");
        return NO;
    }
    SEL sel = NSSelectorFromString(@"setMCLLimit:error:");
    if (![client respondsToSelector:sel]) {
        if (error) *error = unavailableError(@"Selector setMCLLimit:error: unavailable.");
        return NO;
    }
    typedef BOOL (*Fn)(id, SEL, uint8_t, NSError * _Nullable __autoreleasing * _Nullable);
    NSError *localErr = nil;
    BOOL ok = ((Fn)objc_msgSend)(client, sel, limit, &localErr);
    if (error && localErr) *error = localErr;
    return ok;
}

+ (BOOL)enableMCL:(NSError * _Nullable * _Nullable)error {
    id client = createClient();
    if (!client) {
        if (error) *error = unavailableError(@"PowerUISmartChargeClient unavailable.");
        return NO;
    }
    SEL sel = NSSelectorFromString(@"enableMCL:");
    if (![client respondsToSelector:sel]) {
        if (error) *error = unavailableError(@"Selector enableMCL: unavailable.");
        return NO;
    }
    typedef BOOL (*Fn)(id, SEL, NSError * _Nullable __autoreleasing * _Nullable);
    NSError *localErr = nil;
    BOOL ok = ((Fn)objc_msgSend)(client, sel, &localErr);
    if (error && localErr) *error = localErr;
    return ok;
}

+ (BOOL)disableMCL:(NSError * _Nullable * _Nullable)error {
    id client = createClient();
    if (!client) {
        if (error) *error = unavailableError(@"PowerUISmartChargeClient unavailable.");
        return NO;
    }
    SEL sel = NSSelectorFromString(@"disableMCL:");
    if (![client respondsToSelector:sel]) {
        if (error) *error = unavailableError(@"Selector disableMCL: unavailable.");
        return NO;
    }
    typedef BOOL (*Fn)(id, SEL, NSError * _Nullable __autoreleasing * _Nullable);
    NSError *localErr = nil;
    BOOL ok = ((Fn)objc_msgSend)(client, sel, &localErr);
    if (error && localErr) *error = localErr;
    return ok;
}

+ (BOOL)temporarilyDisableMCL:(NSError * _Nullable * _Nullable)error {
    id client = createClient();
    if (!client) {
        if (error) *error = unavailableError(@"PowerUISmartChargeClient unavailable.");
        return NO;
    }
    SEL sel = NSSelectorFromString(@"temporarilyDisableMCL:");
    if (![client respondsToSelector:sel]) {
        if (error) *error = unavailableError(@"Selector temporarilyDisableMCL: unavailable.");
        return NO;
    }
    typedef BOOL (*Fn)(id, SEL, NSError * _Nullable __autoreleasing * _Nullable);
    NSError *localErr = nil;
    BOOL ok = ((Fn)objc_msgSend)(client, sel, &localErr);
    if (error && localErr) *error = localErr;
    return ok;
}

@end
