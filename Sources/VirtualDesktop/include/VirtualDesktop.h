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
FOUNDATION_EXPORT NSString * _Nullable FBProfileName(NSURL *url);
FOUNDATION_EXPORT BOOL FBProfileIsActive(CGDirectDisplayID screen, NSURL *url);

NS_ASSUME_NONNULL_END
