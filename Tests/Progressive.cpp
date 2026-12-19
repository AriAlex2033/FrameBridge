// Offline DeckLink mode / scoped-configuration regression. No hardware I/O.
#include "../Sources/Hardware/Hardware.cpp"
#include <cassert>
#include <cstdio>
#include <deque>

namespace {
struct Mode final : IDeckLinkDisplayMode {
    BMDDisplayMode id=bmdModeHD1080p6000;
    BMDTimeValue duration=1000;
    BMDTimeScale scale=60000;
    BMDFieldDominance fields=bmdProgressiveFrame;
    long width=W, height=H;
    HRESULT QueryInterface(REFIID,LPVOID*) override { return E_NOINTERFACE; }
    ULONG AddRef() override { return 1; }
    ULONG Release() override { return 1; }
    HRESULT GetName(CFStringRef*) override { return E_NOTIMPL; }
    BMDDisplayMode GetDisplayMode() override { return id; }
    long GetWidth() override { return width; }
    long GetHeight() override { return height; }
    HRESULT GetFrameRate(BMDTimeValue* d,BMDTimeScale* s) override {
        *d=duration; *s=scale; return S_OK;
    }
    BMDFieldDominance GetFieldDominance() override { return fields; }
    BMDDisplayModeFlags GetFlags() override { return 0; }
};

struct Configuration final : IDeckLinkConfiguration {
    bool levelA=false, psf=false, rgb=false, ignoreLevel=false;
    int64_t conversion=bmdNoVideoOutputConversion;
    unsigned writes=0, releases=0;
    HRESULT QueryInterface(REFIID,LPVOID*) override { return E_NOINTERFACE; }
    ULONG AddRef() override { return 1; }
    ULONG Release() override { ++releases; return 0; }
    HRESULT GetFlag(BMDDeckLinkConfigurationID id,bool* value) override {
        switch (id) {
            case bmdDeckLinkConfigSMPTELevelAOutput: *value=levelA; break;
            case bmdDeckLinkConfigOutput1080pAsPsF: *value=psf; break;
            case bmdDeckLinkConfig444SDIVideoOutput: *value=rgb; break;
            default: return E_NOTIMPL;
        }
        return S_OK;
    }
    HRESULT SetFlag(BMDDeckLinkConfigurationID id,bool value) override {
        ++writes;
        switch (id) {
            case bmdDeckLinkConfigSMPTELevelAOutput: if (!ignoreLevel) levelA=value; break;
            case bmdDeckLinkConfigOutput1080pAsPsF: psf=value; break;
            case bmdDeckLinkConfig444SDIVideoOutput: rgb=value; break;
            default: std::abort();
        }
        return S_OK;
    }
    HRESULT GetInt(BMDDeckLinkConfigurationID id,int64_t* value) override {
        if (id==bmdDeckLinkConfigVideoOutputConversionMode) *value=conversion;
        else if (id==bmdDeckLinkConfigSDIOutputLinkConfiguration) *value=bmdLinkConfigurationSingleLink;
        else return E_NOTIMPL;
        return S_OK;
    }
    HRESULT SetInt(BMDDeckLinkConfigurationID id,int64_t value) override {
        assert(id==bmdDeckLinkConfigVideoOutputConversionMode);
        ++writes; conversion=value; return S_OK;
    }
    HRESULT SetFloat(BMDDeckLinkConfigurationID,double) override { std::abort(); }
    HRESULT GetFloat(BMDDeckLinkConfigurationID,double*) override { return E_NOTIMPL; }
    HRESULT SetString(BMDDeckLinkConfigurationID,CFStringRef) override { std::abort(); }
    HRESULT GetString(BMDDeckLinkConfigurationID,CFStringRef*) override { return E_NOTIMPL; }
    HRESULT WriteConfigurationToPreferences() override { std::abort(); }
};

struct Status final : IDeckLinkStatus {
    int64_t busy=0, mode=bmdModeHD1080p30, flags=0;
    HRESULT QueryInterface(REFIID,LPVOID*) override { return E_NOINTERFACE; }
    ULONG AddRef() override { return 1; }
    ULONG Release() override { return 1; }
    HRESULT GetInt(BMDDeckLinkStatusID id,int64_t* value) override {
        if (id==bmdDeckLinkStatusBusy) *value=busy;
        else if (id==bmdDeckLinkStatusCurrentVideoOutputMode) *value=mode;
        else if (id==bmdDeckLinkStatusCurrentVideoOutputFlags) *value=flags;
        else if (id==bmdDeckLinkStatusLastVideoOutputPixelFormat) *value=bmdFormat8BitYUV;
        else return E_NOTIMPL;
        return S_OK;
    }
    HRESULT GetFlag(BMDDeckLinkStatusID,bool*) override { return E_NOTIMPL; }
    HRESULT GetFloat(BMDDeckLinkStatusID,double*) override { return E_NOTIMPL; }
    HRESULT GetString(BMDDeckLinkStatusID,CFStringRef*) override { return E_NOTIMPL; }
    HRESULT GetBytes(BMDDeckLinkStatusID,void*,uint32_t*) override { return E_NOTIMPL; }
};

// The readback test only queries an already running session. The scheduler
// mock below additionally accepts frame submissions and exposes a stream clock.
struct Output : IDeckLinkOutput {
    Mode mode;
    BMDTimeValue ticks=2000;
    bool running=true;
    HRESULT QueryInterface(REFIID,LPVOID*) override { return E_NOINTERFACE; }
    ULONG AddRef() override { return 1; }
    ULONG Release() override { return 1; }
    HRESULT GetDisplayMode(BMDDisplayMode id,IDeckLinkDisplayMode** out) override {
        if (id!=mode.id) return E_INVALIDARG;
        *out=&mode;
        return S_OK;
    }
    HRESULT IsScheduledPlaybackRunning(bool* active) override { *active=running; return S_OK; }
    HRESULT GetHardwareReferenceClock(BMDTimeScale scale,BMDTimeValue* now,BMDTimeValue* phase,BMDTimeValue* period) override {
        assert(scale==120000);
        *now=ticks*10; *phase=0; *period=ticks; return S_OK;
    }
#define UNUSED_OUTPUT(name,...) HRESULT name(__VA_ARGS__) override { std::abort(); }
    UNUSED_OUTPUT(DoesSupportVideoMode,BMDVideoConnection,BMDDisplayMode,BMDPixelFormat,BMDVideoOutputConversionMode,
                  BMDSupportedVideoModeFlags,BMDDisplayMode*,bool*)
    UNUSED_OUTPUT(GetDisplayModeIterator,IDeckLinkDisplayModeIterator**)
    UNUSED_OUTPUT(SetScreenPreviewCallback,IDeckLinkScreenPreviewCallback*)
    UNUSED_OUTPUT(EnableVideoOutput,BMDDisplayMode,BMDVideoOutputFlags)
    UNUSED_OUTPUT(DisableVideoOutput)
    UNUSED_OUTPUT(SetVideoOutputFrameMemoryAllocator,IDeckLinkMemoryAllocator*)
    UNUSED_OUTPUT(CreateVideoFrame,int32_t,int32_t,int32_t,BMDPixelFormat,BMDFrameFlags,IDeckLinkMutableVideoFrame**)
    UNUSED_OUTPUT(CreateAncillaryData,BMDPixelFormat,IDeckLinkVideoFrameAncillary**)
    UNUSED_OUTPUT(DisplayVideoFrameSync,IDeckLinkVideoFrame*)
    UNUSED_OUTPUT(ScheduleVideoFrame,IDeckLinkVideoFrame*,BMDTimeValue,BMDTimeValue,BMDTimeScale)
    UNUSED_OUTPUT(SetScheduledFrameCompletionCallback,IDeckLinkVideoOutputCallback*)
    UNUSED_OUTPUT(GetBufferedVideoFrameCount,uint32_t*)
    UNUSED_OUTPUT(EnableAudioOutput,BMDAudioSampleRate,BMDAudioSampleType,uint32_t,BMDAudioOutputStreamType)
    UNUSED_OUTPUT(DisableAudioOutput)
    UNUSED_OUTPUT(WriteAudioSamplesSync,void*,uint32_t,uint32_t*)
    UNUSED_OUTPUT(BeginAudioPreroll)
    UNUSED_OUTPUT(EndAudioPreroll)
    UNUSED_OUTPUT(ScheduleAudioSamples,void*,uint32_t,BMDTimeValue,BMDTimeScale,uint32_t*)
    UNUSED_OUTPUT(GetBufferedAudioSampleFrameCount,uint32_t*)
    UNUSED_OUTPUT(FlushBufferedAudioSamples)
    UNUSED_OUTPUT(SetAudioCallback,IDeckLinkAudioOutputCallback*)
    UNUSED_OUTPUT(StartScheduledPlayback,BMDTimeValue,BMDTimeScale,double)
    UNUSED_OUTPUT(StopScheduledPlayback,BMDTimeValue,BMDTimeValue*,BMDTimeScale)
    UNUSED_OUTPUT(GetScheduledStreamTime,BMDTimeScale,BMDTimeValue*,double*)
    UNUSED_OUTPUT(GetReferenceStatus,BMDReferenceStatus*)
    UNUSED_OUTPUT(GetFrameCompletionReferenceTimestamp,IDeckLinkVideoFrame*,BMDTimeScale,BMDTimeValue*)
#undef UNUSED_OUTPUT
};

// Preload each slot with the current version, so the scheduler only needs
// the identity of each frame. No actual pixels or DeckLink device are used.
struct Frame final : IDeckLinkMutableVideoFrame {
    HRESULT QueryInterface(REFIID,LPVOID*) override { return E_NOINTERFACE; }
    ULONG AddRef() override { return 1; }
    ULONG Release() override { return 1; }
    long GetWidth() override { return W; }
    long GetHeight() override { return H; }
    long GetRowBytes() override { return W*2; }
    BMDPixelFormat GetPixelFormat() override { return bmdFormat8BitYUV; }
    BMDFrameFlags GetFlags() override { return bmdFrameFlagDefault; }
    HRESULT GetBytes(void**) override { return E_NOTIMPL; }
    HRESULT GetTimecode(BMDTimecodeFormat,IDeckLinkTimecode**) override { return E_NOTIMPL; }
    HRESULT GetAncillaryData(IDeckLinkVideoFrameAncillary**) override { return E_NOTIMPL; }
    HRESULT SetFlags(BMDFrameFlags) override { return E_NOTIMPL; }
    HRESULT SetTimecode(BMDTimecodeFormat,IDeckLinkTimecode*) override { return E_NOTIMPL; }
    HRESULT SetTimecodeFromComponents(BMDTimecodeFormat,uint8_t,uint8_t,uint8_t,uint8_t,BMDTimecodeFlags) override { return E_NOTIMPL; }
    HRESULT SetAncillaryData(IDeckLinkVideoFrameAncillary*) override { return E_NOTIMPL; }
    HRESULT SetTimecodeUserBits(BMDTimecodeFormat,BMDTimecodeUserBits) override { return E_NOTIMPL; }
};

// Exercise the actual shutdown path without a device. The stop notification
// can precede the last flush. An unrelated, rejected slot must not block it.
void releaseAfterTail() {
    struct HandoffOutput final : Output {
        Completions* callback=nullptr;
        IDeckLinkVideoFrame* last=nullptr;
        std::thread tail;
        bool detached=false, disabled=false;
        HRESULT ScheduleVideoFrame(IDeckLinkVideoFrame* frame,BMDTimeValue,BMDTimeValue,BMDTimeScale) override {
            if (last) return E_FAIL;
            last=frame;
            return S_OK;
        }
        HRESULT StopScheduledPlayback(BMDTimeValue,BMDTimeValue*,BMDTimeScale) override {
            callback->ScheduledPlaybackHasStopped();
            tail=std::thread([this] {
                std::this_thread::sleep_for(std::chrono::milliseconds(3));
                callback->ScheduledFrameCompleted(last,bmdOutputFrameFlushed);
            });
            return S_OK;
        }
        HRESULT SetScheduledFrameCompletionCallback(IDeckLinkVideoOutputCallback* next) override {
            assert(!next && callback->waitForDrain(std::chrono::milliseconds(0)));
            detached=true;
            return S_OK;
        }
        HRESULT DisableVideoOutput() override {
            assert(detached && !disabled);
            disabled=true;
            return S_OK;
        }
    } output;
    Frame frames[2];
    Playback p(60,false);
    p.output.p=&output;
    output.callback=p.callback.p;
    for (int i=0;i<2;++i) {
        p.callback->frames[i]=&frames[i];
        p.slots[i].frame.p=&frames[i];
        p.slots[i].version=p.version;
    }
    if (p.enqueue(0)!=S_OK || p.enqueue(1)!=E_FAIL) std::abort();
    p.enabled=p.attached=p.playing=true;
    if (p.shutdown()!=S_OK || !output.disabled || p.shutdown()!=S_OK) std::abort();
    output.tail.join();
    assert(p.callback->counters->flushed==1 && !p.callback->counters->failure);
    std::puts("PASS driver receives one disable after the final flush, including a rejected submission");
}

struct ScheduledOutput final : Output {
    std::mutex mutex;
    std::deque<IDeckLinkVideoFrame*> pending;
    BMDTimeValue now=0, next=0;
    enum Clock { valid, failed, stale } clock=valid;

    HRESULT ScheduleVideoFrame(IDeckLinkVideoFrame* frame,BMDTimeValue pts,BMDTimeValue duration,BMDTimeScale scale) override {
        std::lock_guard<std::mutex> lock(mutex);
        assert(scale==120000 && duration==ticks && pts==next && pts>=now);
        assert(std::find(pending.begin(),pending.end(),frame)==pending.end());
        pending.push_back(frame);
        assert(pending.size()<=maxDepth);
        next+=ticks;
        return S_OK;
    }
    HRESULT GetScheduledStreamTime(BMDTimeScale scale,BMDTimeValue* time,double* speed) override {
        std::lock_guard<std::mutex> lock(mutex);
        assert(scale==120000);
        *time=clock==stale ? 0 : now;
        *speed=1.0;
        return clock==failed ? E_FAIL : S_OK;
    }
    void complete(Completions& callback,BMDOutputFrameCompletionResult result,Clock state) {
        IDeckLinkVideoFrame* frame;
        {
            std::lock_guard<std::mutex> lock(mutex);
            assert(pending.size()>=2);
            frame=pending.front();
            pending.pop_front();
            now+=ticks;
            clock=state;
        }
        callback.ScheduledFrameCompleted(frame,result);
        // The real writer either replaces this frame, activates another slot,
        // or retires the completed tail without a submission. Advance virtual
        // time only when the hardware queue matches the reported depth.
        const double deadline=uptimeSeconds()+2;
        for (;;) {
            {
                std::lock_guard<std::mutex> lock(mutex);
                if (pending.size()==callback.counters->depth.load()) return;
            }
            if (callback.counters->failure || uptimeSeconds()>=deadline) {
                std::fputs("FAIL simulated playback stalled\n",stderr);
                std::abort();
            }
            std::this_thread::yield();
        }
    }
};

// Deterministically deliver a batch before letting the writer run again.
// Isolate late callbacks from clock skips so either alone must trigger growth.
void batchedCompletions(int rate) {
    for (bool stalled : {false,true}) {
        fbSetLowLatency(true);
        Frame frames[maxDepth];
        ScheduledOutput output;
        Playback p(rate,false);
        output.ticks=p.duration;
        p.output.p=&output;
        auto& callback=*p.callback.p;
        for (int i=0;i<maxDepth;++i) {
            callback.frames[i]=&frames[i];
            p.slots[i].frame.p=&frames[i];
            p.slots[i].version=p.version;
            if (i<2 && p.enqueue(i)!=S_OK) std::abort();
        }
        p.playing=true;
        for (int i=0;i<maxDepth;++i) p.queue.observe(0);
        while (!output.pending.empty()) {
            callback.ScheduledFrameCompleted(output.pending.front(),
                stalled ? bmdOutputFrameCompleted : bmdOutputFrameDisplayedLate);
            output.pending.pop_front();
        }
        // Two elapsed presentation boundaries, or still before the next one.
        output.now=stalled ? output.next+output.ticks : output.next-1;
        if (stalled) output.next+=2*output.ticks;
        for (int i=0;i<3;++i) {
            if (callback.acquire()!=i || p.enqueue(i)!=S_OK) std::abort();
            assert(callback.counters->depth==3);
        }
        assert(output.pending.size()==3 && callback.counters->skipped==(stalled ? 2u : 0u));
        assert(callback.counters->late==(stalled ? 0u : 2u));
    }
}

void lowHeadroom(int rate) {
    // In normal mode a host scheduling hiccup can consume most of the
    // remaining queue even when the driver has not counted any drops yet.
    fbSetLowLatency(false);
    for (auto clock : {ScheduledOutput::valid,ScheduledOutput::failed,ScheduledOutput::stale}) {
        Frame frames[maxDepth];
        ScheduledOutput output;
        Playback p(rate,false);
        output.ticks=p.duration;
        p.output.p=&output;
        auto& callback=*p.callback.p;
        auto& stats=*callback.counters;
        const auto depth=p.queue.current;
        assert(depth==(rate>30 ? 3 : 2));
        for (int i=0;i<maxDepth;++i) {
            callback.frames[i]=&frames[i];
            p.slots[i].frame.p=&frames[i];
            p.slots[i].version=p.version;
            if (i<depth && p.enqueue(i)!=S_OK) std::abort();
            p.queue.observe(0);
        }
        p.playing=true;
        output.clock=clock;
        output.now=output.next-output.ticks/4;
        // One slot is currently displaying. All others have completed late
        // on the host, but were actually displayed on time by the device.
        while (output.pending.size()>1) {
            callback.ScheduledFrameCompleted(output.pending.front(),bmdOutputFrameCompleted);
            output.pending.pop_front();
        }
        const auto wanted=depth+(clock==ScheduledOutput::valid);
        for (int i=1;i<wanted;++i) {
            assert(std::any_of(callback.free,callback.free+maxDepth,[](bool f){return f;}));
            if (p.enqueue(callback.acquire())!=S_OK) std::abort();
        }
        assert(output.pending.size()==size_t(wanted) && stats.depth==uint32_t(wanted));
        assert(stats.skipped==0 && stats.late==0 && stats.dropped==0);
        assert(output.next==output.now+output.ticks/4+(wanted-1)*output.ticks);
    }
}

void simulatedPlayback(int rate,bool low) {
    fbSetLowLatency(low);
    Frame frames[maxDepth];
    ScheduledOutput output;
    Playback p(rate,false);
    output.ticks=p.duration;
    p.output.p=&output;
    auto& callback=*p.callback.p;
    auto& stats=*callback.counters;
    const int fps=rate==5994 ? 60 : rate;
    const uint32_t normal=rate>30 ? 3 : 2;
    p.queue.prime();
    stats.depth=p.queue.current;
    const uint32_t start=(!low && rate>30) ? 4 : normal;
    assert(stats.depth==start);
    for (int i=0;i<maxDepth;++i) {
        callback.frames[i]=&frames[i];
        p.slots[i].frame.p=&frames[i];
        p.slots[i].version=p.version;
        if (i<p.queue.current && p.enqueue(i)!=S_OK) std::abort();
    }
    p.playing=true;
    std::thread writer(&Playback::run,&p);
    auto advance=[&](int count,ScheduledOutput::Clock clock=ScheduledOutput::valid) {
        for (int i=0;i<count;++i) output.complete(callback,bmdOutputFrameCompleted,clock);
    };
    advance(low ? fps/2 : fps);
    assert(stats.depth==start);
    advance(2*maxDepth);
    if (!low) {
        assert(stats.depth==normal);
        fbSetLowLatency(true);
        // A manual drain activates a six-second backoff watch. Test the
        // following independent late/drop sequence after it has expired.
        advance(6*fps+2*maxDepth);
    }
    assert(stats.depth==2);
    output.complete(callback,bmdOutputFrameDisplayedLate,ScheduledOutput::valid);
    advance(maxDepth+1);
    assert(stats.depth==2);
    output.complete(callback,bmdOutputFrameDisplayedLate,ScheduledOutput::valid);
    advance(maxDepth+1);
    assert(stats.depth==3);
    output.complete(callback,bmdOutputFrameDropped,ScheduledOutput::valid);
    advance(maxDepth+1);
    assert(stats.depth==4);
    advance(2*fps+maxDepth,ScheduledOutput::failed);
    advance(maxDepth*2,ScheduledOutput::stale);
    assert(stats.depth==4);
    advance(maxDepth*2);
    assert(stats.depth==3);
    advance(2*fps-2*maxDepth);
    assert(stats.depth==3);
    advance(maxDepth*2);
    assert(stats.depth==2);
    fbSetLowLatency(false);
    advance(2*maxDepth);
    assert(stats.depth==normal);
    fbSetLowLatency(true);
    advance(2*maxDepth);
    assert(stats.depth==2);
    {
        std::lock_guard<std::mutex> lock(callback.mutex);
        callback.stopping=true;
        callback.changed.notify_all();
    }
    writer.join();
    p.playing=false;
    assert(stats.failure==0 && stats.skipped==0 && stats.late==2 && stats.dropped==1);
    assert(output.next==output.now+2*output.ticks && output.pending.size()==2);
}

void liveReadback() {
    Configuration config;
    config.levelA=true;
    Output output;
    Status status;
    Playback playback(60,true);
    playback.status.p=&status;
    playback.config.p=&config;
    playback.output.p=&output;
    FBState s{};
    playback.enabled=playback.playing=true;
    auto verified=[&] { playback.readLive(s); return s.verified; };
    // Reproduce a driver stuck at the previous, idle Hp30 status.
    assert(!verified());
    playback.callback->counters->completed=2;
    assert(verified() && s.clockVerified && s.actualRate==60 && s.levelA);
    output.ticks=2002;
    assert(!verified() && !s.clockVerified); // 59.94 is not 60
    output.ticks=2000;
    output.running=false;
    assert(!verified());
    output.running=true;
    config.levelA=false;
    assert(!verified());
    config.levelA=true;
    status.flags=bmdDeckLinkVideoStatusPsF;
    assert(!verified() && s.psf);
    status.flags=0;
    status.mode=bmdModeHD1080i6000;
    assert(!verified());
    status.busy=bmdDevicePlaybackBusy;
    assert(!verified()); // do not replace an active 1080i report with the clock
    status.mode=bmdModeHD1080p6000;
    assert(verified() && !s.clockVerified && s.actualRate==60);
    output.mode.fields=bmdLowerFieldFirst;
    assert(!verified() && !s.progressive);
    playback.enabled=playback.playing=false;
    assert(!config.writes);
}
}

int main() {
    assert(!fbReadOutput().verified && fbReadOutput().result==FBSignalMismatch);
    liveReadback();
    releaseAfterTail();
    for (int rate : {24,30,50,5994,60}) {
        batchedCompletions(rate);
        lowHeadroom(rate);
        simulatedPlayback(rate,true);
        simulatedPlayback(rate,false);
        Mode mode;
        mode.id=modeFor(rate);
        mode.scale=rate==5994 ? 60000 : 1000*rate;
        mode.duration=rate==5994 ? 1001 : 1000;
        assert(progressiveRate(mode.id,&mode)==rate);
        mode.fields=bmdProgressiveSegmentedFrame;
        assert(!progressiveRate(mode.id,&mode));
        mode.fields=bmdUpperFieldFirst;
        assert(!progressiveRate(mode.id,&mode));
        mode.fields=bmdProgressiveFrame;
        mode.height=720;
        assert(!progressiveRate(mode.id,&mode));
        mode.height=H;
        mode.duration=rate==5994 ? 1000 : 1001;
        assert(!progressiveRate(mode.id,&mode));
        for (auto interlaced : {bmdModeHD1080i50,bmdModeHD1080i5994,bmdModeHD1080i6000}) {
            mode.id=interlaced;
            assert(!progressiveRate(mode.id,&mode));
        }

        Configuration config;
        LinkSettings link;
        assert(link.read(&config,rate) && config.writes==0);
        assert(link.apply(&config,rate));
        assert(config.levelA==(rate>30) && config.writes==(rate>30 ? 1u : 0u));
        auto writes=config.writes;
        assert(link.apply(&config,rate) && config.writes==writes);
        config.psf=true; config.rgb=true;
        config.conversion=bmdVideoOutputHardwareAnamorphic1080iUpconversion;
        assert(link.apply(&config,rate));
        assert(!config.psf && config.conversion==bmdNoVideoOutputConversion);
        assert(config.rgb==(rate<=30));
    }
    Configuration failed;
    failed.psf=true;
    failed.ignoreLevel=true; // S_OK but readback still Level B
    {
        Playback startup(60,true);
        startup.config.p=&failed;
        assert(!LinkSettings{}.apply(startup.config.p,60));
        assert(!failed.psf && !failed.levelA);
    }
    assert(failed.releases==1); // even before EnableVideoOutput
    std::puts("PASS progressive timing, stale status/clock, PsF/interlace rejection, scoped 3G Level A, partial failure");
    std::puts("PASS simulated playback, batched callbacks, clock stalls, contiguous timestamps, slot ownership, proactive normal-mode growth, recovery and live toggles");
}
