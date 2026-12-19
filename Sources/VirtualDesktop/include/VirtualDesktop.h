#pragma once
#import <Foundation/Foundation.h>
#import <CoreGraphics/CoreGraphics.h>

NS_ASSUME_NONNULL_BEGIN

/// A 1920 × 1080 SDR desktop. Retain this object until capture ends.
/// Construct off the UI thread. After construction, serialize all mutations
/// with capture startup and teardown. The descriptor delivers events on main.
@interface FBVirtualDesktop : NSObject
- (instancetype)init NS_UNAVAILABLE;
- (nullable instancetype)initWithRefreshRate:(double)hz error:(NSError **)error;
- (nullable instancetype)initWithRefreshRate:(double)hz hiDPI:(BOOL)hiDPI error:(NSError **)error
    NS_SWIFT_NAME(init(refreshRate:hiDPI:));
- (nullable instancetype)initWithRefreshRate:(double)hz hiDPI:(BOOL)hiDPI
                      preserveExternalFormat:(BOOL)preserve error:(NSError **)error
    NS_SWIFT_NAME(init(refreshRate:hiDPI:preserveExternalFormat:));
@property(nonatomic, readonly) CGDirectDisplayID displayID;
@property(nonatomic, readonly) BOOL ready;
/// Actual 2x desktop mode read from Quartz, not the requested setting.
@property(nonatomic, readonly) BOOL hiDPIActive;
/// Validate the independent desktop and reselect its native scale if needed.
- (BOOL)ensureDesktopScale;
- (BOOL)placeAtRight;
- (BOOL)moveTo:(CGPoint)point NS_SWIFT_NAME(move(to:));
/// Only configure the owned virtual sink. Passing zero restores an extended screen.
- (BOOL)configureMirror:(CGDirectDisplayID)source;
/// Profiles always belong to the virtual sink, never to a physical source.
@property(nonatomic, readonly, nullable) NSURL *profileURL;
@property(nonatomic, readonly, nullable) NSURL *factoryProfileURL;
- (BOOL)assignProfile:(nullable NSURL *)url;
- (void)invalidate;
@end

/// Safe on the capture queue. Never substitutes another screen for a missing one.
FOUNDATION_EXPORT BOOL FBDesktopIsOwned(CGDirectDisplayID screen);
/// Returns zero during a reconfiguration, never silently falls back to the main display.
FOUNDATION_EXPORT CGDirectDisplayID FBDesktopSourceID(CGDirectDisplayID screen);
FOUNDATION_EXPORT NSArray<NSURL *> *FBInstalledProfiles(void);
FOUNDATION_EXPORT NSString * _Nullable FBActiveProfileName(CGDirectDisplayID screen);
FOUNDATION_EXPORT BOOL FBDesktopIsExtended(CGDirectDisplayID screen);
/// Physical transport format, independent of the ICC profile and the desktop
/// pixel encoding. Use values returned for this display, never mode indices.
typedef struct {
    uint32_t bitDepth, range, transfer, encoding;
} FBOutputFormat;
typedef struct {
    FBOutputFormat active;
    bool isDefault;
} FBOutputChoice;
/// Only independent external displays with a readable, selectable transport.
FOUNDATION_EXPORT BOOL FBReadOutputChoice(CGDirectDisplayID display, int32_t mode,
                                          FBOutputChoice *choice);
/// Stage an exact, supported format in an existing transaction. Does not commit.
FOUNDATION_EXPORT BOOL FBStageOutputChoice(CGDisplayConfigRef config, CGDirectDisplayID display,
                                           int32_t mode, FBOutputFormat expected, FBOutputFormat desired);
FOUNDATION_EXPORT NSString * _Nullable FBProfileName(NSURL *url);
FOUNDATION_EXPORT BOOL FBProfileIsActive(CGDirectDisplayID screen, NSURL *url);

NS_ASSUME_NONNULL_END
