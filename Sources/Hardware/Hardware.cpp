// FrameBridge uses the Desktop Video runtime installed by Blackmagic.
#include "Hardware.h"
#include "DeckLink/DeckLinkAPI.h"
#include <dlfcn.h>
#include <memory>
#include <Accelerate/Accelerate.h>
#include <algorithm>
#include <array>
#include <atomic>
#include <chrono>
#include <cmath>
#include <ctime>
#include <cstring>
#include <mutex>
#include <thread>
#include <condition_variable>
#include <pthread.h>
#include <utility>
#include <vector>

namespace {
constexpr int W = 1920, H = 1080, stride = W * 4;
constexpr CFStringEncoding utf8 = kCFStringEncodingUTF8;
using Factory = IDeckLinkIterator*(*)();

Factory loadFactory() {
    void* lib = dlopen("/Library/Frameworks/DeckLinkAPI.framework/DeckLinkAPI", RTLD_LOCAL | RTLD_NOW);
    return lib ? reinterpret_cast<Factory>(dlsym(lib, "CreateDeckLinkIteratorInstance_0004")) : nullptr;
}
template<class T> struct Ref {
    T* p = nullptr;
    Ref() = default;
    Ref(const Ref&) = delete;
    Ref& operator=(const Ref&) = delete;
    ~Ref() { reset(); }
    void reset() { if(p) p->Release(); p = nullptr; }
    T* operator->() const { return p; }
    void** out() { return reinterpret_cast<void**>(&p); }
};

BMDDisplayMode modeFor(int rate) {
    switch(rate) {
        case 60: return bmdModeHD1080p6000;
        case 5994: return bmdModeHD1080p5994;
        case 50: return bmdModeHD1080p50;
        case 30: return bmdModeHD1080p30;
        case 24: return bmdModeHD1080p24;
        default: return bmdModeUnknown;
    }
}

// 1080p60 and 1080p59.94 both use a 3G link, but not the same clock.
// Validate the mode descriptor instead of inferring timing from callbacks.
int progressiveRate(BMDDisplayMode mode, IDeckLinkDisplayMode* description) {
    BMDTimeValue duration=0;
    BMDTimeScale scale=0;
    if (!description || description->GetDisplayMode()!=mode ||
        description->GetWidth()!=W || description->GetHeight()!=H ||
        description->GetFieldDominance()!=bmdProgressiveFrame ||
        description->GetFrameRate(&duration,&scale)!=S_OK || duration<=0 || scale<=0)
        return 0;
    for (int rate : {24,30,50,5994,60}) {
        if (modeFor(rate)==mode &&
            __int128(duration)*(rate==5994 ? 60000 : rate)==__int128(scale)*(rate==5994 ? 1001 : 1))
            return rate;
    }
    return 0;
}

// Level B can transport progressive frames, but some monitors show one
// interlaced substream. Use direct Level A mapping for 3G, leaving the
// user's 1.5G settings alone wherever they already yield progressive video.
struct LinkSettings {
    bool levelA=false, psf=false, rgb444=false;
    int64_t conversion=0, links=0;

    bool read(IDeckLinkConfiguration* config, int rate) {
        if (!config) return false;
        bool hasLevel=config->GetFlag(bmdDeckLinkConfigSMPTELevelAOutput,&levelA)==S_OK;
        return config->GetFlag(bmdDeckLinkConfigOutput1080pAsPsF,&psf)==S_OK &&
            config->GetInt(bmdDeckLinkConfigVideoOutputConversionMode,&conversion)==S_OK &&
            (rate<=30 || (hasLevel &&
                config->GetFlag(bmdDeckLinkConfig444SDIVideoOutput,&rgb444)==S_OK &&
                config->GetInt(bmdDeckLinkConfigSDIOutputLinkConfiguration,&links)==S_OK &&
                links==bmdLinkConfigurationSingleLink));
    }
    bool direct(int rate) const {
        return !psf && conversion==bmdNoVideoOutputConversion &&
            (rate<=30 || (levelA && !rgb444 && links==bmdLinkConfigurationSingleLink));
    }
    bool apply(IDeckLinkConfiguration* config, int rate) {
        if (!read(config,rate)) return false;
        if (direct(rate)) return true;
        if (conversion!=bmdNoVideoOutputConversion &&
            config->SetInt(bmdDeckLinkConfigVideoOutputConversionMode,bmdNoVideoOutputConversion)!=S_OK)
            return false;
        if (psf && config->SetFlag(bmdDeckLinkConfigOutput1080pAsPsF,false)!=S_OK) return false;
        if (rate>30) {
            if (rgb444 && config->SetFlag(bmdDeckLinkConfig444SDIVideoOutput,false)!=S_OK) return false;
            if (!levelA && config->SetFlag(bmdDeckLinkConfigSMPTELevelAOutput,true)!=S_OK) return false;
        }
        return read(config,rate) && direct(rate);
    }
};

struct Device {
    Ref<IDeckLink> card;
    Ref<IDeckLinkOutput> output;
    Ref<IDeckLinkStatus> status;
    // Keep overrides alive exactly until DisableVideoOutput. Releasing this
    // interface also rolls back partial changes on every early return.
    Ref<IDeckLinkConfiguration> config;

    void readSignal(int rate, FBState& s) {
        s.mode=s.pixel=s.flags=0;
        s.progressive=s.levelA=s.psf=s.verified=s.known=s.clockVerified=false;
        s.actualRate=0;
        if (!status.p) return;
        int64_t v=0;
        if (status->GetInt(bmdDeckLinkStatusBusy,&v)==S_OK) {
            s.known=true;
            s.flags=uint32_t(v);
        }
        if (status->GetInt(bmdDeckLinkStatusLastVideoOutputPixelFormat,&v)==S_OK)
            s.pixel=uint32_t(v);
        if (status->GetInt(bmdDeckLinkStatusCurrentVideoOutputMode,&v)==S_OK)
            s.mode=uint32_t(v);
        LinkSettings link;
        const bool validLink=link.read(config.p,rate);
        s.levelA=link.levelA;
        s.psf=link.psf;
        if (status->GetInt(bmdDeckLinkStatusCurrentVideoOutputFlags,&v)!=S_OK) return;
        s.psf=s.psf || (v & bmdDeckLinkVideoStatusPsF);
        // Idle hardware reports the configured default video standard.
        if (!(s.flags & bmdDevicePlaybackBusy) || !s.mode || s.psf) return;
        Ref<IDeckLinkDisplayMode> description;
        if (output->GetDisplayMode(s.mode,&description.p)!=S_OK) return;
        s.actualRate=progressiveRate(s.mode,description.p);
        s.progressive=s.actualRate!=0;
        s.verified=s.progressive && s.actualRate==rate && validLink && link.direct(rate);
    }

    FBState inspect(int rate) {
        FBState s = {};
        static auto factory = loadFactory();
        Ref<IDeckLinkIterator> iterator;
        if (!factory || !(iterator.p = factory())) { s.result = FBNoDriver; return s; }
        s.result = FBMissing;
        while (iterator->Next(&card.p) == S_OK) {
            CFStringRef model = nullptr;
            char name[256] = {};
            if(card->GetModelName(&model) == S_OK && model) {
                CFStringGetCString(model, name, sizeof(name), utf8);
                CFRelease(model);
            }
            if (strcmp(name, "UltraStudio Monitor 3G") == 0) break;
            card.reset();
        }
        if(!card.p) return s;
        if(card->QueryInterface(IID_IDeckLinkOutput, output.out()) != S_OK) {
            s.result = FBFailed; return s;
        }
        card->QueryInterface(IID_IDeckLinkStatus,status.out());
        card->QueryInterface(IID_IDeckLinkConfiguration,config.out());
        readSignal(rate,s);
        auto mode = modeFor(rate);
        if (mode != bmdModeUnknown) {
            auto supports=[&](BMDPixelFormat format,bool& supported) {
                BMDDisplayMode actual=bmdModeUnknown;
                s.code=output->DoesSupportVideoMode(bmdVideoConnectionSDI,mode,format,
                    bmdNoVideoOutputConversion,bmdSupportedVideoModeSDISingleLink,&actual,&supported);
                supported=s.code==S_OK && supported && actual==mode;
            };
            supports(bmdFormat8BitBGRA,s.supportsBGRA);
            supports(bmdFormat8BitYUV,s.supportsYUV);
        }
        s.result = (s.flags & bmdDevicePlaybackBusy) ? FBBusy :
                   (s.supportsYUV ? FBSuccess : FBUnsupported);
        return s;
    }
};

double uptimeSeconds() {
    // CLOCK_UPTIME_RAW is mach_absolute_time in nanoseconds, excluding sleep.
    return double(clock_gettime_nsec_np(CLOCK_UPTIME_RAW))*1e-9;
}

struct Timing {
    double capture=0, push=0, schedule=0;
    uint64_t version=0;
};

// Keep only the latest uncompressed surface, independent of the card clock.
// A static desktop must continue to produce an uninterrupted signal.
// Move the retained image and its matrix together under surfaceLock.
struct Surface {
    CVPixelBufferRef image = nullptr;
    bool bt2020 = false;
    Timing timing;
};
bool validInput(CVPixelBufferRef image) {
    return image && CVPixelBufferGetWidth(image)==W && CVPixelBufferGetHeight(image)==H &&
        CVPixelBufferGetPixelFormatType(image)==kCVPixelFormatType_32BGRA;
}
std::mutex surfaceLock;
std::condition_variable surfaceChanged;
Surface latest;
bool active = false; // protected by surfaceLock
std::mutex control;
struct LatencyMeter {
    std::mutex lock;
    FBLatency values{};
    // 1 ms bins for percentiles. Full precision for means and extremes.
    std::array<uint64_t,4097> bins{};
    double since=0;
    uint64_t lastVersion=0;

    void record(const Timing& t,double done) {
        if (!(t.capture>0 && t.capture<=t.push && t.push<=t.schedule && t.schedule<=done)) return;
        std::lock_guard<std::mutex> guard(lock);
        if (t.capture<since || t.version<=lastVersion) return;
        lastVersion=t.version;
        auto& v=values;
        ++v.count;
        v.lastMs=(done-t.capture)*1000;
        v.maxMs=std::max(v.maxMs,v.lastMs);
        ++bins[size_t(std::min(v.lastMs+0.5,double(bins.size()-1)))];
        v.meanMs+=(v.lastMs-v.meanMs)/v.count;
        v.captureToPushMs+=((t.push-t.capture)*1000-v.captureToPushMs)/v.count;
        v.pushToScheduleMs+=((t.schedule-t.push)*1000-v.pushToScheduleMs)/v.count;
        v.scheduleToCompletionMs+=((done-t.schedule)*1000-v.scheduleToCompletionMs)/v.count;
    }
    FBLatency snapshot() {
        std::lock_guard<std::mutex> guard(lock);
        auto v=values;
        if (!v.count) return v;
        uint64_t seen=0;
        for (size_t i=0;i<bins.size();++i) {
            auto previous=seen;
            seen+=bins[i];
            if (previous*2<v.count && seen*2>=v.count) v.p50Ms=double(i);
            if (seen*100>=v.count*95) { v.p95Ms=double(i); break; }
        }
        return v;
    }
    void reset() {
        std::lock_guard<std::mutex> guard(lock);
        since=uptimeSeconds(); // exclude pre-reset frames still in the SDK queue
        values={};
        bins.fill(0);
    }
};

constexpr int maxDepth=4;
std::atomic<bool> preferLowLatency{true};
struct QueueDepth {
    const bool adaptive;
    const int window, normal;
    bool low;
    int current;
    int cooldown=maxDepth, untilExpiry=0;
    int clean=0, backoff=1, recentRetirement=0;
    bool priming=false;

    int minimum() const { return low ? 2 : normal; }
    QueueDepth(int rate,int requested)
        : adaptive(requested==0),window(2*(rate==5994 ? 60 : rate)),
          normal(rate<=30 ? 2 : 3), low(preferLowLatency.load()),
          current(requested ? requested : minimum()) {}

    // At 50+ fps use one spare through startup. Normal mode starts at four
    // and drains to three. Low latency still starts at three and drains to two.
    void prime() {
        if (adaptive && normal>2 && current==minimum()) {
            ++current;
            priming=true;
        }
    }
    // Only retire a completed tail slot, leaving active indices contiguous.
    // Recover after two clean seconds. Back off on repeated instability.
    bool canRetire(int slot) const {
        const int required=priming ? (low ? window/4 : window/2) : window*backoff;
        return adaptive && current>minimum() && slot==current-1 && clean>=required;
    }
    void retired() {
        --current;
        clean=untilExpiry=0;
        recentRetirement=priming ? 0 : window*3;
        // Switching to low latency while four slots are primed takes two
        // distinct healthy intervals. Never drop two slots back to back.
        priming=priming && current>minimum();
        // A clean drain adds no queued frames. React to a loss at the
        // reduced depth immediately, even on the very first completion.
        cooldown=0;
    }
    bool observe(uint64_t late,uint64_t lost=0,bool starved=false) {
        if (!adaptive) return false;
        bool requested=preferLowLatency.load(std::memory_order_relaxed);
        if (low!=requested) {
            low=requested;
            backoff=1;
            if (priming && current==maxDepth) clean=0;
            else {
                if (low && current==normal) clean=window;
                priming=false;
            }
            if (current<minimum()) {
                ++current;
                cooldown=maxDepth;
                clean=untilExpiry=recentRetirement=0;
                return true;
            }
        }
        if (late || lost || starved) {
            clean=0;
            // A loss at the ceiling cannot trigger growth. Treat it as a
            // recovery interval rather than draining on the startup timer.
            if (current==maxDepth) priming=false;
        }
        else if (clean<window*15) ++clean;
        if (clean>=window*15) backoff=1;
        if (current>=maxDepth) return false;
        if (cooldown>0) { --cooldown; return false; }
        // A late frame was still displayed. A drop or a missed time slot
        // already interrupted playback. Multiple callbacks can arrive
        // between submissions, so preserve their counts.
        if (starved || lost || late>1 || (late && untilExpiry>0)) {
            ++current;
            priming=false;
            cooldown=maxDepth;
            untilExpiry=0;
            if (recentRetirement>0) backoff=std::min(8,backoff*2);
            recentRetirement=0;
            return true;
        }
        if (recentRetirement>0) --recentRetirement;
        if (late) untilExpiry=window;
        else if (untilExpiry>0) --untilExpiry;
        return false;
    }
};

struct Stats {
    std::atomic<uint64_t> completed{0}, late{0}, dropped{0}, flushed{0}, skipped{0}, updated{0};
    std::atomic<uint64_t> prerollDropped{0};
    uint64_t lost() const { return dropped.load()+skipped.load(); }
    std::atomic<uint32_t> failure{0};
    std::atomic<uint32_t> depth{0};
    LatencyMeter latency;
};
std::shared_ptr<Stats> stats = std::make_shared<Stats>();
constexpr size_t words = W*H/2;

// Keep the SDK callbacks independent of the session lifetime. Do not hold a
// callback lock across an SDK call, including StopScheduledPlayback.
struct Completions final : IDeckLinkVideoOutputCallback {
    std::atomic<ULONG> refs{1};
    const std::shared_ptr<Stats> counters = std::make_shared<Stats>();
    std::mutex mutex;
    std::condition_variable changed;
    IDeckLinkVideoFrame *frames[maxDepth] = {};
    Timing timings[maxDepth] = {};
    bool preroll[maxDepth] = {};
    bool free[maxDepth] = {};
    // A spare/retired slot can be neither available to the writer nor
    // owned by the driver. Track only actual submissions during shutdown.
    std::array<bool,maxDepth> inFlight{};
    bool stopping = false, stopped = false;

    HRESULT QueryInterface(REFIID iid, LPVOID* result) override {
        if (!result) return E_POINTER;
        *result = nullptr;
        const auto unknown = CFUUIDGetUUIDBytes(IUnknownUUID);
        if (memcmp(&iid,&unknown,sizeof(iid)) && memcmp(&iid,&IID_IDeckLinkVideoOutputCallback,sizeof(iid)))
            return E_NOINTERFACE;
        *result = static_cast<IDeckLinkVideoOutputCallback*>(this);
        AddRef();
        return S_OK;
    }
    ULONG AddRef() override { return ++refs; }
    ULONG Release() override {
        ULONG left = --refs;
        if (!left) delete this;
        return left;
    }
    HRESULT ScheduledFrameCompleted(IDeckLinkVideoFrame* frame,
                                    BMDOutputFrameCompletionResult result) override {
        const auto done=uptimeSeconds();
        std::lock_guard<std::mutex> guard(mutex);
        switch (result) {
            case bmdOutputFrameCompleted: ++counters->completed; break;
            case bmdOutputFrameDisplayedLate: ++counters->late; break;
            case bmdOutputFrameDropped: ++counters->dropped; break;
            case bmdOutputFrameFlushed: ++counters->flushed; break;
        }
        for (int i=0;i<maxDepth;++i) {
            if (frame==frames[i]) {
                inFlight[i]=false;
                if (result==bmdOutputFrameDropped && preroll[i]) ++counters->prerollDropped;
                if (result==bmdOutputFrameCompleted || result==bmdOutputFrameDisplayedLate)
                    counters->latency.record(timings[i],done);
                free[i]=true;
                changed.notify_one();
                return S_OK;
            }
        }
        if (!stopping) counters->failure=uint32_t(E_UNEXPECTED);
        changed.notify_all();
        return S_OK;
    }
    void stamp(int index,Timing timing,bool beforeStart=false) {
        std::lock_guard<std::mutex> guard(mutex);
        timing.schedule=uptimeSeconds();
        timings[index]=timing;
        preroll[index]=beforeStart;
        // ScheduleVideoFrame may invoke a callback before it returns.
        inFlight[index]=true;
    }
    void rejected(int index) {
        std::lock_guard<std::mutex> guard(mutex);
        inFlight[index]=false;
    }
    bool waitForDrain(std::chrono::milliseconds budget) {
        std::unique_lock<std::mutex> guard(mutex);
        return changed.wait_for(guard,budget,[this] {
            return stopped && std::none_of(inFlight.begin(),inFlight.end(),[](bool held){ return held; });
        });
    }
    void activateSpare(int index) {
        std::lock_guard<std::mutex> guard(mutex);
        free[index]=true;
        counters->depth=uint32_t(index+1);
    }
    bool retireCompleted(int index) {
        // acquire() handed the writer this slot. No other slot may be
        // awaiting recycling. A subsequent growth reuses this exact index.
        std::lock_guard<std::mutex> guard(mutex);
        if (stopping || index<2 || index>=maxDepth || counters->depth.load()!=uint32_t(index+1) ||
            std::any_of(free,free+maxDepth,[](bool ready){return ready;})) return false;
        counters->depth=uint32_t(index);
        return true;
    }
    HRESULT ScheduledPlaybackHasStopped() override {
        std::lock_guard<std::mutex> guard(mutex);
        stopped=true;
        if (!stopping) counters->failure=uint32_t(E_FAIL);
        changed.notify_all();
        return S_OK;
    }
    int acquire() {
        std::unique_lock<std::mutex> guard(mutex);
        while (!stopping && !counters->failure) {
            for (int i=0;i<maxDepth;++i) if (free[i]) {
                free[i]=false;
                return i;
            }
            if (changed.wait_for(guard,std::chrono::milliseconds(750))==std::cv_status::timeout
                && !stopping && std::none_of(free,free+maxDepth,[](bool b){return b;})) {
                counters->failure=uint32_t(E_FAIL);
                break;
            }
        }
        return -1;
    }
};

void bars(uint32_t* base, uint64_t n) {
    static const uint32_t colors[] = {0xffc0c0c0,0xffc0c000,0xff00c0c0,0xff00c000,
                                        0xffc000c0,0xffc00000,0xff0000c0,0xff141414};
    if (n==0) {
        for (int x=0;x<W;++x) base[x]=colors[x/(W/8)];
        for(int y=1;y<810;++y) memcpy(base+y*W,base,stride);
        for(int x=0;x<W;++x) base[810*W+x]=0xff000000 | ((x*255/(W-1))*0x10101);
        for(int y=811;y<940;++y) memcpy(base+y*W,base+810*W,stride);
        std::fill(base+940*W,base+H*W,0xff101619);
    }
    const int x=int((n*8)%(W-48));
    uint32_t* line=base+976*W;
    std::fill_n(line,W,0xff101619);
    std::fill_n(line+x,48,0xff42efd4);
    for(int y=977;y<1044;++y) memcpy(base+y*W,line,stride);
}

struct Slot {
    Ref<IDeckLinkMutableVideoFrame> frame;
    void* bytes = nullptr;
    uint64_t version = 0;
};

struct Playback : Device {
    Ref<Completions> callback;
    Slot slots[maxDepth];
    QueueDepth queue;
    Timing timing;
    uint64_t previousLate=0, previousLost=0;
    std::thread writer, converter;
    vImage_ARGBToYpCbCr rec709{}, rec2020{};
    std::vector<uint32_t> pixels;
    // A producer fills work without touching the scheduled picture. Only
    // the newest finished conversion is offered to the writer. Swap storage
    // and timing together, never copying from an in-flight DeckLink slot.
    std::vector<uint32_t> work, ready;
    std::mutex readyLock;
    Timing readyTiming;
    bool haveReady=false, stopConverter=false; // readyLock and surfaceLock respectively
    uint64_t version=1;
    BMDTimeValue next=0;
    // Exact frame durations, including 60000/1001. A sub-frame time base
    // prevents rounding the stream clock up to the next frame boundary.
    static constexpr BMDTimeScale scale=120000;
    const BMDTimeValue duration;
    const int requestedRate;
    const bool pattern;
    bool enabled=false, attached=false, playing=false;

    Playback(int rate,bool barsMode,int requested=0) : queue(rate,requested),
        duration(rate==5994 ? 2002 : scale/rate), requestedRate(rate), pattern(barsMode) {
        callback.p=new Completions;
        callback->counters->depth=uint32_t(queue.current);
    }
    ~Playback() { shutdown(); }

    HRESULT initializePixels(const Surface& first={}) {
        pixels.assign(pattern ? W*H : words,0x10801080);
        constexpr vImage_YpCbCrPixelRange range={16,128,235,240,235,16,240,16};
        // ITU-R BT.2020-2 NCL: Cb=(B'-Y')/1.8814, Cr=(R'-Y')/1.4746.
        // vImage uses a shared coefficient of 0.5 for B'->Cb and R'->Cr.
        constexpr float r=0.2627f, g=0.6780f, b=0.0593f;
        constexpr vImage_ARGBToYpCbCrMatrix ncl={
            r, g, b, -r/1.8814f, -g/1.8814f, 0.5f, -g/1.4746f, -b/1.4746f
        };
        auto generate=[&](const vImage_ARGBToYpCbCrMatrix* matrix,vImage_ARGBToYpCbCr& info) {
            return HRESULT(vImageConvert_ARGBToYpCbCr_GenerateConversion(matrix,&range,&info,
                kvImageARGB8888,kvImage422CbYpCrYp8,kvImageNoFlags));
        };
        auto hr=generate(kvImage_ARGBToYpCbCrMatrix_ITU_R_709_2,rec709);
        if (hr!=S_OK || pattern) return hr;
        hr=generate(&ncl,rec2020);
        if (hr!=S_OK) return hr;
        ready.resize(words);
        work.resize(words);
        if (!first.image) return S_OK;
        // Convert once before EnableVideoOutput. The first image belongs
        // only to this Playback, never to the shared live-frame mailbox.
        hr=readSurface(first,pixels.data());
        if (hr!=S_OK) return E_FAIL;
        stampPixels(first.timing);
        return S_OK;
    }
    HRESULT convert(void* input,size_t pitch,void* outputBytes,bool bt2020) {
        vImage_Buffer src={input,H,W,pitch}, dst={outputBytes,H,W,W*2};
        const uint8_t permute[]={3,2,1,0};
        return HRESULT(vImageConvert_ARGB8888To422CbYpCrYp8(&src,&dst,bt2020 ? &rec2020 : &rec709,
            permute,kvImageNoFlags));
    }
    HRESULT readSurface(const Surface& surface,void* destination) {
        auto image=surface.image;
        if (CVPixelBufferLockBaseAddress(image,kCVPixelBufferLock_ReadOnly)!=kCVReturnSuccess)
            return E_FAIL;
        auto data=CVPixelBufferGetBaseAddress(image);
        const size_t pitch=CVPixelBufferGetBytesPerRow(image);
        const HRESULT result=data && pitch>=stride ?
            convert(data,pitch,destination,surface.bt2020) : E_FAIL;
        CVPixelBufferUnlockBaseAddress(image,kCVPixelBufferLock_ReadOnly);
        return result;
    }
    void stampPixels(Timing source) {
        timing=source;
        timing.version=++version;
        ++callback->counters->updated;
    }
    // Locking an IOSurface may wait on a GPU fence. Neither this nor the
    // conversion should ever be in the path from completion to re-enqueue.
    bool convertNext() {
        Surface source;
        {
            std::unique_lock<std::mutex> lock(surfaceLock);
            surfaceChanged.wait(lock,[this]{ return stopConverter || latest.image; });
            if (stopConverter) return false;
            source=std::exchange(latest,Surface{});
        }
        const auto hr=readSurface(source,work.data());
        CVPixelBufferRelease(source.image);
        if (hr==S_OK) {
            std::lock_guard<std::mutex> guard(readyLock);
            ready.swap(work);
            readyTiming=source.timing;
            haveReady=true;
        }
        return true;
    }
    void runConverter() {
        pthread_set_qos_class_self_np(QOS_CLASS_USER_INITIATED,0);
        while (convertNext()) {}
    }
    void endConversion() {
        if (!converter.joinable()) return;
        {
            std::lock_guard<std::mutex> guard(surfaceLock);
            stopConverter=true;
        }
        surfaceChanged.notify_one();
        converter.join();
    }
    HRESULT prepare(Slot& slot) {
        if (pattern) {
            bars(pixels.data(),uint64_t(next/duration));
            return convert(pixels.data(),stride,slot.bytes,false);
        }
        {
            // Even if the converter is preempted while publishing, keep
            // scheduling the last complete image. A real black image is
            // valid content and passes through unchanged.
            std::unique_lock<std::mutex> guard(readyLock,std::try_to_lock);
            if (guard && haveReady) {
                pixels.swap(ready);
                stampPixels(readyTiming);
                haveReady=false;
            }
        }
        // Each slot caches a generation. No CPU reads from buffers in the
        // driver's possession, and a still desktop eventually costs no copies.
        if (slot.version!=version) {
            memcpy(slot.bytes,pixels.data(),words*sizeof(uint32_t));
            slot.version=version;
        }
        return S_OK;
    }
    HRESULT enqueue(int index) {
        auto& slot=slots[index];
        auto hr=prepare(slot);
        if (hr!=S_OK) return hr;
        bool starved=false;
        if (playing) {
            // If the host was preempted for the entire preroll, resume on
            // the next hardware boundary instead of submitting stale frames.
            BMDTimeValue now=0;
            double speed=0;
            if (output->GetScheduledStreamTime(scale,&now,&speed)==S_OK) {
                if (now>=next) {
                    auto missed=(now-next)/duration+1;
                    callback->counters->skipped+=uint64_t(missed);
                    next+=missed*duration;
                } else if (speed==1.0 && now>=0 && next-now<duration/2) {
                    // Less than half a frame remains. Add one spare before
                    // a missed deadline, without reporting a false drop.
                    starved=true;
                }
            }
        }
        callback->stamp(index,timing,!playing);
        hr=output->ScheduleVideoFrame(slot.frame.p,next,duration,scale);
        if (hr==S_OK) {
            next+=duration;
            if (playing && queue.adaptive) {
                auto& stats=*callback->counters;
                const auto late=stats.late.load(), lost=stats.lost();
                if (queue.observe(late-previousLate,lost-previousLost,starved))
                    callback->activateSpare(queue.current-1);
                previousLate=late;
                previousLost=lost;
            }
        } else callback->rejected(index);
        return hr;
    }
    void run() {
        pthread_set_qos_class_self_np(QOS_CLASS_USER_INTERACTIVE,0);
        for (;;) {
            int index=callback->acquire();
            if (index<0) return;
            if (queue.canRetire(index)) {
                auto& stats=*callback->counters;
                BMDTimeValue now=0;
                double speed=0;
                if (stats.late.load()==previousLate && stats.lost()==previousLost &&
                    output->GetScheduledStreamTime(scale,&now,&speed)==S_OK && speed==1.0 &&
                    now>=0 && next-now<=queue.current*duration &&
                    next-now>=(queue.current*2-3)*duration/2 && callback->retireCompleted(index)) {
                    // Let the queue drain by one frame. Do not skip a PTS or
                    // consume a fresh surface until the next completion.
                    queue.retired();
                    continue;
                }
            }
            auto hr=enqueue(index);
            if (hr!=S_OK) {
                callback->counters->failure=uint32_t(hr);
                return;
            }
        }
    }
    void readLive(FBState& s) {
        readSignal(requestedRate,s);
        // Desktop Video can keep reporting the previous idle mode and busy=0
        // throughout playback. Only use this fallback on a session that we
        // enabled, never in a probe or when the driver reports active video.
        if (!enabled || !playing || !s.known || s.flags || s.psf ||
            callback->counters->completed.load()<2 || callback->counters->failure.load()) return;
        if (s.mode==bmdModeHD1080i50 || s.mode==bmdModeHD1080i5994 || s.mode==bmdModeHD1080i6000) return;
        bool running=false;
        BMDTimeValue hardware=0,phase=0,ticks=0;
        int64_t flags=0;
        LinkSettings link;
        Ref<IDeckLinkDisplayMode> descriptor;
        if (output->IsScheduledPlaybackRunning(&running)!=S_OK || !running ||
            output->GetHardwareReferenceClock(scale,&hardware,&phase,&ticks)!=S_OK ||
            ticks!=duration || status->GetInt(bmdDeckLinkStatusCurrentVideoOutputFlags,&flags)!=S_OK ||
            (flags & bmdDeckLinkVideoStatusPsF) || !link.read(config.p,requestedRate) || !link.direct(requestedRate) ||
            output->GetDisplayMode(modeFor(requestedRate),&descriptor.p)!=S_OK ||
            progressiveRate(modeFor(requestedRate),descriptor.p)!=requestedRate) return;
        s.levelA=link.levelA;
        s.actualRate=requestedRate;
        s.progressive=s.verified=s.clockVerified=true;
    }

    HRESULT start(FBState& s,const Surface& first) {
        queue.prime();
        callback->counters->depth=uint32_t(queue.current);
        auto err=initializePixels(first);
        if (err!=S_OK) return err;
        // Reserve spares up front. Only the active slots are scheduled.
        for (int i=0;i<maxDepth;++i) {
            auto& slot=slots[i];
            auto hr=output->CreateVideoFrame(W,H,W*2,bmdFormat8BitYUV,bmdFrameFlagDefault,&slot.frame.p);
            if (hr!=S_OK) return hr;
            if (!slot.frame.p) return E_FAIL;
            hr=slot.frame->GetBytes(&slot.bytes);
            if (hr!=S_OK) return hr;
            if (!slot.bytes) return E_FAIL;
            callback->frames[i]=slot.frame.p;
        }
        // The configuration is visible to the entire device and must be
        // applied before enabling output. Recheck ownership after allocation.
        int64_t busy=0;
        if (!status.p || status->GetInt(bmdDeckLinkStatusBusy,&busy)!=S_OK) {
            s.result=FBSignalMismatch;
            return E_FAIL;
        }
        if (busy & (bmdDevicePlaybackBusy | bmdDeviceCaptureBusy)) return E_ACCESSDENIED;
        LinkSettings link;
        if (!link.apply(config.p,requestedRate)) {
            s.result=FBSignalMismatch;
            return E_FAIL;
        }
        auto hr=output->EnableVideoOutput(modeFor(requestedRate),bmdVideoOutputFlagDefault);
        if (hr!=S_OK) return hr;
        enabled=true;
        hr=output->SetScheduledFrameCompletionCallback(callback.p);
        if (hr!=S_OK) return hr;
        attached=true;
        for (int i=0;i<queue.current;++i) {
            hr=enqueue(i);
            if (hr!=S_OK) return hr;
        }
        hr=output->StartScheduledPlayback(0,scale,1.0);
        if (hr!=S_OK) return hr;
        playing=true;
        writer=std::thread(&Playback::run,this);
        if (!pattern) converter=std::thread(&Playback::runConverter,this);
        // Status can briefly lag a mode change. Keep scheduling during this
        // bounded wait, and never advertise the old/idle timing as verified.
        for (int attempt=0;attempt<=32;++attempt) {
            if (attempt) std::this_thread::sleep_for(std::chrono::milliseconds(25));
            readLive(s);
            if (s.verified) return S_OK;
        }
        s.result=FBSignalMismatch;
        return E_FAIL;
    }
    HRESULT shutdown() {
        if (!enabled) { config.reset(); return S_OK; }
        {
            std::lock_guard<std::mutex> guard(callback->mutex);
            callback->stopping=true;
            callback->changed.notify_all();
        }
        if (writer.joinable()) writer.join();
        HRESULT stop=S_OK, detach=S_OK;
        if (playing) {
            BMDTimeValue actual=0;
            stop=output->StopScheduledPlayback(0,&actual,scale);
            // Desktop Video can report playback stopped with the final
            // frame still buffered. Keep its completion callback attached
            // until the last frame returns, within the same timeout.
            if (stop==S_OK) callback->waitForDrain(std::chrono::milliseconds(75));
        }
        if (attached) detach=output->SetScheduledFrameCompletionCallback(nullptr);
        auto hr=output->DisableVideoOutput();
        enabled=false;
        config.reset();
        endConversion();
        return hr!=S_OK ? hr : (stop!=S_OK ? stop : detach);
    }
};
std::unique_ptr<Playback> session;
}

void fbSetLowLatency(bool enabled) { preferLowLatency.store(enabled); }
FBState fbInspect(int rate) { Device d; return d.inspect(rate); }
FBState fbReadOutput() {
    std::lock_guard<std::mutex> lock(control);
    FBState s={};
    if (session) session->readLive(s);
    s.result=s.verified ? FBSuccess : FBSignalMismatch;
    return s;
}
FBState fbStart(int rate,bool pattern) {
    return fbStartWithDepth(rate,pattern,0);
}
static FBState startSession(int rate,bool pattern,int depth,const Surface& first) {
    std::lock_guard<std::mutex> lock(control);
    FBState s={};
    if (session) { s.result=FBBusy; return s; }
    if (modeFor(rate)==bmdModeUnknown || (depth!=0 && (depth<2 || depth>maxDepth))) {
        s.result=FBUnsupported;
        s.code=uint32_t(E_INVALIDARG);
        return s;
    }
    try {
        auto d=std::make_unique<Playback>(rate,pattern,depth);
        s=d->inspect(rate);
        if (s.result!=FBSuccess) return s;
        s.code=uint32_t(d->start(s,first));
        if (s.code) {
            if (s.result!=FBSignalMismatch)
                s.result=s.code==uint32_t(E_ACCESSDENIED) ? FBBusy : FBFailed;
            return s;
        }
        std::atomic_store(&stats,d->callback->counters);
        session=std::move(d);
        std::lock_guard<std::mutex> guard(surfaceLock);
        active=!pattern;
    } catch (...) {
        s.result=FBFailed;
        s.code=uint32_t(E_FAIL);
    }
    return s;
}
FBState fbStartWithDepth(int rate,bool pattern,int depth) {
    return startSession(rate,pattern,depth,{});
}
FBState fbStartWithFrame(int rate,CVPixelBufferRef buffer,bool bt2020) {
    if (!validInput(buffer)) {
        FBState s{};
        s.result=FBFailed;
        s.code=uint32_t(E_INVALIDARG);
        return s;
    }
    return startSession(rate,false,0,{buffer,bt2020,{}});
}
uint32_t fbStop() {
    std::lock_guard<std::mutex> lock(control);
    if (!session) return 0;
    Surface pending;
    {
        std::lock_guard<std::mutex> guard(surfaceLock);
        active=false;
        pending=std::exchange(latest,Surface{});
    }
    if (pending.image) CVPixelBufferRelease(pending.image);
    auto hr=session->shutdown();
    session.reset();
    return uint32_t(hr);
}
void fbPush(CVPixelBufferRef buffer) {
    fbPushColor(buffer,false);
}
void fbPushColor(CVPixelBufferRef buffer,bool bt2020) {
    fbPushTimed(buffer,bt2020,0);
}
void fbPushTimed(CVPixelBufferRef buffer,bool bt2020,double captureUptimeSeconds) {
    const auto now=uptimeSeconds();
    if (!validInput(buffer)) return;
    Surface previous;
    {
        std::lock_guard<std::mutex> guard(surfaceLock);
        if (!active) return;
        previous=std::exchange(latest,Surface{CVPixelBufferRetain(buffer),bt2020,{captureUptimeSeconds,now}});
    }
    surfaceChanged.notify_one();
    if (previous.image) CVPixelBufferRelease(previous.image);
}
FBLatency fbLatency() {
    auto current=std::atomic_load(&stats);
    auto result=current->latency.snapshot();
    result.depth=current->depth.load();
    return result;
}
void fbResetLatency() { std::atomic_load(&stats)->latency.reset(); }
uint64_t fbCount() {return std::atomic_load(&stats)->completed.load();}
uint64_t fbUpdated() {return std::atomic_load(&stats)->updated.load();}
uint32_t fbFailure() {return std::atomic_load(&stats)->failure.load();}
extern "C" uint64_t fbLate() {return std::atomic_load(&stats)->late.load();}
extern "C" uint64_t fbDropped() {return std::atomic_load(&stats)->dropped.load();}
extern "C" uint64_t fbPrerollDropped() {return std::atomic_load(&stats)->prerollDropped.load();}
extern "C" uint64_t fbFlushed() {return std::atomic_load(&stats)->flushed.load();}
extern "C" uint64_t fbSkipped() {return std::atomic_load(&stats)->skipped.load();}
