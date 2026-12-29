// Copies many small tiles into a texture, as Blood does with letters, and counts wrong pixels.
#import <Foundation/Foundation.h>
#import <Metal/Metal.h>
#define S 1024
#define N 600
static uint8_t want[S*S];
typedef struct { uint32_t x,y,w,h,off,row; } T;
static void go(id<MTLDevice> d, id<MTLCommandQueue> q, const char *name, uint32_t rowAlign, uint32_t offAlign, int evenPos) {
    memset(want,0,sizeof want); srand(7);
    static T t[N]; uint32_t x=4,y=4,sh=0,used=0;
    for (int i=0;i<N;i++) { uint32_t w=1+rand()%14,h=1+rand()%16;
        if (x+w+8>=S){x=4;y+=sh+1;if(evenPos)y=(y+3)&~3u;sh=0;}
        uint32_t row=(w+rowAlign-1)/rowAlign*rowAlign; used=(used+offAlign-1)/offAlign*offAlign;
        t[i]=(T){x,y,w,h,used,row}; used+=row*h; x+=w+1; if(evenPos)x=(x+3)&~3u; if(h>sh)sh=h; }
    id<MTLBuffer> b=[d newBufferWithLength:used+4096 options:MTLResourceStorageModeShared]; uint8_t *p=b.contents; memset(p,0x55,b.length);
    for (int i=0;i<N;i++) for (uint32_t r=0;r<t[i].h;r++) for (uint32_t c=0;c<t[i].w;c++) { uint8_t v=1+rand()%255; p[t[i].off+r*t[i].row+c]=v; want[(t[i].y+r)*S+t[i].x+c]=v; }
    MTLTextureDescriptor *td=[MTLTextureDescriptor texture2DDescriptorWithPixelFormat:MTLPixelFormatR8Unorm width:S height:S mipmapped:NO];
    td.usage=MTLTextureUsageShaderRead|MTLTextureUsageRenderTarget; td.storageMode=MTLStorageModePrivate;
    id<MTLTexture> tex=[d newTextureWithDescriptor:td]; id<MTLBuffer> out=[d newBufferWithLength:S*S options:MTLResourceStorageModeShared];
    id<MTLCommandBuffer> cb=[q commandBuffer]; MTLRenderPassDescriptor *rp=[MTLRenderPassDescriptor renderPassDescriptor];
    rp.colorAttachments[0].texture=tex; rp.colorAttachments[0].loadAction=MTLLoadActionClear; rp.colorAttachments[0].storeAction=MTLStoreActionStore;
    [[cb renderCommandEncoderWithDescriptor:rp] endEncoding];
    id<MTLBlitCommandEncoder> e=[cb blitCommandEncoder];
    for (int i=0;i<N;i++) [e copyFromBuffer:b sourceOffset:t[i].off sourceBytesPerRow:t[i].row sourceBytesPerImage:t[i].row*t[i].h sourceSize:MTLSizeMake(t[i].w,t[i].h,1) toTexture:tex destinationSlice:0 destinationLevel:0 destinationOrigin:MTLOriginMake(t[i].x,t[i].y,0)];
    [e copyFromTexture:tex sourceSlice:0 sourceLevel:0 sourceOrigin:MTLOriginMake(0,0,0) sourceSize:MTLSizeMake(S,S,1) toBuffer:out destinationOffset:0 destinationBytesPerRow:S destinationBytesPerImage:S*S];
    [e endEncoding]; [cb commit]; [cb waitUntilCompleted];
    uint8_t *g=out.contents; int badIn=0,badOut=0,tiles=0;
    for (int i=0;i<S*S;i++) if(g[i]!=want[i]) { if(want[i]) badIn++; else badOut++; }
    for (int i=0;i<N;i++){int bad=0;for(uint32_t r=0;r<t[i].h;r++)for(uint32_t c=0;c<t[i].w;c++)bad|=g[(t[i].y+r)*S+t[i].x+c]!=want[(t[i].y+r)*S+t[i].x+c];tiles+=bad;}
    printf("RESULT blit %-28s wrong tiles %d of %d, wrong pixels inside %d, outside %d%s\n",name,tiles,N,badIn,badOut,cb.error?" ERROR":"");
}
int main(void){@autoreleasepool{ id<MTLDevice> d=MTLCreateSystemDefaultDevice(); if(!d){puts("RESULT no Metal device");return 0;}
    printf("RESULT device %s, unified %d\n",d.name.UTF8String,d.hasUnifiedMemory); id<MTLCommandQueue> q=[d newCommandQueue];
    go(d,q,"as Blood does",1,4,0); go(d,q,"rows of 4",4,4,0); go(d,q,"rows of 256",256,256,0); go(d,q,"as Blood, places of 4",1,4,1); go(d,q,"rows and places of 4",4,4,1); }}
