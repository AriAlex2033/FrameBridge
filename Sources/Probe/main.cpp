#include "Hardware.h"
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <chrono>
#include <thread>
#include <csignal>
using namespace std::chrono;
static volatile sig_atomic_t stopping=0;
void cancel(int){stopping=1;}
void show(const char* label,FBState s) {
    const char* names[]={"free","driver-missing","device-missing","busy","unsupported","failure","signal-mismatch"};
    const bool live=!strcmp(label,"active") || !strcmp(label,"final");
    printf("%lld %s %s status=%s flags=%u %s=%c%c%c%c pixel=%08x hr=%08x",
        duration_cast<milliseconds>(system_clock::now().time_since_epoch()).count(),label,
        live && s.result==FBSuccess ? "playing" : names[s.result],s.known?"known":"unknown",s.flags,
        s.clockVerified ? "cached-mode" : "mode",s.mode?s.mode>>24:'-',s.mode?(s.mode>>16)&255:'-',
        s.mode?(s.mode>>8)&255:'-',s.mode?s.mode&255:'-',s.pixel,s.code);
    if(!live) printf(" BGRA=%d 2vuy=%d",s.supportsBGRA,s.supportsYUV);
    puts("");
    if(s.actualRate || s.result==FBSignalMismatch)
        printf("readback=%d progressive=%d psf=%d levelA=%d verified=%d source=%s\n",
               s.actualRate,s.progressive,s.psf,s.levelA,s.verified,s.clockVerified?"session-clock":"status");
    fflush(stdout);
}
int main(int argc,char** argv) {
    signal(SIGINT,cancel); signal(SIGTERM,cancel);
    int seconds=argc>2?atoi(argv[2]):5,rate=argc>3?atoi(argv[3]):60;
    if(seconds<1 || seconds>600) return 1;
    auto state=fbInspect(rate);
    show("inspect",state);
    if(argc==1 || !strcmp(argv[1],"status")) return state.result;
    auto start=steady_clock::now();
    if(!strcmp(argv[1],"watch")) {
        while(!stopping && steady_clock::now()-start<std::chrono::seconds(seconds)) {
            auto s=fbInspect(rate);
            if(state.pixel!=s.pixel || state.flags!=s.flags || state.mode!=s.mode || state.result!=s.result) show("change",s);
            state=s;
            std::this_thread::sleep_for(milliseconds(100));
        }
        return 0;
    }
    if(strcmp(argv[1],"bars")) return 1;
    state=fbStart(rate,true);
    if(state.result!=FBSuccess) {show("declined",state);return state.result;}
    start=steady_clock::now();
    for(int n=0;n<seconds*10 && !stopping && !fbFailure();n++) {
        std::this_thread::sleep_until(start+milliseconds(100*(n+1)));
        if(n==4) show("active",fbReadOutput());
    }
    auto live=fbReadOutput();
    show("final",live);
    auto frames=fbCount(); auto dt=duration<double>(steady_clock::now()-start).count();
    auto stopTime=steady_clock::now();
    auto result=fbStop();
    auto durationMs=duration<double,std::milli>(steady_clock::now()-stopTime).count();
    printf("late=%llu dropped=%llu skipped=%llu flushed=%llu releaseMs=%.1f\n",
        fbLate(),fbDropped(),fbSkipped(),fbFlushed(),durationMs);
    printf("rate=%d frames=%llu seconds=%.3f fps=%.2f error=%08x disable=%08x\n",rate,frames,dt,frames/dt,fbFailure(),result);
    show("released",fbInspect(rate));
    return (result || fbFailure() || !frames || !live.verified || live.actualRate!=rate)?6:0;
}
