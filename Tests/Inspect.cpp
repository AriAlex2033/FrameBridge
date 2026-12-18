#include "../Sources/Hardware/DeckLink/DeckLinkAPI.h"
#include <dlfcn.h>
#include <cstring>
#include <cstdio>
int main(){
    auto path=dlopen("/Library/Frameworks/DeckLinkAPI.framework/DeckLinkAPI",RTLD_NOW);
    if(!path) return 1;
    auto make=(IDeckLinkIterator*(*)())dlsym(path,"CreateDeckLinkIteratorInstance_0004");
    if(!make) return 2;
    auto it=make(); if(!it) return 3;
    IDeckLink* card=nullptr;
    while(it->Next(&card)==S_OK){
        CFStringRef model=nullptr;
        bool match=false;
        if(card->GetModelName(&model)==S_OK && model){
            match=CFEqual(model,CFSTR("UltraStudio Monitor 3G"));
            CFRelease(model);
        }
        if(!match){card->Release();continue;}
        IDeckLinkStatus* status=nullptr; IDeckLinkConfiguration* config=nullptr;
        if(card->QueryInterface(IID_IDeckLinkStatus,(void**)&status)==S_OK){
            int64_t value=0;
            if(status->GetInt(bmdDeckLinkStatusLastVideoOutputPixelFormat,&value)==S_OK) printf("last pixel format=0x%08x\n",(unsigned)value);
            if(status->GetInt(bmdDeckLinkStatusCurrentVideoOutputFlags,&value)==S_OK) printf("current flags=%llu\n",value);
            unsigned char edid[4096]={};
            uint32_t size=sizeof edid;
            auto hr=status->GetBytes(bmdDeckLinkStatusReceivedEDID,edid,&size);
            printf("EDID result=%08x bytes=%u\n",(unsigned)hr,size);
            if(!hr && size>=128 && size<=sizeof edid && edid[1]==255) {
                for(int k=54;k<=108;k+=18) if(!edid[k] && !edid[k+1] && edid[k+3]==0xfc)
                    printf("model=%.13s\n",edid+k+5);
                printf("preferred mode=%dx%d\n",edid[56]+((edid[58]&240)<<4),edid[59]+((edid[61]&240)<<4));
                if(size>=256 && edid[128]==2) {
                    for(int i=132;i<128+edid[130];) {
                        int count=edid[i]&31;
                        if((edid[i]>>5)==2) {printf("CTA video modes:");for(int j=1;j<=count;j++) printf(" %d",edid[i+j]&127);puts("");}
                        i+=count+1;
                    }
                }
            }
            status->Release();
        }
        if(card->QueryInterface(IID_IDeckLinkConfiguration,(void**)&config)==S_OK){
            int64_t value=0; bool enabled=false;
            if(!config->GetInt(bmdDeckLinkConfigVideoOutputConnection,&value))printf("connections=%lld\n",value);
            if(!config->GetFlag(bmdDeckLinkConfigSMPTELevelAOutput,&enabled))printf("3G level A=%d\n",enabled);
            if(!config->GetFlag(bmdDeckLinkConfigOutput1080pAsPsF,&enabled))printf("PsF=%d\n",enabled);
            config->Release();
        }
        card->Release();
    }
    it->Release();
}
