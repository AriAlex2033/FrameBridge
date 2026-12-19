// Offline tests. Build only this file, no DeckLink runtime or monitor needed.
// xcrun clang++ -std=c++17 -O2 -ISources/Hardware/include Tests/PlaybackTiming.cpp -framework Accelerate -framework CoreFoundation -framework CoreVideo -framework CoreMedia -o /tmp/PlaybackTiming
#include "../Sources/Hardware/Hardware.cpp"
#include <CoreMedia/CoreMedia.h>
#include <cstdio>
#include <cstdlib>

namespace {
void check(bool ok,const char* what) {
    if (!ok) {
        std::fprintf(stderr,"FAIL %s\n",what);
        std::exit(1);
    }
}

void checkDepth() {
    for (int rate : {24,30,50,5994,60}) {
        Playback output(rate,false);
        check(output.duration*(rate==5994 ? 60000 : rate)==
              output.scale*(rate==5994 ? 1001 : 1),"exact rational frame duration");
        auto& q=output.queue;
        int starting=2;
        check(q.current==starting,"starting depth");
        for (int i=0;i<maxDepth;++i) check(!q.observe(1),"ignore preroll");
        check(!q.observe(1),"ignore isolated late display");
        for (int i=0;i<q.window;++i) check(!q.observe(0),"stable output");
        check(!q.observe(1),"old late display expired");
        check(q.observe(1) && q.current==starting+1,"clustered late displays add one buffer");
        for (int i=0;i<maxDepth;++i) check(!q.observe(1,1),"growth cooldown");
        for (int i=0;i<30;++i) q.observe(1);
        check(q.current==4,"upper bound");
        for (int i=0;i<q.window-1;++i) q.observe(0);
        check(!q.canRetire(3),"hold until clean interval");
        q.observe(0);
        check(q.canRetire(3) && !q.canRetire(2),"only highest completed slot can retire");
        q.retired();
        check(q.current==3 && !q.canRetire(2),"drain only one slot");
        check(q.observe(0,1) && q.current==4 && q.backoff==2,"first loss after drain backs off immediately");
        for (int i=0;i<q.window;++i) q.observe(0);
        check(!q.canRetire(3),"longer recovery");
        for (int i=0;i<q.window;++i) q.observe(0);
        check(q.canRetire(3),"clean recovery from max");
        q.retired();
        for (int i=0;i<2*q.window;++i) q.observe(0);
        check(q.canRetire(2),"clean recovery to minimum");
        q.retired();
        check(q.current==2 && !q.canRetire(1),"never shrink to a single frame");
        fbSetLowLatency(false);
        check(q.observe(0)==(rate>30),"live switch to normal");
        check(q.current==(rate>30?3:2),"normal default at rate");
        fbSetLowLatency(true);
        q.observe(0);
        check(q.canRetire(2)==(rate>30),"live switch to low latency");
        QueueDepth warm(rate,0);
        warm.prime();
        check(warm.current==(rate>30 ? 3 : 2),"safe initial preroll");
        for (int i=0;i<warm.window/4;++i) warm.observe(0);
        check(warm.canRetire(2)==(rate>30),"shed preroll after half a second");
        if (rate>30) warm.retired();
        check(warm.observe(2) && warm.current==3,"two callbacks before one submission count separately");
        for (int fixed : {2,3,4}) {
            QueueDepth locked(rate,fixed);
            for (int i=0;i<300;++i) check(!locked.observe(2,1),"fixed queue remains fixed");
            check(locked.current==fixed && !locked.canRetire(fixed-1),"manual override");
        }
    }
}

void checkNormalPreroll() {
    for (int rate : {24,30,50,5994,60}) {
        fbSetLowLatency(false);
        for (int fixed : {2,3,4}) {
            QueueDepth pinned(rate,fixed);
            pinned.prime();
            check(pinned.current==fixed && !pinned.priming,"preroll respects fixed depth");
        }
        QueueDepth q(rate,0);
        q.prime();
        q.prime();
        if (rate<=30) {
            check(q.current==2 && !q.priming,"low rates keep two slots");
            continue;
        }
        const int fps=rate==5994 ? 60 : rate;
        check(q.current==4 && q.priming,"normal high rate starts with full preroll");
        for (int i=1;i<fps;++i) check(!q.observe(0),"stable startup");
        check(!q.canRetire(3),"retain fourth slot until one clean second");
        q.observe(0);
        check(q.canRetire(3) && !q.canRetire(2),"only fourth slot drains");
        q.retired();
        for (int i=0;i<3*fps;++i) q.observe(0);
        check(q.current==3 && !q.canRetire(2),"normal depth holds after startup");
        for (int fault : {0,1,2}) {
            QueueDepth busy(rate,0);
            busy.prime();
            check(!busy.observe(fault==0,fault==1,fault==2) && !busy.priming,
                  "fault at maximum depth cancels accelerated drain");
            for (int i=1;i<2*fps;++i) busy.observe(0);
            check(!busy.canRetire(3),"hold full queue through recovery period");
            busy.observe(0);
            check(busy.canRetire(3),"recover after two healthy seconds");
        }
        QueueDepth changed(rate,0);
        changed.prime();
        for (int i=1;i<fps;++i) changed.observe(0);
        fbSetLowLatency(true);
        for (int tail : {3,2}) {
            for (int i=1;i<fps/2;++i) changed.observe(0);
            check(!changed.canRetire(tail),"independent clean interval per startup slot");
            changed.observe(0);
            check(changed.canRetire(tail),"safe live switch during startup");
            changed.retired();
        }
        check(changed.current==2 && !changed.priming,"low latency settled after live switch");
    }
    fbSetLowLatency(true);
}

void checkDistribution() {
    LatencyMeter meter;
    for (uint64_t i=1;i<=100;++i) {
        const Timing t{1,1.00025,1.00075,i};
        meter.record(t,1+double(i)/1000);
        meter.record(t,99); // repeats do not skew statistics
    }
    auto v=meter.snapshot();
    check(v.count==100 && v.p50Ms==50 && v.p95Ms==95,"nearest-rank percentiles");
    check(std::abs(v.meanMs-50.5)<1e-6 && std::abs(v.maxMs-100)<1e-6,"mean and extreme");
    check(std::abs(v.captureToPushMs-0.25)<1e-6 && std::abs(v.pushToScheduleMs-0.5)<1e-6 &&
          std::abs(v.scheduleToCompletionMs-49.75)<1e-6,"stage averages");
}

// Only the identity of this mock is used by ScheduledFrameCompleted.
struct Frame final : IDeckLinkVideoFrame {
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
};

void checkShutdownDrain() {
    using namespace std::chrono_literals;
    Frame frames[maxDepth];
    for (bool stopFirst : {false,true}) {
        Completions callback;
        for (int i=0;i<maxDepth;++i) callback.frames[i]=&frames[i];
        // One dropped preroll, one submission rejected by the driver,
        // one unallocated spare, and one tail frame still in flight.
        callback.stamp(0,{},true);
        callback.stamp(1,{});
        callback.stamp(2,{});
        callback.rejected(2);
        callback.ScheduledFrameCompleted(&frames[0],bmdOutputFrameDropped);
        callback.stopping=true;
        auto tail=[&]{callback.ScheduledFrameCompleted(&frames[1],bmdOutputFrameFlushed);};
        auto stopped=[&]{callback.ScheduledPlaybackHasStopped();};
        if (stopFirst) stopped(); else tail();
        check(!callback.waitForDrain(0ms),"neither stop nor tail alone releases the device");
        if (stopFirst) tail(); else stopped();
        check(callback.waitForDrain(0ms),"stop and tail in either order complete shutdown");
        check(callback.counters->flushed==1 && callback.counters->prerollDropped==1,
              "flushed and dropped frames both return their slots");
    }
    Completions lost;
    lost.stopping=true;
    lost.frames[0]=&frames[0];
    lost.stamp(0,{});
    lost.ScheduledPlaybackHasStopped();
    check(!lost.waitForDrain(2ms),"a missing driver callback must not hang shutdown");
    std::thread late([&]{
        std::this_thread::sleep_for(3ms);
        lost.ScheduledFrameCompleted(&frames[0],bmdOutputFrameDisplayedLate);
    });
    check(lost.waitForDrain(500ms),"delayed final callback wakes the shutdown waiter");
    late.join();
    puts("PASS stopped before/after tail, rejected submission, delayed flush and bounded shutdown");
}

void checkHandoff() {
    Playback output(30,false);
    check(output.initializePixels()==S_OK,"conversion setup");
    auto& callback=*output.callback.p;
    std::atomic_store(&stats,callback.counters);
    Frame frames[maxDepth];
    std::vector<uint8_t> bytes(W*H*2);
    for (int i=0;i<maxDepth;++i) {
        output.slots[i].bytes=bytes.data();
        callback.frames[i]=&frames[i];
    }
    CVPixelBufferRef buffer=nullptr;
    check(CVPixelBufferCreate(nullptr,W,H,kCVPixelFormatType_32BGRA,nullptr,&buffer)==kCVReturnSuccess,
          "create synthetic CVPixelBuffer");
    check(CVPixelBufferLockBaseAddress(buffer,0)==kCVReturnSuccess,"lock CVPixelBuffer");
    memset(CVPixelBufferGetBaseAddress(buffer),0,H*CVPixelBufferGetBytesPerRow(buffer));
    CVPixelBufferUnlockBaseAddress(buffer,0);
    auto stamp=[&](int index) {
        if (latest.image) check(output.convertNext(),"convert newest capture");
        check(output.prepare(output.slots[index])==S_OK,"prepare a scheduled slot");
        callback.stamp(index,output.timing);
    };
    auto complete=[&](int index,BMDOutputFrameCompletionResult result) {
        callback.ScheduledFrameCompleted(&frames[index],result);
        check(callback.acquire()==index,"completed slot is recyclable");
    };
    auto now=[] {
        return CMTimeGetSeconds(CMClockGetTime(CMClockGetHostTimeClock()));
    };
    active=true;
    const double before=uptimeSeconds();
    const double pts=now();
    check(before-1e-6<=pts && pts<=uptimeSeconds()+1e-6,"Core Media and monotonic host clock agree");
    fbPushTimed(buffer,false,pts-0.4);
    fbPushTimed(buffer,false,pts-0.010); // replace both the pixel buffer and its timestamp
    stamp(0);
    check(callback.timings[0].capture==pts-0.010,"newest pending capture wins");
    stamp(1);
    fbPushTimed(buffer,true,now());
    stamp(2);
    check(callback.timings[2].version!=callback.timings[0].version,"independent in-flight stamps");
    complete(0,bmdOutputFrameCompleted);
    complete(1,bmdOutputFrameCompleted); // repeated static surface
    complete(2,bmdOutputFrameDropped);
    check(fbDropped()==1 && fbPrerollDropped()==0,"live loss is distinct from preroll");
    callback.stamp(2,output.timing,true);
    complete(2,bmdOutputFrameDropped);
    check(fbDropped()==2 && fbPrerollDropped()==1,"include startup drops in the session total");
    stamp(2);
    complete(2,bmdOutputFrameDropped);
    check(fbDropped()==3 && fbPrerollDropped()==1,"a recycled slot is no longer preroll");
    check(fbLatency().count==1 && fbLatency().depth==2,"count first actual display only");
    check(fbLatency().lastMs>=9.999,"timestamp from the matching slot");
    stamp(0);
    complete(0,bmdOutputFrameDisplayedLate); // first actual display after a drop
    check(fbLatency().count==2,"late but displayed");
    fbPushTimed(buffer,false,now());
    stamp(1);
    fbResetLatency();
    complete(1,bmdOutputFrameCompleted);
    check(fbLatency().count==0,"exclude warmup frame after reset");
    for (double invalid : {0.0,-1.0,std::nan(""),now()+60}) {
        fbPushTimed(buffer,false,invalid);
        stamp(1);
        complete(1,bmdOutputFrameCompleted);
    }
    fbPush(buffer);
    stamp(0);
    complete(0,bmdOutputFrameCompleted);
    fbPushTimed(buffer,false,now());
    stamp(0);
    complete(0,bmdOutputFrameFlushed);
    check(fbLatency().count==0,"ignore invalid, legacy, and flushed samples");
    callback.activateSpare(2);
    check(!callback.retireCompleted(2),"never park pending slot");
    check(callback.acquire()==2 && fbLatency().depth==3,"activate spare without stopping playback");
    check(callback.retireCompleted(2) && fbLatency().depth==2,"park tail after completion");
    check(!callback.retireCompleted(1),"reject underflow");
    callback.activateSpare(2);
    check(callback.acquire()==2,"same tail can safely return");
    fbPushTimed(buffer,false,now());
    stamp(2);
    complete(2,bmdOutputFrameCompleted);
    auto v=fbLatency();
    check(v.count==1 && std::abs(v.captureToPushMs+v.pushToScheduleMs+v.scheduleToCompletionMs-v.meanMs)<1e-6,
          "stage durations sum to end-to-end time");
    active=false;
    CVPixelBufferRelease(buffer);
}
}

int main() {
    checkDepth();
    checkNormalPreroll();
    checkDistribution();
    checkShutdownDrain();
    checkHandoff();
    std::puts("PASS adaptive/fixed depth, four-slot startup, live preference and recovery, host PTS, simulated completion, drop/repeat/reset, stages and percentiles");
}
