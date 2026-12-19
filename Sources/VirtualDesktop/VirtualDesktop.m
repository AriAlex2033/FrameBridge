#import "VirtualDesktop.h"
#import <ColorSync/ColorSync.h>
#import <objc/runtime.h>
#include <dlfcn.h>
#include <math.h>

// These protocols describe only the private methods we use. Check their ABI
// before creating anything so that an unsupported OS can fail cleanly.
@protocol FBDescriptor
- (void)setName:(NSString *)name;
- (void)setQueue:(dispatch_queue_t)queue;
- (void)setVendorID:(uint32_t)value;
- (void)setProductID:(uint32_t)value;
- (void)setSerialNum:(uint32_t)value;
- (void)setMaxPixelsWide:(uint32_t)value;
- (void)setMaxPixelsHigh:(uint32_t)value;
- (void)setSizeInMillimeters:(CGSize)value;
- (void)setRedPrimary:(CGPoint)value;
- (void)setGreenPrimary:(CGPoint)value;
- (void)setBluePrimary:(CGPoint)value;
- (void)setWhitePoint:(CGPoint)value;
@end

@protocol FBMode
- (instancetype)initWithWidth:(uint32_t)width height:(uint32_t)height refreshRate:(double)hz;
@end

@protocol FBSettings
- (void)setHiDPI:(uint32_t)enabled;
- (void)setModes:(NSArray *)modes;
@end

@protocol FBDisplay
- (instancetype)initWithDescriptor:(id)descriptor;
- (BOOL)applySettings:(id)settings;
- (uint32_t)displayID;
@end

static BOOL FBMatches(Class type, Protocol *contract) {
    if (!type) return NO;
    unsigned int count = 0;
    struct objc_method_description *methods = protocol_copyMethodDescriptionList(contract, YES, YES, &count);
    BOOL valid = count > 0;
    for (unsigned int i = 0; valid && i < count; ++i) {
        Method method = class_getInstanceMethod(type, methods[i].name);
        valid = method && strcmp(method_getTypeEncoding(method), methods[i].types) == 0;
    }
    free(methods);
    return valid;
}

static id FBFailure(NSError **error, NSString *message) {
    if (error) {
        *error = [NSError errorWithDomain:@"FrameBridge.VirtualDesktop" code:1
                                 userInfo:@{NSLocalizedDescriptionKey: message}];
    }
    return nil;
}

// WindowServer restores the whole display set *inside* applySettings, before
// the client can issue a transaction. Isolate non-default output formats from
// legacy sets saved without a link description. Both identities are stable.
enum { FBVendor = 0x4642, FBProduct = 0x1080, FBSerial = 1, FBLinkSerial = 2,
       FBWidth = 1920, FBHeight = 1080 };

BOOL FBDesktopIsOwned(CGDirectDisplayID screen) {
    if (!screen || !CGDisplayIsOnline(screen) || CGDisplayVendorNumber(screen) != FBVendor ||
        CGDisplayModelNumber(screen) != FBProduct) return NO;
    uint32_t serial = CGDisplaySerialNumber(screen);
    return serial == FBSerial || serial == FBLinkSerial;
}

BOOL FBDesktopIsExtended(CGDirectDisplayID screen) {
    return FBDesktopIsOwned(screen) && CGDisplayIsActive(screen) && !CGDisplayIsMain(screen) &&
        !CGDisplayIsInMirrorSet(screen) && !CGDisplayIsInHWMirrorSet(screen) &&
        CGDisplayMirrorsDisplay(screen) == kCGNullDirectDisplay;
}

// A single Quartz mode can have several physical link formats. Restoring
// the same 4K60 mode with a different range or encoding power-cycles HDMI.
// These optional SkyLight functions are absent on some OS versions. Reject
// unknown results instead of deriving a wire format from a color profile.
typedef struct {
    CGError (*count)(CGDirectDisplayID, int32_t, int32_t *);
    CGError (*list)(CGDirectDisplayID, int32_t, FBOutputFormat *, int32_t *, int32_t *);
    CGError (*stage)(CGDisplayConfigRef, CGDirectDisplayID, FBOutputFormat);
} FBOutputFunctions;
_Static_assert(sizeof(FBOutputFormat) == 16, "Output link layout");

static const FBOutputFunctions *FBOutputAPI(void) {
    static FBOutputFunctions api;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        void *lib = dlopen("/System/Library/PrivateFrameworks/SkyLight.framework/SkyLight",
                           RTLD_LOCAL | RTLD_LAZY);
        if (!lib) return;
        api.count = dlsym(lib, "SLSGetDisplayOutputModeCount");
        api.list = dlsym(lib, "SLSGetDisplayOutputModeLinkDescriptions");
        api.stage = dlsym(lib, "SLSConfigureDisplayOutputMode");
    });
    return api.count && api.list && api.stage ? &api : NULL;
}

static BOOL FBEqualFormat(FBOutputFormat lhs, FBOutputFormat rhs) {
    return lhs.bitDepth == rhs.bitDepth && lhs.range == rhs.range &&
           lhs.transfer == rhs.transfer && lhs.encoding == rhs.encoding;
}

static BOOL FBQueryOutput(CGDirectDisplayID display, int32_t mode, FBOutputChoice *choice,
                          const FBOutputFormat *desired) {
    if (!display || !choice || mode < 0 || !CGDisplayIsOnline(display) || !CGDisplayIsActive(display) ||
        CGDisplayIsBuiltin(display) || CGDisplayIsInMirrorSet(display) ||
        CGDisplayIsInHWMirrorSet(display) || CGDisplayMirrorsDisplay(display) ||
        FBDesktopIsOwned(display)) return NO;
    const FBOutputFunctions *api = FBOutputAPI();
    if (!api) return NO;
    CGDisplayModeRef current = CGDisplayCopyDisplayMode(display);
    if (!current) return NO;
    BOOL match = CGDisplayModeGetIODisplayModeID(current) == mode;
    CGDisplayModeRelease(current);
    if (!match) return NO;
    enum { capacity = 64 };
    FBOutputFormat formats[capacity] = {0};
    int32_t count = 0, selected = -1;
    if (api->count(display, mode, &count) != kCGErrorSuccess || count < 2 || count > capacity)
        return NO;
    int32_t slots = count;
    if (api->list(display, mode, formats, &slots, &selected) != kCGErrorSuccess ||
        slots != count || selected < 0 || selected >= slots) return NO;
    BOOL supported = !desired;
    for (int32_t i = 0; i < slots; ++i) {
        FBOutputFormat value = formats[i];
        if ((value.bitDepth != 8 && value.bitDepth != 10 && value.bitDepth != 12 &&
             value.bitDepth != 16) || value.range > 1 || value.encoding > 3 || value.transfer > 3)
            return NO;
        if (desired && FBEqualFormat(value, *desired)) supported = YES;
    }
    choice->active = formats[selected];
    choice->isDefault = FBEqualFormat(formats[0], choice->active);
    return supported;
}

BOOL FBReadOutputChoice(CGDirectDisplayID display, int32_t mode, FBOutputChoice *choice) {
    return FBQueryOutput(display, mode, choice, NULL);
}

BOOL FBStageOutputChoice(CGDisplayConfigRef config, CGDirectDisplayID display, int32_t mode,
                         FBOutputFormat expected, FBOutputFormat desired) {
    FBOutputChoice actual;
    if (!config || expected.transfer != desired.transfer ||
        !FBQueryOutput(display, mode, &actual, &desired) ||
        !FBEqualFormat(actual.active, expected)) return NO;
    return FBOutputAPI()->stage(config, display, desired) == kCGErrorSuccess;
}

CGDirectDisplayID FBDesktopSourceID(CGDirectDisplayID screen) {
    if (!FBDesktopIsOwned(screen)) return 0;
    CGDirectDisplayID master = CGDisplayMirrorsDisplay(screen);
    if (master) {
        if (master == screen || !CGDisplayIsInMirrorSet(screen) || !CGDisplayIsInMirrorSet(master) ||
            !CGDisplayIsOnline(master) || !CGDisplayIsActive(master)) return 0;
        return master;
    }
    // A zero master also occurs when the sink is itself the master of a
    // mirror set. Never treat that transitional state as an extension.
    return FBDesktopIsExtended(screen) ? screen : 0;
}

static bool FBCollectProfile(CFDictionaryRef info, void *context) {
    NSDictionary *entry = (__bridge NSDictionary *)info;
    NSURL *url = entry[(__bridge NSString *)kColorSyncProfileURL];
    if ([url isKindOfClass:NSURL.class] && url.isFileURL)
        [(__bridge NSMutableArray *)context addObject:url];
    return true;
}

NSArray<NSURL *> *FBInstalledProfiles(void) {
    NSMutableArray *urls = [NSMutableArray array];
    NSDictionary *options = @{(__bridge NSString *)kColorSyncWaitForCacheReply: @YES};
    ColorSyncIterateInstalledProfilesWithOptions(FBCollectProfile, NULL, (__bridge void *)urls,
                                                  (__bridge CFDictionaryRef)options, NULL);
    return urls;
}

NSString *FBActiveProfileName(CGDirectDisplayID screen) {
    if (!FBDesktopIsOwned(screen)) return nil;
    ColorSyncProfileRef profile = ColorSyncProfileCreateWithDisplayID(screen);
    if (!profile) return nil;
    NSString *name = CFBridgingRelease(ColorSyncProfileCopyDescriptionString(profile));
    CFRelease(profile);
    return name;
}

NSString *FBProfileName(NSURL *url) {
    if (!url.isFileURL) return nil;
    ColorSyncProfileRef profile = ColorSyncProfileCreateWithURL((__bridge CFURLRef)url, NULL);
    if (!profile) return nil;
    NSString *name = CFBridgingRelease(ColorSyncProfileCopyDescriptionString(profile));
    CFRelease(profile);
    return name;
}

BOOL FBProfileIsActive(CGDirectDisplayID screen, NSURL *url) {
    if (!FBDesktopIsOwned(screen) || !url.isFileURL) return NO;
    CGColorSpaceRef space = CGDisplayCopyColorSpace(screen);
    if (!space) return NO;
    NSData *data = CFBridgingRelease(CGColorSpaceCopyICCData(space));
    CGColorSpaceRelease(space);
    return data && [data isEqualToData:[NSData dataWithContentsOfURL:url]];
}

@implementation FBVirtualDesktop {
    id<FBDisplay> _display;
    CGDirectDisplayID _primary;
    BOOL _hiDPI;
}

- (nullable instancetype)initWithRefreshRate:(double)hz error:(NSError **)error {
    return [self initWithRefreshRate:hz hiDPI:NO error:error];
}

- (nullable instancetype)initWithRefreshRate:(double)hz hiDPI:(BOOL)hiDPI error:(NSError **)error {
    return [self initWithRefreshRate:hz hiDPI:hiDPI preserveExternalFormat:NO error:error];
}

- (nullable instancetype)initWithRefreshRate:(double)hz hiDPI:(BOOL)hiDPI
                      preserveExternalFormat:(BOOL)preserve error:(NSError **)error {
    self = [super init];
    if (!self) return nil;
    if (!isfinite(hz) || hz < 1 || hz > 120)
        return FBFailure(error, @"无法使用所选刷新率创建扩展屏。");
    _primary = CGMainDisplayID();
    if (!_primary || CGDisplayIsActive(_primary) != 1)
        return FBFailure(error, @"请先连接并启用 Mac 主显示器。");

    Class descriptorType = NSClassFromString(@"CGVirtualDisplayDescriptor");
    Class modeType = NSClassFromString(@"CGVirtualDisplayMode");
    Class settingsType = NSClassFromString(@"CGVirtualDisplaySettings");
    Class displayType = NSClassFromString(@"CGVirtualDisplay");
    if (!FBMatches(descriptorType, @protocol(FBDescriptor)) ||
        !FBMatches(modeType, @protocol(FBMode)) ||
        !FBMatches(settingsType, @protocol(FBSettings)) ||
        !FBMatches(displayType, @protocol(FBDisplay)))
        return FBFailure(error, @"当前 macOS 的虚拟显示器接口与映桥不兼容。");

    @try {
        id<FBDescriptor> descriptor = [[descriptorType alloc] init];
        [descriptor setName:@"映桥 · FrameBridge"];
        [descriptor setQueue:dispatch_get_main_queue()];
        [descriptor setVendorID:FBVendor];
        [descriptor setProductID:FBProduct];
        [descriptor setSerialNum:preserve ? FBLinkSerial : FBSerial];
        [descriptor setMaxPixelsWide:FBWidth];
        [descriptor setMaxPixelsHigh:FBHeight];
        // The capacity is always 1920 x 1080 *pixels*. A 2x mode is
        // expressed in points, so do not double the capture or SDI raster.
        _hiDPI = hiDPI;
        const uint32_t scale = hiDPI ? 2 : 1;
        [descriptor setSizeInMillimeters:CGSizeMake(480.0 / scale, 270.0 / scale)];
        [descriptor setRedPrimary:CGPointMake(0.64, 0.33)];
        [descriptor setGreenPrimary:CGPointMake(0.30, 0.60)];
        [descriptor setBluePrimary:CGPointMake(0.15, 0.06)];
        [descriptor setWhitePoint:CGPointMake(0.3127, 0.3290)];

        id mode = [(id<FBMode>)[modeType alloc] initWithWidth:FBWidth / scale height:FBHeight / scale refreshRate:hz];
        id<FBSettings> settings = [[settingsType alloc] init];
        if (!descriptor || !mode || !settings)
            return FBFailure(error, @"macOS 无法建立 1080p 显示模式。");
        [settings setHiDPI:hiDPI ? 1 : 0];
        [settings setModes:@[mode]];
        _display = [(id<FBDisplay>)[displayType alloc] initWithDescriptor:descriptor];
        if (![_display applySettings:settings] || !_display.displayID)
            return FBFailure(error, @"macOS 未能启用映桥扩展屏，请稍后重试。");
        _displayID = _display.displayID;
    } @catch (NSException *exception) {
        return FBFailure(error, [NSString stringWithFormat:@"创建扩展屏失败（%@）。", exception.name]);
    }
    return self;
}

- (BOOL)ready {
    // A Quartz mirror sink is online but usually inactive, and its mode
    // can differ from the transport's fixed 1080p raster.
    return _display && FBDesktopSourceID(_displayID) != 0;
}

static BOOL FBMatchesRaster(CGDisplayModeRef mode, BOOL hiDPI) {
    size_t scale = hiDPI ? 2 : 1;
    return mode && CGDisplayModeGetWidth(mode) == FBWidth / scale &&
        CGDisplayModeGetHeight(mode) == FBHeight / scale &&
        CGDisplayModeGetPixelWidth(mode) == FBWidth &&
        CGDisplayModeGetPixelHeight(mode) == FBHeight;
}

- (BOOL)hiDPIActive {
    if (!_display || !FBDesktopIsExtended(_displayID)) return NO;
    CGDisplayModeRef current = CGDisplayCopyDisplayMode(_displayID);
    BOOL result = FBMatchesRaster(current, YES);
    CGDisplayModeRelease(current);
    return result;
}

- (BOOL)ensureDesktopScale {
    if (!_display || !FBDesktopIsExtended(_displayID)) return NO;
    CGDisplayModeRef current = CGDisplayCopyDisplayMode(_displayID);
    if (!current) return NO;
    // Preserve a user-selected 1x mode such as 1600 x 900. Reusing the
    // same stable display ID may also restore the last 1x mode at 2x startup.
    BOOL valid = _hiDPI ? FBMatchesRaster(current, YES) :
        (CGDisplayModeGetPixelWidth(current) == CGDisplayModeGetWidth(current) &&
         CGDisplayModeGetPixelHeight(current) == CGDisplayModeGetHeight(current));
    CGDisplayModeRelease(current);
    if (valid) return YES;

    NSDictionary *options = @{(__bridge NSString *)kCGDisplayShowDuplicateLowResolutionModes: @YES};
    CFArrayRef modes = CGDisplayCopyAllDisplayModes(_displayID, (__bridge CFDictionaryRef)options);
    if (!modes) return NO;
    for (CFIndex i = 0; i < CFArrayGetCount(modes); i++) {
        CGDisplayModeRef mode = (CGDisplayModeRef)CFArrayGetValueAtIndex(modes, i);
        if (!FBMatchesRaster(mode, _hiDPI)) continue;
        // Never change a mode inside a mirror set. A mode change there
        // could also reconfigure the user's source display.
        if (FBDesktopIsExtended(_displayID)) CGDisplaySetDisplayMode(_displayID, mode, NULL);
        break;
    }
    CFRelease(modes);
    // The caller waits for a fresh, stable readback before starting capture.
    return NO;
}

- (BOOL)configureMirror:(CGDirectDisplayID)source {
    if (!_display || !FBDesktopIsOwned(_displayID) || source == _displayID) return NO;
    if (source == CGDisplayMirrorsDisplay(_displayID) && (source || FBDesktopIsExtended(_displayID)))
        return YES;
    if (source && (!CGDisplayIsOnline(source) || !CGDisplayIsActive(source) ||
                   FBDesktopIsOwned(source) || CGDisplayMirrorsDisplay(source))) return NO;
    CGDisplayConfigRef config = NULL;
    if (CGBeginDisplayConfiguration(&config) != kCGErrorSuccess || !config) return NO;
    if (!FBDesktopIsOwned(_displayID) ||
        CGConfigureDisplayMirrorOfDisplay(config, _displayID, source) != kCGErrorSuccess) {
        CGCancelDisplayConfiguration(config);
        return NO;
    }
    return CGCompleteDisplayConfiguration(config, kCGConfigureForSession) == kCGErrorSuccess;
}

- (BOOL)placeAtRight {
    if (!self.ready || !FBDesktopIsExtended(_displayID) || CGMainDisplayID() != _primary) return NO;
    uint32_t count = 0;
    if (CGGetActiveDisplayList(0, NULL, &count) != kCGErrorSuccess || count < 2) return NO;
    CGDirectDisplayID *screens = calloc(count, sizeof(CGDirectDisplayID));
    if (!screens) return NO;
    CGError result = CGGetActiveDisplayList(count, screens, &count);
    CGRect right = CGDisplayBounds(_primary);
    for (uint32_t i = 0; result == kCGErrorSuccess && i < count; ++i) {
        if (screens[i] == _displayID) continue;
        CGRect bounds = CGDisplayBounds(screens[i]);
        if (CGRectGetMaxX(bounds) > CGRectGetMaxX(right)) right = bounds;
    }
    free(screens);
    if (result != kCGErrorSuccess || CGRectIsEmpty(right)) return NO;

    // Align to the top of the rightmost existing screen, even if it is
    // above or below the primary. Only this object's display may be moved.
    CGPoint point = CGPointMake(CGRectGetMaxX(right), CGRectGetMinY(right));
    return [self moveTo:point];
}

- (BOOL)moveTo:(CGPoint)point {
    if (!FBDesktopIsExtended(_displayID) || !isfinite(point.x) || !isfinite(point.y) ||
        fabs(point.x) > INT32_MAX || fabs(point.y) > INT32_MAX) return NO;
    if (CGPointEqualToPoint(CGDisplayBounds(_displayID).origin, point)) return YES;
    CGDisplayConfigRef config = NULL;
    if (CGBeginDisplayConfiguration(&config) != kCGErrorSuccess || !config) return NO;
    if (!self.ready || !FBDesktopIsExtended(_displayID) || CGMainDisplayID() != _primary ||
        CGConfigureDisplayOrigin(config, _displayID, (int32_t)point.x, (int32_t)point.y) != kCGErrorSuccess) {
        CGCancelDisplayConfiguration(config);
        return NO;
    }
    return CGCompleteDisplayConfiguration(config, kCGConfigureForSession) == kCGErrorSuccess &&
        CGMainDisplayID() == _primary && CGPointEqualToPoint(CGDisplayBounds(_displayID).origin, point);
}

- (NSURL *)currentProfile:(BOOL)factoryOnly {
    if (!_display || !FBDesktopIsOwned(_displayID)) return nil;
    CFUUIDRef uuid = CGDisplayCreateUUIDFromDisplayID(_displayID);
    if (!uuid) return nil;
    NSDictionary *info = CFBridgingRelease(ColorSyncDeviceCopyDeviceInfo(kColorSyncDisplayDeviceClass, uuid));
    CFRelease(uuid);
    NSDictionary *factory = info[(__bridge NSString *)kColorSyncFactoryProfiles];
    NSString *key = factory[(__bridge NSString *)kColorSyncDeviceDefaultProfileID];
    if (!key) return nil;
    id url = factoryOnly ? nil : info[(__bridge NSString *)kColorSyncCustomProfiles][key];
    if (![url isKindOfClass:NSURL.class])
        url = factory[key][(__bridge NSString *)kColorSyncDeviceProfileURL];
    return [url isKindOfClass:NSURL.class] ? url : nil;
}

- (NSURL *)profileURL { return [self currentProfile:NO]; }
- (NSURL *)factoryProfileURL { return [self currentProfile:YES]; }

- (BOOL)assignProfile:(NSURL *)url {
    if (!_display || !FBDesktopIsOwned(_displayID) || (url && !url.isFileURL)) return NO;
    CFUUIDRef uuid = CGDisplayCreateUUIDFromDisplayID(_displayID);
    if (!uuid) return NO;
    NSDictionary *change = @{(__bridge NSString *)kColorSyncDeviceDefaultProfileID: url ?: NSNull.null,
                             (__bridge NSString *)kColorSyncProfileUserScope: (__bridge NSString *)kCFPreferencesCurrentUser};
    // If an OS maps the sink's UUID to its mirror source, reject the
    // write. A monitor profile must never be assigned to that source.
    BOOL ok = CGDisplayGetDisplayIDFromUUID(uuid) == _displayID && FBDesktopIsOwned(_displayID) &&
        ColorSyncDeviceSetCustomProfiles(kColorSyncDisplayDeviceClass, uuid, (__bridge CFDictionaryRef)change);
    CFRelease(uuid);
    return ok;
}

- (void)invalidate {
    _display = nil;
    _displayID = kCGNullDirectDisplay;
}
@end
