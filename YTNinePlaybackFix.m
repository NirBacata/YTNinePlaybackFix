#import <AVFoundation/AVFoundation.h>
#import <stdarg.h>
#import <CoreMedia/CoreMedia.h>
#import <Foundation/Foundation.h>
#import <MediaPlayer/MediaPlayer.h>
#import <UIKit/UIKit.h>
#import <arpa/inet.h>
#import <dispatch/dispatch.h>
#import <errno.h>
#import <math.h>
#import <netdb.h>
#import <netinet/in.h>
#import <objc/message.h>
#import <objc/runtime.h>
#import <pthread.h>
#import <signal.h>
#import <string.h>
#import <sys/socket.h>
#import <sys/time.h>
#import <fcntl.h>
#import <unistd.h>
#import <Security/SecureTransport.h>

static void YTNLogC(const char *fmt, ...) {
    va_list args;
    va_start(args, fmt);
    char buf[512];
    vsnprintf(buf, sizeof(buf), fmt, args);
    va_end(args);
    FILE *f = fopen("/var/mobile/ytnine_fix.log", "a");
    if (f) {
        fwrite(buf, 1, strlen(buf), f);
        fwrite("\n", 1, 1, f);
        fclose(f);
    }
}

@interface AVAssetResourceLoadingRequest (YTNPrivate)
- (BOOL)cancelled;
@end

static NSString *const kYTNBundleIdentifier = @"com.himais0giiiin.ytnine";
static NSString *const kYTNVisitorKey = @"YTNineVisitorData";
static NSString *const kYTNAndroidVersion = @"20.10.38";
static NSString *const kYTNAndroidUserAgent = @"com.google.android.youtube/20.10.38 (Linux; U; Android 14) gzip";
static NSString *const kYTNVisionOSUserAgent = @"Mozilla/5.0 (Macintosh; Intel Mac OS X 15_7_3) AppleWebKit/605.1.15 "
                                                @"(KHTML, like Gecko) Version/26.0 Safari/605.1.15";
static const NSUInteger kYTNMaximumPlayerResponse = 2 * 1024 * 1024;
static NSString *const kYTNFixLogPath = @"/var/mobile/ytnine_fix.log";

typedef void (^YTNRefreshCompletion)(BOOL success);

static NSObject *YTNLock;
static NSMutableSet *YTNHookedMethods;
static dispatch_once_t YTNBundleGateOnce;
static BOOL YTNBundleGateResult;
static NSString *YTNLastVideoURL134 = nil;
static NSString *YTNLastAudioURL140 = nil;
static NSString *YTNLastProgURL18 = nil;
static NSString *YTNLastVideoID = nil;
static BOOL YTNCacheIsProvisional;
static NSString *YTNSelfFetchInFlight = nil;
static NSString *YTNVisitor;
static NSMutableArray *YTNRefreshWaiters;
static BOOL YTNRefreshInFlight;
static NSInteger YTNHTTPPort = 0;
static NSString *const kYTNFixLogKey = @"YTNFixLogKey";

static BOOL YTNIsYTNineProcess(void);
static inline NSString *YTNVisitorInJSONObject(id json, NSUInteger depth);
static BOOL YTNValidVisitor(NSString *visitor);
static NSString *YTNCurrentVisitor(void);
static BOOL YTNStoreVisitor(NSString *visitor);
static void YTNInvalidateVisitor(void);
static void YTNFixLog(NSString *fmt, ...);
static void YTNFixLogTruncate(void);
static void YTNFinishRefresh(BOOL success);
static void YTNRequestRefresh(BOOL force, void (^completion)(BOOL));
static void YTNFetchVisitor(void);
static BOOL YTNHasProgressive18(NSData *responseData);
static NSString *YTNActiveVideoID(void);
static void YTNMarkActiveVideo(NSString *videoId);
static void YTNInspectPlayerResponse(id response, NSData *data);
static BOOL YTNLocalHLSEnsureServer(void);
static void YTNReplaceSetBody(id self, SEL _cmd, NSData *body);
static void YTNReplaceSendAsync(id self, SEL _cmd, id request, NSOperationQueue *queue,
                                void (^handler)(id, NSData *, NSError *));
static NSData *YTNReplaceSendSync(id self, SEL _cmd, id request, id *responsePtr,
                                  NSError **errorPtr);
static id YTNReplaceDataTaskCompletion(id self, SEL _cmd, id request,
                                       void (^handler)(NSData *, NSURLResponse *, NSError *));
static id YTNReplaceInitWithRequestDelegateHook(id self, SEL _cmd, id request, id delegate);
static id YTNReplaceInitWithRequestDelegateStartHook(id self, SEL _cmd, id request, id delegate,
                                                     BOOL startImmediately);
static void YTNReplaceConnectionDidReceiveData(id delegate, SEL _cmd, id connection, NSData *data);
static void YTNReplaceConnectionDidFinishLoading(id delegate, SEL _cmd, id connection);
static void YTNReplaceConnectionDidFailWithError(id delegate, SEL _cmd, id connection, NSError *error);
static void YTNHookYTHTTPTaskDirect(void);
static void YTNInstallHooks(void);
static NSString *YTNHookedMethodKey(Class cls, SEL sel, BOOL isClassMethod);
static BOOL YTNSafeHookMethod(Class cls, SEL sel, BOOL isClassMethod, IMP newImp, void *oldImp);
static NSData *YTNMaybeInjectLocalHLS(NSData *data);
static NSData *YTNMaybeInjectLocalHLSMPEGTS(NSData *data);
static NSDictionary *YTNFindFormatForItag(NSData *data, int itag);
static NSDictionary *YTNFindNativeProg18(NSData *data);
static NSString *YTNFindHLSManifestUrl(NSData *data);
static void YTNLogPlayerItags(NSData *data, NSString *clientName);
static BOOL YTNResponseHasNativePlayback(NSData *data);
static BOOL YTNResponseUsable(NSData *data);
static long long YTNLongLongFromValue(id value);
static double YTNDurationSecondsFromData(NSData *data, NSDictionary *f134);
static void YTNRangePair(NSDictionary *f, NSString *key, long long *start, long long *end, BOOL *ok);
static void YTNWriteHLSForVideo(NSString *videoId, NSString *url134, NSString *url140, double durationSeconds, long long contentLength134, long long contentLength140, long long vInitS, long long vInitE, long long vIdxE, long long aInitS, long long aInitE, long long aIdxE);
static void YTNWriteMPEGTSForVideo(NSString *videoId, NSString *url134, NSString *url140, double durationSeconds, long long contentLength134, long long contentLength140, long long vInitS, long long vInitE, long long vIdxE, long long aInitS, long long aInitE, long long aIdxE);
static void YTNProxyStreamToClient(int fd, NSString *target, NSString *range);
static NSArray *YTNSelfFetchOnce(NSString *videoId, NSString *visitor, int mode);
static NSData *YTNSelfFetchData(NSString *videoId, NSString *visitor, int mode);
static NSData *YTNSelfFetchAuthenticated(id originalRequest, BOOL useIOS);
static NSString *YTNSelfFetchClientName(int mode);
static void YTNFetchAdaptiveAndInject(NSString *videoId);
static void YTNStoreProgForVideo(NSString *videoId, NSString *url);
static BOOL YTNEnsureFreshVisitorSync(void);
static BOOL YTNIsiOS10OrLater(void);

static const uint8_t YTNMPEGTS_SyncByte = 0x47;
static const uint16_t YTNMPEGTS_PAT_PID = 0x0000;
static const uint16_t YTNMPEGTS_PMT_PID = 0x0010;
static const uint16_t YTNMPEGTS_VIDEO_PID = 0x0100;
static const uint16_t YTNMPEGTS_AUDIO_PID = 0x0101;
static const uint16_t YTNMPEGTS_PCR_PID = 0x0100;

static uint32_t YTNCRC32(const uint8_t *data, size_t len) {
    static uint32_t table[256];
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        for (uint32_t i = 0; i < 256; i++) {
            uint32_t crc = i;
            for (int j = 0; j < 8; j++) {
                crc = (crc >> 1) ^ (0xEDB88320 & -(crc & 1));
            }
            table[i] = crc;
        }
    });
    uint32_t crc = 0xFFFFFFFF;
    for (size_t i = 0; i < len; i++) {
        crc = table[(crc ^ data[i]) & 0xFF] ^ (crc >> 8);
    }
    return crc ^ 0xFFFFFFFF;
}

static void YTNWritePAT(uint8_t *buf, uint16_t *len) {
    uint8_t *p = buf;
    *p++ = YTNMPEGTS_SyncByte;
    *p++ = 0x40;
    *p++ = 0x00;
    *p++ = 0x10;
    *p++ = 0x00;
    *p++ = 0x00;
    *p++ = 0x01;
    *p++ = 0xC1;
    *p++ = 0x00;
    *p++ = 0x00;
    *p++ = 0x00;
    *p++ = 0x01;
    *p++ = 0xE0;
    *p++ = 0x10;
    *p++ = 0x00;
    *p++ = 0x00;
    uint32_t crc = YTNCRC32(buf + 4, 13);
    *p++ = (crc >> 24) & 0xFF;
    *p++ = (crc >> 16) & 0xFF;
    *p++ = (crc >> 8) & 0xFF;
    *p++ = crc & 0xFF;
    *len = p - buf;
}

static void YTNWritePMT(uint8_t *buf, uint16_t *len) {
    uint8_t *p = buf;
    *p++ = YTNMPEGTS_SyncByte;
    *p++ = 0x40;
    *p++ = 0x10;
    *p++ = 0x10;
    *p++ = 0x00;
    *p++ = 0x0F;
    *p++ = 0x02;
    *p++ = 0xE0;
    *p++ = 0x10;
    *p++ = 0x00;
    *p++ = 0x00;
    *p++ = 0x0F;
    *p++ = 0x00;
    *p++ = 0x1B;
    *p++ = 0xE1;
    *p++ = 0x00;
    *p++ = 0x00;
    *p++ = 0x00;
    *p++ = 0x01;
    *p++ = 0xE0;
    *p++ = 0x10;
    *p++ = 0xF0;
    *p++ = 0x00;
    uint32_t crc = YTNCRC32(buf + 4, 25);
    *p++ = (crc >> 24) & 0xFF;
    *p++ = (crc >> 16) & 0xFF;
    *p++ = (crc >> 8) & 0xFF;
    *p++ = crc & 0xFF;
    *len = p - buf;
}

static void YTNWritePESHeader(uint8_t *buf, uint16_t *len, uint16_t pid, uint8_t streamId, uint64_t pts, BOOL payloadUnitStartIndicator, BOOL pcrFlag, uint64_t pcr) {
    uint8_t *p = buf;
    *p++ = YTNMPEGTS_SyncByte;
    uint8_t flags = 0x40;
    if (payloadUnitStartIndicator) flags |= 0x40;
    if (pcrFlag) flags |= 0x20;
    *p++ = (pid >> 8) | flags;
    *p++ = pid & 0xFF;
    *p++ = 0x10;
    if (pcrFlag) {
        *p++ = 0x07;
        *p++ = ((pcr >> 30) & 0x01) | ((pcr >> 15) & 0x7F) << 1 | 0x01;
        *p++ = ((pcr >> 7) & 0x7F) << 1 | 0x01;
        *p++ = ((pcr & 0x7F) << 1) | 0x01;
        *p++ = 0x00;
        *p++ = 0x00;
        *p++ = 0x00;
    } else {
        *p++ = 0x00;
    }
    *p++ = 0x00;
    *p++ = streamId;
    *p++ = 0x00;
    *p++ = 0x00;
    *p++ = 0x80;
    *p++ = 0x0A;
    *p++ = ((pts >> 30) & 0x01) | ((pts >> 15) & 0x7F) << 1 | 0x01;
    *p++ = ((pts >> 7) & 0x7F) << 1 | 0x01;
    *p++ = ((pts & 0x7F) << 1) | 0x01;
    *p++ = 0x00;
    *p++ = 0x00;
    *len = p - buf;
}

static void YTNWriteADTSHeader(uint8_t *buf, uint16_t *len, uint16_t frameLen, uint8_t profile, uint8_t samplingFreqIndex, uint8_t channelConfig) {
    uint8_t *p = buf;
    *p++ = 0xFF;
    *p++ = 0xF1;
    *p++ = (profile << 6) | (samplingFreqIndex << 2) | ((channelConfig >> 2) & 0x03);
    *p++ = ((channelConfig & 0x03) << 6) | ((frameLen >> 11) & 0x3F);
    *p++ = (frameLen >> 3) & 0xFF;
    *p++ = ((frameLen & 0x07) << 5) | 0x1F;
    *p++ = 0xFC;
    *len = 7;
}

static void YTNWriteAnnexBNAL(uint8_t *buf, uint16_t *len, const uint8_t *data, size_t dataLen) {
    uint8_t *p = buf;
    *p++ = 0x00;
    *p++ = 0x00;
    *p++ = 0x00;
    *p++ = 0x01;
    memcpy(p, data, dataLen);
    p += dataLen;
    *len = p - buf;
}

static void YTNParseMP4Box(const uint8_t *data, size_t size, const char *boxType, uint8_t **outData, size_t *outSize) {
    size_t offset = 0;
    size_t iterations = 0;
    while (offset + 8 <= size && iterations < 1000) {
        iterations++;
        if (offset + 8 > size) break;
        uint32_t boxSize = (data[offset] << 24) | (data[offset+1] << 16) | (data[offset+2] << 8) | data[offset+3];
        if (boxSize < 8 || boxSize > size) break;
        char type[5] = { data[offset+4], data[offset+5], data[offset+6], data[offset+7], '\0' };
        if (strcmp(type, boxType) == 0) {
            *outData = (uint8_t *)(data + offset + 8);
            *outSize = boxSize - 8;
            return;
        }
        if (boxSize == 0) break;
        offset += boxSize;
    }
    *outData = NULL;
    *outSize = 0;
}

static void YTNParseSIDX(const uint8_t *data, size_t size, uint64_t *earliestPresentationTime, uint16_t *firstSegmentNum, uint16_t *referenceCount, uint32_t *referenceIds, uint64_t *referenceSizes, uint64_t *referenceDurations) {
    if (size < 20) return;
    size_t offset = 0;
    if (offset >= size) return;
    uint8_t version = data[offset++];
    if (offset + 3 > size) return;
    offset += 3;
    if (offset + 4 > size) return;
    uint32_t referenceID = (data[offset] << 24) | (data[offset+1] << 16) | (data[offset+2] << 8) | data[offset+3];
    offset += 4;
    if (offset + 4 > size) return;
    uint32_t timescale = (data[offset] << 24) | (data[offset+1] << 16) | (data[offset+2] << 8) | data[offset+3];
    offset += 4;
    if (version == 0) {
        if (offset + 4 > size) return;
        *earliestPresentationTime = (data[offset] << 24) | (data[offset+1] << 16) | (data[offset+2] << 8) | data[offset+3];
        offset += 4;
        if (offset + 2 > size) return;
        *firstSegmentNum = (data[offset] << 8) | data[offset+1];
        offset += 2;
        if (offset + 2 > size) return;
        *referenceCount = (data[offset] << 8) | data[offset+1];
        offset += 2;
    } else {
        if (offset + 8 > size) return;
        *earliestPresentationTime = ((uint64_t)data[offset] << 56) | ((uint64_t)data[offset+1] << 48) | ((uint64_t)data[offset+2] << 40) | ((uint64_t)data[offset+3] << 32) | ((uint64_t)data[offset+4] << 24) | ((uint64_t)data[offset+5] << 16) | ((uint64_t)data[offset+6] << 8) | data[offset+7];
        offset += 8;
        if (offset + 2 > size) return;
        *firstSegmentNum = (data[offset] << 8) | data[offset+1];
        offset += 2;
        if (offset + 2 > size) return;
        *referenceCount = (data[offset] << 8) | data[offset+1];
        offset += 2;
    }
    if (offset + 2 > size) return;
    offset += 2;
    for (int i = 0; i < *referenceCount && i < 100; i++) {
        if (offset + 12 > size) break;
        referenceIds[i] = (data[offset] << 24) | (data[offset+1] << 16) | (data[offset+2] << 8) | (data[offset+3] & 0x7F);
        referenceSizes[i] = ((uint64_t)(data[offset+3] & 0x80) << 56) | ((uint64_t)data[offset+4] << 48) | ((uint64_t)data[offset+5] << 40) | ((uint64_t)data[offset+6] << 32) | ((uint64_t)data[offset+7] << 24) | ((uint64_t)data[offset+8] << 16) | ((uint64_t)data[offset+9] << 8) | data[offset+10];
        referenceDurations[i] = (data[offset+11] << 24) | (data[offset+12] << 16) | (data[offset+13] << 8) | data[offset+14];
        offset += 12;
    }
}

static void YTNParseTFDT(const uint8_t *data, size_t size, uint64_t *baseMediaDecodeTime) {
    if (size < 8) return;
    size_t offset = 0;
    if (offset >= size) return;
    uint8_t version = data[offset++];
    if (offset + 3 > size) return;
    offset += 3;
    if (version == 1) {
        if (offset + 8 > size) return;
        *baseMediaDecodeTime = ((uint64_t)data[offset] << 56) | ((uint64_t)data[offset+1] << 48) | ((uint64_t)data[offset+2] << 40) | ((uint64_t)data[offset+3] << 32) | ((uint64_t)data[offset+4] << 24) | ((uint64_t)data[offset+5] << 16) | ((uint64_t)data[offset+6] << 8) | data[offset+7];
    } else {
        if (offset + 4 > size) return;
        *baseMediaDecodeTime = (data[offset] << 24) | (data[offset+1] << 16) | (data[offset+2] << 8) | data[offset+3];
    }
}

static void YTNParseTFHD(const uint8_t *data, size_t size, uint32_t *trackId, uint32_t *defaultBaseIsMoof) {
    if (size < 8) return;
    size_t offset = 0;
    if (offset >= size) return;
    uint8_t version = data[offset++];
    if (offset + 3 > size) return;
    uint32_t flags = (data[offset] << 16) | (data[offset+1] << 8) | data[offset+2];
    offset += 3;
    if (offset + 4 > size) return;
    *trackId = (data[offset] << 24) | (data[offset+1] << 16) | (data[offset+2] << 8) | data[offset+3];
    offset += 4;
    *defaultBaseIsMoof = (flags & 0x000008) ? 1 : 0;
}

static void YTNParseTRUN(const uint8_t *data, size_t size, uint32_t *sampleCount, uint32_t *sampleSize, uint32_t *sampleDuration, uint32_t *sampleFlags, uint32_t *sampleCompositionTimeOffset) {
    if (size < 12) return;
    size_t offset = 0;
    if (offset >= size) return;
    uint8_t version = data[offset++];
    if (offset + 3 > size) return;
    uint32_t flags = (data[offset] << 16) | (data[offset+1] << 8) | data[offset+2];
    offset += 3;
    if (offset + 4 > size) return;
    *sampleCount = (data[offset] << 24) | (data[offset+1] << 16) | (data[offset+2] << 8) | data[offset+3];
    offset += 4;
    if (flags & 0x000100) {
        if (offset + 4 > size) return;
        offset += 4;
    }
    if (*sampleCount > 0) {
        if (flags & 0x000200) {
            if (offset + 4 > size) return;
            *sampleDuration = (data[offset] << 24) | (data[offset+1] << 16) | (data[offset+2] << 8) | data[offset+3];
            offset += 4;
        }
        if (flags & 0x000400) {
            if (offset + 4 > size) return;
            *sampleSize = (data[offset] << 24) | (data[offset+1] << 16) | (data[offset+2] << 8) | data[offset+3];
            offset += 4;
        }
        if (flags & 0x000800) {
            if (offset + 4 > size) return;
            *sampleFlags = (data[offset] << 24) | (data[offset+1] << 16) | (data[offset+2] << 8) | data[offset+3];
            offset += 4;
        }
        if (flags & 0x001000) {
            if (offset + 4 > size) return;
            *sampleCompositionTimeOffset = (data[offset] << 24) | (data[offset+1] << 16) | (data[offset+2] << 8) | data[offset+3];
        }
    }
}

static void YTNWriteMPEGTSForVideo(NSString *videoId, NSString *url134, NSString *url140, double durationSeconds, long long contentLength134, long long contentLength140, long long vInitS, long long vInitE, long long vIdxE, long long aInitS, long long aInitE, long long aIdxE) {
    if (!videoId || !url134 || !url140) return;
    @try {
        YTNLocalHLSEnsureServer();
        NSString *audioPath = [NSString stringWithFormat:@"/tmp/ytn_%@_audio.m3u8", videoId];
        NSString *videoPath = [NSString stringWithFormat:@"/tmp/ytn_%@_video.m3u8", videoId];
        NSString *masterPath = [NSString stringWithFormat:@"/tmp/ytn_%@_master.m3u8", videoId];
        [[url134 dataUsingEncoding:NSUTF8StringEncoding] writeToFile:[NSString stringWithFormat:@"/tmp/ytn_%@_v.url", videoId] atomically:YES];
        [[url140 dataUsingEncoding:NSUTF8StringEncoding] writeToFile:[NSString stringWithFormat:@"/tmp/ytn_%@_a.url", videoId] atomically:YES];
        if ([[NSFileManager defaultManager] fileExistsAtPath:masterPath]) {
            YTNFixLog(@"local MPEG-TS already prepared for %@, skipping rewrite", videoId);
            return;
        }
        NSString *audioSeg = [NSString stringWithFormat:@"http://127.0.0.1:8888/ytn_%@/audio", videoId];
        NSString *videoSeg = [NSString stringWithFormat:@"http://127.0.0.1:8888/ytn_%@/video", videoId];
        double dur = durationSeconds > 0.0 ? durationSeconds : 1.0;
        int target = [[NSNumber numberWithDouble:dur] intValue];
        if ((double) target < dur) target++;
        if (target < 1) target = 1;
        long long clenA = contentLength140 > 0 ? contentLength140 : 1;
        long long clenV = contentLength134 > 0 ? contentLength134 : 1;
        long long vInitLen = (vInitE >= vInitS && vInitS >= 0) ? (vInitE - vInitS + 1) : 0;
        long long aInitLen = (aInitE >= aInitS && aInitS >= 0) ? (aInitE - aInitS + 1) : 0;
        long long vSegStart = vIdxE + 1;
        long long aSegStart = aIdxE + 1;
        long long vSegLen = (clenV > vSegStart && vIdxE > 0) ? (clenV - vSegStart) : 0;
        long long aSegLen = (clenA > aSegStart && aIdxE > 0) ? (clenA - aSegStart) : 0;
        NSString *audio = nil;
        NSString *video = nil;
        if (vInitLen > 0 && vSegLen > 0 && aInitLen > 0 && aSegLen > 0) {
            video = [NSString
                stringWithFormat:@"#EXTM3U\n#EXT-X-VERSION:4\n#EXT-X-TARGETDURATION:%d\n#EXT-X-MEDIA-SEQUENCE:0\n#"
                                 @"EXT-X-PLAYLIST-TYPE:VOD\n#EXTINF:%.3f,\n%c%04lu.ts\n#EXT-X-ENDLIST\n",
                                  target, dur, 'v', 1UL];
            audio = [NSString
                stringWithFormat:@"#EXTM3U\n#EXT-X-VERSION:4\n#EXT-X-TARGETDURATION:%d\n#EXT-X-MEDIA-SEQUENCE:0\n#"
                                 @"EXT-X-PLAYLIST-TYPE:VOD\n#EXTINF:%.3f,\n%c%04lu.ts\n#EXT-X-ENDLIST\n",
                                  target, dur, 'a', 1UL];
            YTNFixLog(@"MPEG-TS playlists vSeg=%lld aSeg=%lld", vSegLen, aSegLen);
        } else if (clenA > 0 && clenV > 0) {
            audio = [NSString
                stringWithFormat:@"#EXTM3U\n#EXT-X-VERSION:4\n#EXT-X-TARGETDURATION:%d\n#EXT-X-MEDIA-SEQUENCE:0\n#"
                                 @"EXT-X-PLAYLIST-TYPE:VOD\n#EXTINF:%.3f,\n%c%04lu.ts\n#EXT-X-ENDLIST\n",
                                  target, dur, 'a', 1UL];
            video = [NSString
                stringWithFormat:@"#EXTM3U\n#EXT-X-VERSION:4\n#EXT-X-TARGETDURATION:%d\n#EXT-X-MEDIA-SEQUENCE:0\n#"
                                 @"EXT-X-PLAYLIST-TYPE:VOD\n#EXTINF:%.3f,\n%c%04lu.ts\n#EXT-X-ENDLIST\n",
                                  target, dur, 'v', 1UL];
            YTNFixLog(@"MPEG-TS playlists whole-file v=%lld a=%lld", clenV, clenA);
        } else {
            audio = [NSString
                stringWithFormat:@"#EXTM3U\n#EXT-X-VERSION:4\n#EXT-X-TARGETDURATION:%d\n#EXT-X-MEDIA-SEQUENCE:0\n#"
                                 @"EXT-X-PLAYLIST-TYPE:VOD\n#EXTINF:%.3f,\n%@\n#EXT-X-ENDLIST\n",
                                  target, dur, audioSeg];
            video = [NSString
                stringWithFormat:@"#EXTM3U\n#EXT-X-VERSION:4\n#EXT-X-TARGETDURATION:%d\n#EXT-X-MEDIA-SEQUENCE:0\n#"
                                 @"EXT-X-PLAYLIST-TYPE:VOD\n#EXTINF:%.3f,\n%@\n#EXT-X-ENDLIST\n",
                                  target, dur, videoSeg];
            YTNFixLog(@"MPEG-TS playlists plain (fallback)");
        }
        NSString *master =
            [NSString stringWithFormat:@"#EXTM3U\n#EXT-X-VERSION:4\n#EXT-X-MEDIA:TYPE=AUDIO,GROUP-ID=\"a\",NAME="
                                       @"\"audio\",DEFAULT=YES,AUTOSELECT=YES,URI=\"%@\"\n#EXT-X-STREAM-INF:"
                                       @"BANDWIDTH=800000,CODECS=\"avc1.4d401e,mp4a.40.2\",AUDIO=\"a\"\n%@\n",
                                       [NSString stringWithFormat:@"http://127.0.0.1:8888/ytn_%@_audio.m3u8", videoId],
                                       [NSString stringWithFormat:@"http://127.0.0.1:8888/ytn_%@_video.m3u8", videoId]];
        [audio writeToFile:audioPath atomically:YES encoding:NSUTF8StringEncoding error:nil];
        [video writeToFile:videoPath atomically:YES encoding:NSUTF8StringEncoding error:nil];
        [master writeToFile:masterPath atomically:YES encoding:NSUTF8StringEncoding error:nil];
        YTNFixLog(@"wrote local MPEG-TS HLS master=%@ dur=%.3f vlen=%lld alen=%lld", masterPath, dur, clenV, clenA);
    } @catch (NSException *e) {
        YTNFixLog(@"MPEG-TS HLS write exception: %@", e);
    }
}

static void YTNWriteHLSForVideo(NSString *videoId, NSString *url134, NSString *url140, double durationSeconds, long long contentLength134, long long contentLength140, long long vInitS, long long vInitE, long long vIdxE, long long aInitS, long long aInitE, long long aIdxE) {
    if (!videoId || !url134 || !url140) return;
    @try {
        YTNLocalHLSEnsureServer();
        NSString *audioPath = [NSString stringWithFormat:@"/tmp/ytn_%@_audio.m3u8", videoId];
        NSString *videoPath = [NSString stringWithFormat:@"/tmp/ytn_%@_video.m3u8", videoId];
        NSString *masterPath = [NSString stringWithFormat:@"/tmp/ytn_%@_master.m3u8", videoId];
        [[url134 dataUsingEncoding:NSUTF8StringEncoding] writeToFile:[NSString stringWithFormat:@"/tmp/ytn_%@_v.url", videoId] atomically:YES];
        [[url140 dataUsingEncoding:NSUTF8StringEncoding] writeToFile:[NSString stringWithFormat:@"/tmp/ytn_%@_a.url", videoId] atomically:YES];
        if ([[NSFileManager defaultManager] fileExistsAtPath:masterPath]) {
            YTNFixLog(@"local HLS already prepared for %@, skipping rewrite", videoId);
            return;
        }
        NSString *audioURL = [NSString stringWithFormat:@"http://127.0.0.1:8888/ytn_%@_audio.m3u8", videoId];
        NSString *videoURL = [NSString stringWithFormat:@"http://127.0.0.1:8888/ytn_%@_video.m3u8", videoId];
        double dur = durationSeconds > 0.0 ? durationSeconds : 1.0;
        int target = [[NSNumber numberWithDouble:dur] intValue];
        if ((double) target < dur) target++;
        if (target < 1) target = 1;
        long long clenA = contentLength140 > 0 ? contentLength140 : 1;
        long long clenV = contentLength134 > 0 ? contentLength134 : 1;

        if (YTNIsiOS10OrLater()) {
            NSString *audioBR = [NSString
                stringWithFormat:@"#EXTM3U\n#EXT-X-VERSION:7\n#EXT-X-TARGETDURATION:%d\n#EXT-X-MEDIA-SEQUENCE:0\n#"
                                 @"EXT-X-PLAYLIST-TYPE:VOD\n#EXT-X-MAP:URI=\"%@\",BYTERANGE=\"0@0\"\n#EXTINF:%.3f,"
                                 @"\n#EXT-X-BYTERANGE:%lld@0\n%@\n#EXT-X-ENDLIST\n",
                                  target, [url140 stringByAddingPercentEscapesUsingEncoding:NSUTF8StringEncoding], dur, clenA, url140];
            NSString *videoBR = [NSString
                stringWithFormat:@"#EXTM3U\n#EXT-X-VERSION:7\n#EXT-X-TARGETDURATION:%d\n#EXT-X-MEDIA-SEQUENCE:0\n#"
                                 @"EXT-X-PLAYLIST-TYPE:VOD\n#EXT-X-MAP:URI=\"%@\",BYTERANGE=\"0@0\"\n#EXTINF:%.3f,"
                                 @"\n#EXT-X-BYTERANGE:%lld@0\n%@\n#EXT-X-ENDLIST\n",
                                  target, [url134 stringByAddingPercentEscapesUsingEncoding:NSUTF8StringEncoding], dur, clenV, url134];

            NSString *masterBR =
                [NSString stringWithFormat:@"#EXTM3U\n#EXT-X-VERSION:7\n#EXT-X-MEDIA:TYPE=AUDIO,GROUP-ID=\"a\",NAME="
                                           @"\"Original\",DEFAULT=YES,AUTOSELECT=YES,URI=\"%@\"\n#EXT-X-STREAM-INF:"
                                           @"BANDWIDTH=800000,CODECS=\"avc1.4d401e,mp4a.40.2\",AUDIO=\"a\"\n%@\n",
                                           audioURL, videoURL];
            [audioBR writeToFile:audioPath atomically:YES encoding:NSUTF8StringEncoding error:nil];
            [videoBR writeToFile:videoPath atomically:YES encoding:NSUTF8StringEncoding error:nil];
            [masterBR writeToFile:masterPath atomically:YES encoding:NSUTF8StringEncoding error:nil];
            YTNFixLog(@"wrote local HLS byte-range (iOS10+) master=%@ dur=%.3f vlen=%lld alen=%lld", masterPath, dur, clenV, clenA);
        } else {
            YTNWriteMPEGTSForVideo(videoId, url134, url140, durationSeconds, contentLength134, contentLength140, vInitS, vInitE, vIdxE, aInitS, aInitE, aIdxE);
        }
    } @catch (NSException *e) {
        YTNFixLog(@"HLS write exception: %@", e);
    }
}

static OSStatus YTNGVSocketRead(SSLConnectionRef conn, void *data, size_t *len) {
    int s = (int) (intptr_t) conn;
    size_t got = 0;
    while (got < *len) {
        ssize_t r = read(s, (char *) data + got, *len - got);
        if (r < 0) {
            if (errno == EINTR) continue;
            *len = got;
            return (errno == EAGAIN || errno == EWOULDBLOCK) ? errSSLWouldBlock : errSecIO;
        }
        if (r == 0) break;
        got += (size_t) r;
    }
    *len = got;
    return noErr;
}

static OSStatus YTNGVSocketWrite(SSLConnectionRef conn, const void *data, size_t *len) {
    int s = (int) (intptr_t) conn;
    size_t sent = 0;
    while (sent < *len) {
        ssize_t w = write(s, (const char *) data + sent, *len - sent);
        if (w < 0) {
            if (errno == EINTR) continue;
            *len = sent;
            return (errno == EAGAIN || errno == EWOULDBLOCK) ? errSSLWouldBlock : errSecIO;
        }
        sent += (size_t) w;
    }
    *len = sent;
    return noErr;
}

typedef struct {
    int fd;
    SSLContextRef ssl;
} YTNGVConn;

static long YTNGVRecv(YTNGVConn *c, void *buf, size_t len) {
    if (c->ssl) {
        size_t processed = 0;
        OSStatus st = SSLRead(c->ssl, buf, len, &processed);
        if (st == noErr) return (long) processed;
        if (st == errSSLClosedGraceful || st == errSSLClosedAbort) return (long) processed;
        return (processed > 0) ? (long) processed : -1;
    }
    return read(c->fd, buf, len);
}

static long YTNGVSendAll(YTNGVConn *c, const void *buf, size_t len) {
    const char *p = (const char *) buf;
    size_t sent = 0;
    while (sent < len) {
        long w;
        if (c->ssl) {
            size_t processed = 0;
            OSStatus st = SSLWrite(c->ssl, p + sent, len - sent, &processed);
            if (st != noErr && st != errSSLWouldBlock) return -1;
            w = (long) processed;
            if (w <= 0 && st != errSSLWouldBlock) return -1;
            if (w == 0) return -1;
        } else {
            w = write(c->fd, p + sent, len - sent);
            if (w <= 0) {
                if (w < 0 && errno == EINTR) continue;
                return -1;
            }
        }
        sent += (size_t) w;
    }
    return (long) sent;
}

static long YTNGVSendClient(int fd, const void *buf, size_t len) {
    const char *p = (const char *) buf;
    size_t sent = 0;
    while (sent < len) {
        ssize_t w = write(fd, p + sent, len - sent);
        if (w <= 0) {
            if (w < 0 && errno == EINTR) continue;
            return -1;
        }
        sent += (size_t) w;
    }
    return (long) sent;
}

static void YTNGVClose(YTNGVConn *c) {
    if (c->ssl) {
        SSLClose(c->ssl);
        CFRelease(c->ssl);
        c->ssl = NULL;
    }
    if (c->fd >= 0) {
        close(c->fd);
        c->fd = -1;
    }
}

static int YTNGVConnect(const char *host, int port) {
    struct hostent *he = gethostbyname(host);
    if (!he || !he->h_addr_list[0]) return -1;
    int s = socket(AF_INET, SOCK_STREAM, 0);
    if (s < 0) return -1;
    int flags = fcntl(s, F_GETFL, 0);
    if (flags >= 0) fcntl(s, F_SETFL, flags | O_NONBLOCK);
    struct sockaddr_in addr;
    memset(&addr, 0, sizeof(addr));
    addr.sin_family = AF_INET;
    addr.sin_port = htons((uint16_t) port);
    memcpy(&addr.sin_addr.s_addr, he->h_addr_list[0], sizeof(addr.sin_addr.s_addr));
    int rc = connect(s, (struct sockaddr *) &addr, sizeof(addr));
    if (rc != 0) {
        if (errno != EINPROGRESS) {
            close(s);
            return -1;
        }
        fd_set wfds;
        FD_ZERO(&wfds);
        FD_SET(s, &wfds);
        struct timeval tv;
        tv.tv_sec = 10;
        tv.tv_usec = 0;
        if (select(s + 1, NULL, &wfds, NULL, &tv) != 1) {
            close(s);
            return -1;
        }
        int err = 0;
        socklen_t elen = sizeof(err);
        if (getsockopt(s, SOL_SOCKET, SO_ERROR, &err, &elen) != 0 || err != 0) {
            close(s);
            return -1;
        }
    }
    if (flags >= 0) fcntl(s, F_SETFL, flags);
    struct timeval stv;
    stv.tv_sec = 20;
    stv.tv_usec = 0;
    setsockopt(s, SOL_SOCKET, SO_RCVTIMEO, &stv, sizeof(stv));
    setsockopt(s, SOL_SOCKET, SO_SNDTIMEO, &stv, sizeof(stv));
    return s;
}

static void YTNProxyStreamToClient(int fd, NSString *target, NSString *range) {
    YTNGVConn gv;
    gv.fd = -1;
    gv.ssl = NULL;
    long long bytes = 0;
    long httpStatus = 0;
    YTNFixLog(@"proxy start range=%@ hasTarget=%@", range ? range : @"none", target ? @"YES" : @"NO");
    NSString *current = target;
    for (int hop = 0; hop < 5 && current; hop++) {
        @autoreleasepool {
            NSURL *u = [NSURL URLWithString:current];
            NSString *host = [u host];
            NSString *pathq = [u path];
            NSString *query = [u query];
            NSString *scheme = [u scheme];
            if (![host isKindOfClass:[NSString class]] || [host length] == 0) {
                YTNFixLog(@"proxy bad url");
                const char *bad = "HTTP/1.1 502 Bad Gateway\r\nContent-Length: 0\r\nConnection: close\r\n\r\n";
                YTNGVSendClient(fd, bad, strlen(bad));
                return;
            }
            if (![pathq isKindOfClass:[NSString class]] || [pathq length] == 0) pathq = @"/";
            NSMutableString *reqPath = [NSMutableString stringWithString:pathq];
            if ([query isKindOfClass:[NSString class]] && [query length] > 0) {
                [reqPath appendFormat:@"?%@", query];
            }
            BOOL isHTTPS = [scheme isEqualToString:@"https"];
            int port = isHTTPS ? 443 : 80;
            NSString *hostPort = host;
            NSString *hostOnly = host;
            NSRange colon = [host rangeOfString:@":"];
            if (colon.location != NSNotFound && colon.location + 1 < [host length]) {
                hostOnly = [host substringToIndex:colon.location];
                port = [[host substringFromIndex:colon.location + 1] intValue];
            }
            gv.fd = YTNGVConnect([hostOnly UTF8String], port);
            if (gv.fd < 0) {
                YTNFixLog(@"proxy connect failed %@:%d", hostOnly, port);
                const char *bad = "HTTP/1.1 502 Bad Gateway\r\nContent-Length: 0\r\nConnection: close\r\n\r\n";
                YTNGVSendClient(fd, bad, strlen(bad));
                return;
            }
            if (isHTTPS) {
                gv.ssl = SSLCreateContext(NULL, kSSLClientSide, kSSLStreamType);
                if (!gv.ssl) {
                    YTNGVClose(&gv);
                    const char *bad = "HTTP/1.1 502 Bad Gateway\r\nContent-Length: 0\r\nConnection: close\r\n\r\n";
                    YTNGVSendClient(fd, bad, strlen(bad));
                    return;
                }
                SSLSetIOFuncs(gv.ssl, &YTNGVSocketRead, &YTNGVSocketWrite);
                SSLSetConnection(gv.ssl, (SSLConnectionRef) (intptr_t) gv.fd);
                SSLSetPeerDomainName(gv.ssl, [hostOnly UTF8String], [hostOnly lengthOfBytesUsingEncoding:NSUTF8StringEncoding]);
                OSStatus hs = errSSLWouldBlock;
                for (int i = 0; i < 20 && hs == errSSLWouldBlock; i++) {
                    hs = SSLHandshake(gv.ssl);
                }
                if (hs == errSSLXCertChainInvalid || hs == errSSLUnknownRootCert || hs == errSSLNoRootCert) {
                    YTNFixLog(@"proxy tls trust failed %d, retrying unvalidated", (int) hs);
                    SSLClose(gv.ssl);
                    CFRelease(gv.ssl);
                    gv.ssl = SSLCreateContext(NULL, kSSLClientSide, kSSLStreamType);
                    if (gv.ssl) {
                        SSLSetIOFuncs(gv.ssl, &YTNGVSocketRead, &YTNGVSocketWrite);
                        SSLSetConnection(gv.ssl, (SSLConnectionRef) (intptr_t) gv.fd);
                        SSLSetPeerDomainName(gv.ssl, [hostOnly UTF8String], [hostOnly lengthOfBytesUsingEncoding:NSUTF8StringEncoding]);
                        SSLSetSessionOption(gv.ssl, kSSLSessionOptionBreakOnServerAuth, true);
                        hs = errSSLWouldBlock;
                        for (int i = 0; i < 20 && hs == errSSLWouldBlock; i++) {
                            hs = SSLHandshake(gv.ssl);
                        }
                        if (hs == errSSLServerAuthCompleted) hs = errSSLWouldBlock;
                        for (int i = 0; i < 20 && hs == errSSLWouldBlock; i++) {
                            hs = SSLHandshake(gv.ssl);
                        }
                    }
                }
                if (hs != noErr || !gv.ssl) {
                    YTNFixLog(@"proxy tls handshake failed %d", (int) hs);
                    YTNGVClose(&gv);
                    const char *bad = "HTTP/1.1 502 Bad Gateway\r\nContent-Length: 0\r\nConnection: close\r\n\r\n";
                    YTNGVSendClient(fd, bad, strlen(bad));
                    return;
                }
                YTNFixLog(@"proxy tls ok %@", hostOnly);
            }
            NSMutableString *req = [NSMutableString string];
            [req appendFormat:@"GET %@ HTTP/1.1\r\n", reqPath];
            [req appendFormat:@"Host: %@\r\n", hostPort];
            [req appendFormat:@"User-Agent: %@\r\n", kYTNVisionOSUserAgent];
            [req appendString:@"Accept: */*\r\n"];
            if ([range isKindOfClass:[NSString class]] && [range length] > 0) {
                [req appendFormat:@"Range: %@\r\n", range];
            }
            [req appendString:@"Connection: close\r\n\r\n"];
            NSData *reqData = [req dataUsingEncoding:NSUTF8StringEncoding];
            if (YTNGVSendAll(&gv, [reqData bytes], [reqData length]) < 0) {
                YTNFixLog(@"proxy send failed %@", hostOnly);
                YTNGVClose(&gv);
                const char *bad = "HTTP/1.1 502 Bad Gateway\r\nContent-Length: 0\r\nConnection: close\r\n\r\n";
                YTNGVSendClient(fd, bad, strlen(bad));
                return;
            }
            char hdr[16384];
            size_t hdrLen = 0;
            size_t bodyStart = 0;
            BOOL headerDone = NO;
            while (!headerDone && hdrLen < sizeof(hdr) - 1) {
                long r = YTNGVRecv(&gv, hdr + hdrLen, sizeof(hdr) - 1 - hdrLen);
                if (r <= 0) break;
                hdrLen += (size_t) r;
                hdr[hdrLen] = '\0';
                char *p = strstr(hdr, "\r\n\r\n");
                if (p) {
                    bodyStart = (size_t) (p - hdr) + 4;
                    headerDone = YES;
                }
            }
            if (!headerDone) {
                YTNFixLog(@"proxy bad response header %@", hostOnly);
                YTNGVClose(&gv);
                const char *bad = "HTTP/1.1 502 Bad Gateway\r\nContent-Length: 0\r\nConnection: close\r\n\r\n";
                YTNGVSendClient(fd, bad, strlen(bad));
                return;
            }
            hdr[bodyStart > 0 ? bodyStart - 2 : 0] = '\0';
            char *statusLine = hdr;
            char *sp = strchr(statusLine, ' ');
            if (sp) httpStatus = atol(sp + 1);
            char *ctPtr = strcasestr(hdr, "\r\nContent-Type:");
            char *clPtr = strcasestr(hdr, "\r\nContent-Length:");
            char *crPtr = strcasestr(hdr, "\r\nContent-Range:");
            char *locPtr = strcasestr(hdr, "\r\nLocation:");
            {
                NSString *ctLog = nil;
                if (ctPtr) {
                    char *v = ctPtr + strlen("\r\nContent-Type:");
                    while (*v == ' ') v++;
                    char *e = strstr(v, "\r\n");
                    if (e) ctLog = [[NSString alloc] initWithBytes:v length:(NSUInteger) (e - v) encoding:NSUTF8StringEncoding];
                }
                NSString *clLog = nil;
                if (clPtr) {
                    char *v = clPtr + strlen("\r\nContent-Length:");
                    while (*v == ' ') v++;
                    char *e = strstr(v, "\r\n");
                    if (e) clLog = [[NSString alloc] initWithBytes:v length:(NSUInteger) (e - v) encoding:NSUTF8StringEncoding];
                }
                NSString *crLog = nil;
                if (crPtr) {
                    char *v = crPtr + strlen("\r\nContent-Range:");
                    while (*v == ' ') v++;
                    char *e = strstr(v, "\r\n");
                    if (e) crLog = [[NSString alloc] initWithBytes:v length:(NSUInteger) (e - v) encoding:NSUTF8StringEncoding];
                }
                YTNFixLog(@"proxy resp http=%ld ct=%@ clen=%@ crange=%@", httpStatus,
                          ctLog ? ctLog : @"?", clLog ? clLog : @"?", crLog ? crLog : @"?");
                [ctLog release];
                [clLog release];
                [crLog release];
            }
            if ((httpStatus == 301 || httpStatus == 302 || httpStatus == 303 || httpStatus == 307 || httpStatus == 308) && locPtr) {
                char *v = locPtr + strlen("\r\nLocation:");
                while (*v == ' ') v++;
                char *e = strstr(v, "\r\n");
                if (e) {
                    NSString *loc = [[[NSString alloc] initWithBytes:v length:(NSUInteger) (e - v) encoding:NSUTF8StringEncoding] autorelease];
                    YTNFixLog(@"proxy redirect %ld", httpStatus);
                    YTNGVClose(&gv);
                    current = loc;
                    continue;
                }
            }
            NSMutableString *resp = [NSMutableString string];
            [resp appendFormat:@"HTTP/1.1 %ld %@\r\n", httpStatus,
                (httpStatus == 206 ? @"Partial Content" : (httpStatus == 200 ? @"OK" : @""))];
            [resp appendString:@"Accept-Ranges: bytes\r\n"];
            if (ctPtr) {
                char *v = ctPtr + strlen("\r\nContent-Type:");
                while (*v == ' ') v++;
                char *e = strstr(v, "\r\n");
                if (e) [resp appendFormat:@"Content-Type: %.*s\r\n", (int) (e - v), v];
            }
            if (crPtr) {
                char *v = crPtr + strlen("\r\nContent-Range:");
                while (*v == ' ') v++;
                char *e = strstr(v, "\r\n");
                if (e) [resp appendFormat:@"Content-Range: %.*s\r\n", (int) (e - v), v];
            }
            if (clPtr) {
                char *v = clPtr + strlen("\r\nContent-Length:");
                while (*v == ' ') v++;
                char *e = strstr(v, "\r\n");
                if (e) [resp appendFormat:@"Content-Length: %.*s\r\n", (int) (e - v), v];
            }
            [resp appendString:@"Connection: close\r\n\r\n"];
            NSData *respData = [resp dataUsingEncoding:NSUTF8StringEncoding];
            if (YTNGVSendClient(fd, [respData bytes], [respData length]) < 0) {
                YTNGVClose(&gv);
                return;
            }
            uint8_t buffer[8192];
            for (;;) {
                long r = YTNGVRecv(&gv, buffer, sizeof(buffer));
                if (r <= 0) break;
                if (YTNGVSendClient(fd, buffer, (size_t) r) < 0) break;
                bytes += r;
            }
            YTNGVClose(&gv);
            YTNFixLog(@"proxy done %lld bytes http=%ld", bytes, httpStatus);
            return;
        }
    }
    YTNGVClose(&gv);
    const char *bad = "HTTP/1.1 502 Bad Gateway\r\nContent-Length: 0\r\nConnection: close\r\n\r\n";
    YTNGVSendClient(fd, bad, strlen(bad));
}

static void YTNLocalHLSHandleClient(int fd) {
    struct timeval tv;
    tv.tv_sec = 30;
    tv.tv_usec = 0;
    setsockopt(fd, SOL_SOCKET, SO_RCVTIMEO, &tv, sizeof(tv));
    setsockopt(fd, SOL_SOCKET, SO_SNDTIMEO, &tv, sizeof(tv));
    char req[8192];
    memset(req, 0, sizeof(req));
    size_t reqLen = 0;
    BOOL headerDone = NO;
    while (!headerDone && reqLen < sizeof(req) - 1) {
        ssize_t r = read(fd, req + reqLen, sizeof(req) - 1 - reqLen);
        if (r <= 0) break;
        reqLen += (size_t) r;
        req[reqLen] = '\0';
        if (strstr(req, "\r\n\r\n") || strstr(req, "\n\n")) headerDone = YES;
    }
    if (reqLen == 0) {
        close(fd);
        return;
    }
    char method[16] = {0};
    char path[512] = {0};
    if (sscanf(req, "%15s %511s", method, path) != 2) {
        close(fd);
        return;
    }
    char rangeVal[256] = {0};
    char *rng = strcasestr(req, "\r\nRange:");
    if (!rng) rng = strcasestr(req, "\nRange:");
    if (rng) {
        char *colon = strchr(rng, ':');
        char *v = colon ? colon + 1 : rng;
        while (*v == ' ') v++;
        char *e = strstr(v, "\r\n");
        if (!e) e = strstr(v, "\n");
        if (e && (size_t) (e - v) < sizeof(rangeVal) - 1) {
            memcpy(rangeVal, v, (size_t) (e - v));
            rangeVal[e - v] = '\0';
        }
    }
    if (path[0] == '/') memmove(path, path + 1, strlen(path));
    if (path[0] == '\0' || strstr(path, "..")) {
        const char *bad = "HTTP/1.1 403 Forbidden\r\nContent-Length: 0\r\nConnection: close\r\n\r\n";
        YTNGVSendClient(fd, bad, strlen(bad));
        close(fd);
        return;
    }
    YTNFixLog(@"server req %@ %@ range=%@",
              [NSString stringWithUTF8String:method],
              [NSString stringWithUTF8String:path],
              rangeVal[0] ? [NSString stringWithUTF8String:rangeVal] : @"none");
    NSString *route = [NSString stringWithUTF8String:path];
    NSArray *parts = [route componentsSeparatedByString:@"/"];
    if ([parts count] == 2) {
        NSString *vid = parts[0];
        NSString *kind = parts[1];
        NSString *bareVid = ([vid hasPrefix:@"ytn_"] && [vid length] > 4) ? [vid substringFromIndex:4] : vid;
        NSString *target = nil;
        if ([bareVid length] > 0) {
            NSString *fn = nil;
            if ([kind isEqualToString:@"video"]) fn = @"v.url";
            else if ([kind isEqualToString:@"audio"]) fn = @"a.url";
            else if ([kind isEqualToString:@"prog"]) fn = @"p.url";
            if (fn) {
                NSString *p = [NSString stringWithFormat:@"/tmp/ytn_%@_%@", bareVid, fn];
                NSData *fd = [NSData dataWithContentsOfFile:p];
                if ([fd length] > 0) {
                    NSString *f = [[[NSString alloc] initWithData:fd encoding:NSUTF8StringEncoding] autorelease];
                    if (![f isKindOfClass:[NSString class]] || [f length] == 0) {
                        f = [[[NSString alloc] initWithData:fd encoding:NSISOLatin1StringEncoding] autorelease];
                    }
                    if ([f isKindOfClass:[NSString class]] && [f length] > 0) {
                        target = [f stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
                    }
                }
                YTNFixLog(@"server file-target %@ bytes=%lu", kind, (unsigned long)[fd length]);
            }
        }
        if (!target) {
            NSString *memVid = nil;
            @synchronized(YTNLock) {
                if ([kind isEqualToString:@"video"]) target = [[YTNLastVideoURL134 copy] autorelease];
                else if ([kind isEqualToString:@"audio"]) target = [[YTNLastAudioURL140 copy] autorelease];
                else if ([kind isEqualToString:@"prog"]) target = [[YTNLastProgURL18 copy] autorelease];
                memVid = [[YTNLastVideoID copy] autorelease];
            }
            if (target && [bareVid length] > 0 && memVid && ![memVid isEqualToString:bareVid]) {
                YTNFixLog(@"server mem-mismatch %@ memVid=%@ bare=%@", kind, memVid, bareVid);
                target = nil;
            }
            YTNFixLog(@"server mem-target %@=%@", kind, target ? @"set" : @"nil");
        }
        if (target) {
            if ([target rangeOfString:@"cver="].location == NSNotFound) {
                target = [target stringByAppendingString:@"&cver=1.02"];
            }
            NSString *rangeStr = rangeVal[0] ? [NSString stringWithUTF8String:rangeVal] : nil;
            YTNProxyStreamToClient(fd, target, rangeStr);
            close(fd);
            return;
        }
        {
            NSString *d134 = nil;
            NSString *d140 = nil;
            NSString *dvid = nil;
            @synchronized(YTNLock) {
                d134 = YTNLastVideoURL134 ? @"set" : @"nil";
                d140 = YTNLastAudioURL140 ? @"set" : @"nil";
                dvid = YTNLastVideoID ? [[YTNLastVideoID copy] autorelease] : @"nil";
            }
            YTNFixLog(@"server 403 no-target %@ active=%@ vid=%@ u134=%@ u140=%@", route, YTNActiveVideoID() ? @"set" : @"nil", dvid, d134, d140);
            YTNFixLog(@"server 403 no-target detail prog=%@ bare=%@ kind=%@", YTNLastProgURL18 ? @"set" : @"nil", bareVid, kind);
        }
    }
    if (strchr(path, '/') || !strstr(path, ".m3u8")) {
        const char *bad = "HTTP/1.1 403 Forbidden\r\nContent-Length: 0\r\nConnection: close\r\n\r\n";
        write(fd, bad, strlen(bad));
        close(fd);
        return;
    }
    NSString *name = [NSString stringWithUTF8String:path];
    NSString *full = [@"/tmp" stringByAppendingPathComponent:name];
    NSData *data = [NSData dataWithContentsOfFile:full];
    if (!data) {
        YTNFixLog(@"server GET %@ -> 404", name);
        const char *nf = "HTTP/1.1 404 Not Found\r\nContent-Length: 0\r\nConnection: close\r\n\r\n";
        write(fd, nf, strlen(nf));
        close(fd);
        return;
    }
    YTNFixLog(@"server GET %@ -> %lu bytes", name, (unsigned long) [data length]);
    NSMutableData *out = [NSMutableData data];
    [out appendData:[[NSString stringWithFormat:
        @"HTTP/1.1 200 OK\r\nContent-Type: application/vnd.apple.mpegurl\r\n"
         @"Content-Length: %lu\r\nAccept-Ranges: none\r\nConnection: close\r\n\r\n",
        (unsigned long) [data length]] dataUsingEncoding:NSUTF8StringEncoding]];
    [out appendData:data];
    const char *bytes = (const char *) [out bytes];
    size_t total = [out length];
    size_t sent = 0;
    while (sent < total) {
        ssize_t w = write(fd, bytes + sent, total - sent);
        if (w <= 0) break;
        sent += (size_t) w;
    }
    close(fd);
}

static void *YTNLocalHLSClientThread(void *arg) {
    @autoreleasepool {
        YTNLocalHLSHandleClient((int) (intptr_t) arg);
    }
    return NULL;
}

static void *YTNLocalHLSServerLoop(void *arg) {
    int srv = socket(AF_INET, SOCK_STREAM, 0);
    if (srv < 0) return NULL;
    int yes = 1;
    setsockopt(srv, SOL_SOCKET, SO_REUSEADDR, &yes, sizeof(yes));
    struct sockaddr_in addr;
    memset(&addr, 0, sizeof(addr));
    addr.sin_family = AF_INET;
    addr.sin_addr.s_addr = htonl(INADDR_LOOPBACK);
    addr.sin_port = htons(8888);
    if (bind(srv, (struct sockaddr *) &addr, sizeof(addr)) != 0) {
        close(srv);
        return NULL;
    }
    if (listen(srv, 8) != 0) {
        close(srv);
        return NULL;
    }
    YTNFixLog(@"local HLS server listening on 127.0.0.1:8888");
    for (;;) {
        int cli = accept(srv, NULL, NULL);
        if (cli < 0) continue;
        pthread_t t;
        if (pthread_create(&t, NULL, YTNLocalHLSClientThread, (void *) (intptr_t) cli) == 0) {
            pthread_detach(t);
        } else {
            close(cli);
        }
    }
    return NULL;
}

static BOOL YTNLocalHLSEnsureServer(void) {
    static dispatch_once_t once;
    static BOOL started = NO;
    dispatch_once(&once, ^{
        @autoreleasepool {
            NSFileManager *fm = [NSFileManager defaultManager];
            for (NSString *fn in [fm contentsOfDirectoryAtPath:@"/tmp" error:nil]) {
                if ([fn hasPrefix:@"ytn_"] && [fn hasSuffix:@".m3u8"]) {
                    [fm removeItemAtPath:[@"/tmp" stringByAppendingPathComponent:fn] error:nil];
                }
            }
        }
        signal(SIGPIPE, SIG_IGN);
        pthread_t thread;
        if (pthread_create(&thread, NULL, YTNLocalHLSServerLoop, NULL) == 0) {
            pthread_detach(thread);
            started = YES;
        }
    });
    return started;
}

static NSData *YTNMaybeInjectLocalHLS(NSData *data) {
    if (!data || [data length] == 0) return data;
    @try {
        id obj = [NSJSONSerialization JSONObjectWithData:data options:0 error:(NSError **) 0];
        if (![obj isKindOfClass:[NSDictionary class]]) {
            NSString *head = [[NSString alloc] initWithData:[data subdataWithRange:NSMakeRange(0, MIN((NSUInteger) 100, [data length]))] encoding:NSUTF8StringEncoding];
            YTNFixLog(@"inject parse-fail class=%@ head=%@", [obj class], head);
            [head release];
            return data;
        }
        NSMutableDictionary *root = [NSMutableDictionary dictionaryWithDictionary:(NSDictionary *) obj];
        NSDictionary *playability = root[@"playabilityStatus"];
        if (![playability isKindOfClass:[NSDictionary class]]) {
            YTNFixLog(@"inject skip: no playabilityStatus");
            return data;
        }
        NSString *status = playability[@"status"];
        if (![status isKindOfClass:[NSString class]] || ![status isEqualToString:@"OK"]) {
            YTNFixLog(@"inject skip: status=%@", status);
            NSString *reason = playability[@"reason"];
            BOOL botWall = [status isEqualToString:@"LOGIN_REQUIRED"] ||
                (reason && [reason rangeOfString:@"not a bot" options:NSCaseInsensitiveSearch].location != NSNotFound);
            if (botWall) {
                YTNFixLog(@"player response bot-wall: status=%@ reason=%@", status, reason);
                YTNInvalidateVisitor();
                return data;
            }
            return data;
        }

        NSMutableDictionary *sd = [NSMutableDictionary dictionary];
        id sdOrig = root[@"streamingData"];
        if ([sdOrig isKindOfClass:[NSDictionary class]]) [sd addEntriesFromDictionary:(NSDictionary *) sdOrig];
        NSArray *formats = sd[@"formats"];

        if ([formats isKindOfClass:[NSArray class]]) {
            for (id item in (NSArray *) formats) {
                if ([item isKindOfClass:[NSDictionary class]]) {
                    id itag = ((NSDictionary *) item)[@"itag"];
                    if ([itag respondsToSelector:@selector(intValue)] && [itag intValue] == 18) {
                        YTNFixLog(@"native itag 18 present in incoming formats, will route via local proxy");
                    }
                }
            }
        }

        NSString *respVid = nil;
        id vdObj = root[@"videoDetails"];
        if ([vdObj isKindOfClass:[NSDictionary class]]) respVid = ((NSDictionary *) vdObj)[@"videoId"];
        if (![respVid isKindOfClass:[NSString class]] || [respVid length] == 0) respVid = nil;
        NSString *activeVid = YTNActiveVideoID();
        BOOL respIsActive = !respVid || !activeVid || [activeVid isEqualToString:respVid];
        if (respIsActive && respVid) YTNMarkActiveVideo(respVid);
        NSString *u134 = nil;
        NSString *u140 = nil;
        NSString *vid = nil;
        @synchronized(YTNLock) {
            u134 = [[YTNLastVideoURL134 copy] autorelease];
            u140 = [[YTNLastAudioURL140 copy] autorelease];
            vid = [[YTNLastVideoID copy] autorelease];
        }
        if (respVid && vid && ![vid isEqualToString:respVid]) {
            u134 = nil;
            u140 = nil;
        }
        BOOL parsedFallback = NO;
        NSDictionary *f134 = YTNFindFormatForItag(data, 134);
        NSDictionary *f140 = YTNFindFormatForItag(data, 140);
        NSDictionary *fprog = YTNFindNativeProg18(data);
        NSString *uprog = fprog ? (NSString *) [fprog objectForKey:@"url"] : nil;
        if (![uprog isKindOfClass:[NSString class]] || [uprog length] == 0) uprog = nil;
        NSString *hlsManifest = YTNFindHLSManifestUrl(data);
        BOOL hasHLSManifest = (hlsManifest && [hlsManifest length] > 0);
        if (!u134 || !u140) {
            u134 = f134 ? (NSString *) [f134 objectForKey:@"url"] : nil;
            u140 = f140 ? (NSString *) [f140 objectForKey:@"url"] : nil;
            if (![u134 isKindOfClass:[NSString class]] || [u134 length] == 0) u134 = nil;
            if (![u140 isKindOfClass:[NSString class]] || [u140 length] == 0) u140 = nil;
            if ((!u134 || !u140) && !uprog && !hasHLSManifest) {
                YTNFixLog(@"player response missing itag 134/140/prog18/hlsManifest: u134=%@ u140=%@ prog=%@ hls=%@",
                          u134 ? @"YES" : @"NO", u140 ? @"YES" : @"NO", uprog ? @"YES" : @"NO", hasHLSManifest ? @"YES" : @"NO");
                YTNInvalidateVisitor();
                return data;
            }
            parsedFallback = YES;
        }
        if (respVid) vid = respVid;
        if (![vid isKindOfClass:[NSString class]] || [vid length] == 0) return data;

        if (respIsActive) {
            @synchronized(YTNLock) {
                [YTNLastVideoURL134 release];
                YTNLastVideoURL134 = [u134 copy];
                [YTNLastAudioURL140 release];
                YTNLastAudioURL140 = [u140 copy];
                [YTNLastProgURL18 release];
                YTNLastProgURL18 = [uprog copy];
                [YTNLastVideoID release];
                YTNLastVideoID = [vid copy];
                if (parsedFallback) YTNCacheIsProvisional = YES;
            }
        }
        if (uprog) YTNStoreProgForVideo(vid, uprog);
        double dur = YTNDurationSecondsFromData(data, f134);
        long long clen134 = YTNLongLongFromValue([f134 objectForKey:@"contentLength"]);
        long long clen140 = YTNLongLongFromValue([f140 objectForKey:@"contentLength"]);
        BOOL hasNativeProg18 = (uprog != nil);
        if (!YTNIsiOS10OrLater() && !hasNativeProg18 && !hasHLSManifest) {
            YTNFixLog(@"iOS<10: no native itag18 or hlsManifestUrl, skipping fMP4 injection to avoid AVPlayer crash");
        } else if (u134 && u140) {
            long long vInitS = 0, vInitE = 0, vIdxE = 0, aInitS = 0, aInitE = 0, aIdxE = 0;
            BOOL vInitOK = NO, vIdxOK = NO, aInitOK = NO, aIdxOK = NO;
            YTNRangePair(f134, @"initRange", &vInitS, &vInitE, &vInitOK);
            {
                long long vIdxS = 0;
                YTNRangePair(f134, @"indexRange", &vIdxS, &vIdxE, &vIdxOK);
            }
            YTNRangePair(f140, @"initRange", &aInitS, &aInitE, &aInitOK);
            {
                long long aIdxS = 0;
                YTNRangePair(f140, @"indexRange", &aIdxS, &aIdxE, &aIdxOK);
            }
            YTNWriteHLSForVideo(vid, u134, u140, dur, clen134, clen140,
                                vInitOK ? vInitS : -1, vInitOK ? vInitE : -1, vIdxOK ? vIdxE : -1,
                                aInitOK ? aInitS : -1, aInitOK ? aInitE : -1, aIdxOK ? aIdxE : -1);
        } else if (hasHLSManifest) {
            YTNFixLog(@"using hlsManifestUrl for playback: %@", hlsManifest);
        }
        NSString *localURL = nil;
        if (uprog) {
            localURL = [NSString stringWithFormat:@"http://127.0.0.1:8888/ytn_%@/prog", vid];
        } else {
            NSString *masterPath = [NSString stringWithFormat:@"/tmp/ytn_%@_master.m3u8", vid];
            if (![[NSFileManager defaultManager] fileExistsAtPath:masterPath]) return data;
            localURL = [NSString stringWithFormat:@"http://127.0.0.1:8888/ytn_%@_master.m3u8", vid];
        }

        NSMutableDictionary *fake18 = [(f134 ? f134 : fprog) mutableCopy];
        [fake18 setObject:[NSNumber numberWithInt:18] forKey:@"itag"];
        [fake18 setObject:localURL forKey:@"url"];
        [fake18 setObject:@"video/mp4; codecs=\"avc1.42001E, mp4a.40.2\"" forKey:@"mimeType"];
        [fake18 setObject:[NSNumber numberWithInt:360] forKey:@"height"];
        [fake18 setObject:[NSNumber numberWithInt:640] forKey:@"width"];
        [fake18 setObject:@"360p" forKey:@"qualityLabel"];
        [fake18 setObject:@"360p" forKey:@"quality"];
        [fake18 setObject:@"audio/video" forKey:@"projectionType"];
        [fake18 setObject:[NSNumber numberWithInt:30] forKey:@"fps"];
        [fake18 setObject:@"AUDIO_QUALITY_MEDIUM" forKey:@"audioQuality"];
        [fake18 setObject:@"44100" forKey:@"audioSampleRate"];
        [fake18 setObject:@2 forKey:@"audioChannels"];
        [fake18 setObject:[NSNumber numberWithLongLong:[[NSNumber numberWithDouble:dur * 1000.0] longLongValue]] forKey:@"approxDurationMs"];
        if (uprog) {
            long long clenProg = YTNLongLongFromValue([fprog objectForKey:@"contentLength"]);
            if (clenProg > 0) [fake18 setObject:[NSNumber numberWithLongLong:clenProg] forKey:@"contentLength"];
        }
        NSMutableArray *newFormats = [NSMutableArray array];
        [newFormats addObject:fake18];
        if ([formats isKindOfClass:[NSArray class]]) [newFormats addObjectsFromArray:(NSArray *) formats];
        sd[@"formats"] = newFormats;
        root[@"streamingData"] = sd;
        NSData *out = [NSJSONSerialization dataWithJSONObject:root options:0 error:nil];
        if (out && [out length] > 0) {
            YTNFixLog(@"injected itag 18 (%@) for %@ (url=%@)", uprog ? @"prog18" : @"split-hls", vid, localURL);
            YTNFixLog(@"ready: tracks=2");
            return out;
        }
    } @catch (NSException *e) {
        YTNFixLog(@"inject exc: %@", e);
    }
    return data;
}

static NSString *YTNSelfFetchClientName(int mode) {
    if (mode == 0) return @"VISIONOS";
    if (mode == 1) return @"ANDROID";
    if (mode == 2) return @"ANDROID_VR";
    if (mode == 3) return @"TVHTML5_EMBEDDED";
    if (mode == 4) return @"IOS";
    if (mode == 5) return @"MWEB";
    return @"WEB";
}

static NSData *YTNSelfFetchData(NSString *videoId, NSString *visitor, int mode) {
    @try {
        NSDictionary *client = nil;
        if (mode == 0) {
            client = [NSDictionary
                dictionaryWithObjectsAndKeys:@"VISIONOS", @"clientName", @"1.02", @"clientVersion", @"Apple",
                                             @"deviceMake", @"RealityDevice14,1", @"deviceModel", @"en", @"hl",
                                             @"US", @"gl", @"visionOS", @"osName", @"1.0.2.21O209", @"osVersion",
                                             kYTNVisionOSUserAgent, @"userAgent", visitor, @"visitorData", nil];
        } else if (mode == 2) {
            client = [NSDictionary
                dictionaryWithObjectsAndKeys:@"ANDROID_VR", @"clientName", @"1.60.19", @"clientVersion",
                                             @"Google", @"deviceMake", @"Quest 3", @"deviceModel", @"en", @"hl",
                                             @"US", @"gl", @"Android", @"osName", @"12L", @"osVersion",
                                             [NSNumber numberWithInt:32], @"androidSdkVersion",
                                             visitor, @"visitorData", nil];
        } else if (mode == 3) {
            client = [NSDictionary
                dictionaryWithObjectsAndKeys:@"TVHTML5_SIMPLY_EMBEDDED_PLAYER", @"clientName", @"2.0",
                                             @"clientVersion", @"en", @"hl", @"US", @"gl",
                                             visitor, @"visitorData", nil];
        } else if (mode == 4) {
            client = [NSDictionary
                dictionaryWithObjectsAndKeys:@"IOS", @"clientName", @"20.10.4", @"clientVersion",
                                             @"Apple", @"deviceMake", @"iPhone14,2", @"deviceModel",
                                             @"en", @"hl", @"US", @"gl", @"iOS", @"osName",
                                             @"16.6", @"osVersion",
                                             @"America/Los_Angeles", @"timeZone",
                                             [NSNumber numberWithInt:-420], @"utcOffsetMinutes",
                                             [NSArray array], @"experimentIds",
                                             @"", @"experimentsToken",
                                             visitor, @"visitorData", nil];
        } else if (mode == 5) {
            client = [NSDictionary
                dictionaryWithObjectsAndKeys:@"MWEB", @"clientName", @"2.20240726.00.00", @"clientVersion",
                                             @"en", @"hl", @"US", @"gl",
                                             visitor, @"visitorData", nil];
        } else {
            client = [NSDictionary
                dictionaryWithObjectsAndKeys:@"WEB", @"clientName", @"2.20240726.00.00", @"clientVersion",
                                             @"en", @"hl", @"US", @"gl",
                                             visitor, @"visitorData", nil];
        }
        NSMutableDictionary *body = [NSMutableDictionary
            dictionaryWithObjectsAndKeys:[NSDictionary dictionaryWithObject:client forKey:@"client"], @"context",
                                         videoId, @"videoId", [NSNumber numberWithBool:YES], @"contentCheckOk",
                                         [NSNumber numberWithBool:YES], @"racyCheckOk", nil];
        if (mode == 1) {
            [body setObject:[NSDictionary
                                dictionaryWithObject:[NSDictionary
                                                         dictionaryWithObjectsAndKeys:@"HTML5_PREF_WANTS",
                                                                                     @"html5Preference",
                                                                                     [NSNumber numberWithInt:20789],
                                                                                     @"signatureTimestamp", nil]
                                                   forKey:@"contentPlaybackContext"]
                          forKey:@"playbackContext"];
        }
        NSData *payload = [NSJSONSerialization dataWithJSONObject:body options:0 error:nil];
        if (!payload) return nil;
        id req = ((id (*)(id,SEL,id,NSUInteger,double))objc_msgSend)(NSClassFromString(@"NSMutableURLRequest"), @selector(requestWithURL:cachePolicy:timeoutInterval:), [NSURL URLWithString:@"https://www.youtube.com/youtubei/v1/player?prettyPrint=false"], (NSUInteger)NSURLRequestReloadIgnoringLocalCacheData, 20.0);
        [req setHTTPMethod:@"POST"];
        [req setValue:@"application/json" forHTTPHeaderField:@"Content-Type"];
        NSString *ua = nil;
        NSString *cn = nil;
        NSString *cv = nil;
        if (mode == 0) {
            ua = kYTNVisionOSUserAgent;
            cn = @"101";
            cv = @"1.02";
        } else if (mode == 1) {
            ua = kYTNAndroidUserAgent;
            cn = @"3";
            cv = kYTNAndroidVersion;
        } else if (mode == 2) {
            ua = @"com.google.android.apps.youtube.vr.oculus/1.60.19 (Linux; U; Android 12L; eureka-user Build/SQ3A.220605.009.A1) gzip";
            cn = @"28";
            cv = @"1.60.19";
        } else if (mode == 3) {
            ua = @"Mozilla/5.0 (ChromiumStylePlatform) Cobalt/Version";
            cn = @"85";
            cv = @"2.0";
        } else if (mode == 4) {
            ua = @"com.google.ios.youtube/20.10.4 (iPhone14,2; U; CPU iOS 16_6 like Mac OS X;)";
            cn = @"5";
            cv = @"20.10.4";
        } else if (mode == 5) {
            ua = @"Mozilla/5.0 (iPhone; CPU iPhone OS 17_5_1 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.5 Mobile/15E148 Safari/604.1";
            cn = @"2";
            cv = @"2.20240726.00.00";
        } else {
            ua = @"Mozilla/5.0 (iPhone; CPU iPhone OS 17_5_1 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.5 Mobile/15E148 Safari/604.1";
            cn = @"1";
            cv = @"2.20240726.00.00";
        }
        [req setValue:ua forHTTPHeaderField:@"User-Agent"];
        [req setValue:cn forHTTPHeaderField:@"X-YouTube-Client-Name"];
        [req setValue:cv forHTTPHeaderField:@"X-YouTube-Client-Version"];
        [req setValue:@"2" forHTTPHeaderField:@"X-Goog-Api-Format-Version"];
        [req setValue:visitor forHTTPHeaderField:@"X-Goog-Visitor-Id"];
        [req setHTTPBody:payload];
        id resp = nil;
        NSError *err = nil;
        NSData *data = [NSClassFromString(@"NSURLConnection") sendSynchronousRequest:req returningResponse:&resp error:&err];
        if (err || !data) {
            YTNFixLog(@"self-fetch (%@) error code=%ld", YTNSelfFetchClientName(mode),
                      err ? (long) [err code] : -1);
            return nil;
        }
        NSInteger httpStatus = 0;
        @try {
            httpStatus = [(id) resp statusCode];
        } @catch (NSException *e) {
            httpStatus = 0;
        }
        NSString *pstatus = nil;
        NSString *preason = nil;
        @try {
            id j = [NSJSONSerialization JSONObjectWithData:data options:0 error:nil];
            if ([j isKindOfClass:[NSDictionary class]]) {
                id ps = j[@"playabilityStatus"];
                if ([ps isKindOfClass:[NSDictionary class]]) {
                    pstatus = ps[@"status"];
                    preason = ps[@"reason"];
                }
            }
        } @catch (NSException *e) {
        }
        YTNFixLog(@"self-fetch (%@) got %lu bytes http=%ld playability=%@ reason=%@",
                  YTNSelfFetchClientName(mode), (unsigned long) [data length],
                  (long) httpStatus, pstatus, preason);
        return data;
    } @catch (NSException *e) {
        YTNFixLog(@"self-fetch (%@) exception: %@", YTNSelfFetchClientName(mode), e);
        return nil;
    }
}

static NSDictionary *YTNFindFormatOrNil(NSData *data, int itag) {
    NSDictionary *f = YTNFindFormatForItag(data, itag);
    return f ? f : (NSDictionary *) nil;
}

static NSData *YTNSelfFetchAuthenticated(id originalRequest, BOOL useIOS) {
    if (!originalRequest) return nil;
    @try {
        NSURL *origURL = [(NSURLRequest *) originalRequest URL];
        if (!origURL) return nil;
        NSString *abs = [origURL absoluteString];
        if ([abs rangeOfString:@"www.youtube.com/youtubei/v1/player"].location != NSNotFound) return nil;
        NSString *urlStr = [abs stringByReplacingOccurrencesOfString:@"https://youtubei.googleapis.com/"
                                                             withString:@"https://www.youtube.com/"];
        if (useIOS) {
            urlStr = @"https://www.youtube.com/youtubei/v1/player?prettyPrint=false";
        }
        id req = ((id (*)(id, SEL, id, NSUInteger, double)) objc_msgSend)(
            NSClassFromString(@"NSMutableURLRequest"), @selector(requestWithURL:cachePolicy:timeoutInterval:),
            [NSURL URLWithString:urlStr], (NSUInteger) NSURLRequestReloadIgnoringLocalCacheData, 20.0);
        [req setHTTPMethod:@"POST"];
        NSDictionary *headers = [(NSURLRequest *) originalRequest allHTTPHeaderFields];
        YTNFixLog(@"session headers auth=%@ cookie=%@ authuser=%@ pageid=%@",
                  [headers objectForKey:@"Authorization"] ? @"YES" : @"NO",
                  [headers objectForKey:@"Cookie"] ? @"YES" : @"NO",
                  [headers objectForKey:@"X-Goog-AuthUser"] ? @"YES" : @"NO",
                  [headers objectForKey:@"X-Goog-PageId"] ? @"YES" : @"NO");
        for (NSString *k in headers) {
            [req setValue:[headers objectForKey:k] forHTTPHeaderField:k];
        }
        NSData *body = [(NSURLRequest *) originalRequest HTTPBody];
        if (useIOS && body) {
            @try {
                id j = [NSJSONSerialization JSONObjectWithData:body options:0 error:nil];
                if ([j isKindOfClass:[NSDictionary class]]) {
                    NSMutableDictionary *mj = [j mutableCopy];
                    id ctxObj = [mj objectForKey:@"context"];
                    if ([ctxObj isKindOfClass:[NSDictionary class]]) {
                        NSMutableDictionary *ctx = [ctxObj mutableCopy];
                        NSMutableDictionary *cl = [[ctx objectForKey:@"client"] mutableCopy];
                        if (!cl) cl = [NSMutableDictionary dictionary];
                        [cl setObject:@"IOS" forKey:@"clientName"];
                        [cl setObject:@"20.10.4" forKey:@"clientVersion"];
                        [cl setObject:@"Apple" forKey:@"deviceMake"];
                        [cl setObject:@"iPad2,1" forKey:@"deviceModel"];
                        [cl setObject:@"iPhone" forKey:@"osName"];
                        [cl setObject:@"9.3.5" forKey:@"osVersion"];
                        [cl setObject:@"es" forKey:@"hl"];
                        [cl setObject:@"CO" forKey:@"gl"];
                        [cl setObject:@"Mozilla/5.0 (iPad; CPU OS 9_3_5 like Mac OS X) AppleWebKit/601.1.46 (KHTML, like Gecko) Version/9.0 Mobile/13G36 Safari/601.1" forKey:@"userAgent"];
                        [ctx setObject:cl forKey:@"client"];
                        [mj setObject:ctx forKey:@"context"];
                        NSData *nb = [NSJSONSerialization dataWithJSONObject:mj options:0 error:nil];
                        if (nb) body = nb;
                    }
                }
            } @catch (NSException *e) {
            }
            [req setValue:@"5" forHTTPHeaderField:@"X-YouTube-Client-Name"];
            [req setValue:@"20.10.4" forHTTPHeaderField:@"X-YouTube-Client-Version"];
            [req setValue:@"Mozilla/5.0 (iPad; CPU OS 9_3_5 like Mac OS X) AppleWebKit/601.1.46 (KHTML, like Gecko) Version/9.0 Mobile/13G36 Safari/601.1" forHTTPHeaderField:@"User-Agent"];
        }
        [req setValue:@"2" forHTTPHeaderField:@"X-Goog-Api-Format-Version"];
        [req setHTTPShouldHandleCookies:YES];
        [req setHTTPBody:body];
        id resp = nil;
        NSError *err = nil;
        NSData *data = [NSClassFromString(@"NSURLConnection") sendSynchronousRequest:req returningResponse:&resp error:&err];
        if (!data || err) {
            YTNFixLog(@"self-fetch (%@) error code=%ld", useIOS ? @"SESSION IOS" : @"SESSION",
                      err ? (long) [err code] : -1);
            return nil;
        }
        NSInteger httpStatus = 0;
        @try { httpStatus = [(NSHTTPURLResponse *) resp statusCode]; } @catch (NSException *e) { httpStatus = 0; }
        NSString *pstatus = nil;
        NSString *preason = nil;
        @try {
            id j = [NSJSONSerialization JSONObjectWithData:data options:0 error:nil];
            if ([j isKindOfClass:[NSDictionary class]]) {
                id ps = j[@"playabilityStatus"];
                if ([ps isKindOfClass:[NSDictionary class]]) {
                    pstatus = ps[@"status"];
                    preason = ps[@"reason"];
                }
            }
        } @catch (NSException *e) {
        }
        YTNFixLog(@"self-fetch (%@) got %lu bytes http=%ld playability=%@ reason=%@",
                  useIOS ? @"SESSION IOS" : @"SESSION", (unsigned long) [data length], (long) httpStatus, pstatus, preason);
        return data;
    } @catch (NSException *e) {
        YTNFixLog(@"self-fetch (%@) exception: %@", useIOS ? @"SESSION IOS" : @"SESSION", e);
        return nil;
    }
}

static NSArray *YTNSelfFetchOnce(NSString *videoId, NSString *visitor, int mode) {
    NSData *data = YTNSelfFetchData(videoId, visitor, mode);
    if (!data) return nil;
    NSDictionary *f134 = YTNFindFormatForItag(data, 134);
    NSDictionary *f140 = YTNFindFormatForItag(data, 140);
    NSString *u134 = f134 ? (NSString *) [f134 objectForKey:@"url"] : nil;
    NSString *u140 = f140 ? (NSString *) [f140 objectForKey:@"url"] : nil;
    if (![u134 isKindOfClass:[NSString class]] || [u134 length] == 0) u134 = nil;
    if (![u140 isKindOfClass:[NSString class]] || [u140 length] == 0) u140 = nil;
    NSDictionary *fprog = YTNFindNativeProg18(data);
    NSString *uprog = fprog ? (NSString *) [fprog objectForKey:@"url"] : nil;
    if (![uprog isKindOfClass:[NSString class]] || [uprog length] == 0) uprog = nil;
    NSString *hlsManifest = YTNFindHLSManifestUrl(data);
    YTNLogPlayerItags(data, YTNSelfFetchClientName(mode));
    YTNFixLog(@"self-fetch (%@) got %lu bytes itag134=%@ itag140=%@ prog18=%@ hlsManifest=%@", YTNSelfFetchClientName(mode),
              (unsigned long) [data length], u134 ? @"YES" : @"NO", u140 ? @"YES" : @"NO", uprog ? @"YES" : @"NO", hlsManifest ? @"YES" : @"NO");
    if ((u134 && u140) || uprog || hlsManifest) {
        double dur = YTNDurationSecondsFromData(data, f134);
        long long clen134 = YTNLongLongFromValue([f134 objectForKey:@"contentLength"]);
        long long clen140 = YTNLongLongFromValue([f140 objectForKey:@"contentLength"]);
        long long clenProg = YTNLongLongFromValue([fprog objectForKey:@"contentLength"]);
        NSMutableArray *arr = [NSMutableArray array];
        [arr addObject:u134 ? u134 : @""];
        [arr addObject:u140 ? u140 : @""];
        [arr addObject:[NSNumber numberWithDouble:dur]];
        [arr addObject:[NSNumber numberWithLongLong:clen134]];
        [arr addObject:[NSNumber numberWithLongLong:clen140]];
        [arr addObject:uprog ? uprog : @""];
        [arr addObject:[NSNumber numberWithLongLong:clenProg]];
        long long rInitS = 0, rInitE = 0, rIdxS = 0, rIdxE = 0, rvInitS = 0, rvInitE = 0, rvIdxS = 0, rvIdxE = 0;
        BOOL rInitOK = NO, rIdxOK = NO, rvInitOK = NO, rvIdxOK = NO;
        YTNRangePair(f134, @"initRange", &rInitS, &rInitE, &rInitOK);
        YTNRangePair(f134, @"indexRange", &rIdxS, &rIdxE, &rIdxOK);
        YTNRangePair(f140, @"initRange", &rvInitS, &rvInitE, &rvInitOK);
        YTNRangePair(f140, @"indexRange", &rvIdxS, &rvIdxE, &rvIdxOK);
        [arr addObject:[NSNumber numberWithLongLong:rInitOK ? rInitS : -1]];
        [arr addObject:[NSNumber numberWithLongLong:rInitOK ? rInitE : -1]];
        [arr addObject:[NSNumber numberWithLongLong:rIdxOK ? rIdxE : -1]];
        [arr addObject:[NSNumber numberWithLongLong:rvInitOK ? rvInitS : -1]];
        [arr addObject:[NSNumber numberWithLongLong:rvInitOK ? rvInitE : -1]];
        [arr addObject:[NSNumber numberWithLongLong:rvIdxOK ? rvIdxE : -1]];
        [arr addObject:hlsManifest ? hlsManifest : @""];
        return arr;
    }
    return nil;
}

static void YTNFetchAdaptiveAndInject(NSString *videoId) {
    if (!videoId || [videoId length] == 0) return;
    @autoreleasepool {
        BOOL shouldFetch = NO;
        NSDate *waitDeadline = [NSDate dateWithTimeIntervalSinceNow:12];
        for (;;) {
            @synchronized(YTNLock) {
                if (YTNSelfFetchInFlight && [YTNSelfFetchInFlight isEqualToString:videoId]) {
                    shouldFetch = NO;
                } else {
                    [YTNSelfFetchInFlight release];
                    YTNSelfFetchInFlight = [videoId copy];
                    shouldFetch = YES;
                }
            }
            if (shouldFetch) break;
            if ([[NSDate date] compare:waitDeadline] != NSOrderedAscending) {
                YTNFixLog(@"self-fetch wait timeout %@", videoId);
                return;
            }
            [NSThread sleepForTimeInterval:0.2];
            @synchronized(YTNLock) {
                if (!YTNSelfFetchInFlight || ![YTNSelfFetchInFlight isEqualToString:videoId]) {
                    YTNFixLog(@"self-fetch wait done %@", videoId);
                    return;
                }
            }
        }
        @try {
            NSString *visitor = YTNCurrentVisitor();
            if (!visitor) {
                YTNFixLog(@"self-fetch: no visitor, requesting fresh");
                visitor = YTNEnsureFreshVisitorSync() ? YTNCurrentVisitor() : nil;
            }
            if (!visitor) {
                YTNFixLog(@"self-fetch: visitor fetch failed");
            } else {
                NSArray *urls = nil;
                if (!YTNIsiOS10OrLater()) {
                    urls = YTNSelfFetchOnce(videoId, visitor, 4);
                    if (!urls) {
                        YTNFixLog(@"self-fetch IOS failed, falling back to VISIONOS");
                        urls = YTNSelfFetchOnce(videoId, visitor, 0);
                    }
                    if (!urls) {
                        YTNFixLog(@"self-fetch VISIONOS failed, falling back to ANDROID");
                        urls = YTNSelfFetchOnce(videoId, visitor, 1);
                    }
                    if (!urls) {
                        YTNFixLog(@"self-fetch ANDROID failed, falling back to MWEB");
                        urls = YTNSelfFetchOnce(videoId, visitor, 5);
                    }
                    if (!urls) {
                        YTNFixLog(@"self-fetch MWEB failed, falling back to WEB");
                        urls = YTNSelfFetchOnce(videoId, visitor, 6);
                    }
                } else {
                    urls = YTNSelfFetchOnce(videoId, visitor, 0);
                    if (!urls) {
                        YTNFixLog(@"self-fetch VISIONOS failed, falling back to ANDROID");
                        urls = YTNSelfFetchOnce(videoId, visitor, 1);
                    }
                    if (!urls) {
                        YTNFixLog(@"self-fetch ANDROID failed, falling back to IOS");
                        urls = YTNSelfFetchOnce(videoId, visitor, 4);
                    }
                    if (!urls) {
                        YTNFixLog(@"self-fetch IOS failed, falling back to MWEB");
                        urls = YTNSelfFetchOnce(videoId, visitor, 5);
                    }
                    if (!urls) {
                        YTNFixLog(@"self-fetch MWEB failed, falling back to WEB");
                        urls = YTNSelfFetchOnce(videoId, visitor, 6);
                    }
                }
                if (urls) {
                    NSString *u134 = [urls objectAtIndex:0];
                    NSString *u140 = [urls objectAtIndex:1];
                    if (![u134 isKindOfClass:[NSString class]] || [u134 length] == 0) u134 = nil;
                    if (![u140 isKindOfClass:[NSString class]] || [u140 length] == 0) u140 = nil;
                    double dur = [[urls objectAtIndex:2] doubleValue];
                    long long clen134 = [[urls objectAtIndex:3] longLongValue];
                    long long clen140 = [[urls objectAtIndex:4] longLongValue];
                    NSString *uprog = [urls objectAtIndex:5];
                    if (![uprog isKindOfClass:[NSString class]] || [uprog length] == 0) uprog = nil;
                    long long clenProg = [[urls objectAtIndex:6] longLongValue];
                    long long vInitS = [[urls objectAtIndex:7] longLongValue];
                    long long vInitE = [[urls objectAtIndex:8] longLongValue];
                    long long vIdxE = [[urls objectAtIndex:9] longLongValue];
                    long long aInitS = [[urls objectAtIndex:10] longLongValue];
                    long long aInitE = [[urls objectAtIndex:11] longLongValue];
                    long long aIdxE = [[urls objectAtIndex:12] longLongValue];
                    NSString *hlsManifest = [urls objectAtIndex:13];
                    if (![hlsManifest isKindOfClass:[NSString class]] || [hlsManifest length] == 0) hlsManifest = nil;
                    @synchronized(YTNLock) {
                        [YTNLastVideoURL134 release];
                        YTNLastVideoURL134 = [u134 copy];
                        [YTNLastAudioURL140 release];
                        YTNLastAudioURL140 = [u140 copy];
                        [YTNLastProgURL18 release];
                        YTNLastProgURL18 = [uprog copy];
                        [YTNLastVideoID release];
                        YTNLastVideoID = [videoId copy];
                    }
                    if (uprog) YTNStoreProgForVideo(videoId, uprog);
                    if (!YTNIsiOS10OrLater() && !uprog && !hlsManifest) {
                        YTNFixLog(@"iOS<10: no native itag18 or hlsManifestUrl, skipping fMP4 injection to avoid AVPlayer crash");
                    } else if (u134 && u140) {
                        YTNWriteHLSForVideo(videoId, u134, u140, dur, clen134, clen140,
                                            vInitS >= 0 ? vInitS : -1, vInitS >= 0 ? vInitE : -1, vIdxE >= 0 ? vIdxE : -1,
                                            aInitS >= 0 ? aInitS : -1, aInitS >= 0 ? aInitE : -1, aIdxE >= 0 ? aIdxE : -1);
                    } else if (hlsManifest) {
                        YTNFixLog(@"using hlsManifestUrl for playback: %@", hlsManifest);
                    }
                    YTNFixLog(@"self-fetch OK for %@", videoId);
                }
            }
        } @catch (NSException *e) {
            YTNFixLog(@"self-fetch exc: %@", e);
        }
        @synchronized(YTNLock) {
            if (YTNSelfFetchInFlight && [YTNSelfFetchInFlight isEqualToString:videoId]) {
                [YTNSelfFetchInFlight release];
                YTNSelfFetchInFlight = nil;
            }
        }
    }
}

static void YTNStoreProgForVideo(NSString *videoId, NSString *url) {
    if (!videoId || !url) return;
    NSString *p = [NSString stringWithFormat:@"/tmp/ytn_%@_p.url", videoId];
    [[url dataUsingEncoding:NSUTF8StringEncoding] writeToFile:p atomically:YES];
}

static NSData *YTNMaybeInjectLocalHLSMPEGTS(NSData *data) {
    if (!data || [data length] == 0) return data;
    @try {
        id obj = [NSJSONSerialization JSONObjectWithData:data options:0 error:(NSError **) 0];
        if (![obj isKindOfClass:[NSDictionary class]]) {
            return data;
        }
        NSMutableDictionary *root = [NSMutableDictionary dictionaryWithDictionary:(NSDictionary *) obj];
        NSDictionary *playability = root[@"playabilityStatus"];
        if (![playability isKindOfClass:[NSDictionary class]]) {
            return data;
        }
        NSString *status = playability[@"status"];
        if (![status isKindOfClass:[NSString class]] || ![status isEqualToString:@"OK"]) {
            return data;
        }
        NSMutableDictionary *sd = [NSMutableDictionary dictionary];
        id sdOrig = root[@"streamingData"];
        if ([sdOrig isKindOfClass:[NSDictionary class]]) [sd addEntriesFromDictionary:(NSDictionary *) sdOrig];
        NSArray *formats = sd[@"formats"];
        NSString *respVid = nil;
        id vdObj = root[@"videoDetails"];
        if ([vdObj isKindOfClass:[NSDictionary class]]) respVid = ((NSDictionary *) vdObj)[@"videoId"];
        if (![respVid isKindOfClass:[NSString class]] || [respVid length] == 0) respVid = nil;
        NSString *activeVid = YTNActiveVideoID();
        BOOL respIsActive = !respVid || !activeVid || [activeVid isEqualToString:respVid];
        if (respIsActive && respVid) YTNMarkActiveVideo(respVid);
        NSString *u134 = nil;
        NSString *u140 = nil;
        NSString *vid = nil;
        @synchronized(YTNLock) {
            u134 = [[YTNLastVideoURL134 copy] autorelease];
            u140 = [[YTNLastAudioURL140 copy] autorelease];
            vid = [[YTNLastVideoID copy] autorelease];
        }
        if (respVid && vid && ![vid isEqualToString:respVid]) {
            u134 = nil;
            u140 = nil;
        }
        BOOL parsedFallback = NO;
        NSDictionary *f134 = YTNFindFormatForItag(data, 134);
        NSDictionary *f140 = YTNFindFormatForItag(data, 140);
        NSDictionary *fprog = YTNFindNativeProg18(data);
        NSString *uprog = fprog ? (NSString *) [fprog objectForKey:@"url"] : nil;
        if (![uprog isKindOfClass:[NSString class]] || [uprog length] == 0) uprog = nil;
        NSString *hlsManifest = YTNFindHLSManifestUrl(data);
        BOOL hasHLSManifest = (hlsManifest && [hlsManifest length] > 0);
        if (!u134 || !u140) {
            u134 = f134 ? (NSString *) [f134 objectForKey:@"url"] : nil;
            u140 = f140 ? (NSString *) [f140 objectForKey:@"url"] : nil;
            if (![u134 isKindOfClass:[NSString class]] || [u134 length] == 0) u134 = nil;
            if (![u140 isKindOfClass:[NSString class]] || [u140 length] == 0) u140 = nil;
            if ((!u134 || !u140) && !uprog && !hasHLSManifest) {
                YTNInvalidateVisitor();
                return data;
            }
            parsedFallback = YES;
        }
        if (respVid) vid = respVid;
        if (![vid isKindOfClass:[NSString class]] || [vid length] == 0) return data;
        if (respIsActive) {
            @synchronized(YTNLock) {
                [YTNLastVideoURL134 release];
                YTNLastVideoURL134 = [u134 copy];
                [YTNLastAudioURL140 release];
                YTNLastAudioURL140 = [u140 copy];
                [YTNLastProgURL18 release];
                YTNLastProgURL18 = [uprog copy];
                [YTNLastVideoID release];
                YTNLastVideoID = [vid copy];
                if (parsedFallback) YTNCacheIsProvisional = YES;
            }
        }
        if (uprog) YTNStoreProgForVideo(vid, uprog);
        double dur = YTNDurationSecondsFromData(data, f134);
        long long clen134 = YTNLongLongFromValue([f134 objectForKey:@"contentLength"]);
        long long clen140 = YTNLongLongFromValue([f140 objectForKey:@"contentLength"]);
        BOOL hasNativeProg18 = (uprog != nil);
        if (!YTNIsiOS10OrLater() && !hasNativeProg18 && !hasHLSManifest) {
            YTNFixLog(@"iOS<10: no native itag18 or hlsManifestUrl, skipping MPEG-TS injection");
        } else if (u134 && u140) {
            long long vInitS = 0, vInitE = 0, vIdxE = 0, aInitS = 0, aInitE = 0, aIdxE = 0;
            BOOL vInitOK = NO, vIdxOK = NO, aInitOK = NO, aIdxOK = NO;
            YTNRangePair(f134, @"initRange", &vInitS, &vInitE, &vInitOK);
            {
                long long vIdxS = 0;
                YTNRangePair(f134, @"indexRange", &vIdxS, &vIdxE, &vIdxOK);
            }
            YTNRangePair(f140, @"initRange", &aInitS, &aInitE, &aInitOK);
            {
                long long aIdxS = 0;
                YTNRangePair(f140, @"indexRange", &aIdxS, &aIdxE, &aIdxOK);
            }
            YTNWriteMPEGTSForVideo(vid, u134, u140, dur, clen134, clen140,
                                   vInitOK ? vInitS : -1, vInitOK ? vInitE : -1, vIdxOK ? vIdxE : -1,
                                   aInitOK ? aInitS : -1, aInitOK ? aInitE : -1, aIdxOK ? aIdxE : -1);
        } else if (hasHLSManifest) {
            YTNFixLog(@"using hlsManifestUrl for playback: %@", hlsManifest);
        }
        NSString *localURL = nil;
        if (uprog) {
            localURL = [NSString stringWithFormat:@"http://127.0.0.1:8888/ytn_%@/prog", vid];
        } else {
            NSString *masterPath = [NSString stringWithFormat:@"/tmp/ytn_%@_master.m3u8", vid];
            if (![[NSFileManager defaultManager] fileExistsAtPath:masterPath]) return data;
            localURL = [NSString stringWithFormat:@"http://127.0.0.1:8888/ytn_%@_master.m3u8", vid];
        }
        NSMutableDictionary *fake18 = [(f134 ? f134 : fprog) mutableCopy];
        [fake18 setObject:[NSNumber numberWithInt:18] forKey:@"itag"];
        [fake18 setObject:localURL forKey:@"url"];
        [fake18 setObject:@"video/mp4; codecs=\"avc1.42001E, mp4a.40.2\"" forKey:@"mimeType"];
        [fake18 setObject:[NSNumber numberWithInt:360] forKey:@"height"];
        [fake18 setObject:[NSNumber numberWithInt:640] forKey:@"width"];
        [fake18 setObject:@"360p" forKey:@"qualityLabel"];
        [fake18 setObject:@"360p" forKey:@"quality"];
        [fake18 setObject:@"audio/video" forKey:@"projectionType"];
        [fake18 setObject:[NSNumber numberWithInt:30] forKey:@"fps"];
        [fake18 setObject:@"AUDIO_QUALITY_MEDIUM" forKey:@"audioQuality"];
        [fake18 setObject:@"44100" forKey:@"audioSampleRate"];
        [fake18 setObject:@2 forKey:@"audioChannels"];
        [fake18 setObject:[NSNumber numberWithLongLong:[[NSNumber numberWithDouble:dur * 1000.0] longLongValue]] forKey:@"approxDurationMs"];
        if (uprog) {
            long long clenProg = YTNLongLongFromValue([fprog objectForKey:@"contentLength"]);
            if (clenProg > 0) [fake18 setObject:[NSNumber numberWithLongLong:clenProg] forKey:@"contentLength"];
        }
        NSMutableArray *newFormats = [NSMutableArray array];
        [newFormats addObject:fake18];
        if ([formats isKindOfClass:[NSArray class]]) [newFormats addObjectsFromArray:(NSArray *) formats];
        sd[@"formats"] = newFormats;
        root[@"streamingData"] = sd;
        NSData *out = [NSJSONSerialization dataWithJSONObject:root options:0 error:nil];
        if (out && [out length] > 0) {
            YTNFixLog(@"injected itag 18 (%@) for %@ (url=%@)", uprog ? @"prog18" : @"mpegts-hls", vid, localURL);
            return out;
        }
    } @catch (NSException *e) {
        YTNFixLog(@"inject MPEG-TS exc: %@", e);
    }
    return data;
}

static void YTNLogPlayerItags(NSData *data, NSString *clientName) {
    if (!data || [data length] == 0) return;
    @try {
        id obj = [NSJSONSerialization JSONObjectWithData:data options:0 error:nil];
        if (![obj isKindOfClass:[NSDictionary class]]) return;
        id sd = obj[@"streamingData"];
        if (![sd isKindOfClass:[NSDictionary class]]) return;
        id formats = sd[@"formats"];
        if (![formats isKindOfClass:[NSArray class]]) return;
        NSMutableString *itagList = [NSMutableString string];
        for (id f in (NSArray *) formats) {
            if (![f isKindOfClass:[NSDictionary class]]) continue;
            id itag = f[@"itag"];
            if ([itag respondsToSelector:@selector(intValue)]) {
                [itagList appendFormat:@"%ld,", (long) [itag intValue]];
            }
        }
        YTNFixLog(@"itags(%@) fmt=[%@]", clientName, itagList);
    } @catch (NSException *e) {
    }
}

static BOOL YTNResponseHasNativePlayback(NSData *data) {
    if (!data || [data length] == 0) return NO;
    @try {
        id obj = [NSJSONSerialization JSONObjectWithData:data options:0 error:nil];
        if (![obj isKindOfClass:[NSDictionary class]]) return NO;
        id sd = obj[@"streamingData"];
        if (![sd isKindOfClass:[NSDictionary class]]) return NO;
        id formats = sd[@"formats"];
        if (![formats isKindOfClass:[NSArray class]]) return NO;
        for (id f in (NSArray *) formats) {
            if (![f isKindOfClass:[NSDictionary class]]) continue;
            id itag = f[@"itag"];
            if ([itag respondsToSelector:@selector(intValue)]) {
                int it = [itag intValue];
                if (it == 18 || it == 133 || it == 134 || it == 135 || it == 136 || it == 137 || it == 138 || it == 139 || it == 140 || it == 141 || it == 160 || it == 171 || it == 172 || it == 218 || it == 219 || it == 220 || it == 221 || it == 222 || it == 223 || it == 224 || it == 225 || it == 226 || it == 227 || it == 228 || it == 229 || it == 230 || it == 231 || it == 232 || it == 233 || it == 234 || it == 235 || it == 236 || it == 237 || it == 238 || it == 239 || it == 240 || it == 241 || it == 242 || it == 243 || it == 244 || it == 245 || it == 246 || it == 247 || it == 248 || it == 249 || it == 250 || it == 251 || it == 271 || it == 272 || it == 278 || it == 298 || it == 299 || it == 302 || it == 303 || it == 308 || it == 313 || it == 315 || it == 394 || it == 395 || it == 396 || it == 397 || it == 398 || it == 399 || it == 400 || it == 401 || it == 402) {
                    id mime = f[@"mimeType"];
                    if ([mime isKindOfClass:[NSString class]] && ([mime rangeOfString:@"video/"].location != NSNotFound || [mime rangeOfString:@"audio/"].location != NSNotFound)) {
                        return YES;
                    }
                }
            }
        }
    } @catch (NSException *e) {
    }
    return NO;
}

static BOOL YTNResponseUsable(NSData *data) {
    if (!data || [data length] == 0) return NO;
    @try {
        id obj = [NSJSONSerialization JSONObjectWithData:data options:0 error:nil];
        if (![obj isKindOfClass:[NSDictionary class]]) return NO;
        id ps = obj[@"playabilityStatus"];
        if (![ps isKindOfClass:[NSDictionary class]]) return NO;
        NSString *st = ps[@"status"];
        if (![st isKindOfClass:[NSString class]] || ![st isEqualToString:@"OK"]) return NO;
        id sd = obj[@"streamingData"];
        if (![sd isKindOfClass:[NSDictionary class]]) return NO;
        id formats = sd[@"formats"];
        if (![formats isKindOfClass:[NSArray class]]) return NO;
        return YES;
    } @catch (NSException *e) {
        return NO;
    }
}

static long long YTNLongLongFromValue(id value) {
    if (!value) return 0;
    if ([value isKindOfClass:[NSNumber class]]) return [value longLongValue];
    if ([value isKindOfClass:[NSString class]]) return [value longLongValue];
    return 0;
}

static double YTNDurationSecondsFromData(NSData *data, NSDictionary *f134) {
    if (f134) {
        id ad = f134[@"approxDurationMs"];
        if ([ad respondsToSelector:@selector(doubleValue)]) {
            return [ad doubleValue] / 1000.0;
        }
    }
    @try {
        id obj = [NSJSONSerialization JSONObjectWithData:data options:0 error:nil];
        if ([obj isKindOfClass:[NSDictionary class]]) {
            id vd = obj[@"videoDetails"];
            if ([vd isKindOfClass:[NSDictionary class]]) {
                id len = vd[@"lengthSeconds"];
                if ([len respondsToSelector:@selector(doubleValue)]) {
                    return [len doubleValue];
                }
            }
        }
    } @catch (NSException *e) {
    }
    return 1.0;
}

static NSDictionary *YTNFindFormatForItag(NSData *data, int itag) {
    if (!data || [data length] == 0) return nil;
    @try {
        id obj = [NSJSONSerialization JSONObjectWithData:data options:0 error:nil];
        if (![obj isKindOfClass:[NSDictionary class]]) return nil;
        id sd = obj[@"streamingData"];
        if (![sd isKindOfClass:[NSDictionary class]]) return nil;
        id formats = sd[@"formats"];
        if (![formats isKindOfClass:[NSArray class]]) return nil;
        for (id f in (NSArray *) formats) {
            if (![f isKindOfClass:[NSDictionary class]]) continue;
            id it = f[@"itag"];
            if ([it respondsToSelector:@selector(intValue)] && [it intValue] == itag) {
                return (NSDictionary *) f;
            }
        }
        id adaptive = sd[@"adaptiveFormats"];
        if ([adaptive isKindOfClass:[NSArray class]]) {
            for (id f in (NSArray *) adaptive) {
                if (![f isKindOfClass:[NSDictionary class]]) continue;
                id it = f[@"itag"];
                if ([it respondsToSelector:@selector(intValue)] && [it intValue] == itag) {
                    return (NSDictionary *) f;
                }
            }
        }
    } @catch (NSException *e) {
    }
    return nil;
}

static NSDictionary *YTNFindNativeProg18(NSData *data) {
    if (!data || [data length] == 0) return nil;
    @try {
        id obj = [NSJSONSerialization JSONObjectWithData:data options:0 error:nil];
        if (![obj isKindOfClass:[NSDictionary class]]) return nil;
        id sd = obj[@"streamingData"];
        if (![sd isKindOfClass:[NSDictionary class]]) return nil;
        id formats = sd[@"formats"];
        if (![formats isKindOfClass:[NSArray class]]) return nil;
        for (id f in (NSArray *) formats) {
            if (![f isKindOfClass:[NSDictionary class]]) continue;
            id it = f[@"itag"];
            if ([it respondsToSelector:@selector(intValue)] && [it intValue] == 18) {
                id mime = f[@"mimeType"];
                if ([mime isKindOfClass:[NSString class]] && [mime rangeOfString:@"video/mp4"].location != NSNotFound) {
                    id url = f[@"url"];
                    if ([url isKindOfClass:[NSString class]] && [url length] > 0) {
                        return (NSDictionary *) f;
                    }
                }
            }
        }
    } @catch (NSException *e) {
    }
    return nil;
}

static NSString *YTNFindHLSManifestUrl(NSData *data) {
    if (!data || [data length] == 0) return nil;
    @try {
        id obj = [NSJSONSerialization JSONObjectWithData:data options:0 error:nil];
        if (![obj isKindOfClass:[NSDictionary class]]) return nil;
        id sd = obj[@"streamingData"];
        if (![sd isKindOfClass:[NSDictionary class]]) return nil;
        id hls = sd[@"hlsManifestUrl"];
        if ([hls isKindOfClass:[NSString class]] && [hls length] > 0) return hls;
        id dash = sd[@"dashManifestUrl"];
        if ([dash isKindOfClass:[NSString class]] && [dash length] > 0) return dash;
    } @catch (NSException *e) {
    }
    return nil;
}

static void YTNFixLog(NSString *fmt, ...) {
    va_list args;
    va_start(args, fmt);
    NSString *msg = [[NSString alloc] initWithFormat:fmt arguments:args];
    va_end(args);
    NSDateFormatter *df = [[NSDateFormatter alloc] init];
    [df setDateFormat:@"hh:mm:ss a"];
    NSString *ts = [df stringFromDate:[NSDate date]];
    NSString *logLine = [NSString stringWithFormat:@"%@ %@", ts, msg];
    [msg release];
    [df release];
    FILE *f = fopen("/var/mobile/ytnine_fix.log", "a");
    if (f) {
        const char *c = [logLine UTF8String];
        fwrite(c, 1, strlen(c), f);
        fwrite("\n", 1, 1, f);
        fclose(f);
    }
    [logLine release];
}

static void YTNFixLogTruncate(void) {
    FILE *f = fopen("/var/mobile/ytnine_fix.log", "w");
    if (f) fclose(f);
}

static void YTNFinishRefresh(BOOL success) {
    @synchronized(YTNLock) {
        if (YTNRefreshWaiters) {
            for (NSValue *w in YTNRefreshWaiters) {
                ((void (^)(BOOL))[w pointerValue])(success);
            }
            [YTNRefreshWaiters removeAllObjects];
        }
        YTNRefreshInFlight = NO;
    }
}

static void YTNRequestRefresh(BOOL force, void (^completion)(BOOL)) {
    @synchronized(YTNLock) {
        if (!YTNRefreshWaiters) YTNRefreshWaiters = [NSMutableArray array];
        if (completion) [YTNRefreshWaiters addObject:[NSValue valueWithPointer:(__bridge void *)completion]];
        if (YTNRefreshInFlight && !force) return;
        YTNRefreshInFlight = YES;
    }
    [NSThread detachNewThreadWithBlock:^{
        @autoreleasepool {
            YTNFetchVisitor();
        }
    }];
}

static void YTNFetchVisitor(void) {
    @autoreleasepool {
        NSUserDefaults *ud = [NSUserDefaults standardUserDefaults];
        NSString *visitor = [ud objectForKey:kYTNVisitorKey];
        if (visitor && [visitor length] > 0 && YTNValidVisitor(visitor)) {
            @synchronized(YTNLock) {
                [YTNVisitor release];
                YTNVisitor = [visitor copy];
            }
            YTNFinishRefresh(YES);
            return;
        }
        YTNFixLog(@"visitor fetch start");
        id req = ((id (*)(id,SEL,id,NSUInteger,double))objc_msgSend)(NSClassFromString(@"NSMutableURLRequest"), @selector(requestWithURL:cachePolicy:timeoutInterval:), [NSURL URLWithString:@"https://www.youtube.com/youtubei/v1/visitor?prettyPrint=false"], (NSUInteger)NSURLRequestReloadIgnoringLocalCacheData, 20.0);
        [req setHTTPMethod:@"POST"];
        [req setValue:@"application/json" forHTTPHeaderField:@"Content-Type"];
        [req setValue:kYTNVisionOSUserAgent forHTTPHeaderField:@"User-Agent"];
        [req setValue:@"101" forHTTPHeaderField:@"X-YouTube-Client-Name"];
        [req setValue:@"1.02" forHTTPHeaderField:@"X-YouTube-Client-Version"];
        [req setValue:@"2" forHTTPHeaderField:@"X-Goog-Api-Format-Version"];
        NSDictionary *body = @{@"context": @{@"client": @{@"clientName": @"VISIONOS", @"clientVersion": @"1.02", @"deviceMake": @"Apple", @"deviceModel": @"RealityDevice14,1", @"hl": @"en", @"gl": @"US", @"osName": @"visionOS", @"osVersion": @"1.0.2.21O209", @"userAgent": kYTNVisionOSUserAgent}}};
        NSData *payload = [NSJSONSerialization dataWithJSONObject:body options:0 error:nil];
        [req setHTTPBody:payload];
        id resp = nil;
        NSError *err = nil;
        NSData *data = [NSClassFromString(@"NSURLConnection") sendSynchronousRequest:req returningResponse:&resp error:&err];
        if (!err && data) {
            @try {
                id obj = [NSJSONSerialization JSONObjectWithData:data options:0 error:nil];
                NSString *newVisitor = YTNVisitorInJSONObject(obj, 0);
                if (newVisitor && YTNValidVisitor(newVisitor)) {
                    YTNStoreVisitor(newVisitor);
                    YTNFixLog(@"visitor fetch ok len=%lu", (unsigned long) [newVisitor length]);
                    YTNFinishRefresh(YES);
                    return;
                }
            } @catch (NSException *e) {
            }
        }
        YTNFixLog(@"visitor fetch failed");
        YTNFinishRefresh(NO);
    }
}

static inline NSString *YTNVisitorInJSONObject(id json, NSUInteger depth) {
    if (depth > 3) return nil;
    if (![json isKindOfClass:[NSDictionary class]]) return nil;
    id visitorData = json[@"visitorData"];
    if ([visitorData isKindOfClass:[NSString class]] && YTNValidVisitor(visitorData)) {
        return visitorData;
    }
    for (id v in [json allValues]) {
        NSString *found = YTNVisitorInJSONObject(v, depth + 1);
        if (found) return found;
    }
    return nil;
}

static BOOL YTNValidVisitor(NSString *visitor) {
    return visitor && [visitor length] > 20 && [visitor rangeOfString:@"Cgt"].location != NSNotFound;
}

static NSString *YTNCurrentVisitor(void) {
    @synchronized(YTNLock) {
        return YTNVisitor ? [[YTNVisitor copy] autorelease] : nil;
    }
}

static BOOL YTNStoreVisitor(NSString *visitor) {
    if (!YTNValidVisitor(visitor)) return NO;
    @synchronized(YTNLock) {
        [YTNVisitor release];
        YTNVisitor = [visitor copy];
    }
    [[NSUserDefaults standardUserDefaults] setObject:visitor forKey:kYTNVisitorKey];
    [[NSUserDefaults standardUserDefaults] synchronize];
    return YES;
}

static void YTNInvalidateVisitor(void) {
    @synchronized(YTNLock) {
        [YTNVisitor release];
        YTNVisitor = nil;
    }
    [[NSUserDefaults standardUserDefaults] removeObjectForKey:kYTNVisitorKey];
    [[NSUserDefaults standardUserDefaults] synchronize];
}

static BOOL YTNEnsureFreshVisitorSync(void) {
    @autoreleasepool {
        YTNFetchVisitor();
    }
    return (YTNVisitor != nil);
}

static BOOL YTNHasProgressive18(NSData *responseData) {
    return YTNFindNativeProg18(responseData) != nil;
}

static NSString *YTNActiveVideoID(void) {
    @synchronized(YTNLock) {
        return YTNLastVideoID ? [[YTNLastVideoID copy] autorelease] : nil;
    }
}

static void YTNMarkActiveVideo(NSString *videoId) {
    @synchronized(YTNLock) {
        [YTNLastVideoID release];
        YTNLastVideoID = [videoId copy];
    }
}

static void YTNInspectPlayerResponse(id response, NSData *data) {
    if (!data || [data length] == 0) return;
    @try {
        id obj = [NSJSONSerialization JSONObjectWithData:data options:0 error:nil];
        if (![obj isKindOfClass:[NSDictionary class]]) return;
        id sd = obj[@"streamingData"];
        if (![sd isKindOfClass:[NSDictionary class]]) return;
        id formats = sd[@"formats"];
        if (![formats isKindOfClass:[NSArray class]]) return;
        for (id f in (NSArray *) formats) {
            if (![f isKindOfClass:[NSDictionary class]]) continue;
            id itag = f[@"itag"];
            if ([itag respondsToSelector:@selector(intValue)] && [itag intValue] == 18) {
                YTNFixLog(@"player response has native itag 18");
            }
        }
    } @catch (NSException *e) {
    }
}

static BOOL YTNIsYTNineProcess(void) {
    NSString *bundleId = [[NSBundle mainBundle] bundleIdentifier];
    return [bundleId isEqualToString:kYTNBundleIdentifier];
}

static BOOL YTNIsiOS10OrLater(void) {
    NSOperatingSystemVersion version = [[NSProcessInfo processInfo] operatingSystemVersion];
    return version.majorVersion >= 10;
}

static id (*YTNOriginalDataTaskCompletion)(id, SEL, id, void (^)(NSData *, NSURLResponse *, NSError *));

static void YTNInstallHooks(void) {
    if (!YTNIsYTNineProcess()) {
        YTNFixLog(@"YTNInstallHooks: not YTNine process, bundleId=%@", [[NSBundle mainBundle] bundleIdentifier]);
        return;
    }
    YTNLock = [[NSObject alloc] init];
    YTNHookedMethods = [NSMutableSet set];
    YTNFixLogTruncate();
    YTNFixLog(@"YTNinePlaybackFix 1.0.28 loaded");
    Class nsurlSession = NSClassFromString(@"NSURLSession");
    if (nsurlSession) {
        Method method = class_getInstanceMethod(nsurlSession, @selector(dataTaskWithRequest:completionHandler:));
        if (method) {
            if (YTNSafeHookMethod(nsurlSession, @selector(dataTaskWithRequest:completionHandler:), NO, (IMP)YTNReplaceDataTaskCompletion, (void *)&YTNOriginalDataTaskCompletion)) {
                YTNFixLog(@"swizzled dataTaskWithRequest:completionHandler: on NSURLSession");
            }
        }
    }
    Class ytHTTPTask = NSClassFromString(@"YTHTTPTask");
    if (ytHTTPTask) {
        SEL setBody = @selector(setHTTPBody:);
        if ([ytHTTPTask instancesRespondToSelector:setBody]) {
            YTNSafeHookMethod(ytHTTPTask, setBody, NO, (IMP)YTNReplaceSetBody, NULL);
        }
        SEL sendAsync = @selector(sendAsynchronousRequest:queue:completionHandler:);
        if ([ytHTTPTask instancesRespondToSelector:sendAsync]) {
            YTNSafeHookMethod(ytHTTPTask, sendAsync, NO, (IMP)YTNReplaceSendAsync, NULL);
        }
        SEL sendSync = @selector(sendSynchronousRequest:returningResponse:error:);
        if ([ytHTTPTask instancesRespondToSelector:sendSync]) {
            YTNSafeHookMethod(ytHTTPTask, sendSync, NO, (IMP)YTNReplaceSendSync, NULL);
        }
        SEL initDel = @selector(initWithRequest:delegate:);
        if ([ytHTTPTask instancesRespondToSelector:initDel]) {
            YTNSafeHookMethod(ytHTTPTask, initDel, NO, (IMP)YTNReplaceInitWithRequestDelegateHook, NULL);
        }
        SEL initDelStart = @selector(initWithRequest:delegate:startImmediately:);
        if ([ytHTTPTask instancesRespondToSelector:initDelStart]) {
            YTNSafeHookMethod(ytHTTPTask, initDelStart, NO, (IMP)YTNReplaceInitWithRequestDelegateStartHook, NULL);
        }
    }
    Class nsURLConnection = NSClassFromString(@"NSURLConnection");
    if (nsURLConnection) {
        SEL delData = @selector(connection:didReceiveData:);
        SEL delFinish = @selector(connectionDidFinishLoading:);
        SEL delFail = @selector(connection:didFailWithError:);
        Class nsConnDelegate = NSClassFromString(@"NSURLConnectionDelegate");
        if (nsConnDelegate) {
            YTNSafeHookMethod(nsConnDelegate, delData, NO, (IMP)YTNReplaceConnectionDidReceiveData, NULL);
            YTNSafeHookMethod(nsConnDelegate, delFinish, NO, (IMP)YTNReplaceConnectionDidFinishLoading, NULL);
            YTNSafeHookMethod(nsConnDelegate, delFail, NO, (IMP)YTNReplaceConnectionDidFailWithError, NULL);
        }
    }
}

static void YTNReplaceSetBody(id self, SEL _cmd, NSData *body) {
    ((void (*)(id, SEL, NSData *))objc_msgSend)(self, _cmd, body);
    @try {
        NSURL *url = [(id) self URL];
        if (url && [[url absoluteString] rangeOfString:@"/youtubei/v1/player"].location != NSNotFound) {
            NSString *visitor = YTNCurrentVisitor();
            if (visitor) {
                id j = [NSJSONSerialization JSONObjectWithData:body options:0 error:nil];
                if ([j isKindOfClass:[NSDictionary class]]) {
                    id ctx = j[@"context"];
                    if ([ctx isKindOfClass:[NSDictionary class]]) {
                        id cl = ctx[@"client"];
                        if ([cl isKindOfClass:[NSDictionary class]]) {
                            NSMutableDictionary *newBody = [j mutableCopy];
                            NSMutableDictionary *newCtx = [ctx mutableCopy];
                            NSMutableDictionary *newCl = [cl mutableCopy];
                            [newCl setObject:visitor forKey:@"visitorData"];
                            [newCtx setObject:newCl forKey:@"client"];
                            [newBody setObject:newCtx forKey:@"context"];
                            NSData *newData = [NSJSONSerialization dataWithJSONObject:newBody options:0 error:nil];
                            if (newData) {
                                ((void (*)(id, SEL, NSData *))objc_msgSend)(self, @selector(setHTTPBody:), newData);
                            }
                        }
                    }
                }
            }
        }
    } @catch (NSException *e) {
    }
}

static void YTNReplaceSendAsync(id self, SEL _cmd, id request, NSOperationQueue *queue,
                                void (^handler)(id, NSData *, NSError *)) {
    @try {
        NSURL *url = [request URL];
        if (url && [[url absoluteString] rangeOfString:@"/youtubei/v1/player"].location != NSNotFound) {
            NSString *visitor = YTNCurrentVisitor();
            if (visitor) {
                NSData *body = [request HTTPBody];
                if (body) {
                    id j = [NSJSONSerialization JSONObjectWithData:body options:0 error:nil];
                    if ([j isKindOfClass:[NSDictionary class]]) {
                        id ctx = j[@"context"];
                        if ([ctx isKindOfClass:[NSDictionary class]]) {
                            id cl = ctx[@"client"];
                            if ([cl isKindOfClass:[NSDictionary class]]) {
                                NSMutableDictionary *newBody = [j mutableCopy];
                                NSMutableDictionary *newCtx = [ctx mutableCopy];
                                NSMutableDictionary *newCl = [cl mutableCopy];
                                [newCl setObject:visitor forKey:@"visitorData"];
                                [newCtx setObject:newCl forKey:@"client"];
                                [newBody setObject:newCtx forKey:@"context"];
                                NSData *newData = [NSJSONSerialization dataWithJSONObject:newBody options:0 error:nil];
                                if (newData) {
                                    id newReq = [request mutableCopy];
                                    [newReq setHTTPBody:newData];
                                    ((void (*)(id, SEL, id, NSOperationQueue *, void (^)(id, NSData *, NSError *)))objc_msgSend)(self, _cmd, newReq, queue, handler);
                                    return;
                                }
                            }
                        }
                    }
                }
            }
        }
    } @catch (NSException *e) {
    }
    ((void (*)(id, SEL, id, NSOperationQueue *, void (^)(id, NSData *, NSError *)))objc_msgSend)(self, _cmd, request, queue, handler);
}

static NSData *YTNReplaceSendSync(id self, SEL _cmd, id request, id *responsePtr,
                                  NSError **errorPtr) {
    @try {
        NSURL *url = [request URL];
        if (url && [[url absoluteString] rangeOfString:@"/youtubei/v1/player"].location != NSNotFound) {
            NSString *visitor = YTNCurrentVisitor();
            if (visitor) {
                NSData *body = [request HTTPBody];
                if (body) {
                    id j = [NSJSONSerialization JSONObjectWithData:body options:0 error:nil];
                    if ([j isKindOfClass:[NSDictionary class]]) {
                        id ctx = j[@"context"];
                        if ([ctx isKindOfClass:[NSDictionary class]]) {
                            id cl = ctx[@"client"];
                            if ([cl isKindOfClass:[NSDictionary class]]) {
                                NSMutableDictionary *newBody = [j mutableCopy];
                                NSMutableDictionary *newCtx = [ctx mutableCopy];
                                NSMutableDictionary *newCl = [cl mutableCopy];
                                [newCl setObject:visitor forKey:@"visitorData"];
                                [newCtx setObject:newCl forKey:@"client"];
                                [newBody setObject:newCtx forKey:@"context"];
                                NSData *newData = [NSJSONSerialization dataWithJSONObject:newBody options:0 error:nil];
                                if (newData) {
                                    id newReq = [request mutableCopy];
                                    [newReq setHTTPBody:newData];
                                    return ((NSData *(*)(id, SEL, id, id *, NSError **))objc_msgSend)(self, _cmd, newReq, responsePtr, errorPtr);
                                }
                            }
                        }
                    }
                }
            }
        }
    } @catch (NSException *e) {
    }
    return ((NSData *(*)(id, SEL, id, id *, NSError **))objc_msgSend)(self, _cmd, request, responsePtr, errorPtr);
}

static id YTNReplaceDataTaskCompletion(id self, SEL _cmd, id request,
                                       void (^handler)(NSData *, NSURLResponse *, NSError *)) {
    NSURL *url = [request URL];
    if (!url) return YTNOriginalDataTaskCompletion ? YTNOriginalDataTaskCompletion(self, _cmd, request, handler) : nil;
    NSString *absStr = [url absoluteString];
    if ([absStr rangeOfString:@"/youtubei/v1/player"].location == NSNotFound) {
        return YTNOriginalDataTaskCompletion ? YTNOriginalDataTaskCompletion(self, _cmd, request, handler) : nil;
    }
    YTNFixLog(@"dataTask player request %@", absStr);
    NSString *visitor = YTNCurrentVisitor();
    if (!visitor) {
        visitor = YTNEnsureFreshVisitorSync() ? YTNCurrentVisitor() : nil;
    }
    if (!visitor || !YTNOriginalDataTaskCompletion) return YTNOriginalDataTaskCompletion ? YTNOriginalDataTaskCompletion(self, _cmd, request, handler) : nil;
    NSData *body = [request HTTPBody];
    if (!body || !YTNOriginalDataTaskCompletion) return YTNOriginalDataTaskCompletion ? YTNOriginalDataTaskCompletion(self, _cmd, request, handler) : nil;
    @try {
        id j = [NSJSONSerialization JSONObjectWithData:body options:0 error:nil];
    } @catch (NSException *e) {
        return YTNOriginalDataTaskCompletion ? YTNOriginalDataTaskCompletion(self, _cmd, request, handler) : nil;
    }
    id j = [NSJSONSerialization JSONObjectWithData:body options:0 error:nil];
    if (![j isKindOfClass:[NSDictionary class]] || !YTNOriginalDataTaskCompletion) return YTNOriginalDataTaskCompletion ? YTNOriginalDataTaskCompletion(self, _cmd, request, handler) : nil;
    id ctx = j[@"context"];
    if (![ctx isKindOfClass:[NSDictionary class]] || !YTNOriginalDataTaskCompletion) return YTNOriginalDataTaskCompletion ? YTNOriginalDataTaskCompletion(self, _cmd, request, handler) : nil;
    id cl = ctx[@"client"];
    if (![cl isKindOfClass:[NSDictionary class]] || !YTNOriginalDataTaskCompletion) return YTNOriginalDataTaskCompletion ? YTNOriginalDataTaskCompletion(self, _cmd, request, handler) : nil;
    NSMutableDictionary *newBody = [j mutableCopy];
    NSMutableDictionary *newCtx = [ctx mutableCopy];
    NSMutableDictionary *newCl = [cl mutableCopy];
    [newCl setObject:visitor forKey:@"visitorData"];
    [newCtx setObject:newCl forKey:@"client"];
    [newBody setObject:newCtx forKey:@"context"];
    NSData *newData = [NSJSONSerialization dataWithJSONObject:newBody options:0 error:nil];
    if (!newData || !YTNOriginalDataTaskCompletion) return YTNOriginalDataTaskCompletion ? YTNOriginalDataTaskCompletion(self, _cmd, request, handler) : nil;
    id newReq = [request mutableCopy];
    [newReq setHTTPBody:newData];
    if (!YTNOriginalDataTaskCompletion) return nil;
    id task = YTNOriginalDataTaskCompletion(self, _cmd, newReq, ^(NSData *data, NSURLResponse *resp, NSError *err) {
        @autoreleasepool {
            if (!handler) return;
            if (!err && data && [data length] > 0) {
                @try {
                    id j2 = [NSJSONSerialization JSONObjectWithData:data options:0 error:nil];
                    if ([j2 isKindOfClass:[NSDictionary class]]) {
                        id ps = j2[@"playabilityStatus"];
                        if ([ps isKindOfClass:[NSDictionary class]]) {
                            NSString *st = ps[@"status"];
                            if ([st isKindOfClass:[NSString class]] && ![st isEqualToString:@"OK"]) {
                                NSString *reason = ps[@"reason"];
                                BOOL botWall = [st isEqualToString:@"LOGIN_REQUIRED"] ||
                                    (reason && [reason rangeOfString:@"not a bot" options:NSCaseInsensitiveSearch].location != NSNotFound);
                                if (botWall) {
                                    YTNFixLog(@"dataTask bot-wall: status=%@ reason=%@", st, reason);
                                    YTNInvalidateVisitor();
                                }
                            }
                        }
                    }
                } @catch (NSException *e) {
                }
                if (!YTNIsiOS10OrLater()) {
                    NSData *injected = YTNMaybeInjectLocalHLS(data);
                    if (injected != data) {
                        handler(injected, resp, err);
                        return;
                    }
                }
            }
            handler(data, resp, err);
        }
    });
    return task;
}

static id YTNReplaceInitWithRequestDelegateHook(id self, SEL _cmd, id request, id delegate) {
    return ((id (*)(id, SEL, id, id))objc_msgSend)(self, _cmd, request, delegate);
}

static id YTNReplaceInitWithRequestDelegateStartHook(id self, SEL _cmd, id request, id delegate,
                                                     BOOL startImmediately) {
    return ((id (*)(id, SEL, id, id, BOOL))objc_msgSend)(self, _cmd, request, delegate, startImmediately);
}

static void YTNReplaceConnectionDidReceiveData(id delegate, SEL _cmd, id connection, NSData *data) {
    ((void (*)(id, SEL, id, NSData *))objc_msgSend)(delegate, _cmd, connection, data);
}

static void YTNReplaceConnectionDidFinishLoading(id delegate, SEL _cmd, id connection) {
    ((void (*)(id, SEL, id))objc_msgSend)(delegate, _cmd, connection);
}

static void YTNReplaceConnectionDidFailWithError(id delegate, SEL _cmd, id connection, NSError *error) {
    ((void (*)(id, SEL, id, NSError *))objc_msgSend)(delegate, _cmd, connection, error);
}

static void YTNHookYTHTTPTaskDirect(void) {
}

static NSString *YTNHookedMethodKey(Class cls, SEL sel, BOOL isClassMethod) {
    NSString *prefix = isClassMethod ? @"+" : @"-";
    NSString *selName = NSStringFromSelector(sel);
    return [prefix stringByAppendingFormat:@"%@%@", selName, NSStringFromClass(cls)];
}

static BOOL YTNSafeHookMethod(Class cls, SEL sel, BOOL isClassMethod, IMP newImp, void *oldImp) {
    NSString *key = YTNHookedMethodKey(cls, sel, isClassMethod);
    @synchronized(YTNHookedMethods) {
        if ([YTNHookedMethods containsObject:key]) return NO;
        if (!cls || !sel) return NO;
        Method m = isClassMethod ? class_getClassMethod(cls, sel) : class_getInstanceMethod(cls, sel);
        if (!m) return NO;
        if (oldImp) {
            IMP *oldImpPtr = (IMP *) oldImp;
            *oldImpPtr = method_getImplementation(m);
        }
        method_setImplementation(m, newImp);
        [YTNHookedMethods addObject:key];
        return YES;
    }
}

__attribute__((constructor)) static void YTNEntryPoint(void) {
    if (!YTNIsYTNineProcess()) return;
    YTNInstallHooks();
}