// Build this test alone. Including the implementation exposes its private
// CPU path without adding test-only symbols to the Swift-facing API.
// xcrun clang++ -std=c++17 -O2 -ISources/Hardware/include Tests/VideoLevels.cpp -framework Accelerate -framework CoreVideo -framework CoreFoundation -o /tmp/VideoLevels
#include "../Sources/Hardware/Hardware.cpp"
#include <cmath>
#include <cstdio>
#include <cstdlib>
#include <future>

namespace {
void check(bool ok,const char* message) {
    if (!ok) {
        std::fprintf(stderr,"FAIL %s\n",message);
        std::exit(1);
    }
}

struct RGB { int r,g,b; };
constexpr RGB colors[]={
    {255,0,0},{0,255,0},{0,0,255},{0,255,255},{255,0,255},{255,255,0},
    {192,0,0},{0,192,0},{0,0,192},{83,146,221}
};
constexpr int rows=256+int(std::size(colors));
RGB sample(int row) {
    return row<256 ? RGB{row,row,row} : colors[row-256];
}

// Uniform rows avoid mixing distinct colors in the 4:2:2 chroma filter.
CVPixelBufferRef makeImage(bool reverse) {
    CVPixelBufferRef image=nullptr;
    check(CVPixelBufferCreate(nullptr,W,H,kCVPixelFormatType_32BGRA,nullptr,&image)==kCVReturnSuccess,
          "CVPixelBufferCreate");
    check(CVPixelBufferLockBaseAddress(image,0)==kCVReturnSuccess,"lock source");
    auto base=static_cast<uint8_t*>(CVPixelBufferGetBaseAddress(image));
    for (int y=0;y<H;++y) {
        auto c=sample((reverse ? H-1-y : y)%rows);
        auto line=reinterpret_cast<uint32_t*>(base+y*CVPixelBufferGetBytesPerRow(image));
        std::fill_n(line,W,0xff000000u | (c.r<<16) | (c.g<<8) | c.b);
    }
    CVPixelBufferUnlockBaseAddress(image,0);
    return image;
}

// Independent normalized R'G'B' reference, rounded to video-range codes.
// Accelerate uses fixed-point arithmetic, so interior codes may differ by 1.
void verify(const uint8_t* pair,RGB c,bool bt2020) {
    const double kr=bt2020 ? 0.2627 : 0.2126;
    const double kb=bt2020 ? 0.0593 : 0.0722;
    const double y=(kr*c.r+(1-kr-kb)*c.g+kb*c.b)/255.0;
    const long Y=std::lround(16+219*y);
    const long Cb=std::lround(128+112*(c.b/255.0-y)/(1-kb));
    const long Cr=std::lround(128+112*(c.r/255.0-y)/(1-kr));
    const bool neutral=c.r==c.g && c.g==c.b;
    const int yTol=neutral && (c.r==0 || c.r==255) ? 0 : 1;
    const int cTol=neutral ? 0 : 1;
    if (pair[1]!=pair[3] || pair[1]<16 || pair[1]>235 || pair[0]<16 || pair[0]>240 ||
        pair[2]<16 || pair[2]>240 || std::abs(pair[1]-Y)>yTol ||
        std::abs(pair[0]-Cb)>cTol || std::abs(pair[2]-Cr)>cTol) {
        std::fprintf(stderr,"FAIL BT.%s RGB(%d,%d,%d) expected 2vuy %ld %ld %ld %ld got %u %u %u %u\n",
            bt2020 ? "2020" : "709",c.r,c.g,c.b,Cb,Y,Cr,Y,pair[0],pair[1],pair[2],pair[3]);
        std::exit(1);
    }
}
void verifyImage(const uint8_t* bytes,bool bt2020) {
    std::printf("BT.%s Y/Cb/Cr [black white R G B]",bt2020 ? "2020 NCL" : "709");
    int previous=0;
    for (int y=0;y<H;++y) {
        const uint8_t* line=bytes+y*W*2;
        for (int x=0;x<W;x+=2) verify(line+x*2,sample(y%rows),bt2020);
        if (y<256) {
            check(line[1]>=previous,"non-monotonic gray ramp");
            previous=line[1];
        }
        if (y==0 || (y>=255 && y<=258)) std::printf(" %u/%u/%u",line[1],line[0],line[2]);
    }
    std::puts("");
}

void checkPreroll() {
    CVPixelBufferRef wrong=nullptr;
    check(CVPixelBufferCreate(nullptr,W/2,H,kCVPixelFormatType_32BGRA,nullptr,&wrong)==kCVReturnSuccess,
          "create invalid-size input");
    check(!validInput(wrong),"invalid first frame rejected");
    CVPixelBufferRelease(wrong);
    for (bool bt2020 : {false,true}) {
        Playback output(60,false);
        auto image=makeImage(false);
        check(validInput(image) && output.initializePixels({image,bt2020,{}})==S_OK,"seed preroll");
        CVPixelBufferRelease(image);
        output.queue.prime();
        std::vector<uint8_t> bytes(W*H*2);
        for (int i=0;i<output.queue.current;++i) {
            auto& slot=output.slots[i];
            std::fill(bytes.begin(),bytes.end(),0);
            slot.bytes=bytes.data();
            check(output.prepare(slot)==S_OK,"preroll slot");
            verify(bytes.data()+256*W*2,colors[0],bt2020);
        }
        check(output.callback->counters->updated==1 && !active && !latest.image,
              "one conversion, no shared image during preroll");
    }
    Playback next(60,false);
    check(next.initializePixels()==S_OK && next.callback->counters->updated==0 &&
          std::all_of(next.pixels.begin(),next.pixels.end(),[](uint32_t p){return p==0x10801080;}),
          "no previous image in new session");
    std::puts("PASS all preroll slots use this session's first image, both matrices, no image carried over");
}

void checkInterruptedConversion() {
    auto first=makeImage(false);
    auto second=makeImage(true);
    Playback output(60,false);
    check(output.initializePixels({first,false,{1,2}})==S_OK,"seed last good picture");
    CVPixelBufferRef black=nullptr;
    check(CVPixelBufferCreate(nullptr,W,H,kCVPixelFormatType_32BGRA,nullptr,&black)==kCVReturnSuccess,
          "create black scene");
    check(CVPixelBufferLockBaseAddress(black,0)==kCVReturnSuccess,"lock black scene");
    auto base=static_cast<uint8_t*>(CVPixelBufferGetBaseAddress(black));
    for (int y=0;y<H;++y) {
        auto line=reinterpret_cast<uint32_t*>(base+y*CVPixelBufferGetBytesPerRow(black));
        std::fill_n(line,W,0xff000000u);
    }
    CVPixelBufferUnlockBaseAddress(black,0);

    active=true;
    Slot slot;
    std::vector<uint32_t> frame(words);
    slot.bytes=frame.data();
    check(output.prepare(slot)==S_OK,"first complete picture");
    const auto seed=frame;
    fbPushTimed(second,true,3);
    check(output.prepare(slot)==S_OK && frame==seed && output.timing.capture==1,
          "a pending surface cannot block or replace the seed");
    check(output.convertNext(),"publish second image");
    {
        // A stalled producer can be preempted even while flipping the mailbox.
        // Schedule on a fresh slot to exercise a full repeat of cached pixels.
        std::lock_guard<std::mutex> held(output.readyLock);
        slot.version=0;
        std::fill(frame.begin(),frame.end(),0);
        auto writer=std::async(std::launch::async,[&]{ return output.prepare(slot); });
        check(writer.wait_for(std::chrono::seconds(1))==std::future_status::ready &&
              writer.get()==S_OK && frame==seed && output.timing.capture==1,
              "writer keeps complete picture while conversion is stalled");
    }
    check(output.prepare(slot)==S_OK && frame!=seed && output.timing.capture==3,
          "adopt the new image and timestamp in the first available slot");
    verify(reinterpret_cast<uint8_t*>(frame.data())+(H-1-256)*W*2,colors[0],true);

    auto send=[&](CVPixelBufferRef image,int time) {
        fbPushTimed(image,false,time);
        check(output.convertNext(),"convert live image");
    };
    // Two completed conversions with no intervening display should use the
    // newest. Preserve an actual single-frame cut to black and a longer one.
    send(second,4);
    send(first,5);
    check(output.prepare(slot)==S_OK && frame==seed && output.timing.capture==5,
          "latest conversion wins with matching timestamp");
    for (int count : {1,4}) {
        for (int i=0;i<count;++i) {
            send(black,10*count+i);
            check(output.prepare(slot)==S_OK &&
                  std::all_of(frame.begin(),frame.end(),[](uint32_t p){return p==0x10801080;}),
                  "legitimate black content survives");
        }
        send(first,10*count+count);
        check(output.prepare(slot)==S_OK && frame==seed,"first frame after black cut");
    }
    active=false;
    CVPixelBufferRelease(black);
    CVPixelBufferRelease(first);
    CVPixelBufferRelease(second);
    std::puts("PASS blocked producer, complete frame reuse, matching timestamps and legal black cuts");
}
}

int main() {
    // No fbStart, device discovery, driver loading, playback or SDK calls.
    checkPreroll();
    checkInterruptedConversion();
    Playback output(60,false);
    check(output.initializePixels()==S_OK,"initialize matrices");
    std::vector<uint8_t> bytes(W*H*2), copy(bytes.size());
    Slot slot, repeated;
    slot.bytes=bytes.data();
    repeated.bytes=copy.data();
    auto image=makeImage(false);
    auto inverse=makeImage(true);
    active=true;
    for (bool bt2020 : {false,true,false}) {
        // Replace an unconsumed frame, including its different matrix.
        fbPushColor(inverse,!bt2020);
        if (bt2020) fbPushColor(image,true);
        else fbPush(image);
        check(output.convertNext(),"convert newest source");
        check(output.prepare(slot)==S_OK,"prepare source");
        verifyImage(bytes.data(),bt2020);
        check(output.prepare(repeated)==S_OK && bytes==copy,"repeat cached frame");
    }
    check(output.callback->counters->updated==3,"count each consumed source only once");

    // Two immutable source images have different row orders and different
    // matrices. Identify the image by its first row and verify its red row.
    std::atomic<bool> done{false};
    output.converter=std::thread(&Playback::runConverter,&output);
    std::thread producer([&] {
        while (!done) {
            fbPush(image);
            std::this_thread::yield();
            fbPushColor(inverse,true);
            std::this_thread::yield();
        }
    });
    int observed[2]={};
    auto deadline=std::chrono::steady_clock::now()+std::chrono::seconds(3);
    while ((observed[0]<8 || observed[1]<8) && std::chrono::steady_clock::now()<deadline) {
        auto generation=slot.version;
        check(output.prepare(slot)==S_OK,"concurrent prepare");
        if (slot.version==generation) continue;
        bool flipped=bytes[1]!=16;
        verify(bytes.data()+(flipped ? H-1-256 : 256)*W*2,colors[0],flipped);
        ++observed[flipped];
    }
    done=true;
    producer.join();
    output.endConversion();
    check(observed[0]>=8 && observed[1]>=8,"both sources consumed");
    if (latest.image) CVPixelBufferRelease(std::exchange(latest,Surface{}).image);
    active=false;
    CVPixelBufferRelease(image);
    CVPixelBufferRelease(inverse);

    Playback pattern(60,true);
    check(pattern.initializePixels()==S_OK && pattern.prepare(slot)==S_OK,"test pattern");
    verify(bytes.data()+1320*2,{192,0,0},false);
    verify(bytes.data()+810*W*2,{0,0,0},false);
    // The gradient's final 4:2:2 pair contains RGB 254 followed by 255.
    const uint8_t* end=bytes.data()+(810*W+W-2)*2;
    check(end[0]==128 && end[1]==234 && end[2]==128 && end[3]==235,"gradient endpoint");
    std::printf("PASS 256 gray codes, 10 colors, cache, pattern, concurrent 709/2020 frames %d/%d\n",
                observed[0],observed[1]);
}
