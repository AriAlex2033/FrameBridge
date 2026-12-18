#pragma once
#include <stdint.h>
#include <stdbool.h>
#include <CoreVideo/CoreVideo.h>
#ifdef __cplusplus
extern "C" {
#endif
typedef enum {
    FBSuccess=0, FBNoDriver=1, FBMissing=2, FBBusy=3, FBUnsupported=4, FBFailed=5,
    FBSignalMismatch=6
} FBResult;

typedef struct {
    FBResult result;
    uint32_t flags, mode, code, pixel;
    bool supportsBGRA, supportsYUV, known;
    // Live DeckLink readback, not a measurement of the receiving monitor.
    // verified requires active playback, exact progressive timing, no
    // conversion/PsF and, above 30 fps, single-link 3G-SDI Level A.
    bool progressive, levelA, psf, verified;
    int32_t actualRate; // same units as rate; zero for idle or non-progressive
    bool clockVerified; // global mode cache stale, verified via our running session's hardware clock
} FBState;

// Inspect does not enable any output. Rates are represented as 60, 5994, 50, 30, 24.
FBState fbInspect(int rate);
FBState fbStart(int rate, bool pattern);
// Desktop playback. Seed the entire preroll from this session's validated BGRA
// image, borrowed for this call. Fail before enabling output if unreadable.
FBState fbStartWithFrame(int rate, CVPixelBufferRef _Nonnull buffer, bool bt2020);
// Live adaptive queue preference. Fixed-depth test runs are unaffected.
void fbSetLowLatency(bool enabled);
// Serialized against start/stop. FBSignalMismatch if no verified session.
FBState fbReadOutput(void);
// Same as fbStart for depth 0 (adaptive). Fixed depths 2, 3 and 4 support A/B testing.
FBState fbStartWithDepth(int rate, bool pattern, int depth);
uint32_t fbStop(void);
// 1920x1080 full-range BGRA input, already encoded in the target primaries
// and transfer function. Both paths output video-range 8-bit 2vuy.
// fbPush defaults to BT.709. bt2020 selects the BT.2020 NCL matrix only.
void fbPush(CVPixelBufferRef _Nonnull buffer);
void fbPushColor(CVPixelBufferRef _Nonnull buffer, bool bt2020);
// ScreenCaptureKit callback entry timestamp in host-clock seconds (mach uptime).
// A non-positive or invalid timestamp disables measurement for that source frame.
void fbPushTimed(CVPixelBufferRef _Nonnull buffer, bool bt2020, double captureUptimeSeconds);
// Capture to first displayed completion callback per new source frame.
// Stage timings are averages. Monitor processing time is outside this interval.
typedef struct {
    uint64_t count;
    uint32_t depth;
    double lastMs, meanMs, p50Ms, p95Ms, maxMs;
    double captureToPushMs, pushToScheduleMs, scheduleToCompletionMs;
} FBLatency;
FBLatency fbLatency(void);
void fbResetLatency(void);
uint64_t fbCount(void);
uint64_t fbUpdated(void);
uint64_t fbLate(void);
uint64_t fbDropped(void);
// Subset of fbDropped submitted before StartScheduledPlayback.
uint64_t fbPrerollDropped(void);
uint64_t fbFlushed(void);
uint64_t fbSkipped(void);
uint32_t fbFailure(void);
#ifdef __cplusplus
}
#endif
