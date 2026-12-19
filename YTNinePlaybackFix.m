#import <AVFoundation/AVFoundation.h>
#import <CoreMedia/CoreMedia.h>
#import <Foundation/Foundation.h>
#import <MediaPlayer/MediaPlayer.h>
#import <UIKit/UIKit.h>
#import <arpa/inet.h>
#import <dispatch/dispatch.h>
#import <errno.h>
#import <math.h>
#import <netinet/in.h>
#import <objc/message.h>
#import <objc/runtime.h>
#import <pthread.h>
#import <signal.h>
#import <string.h>
#import <sys/socket.h>
#import <unistd.h>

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
static BOOL YTNHookMethod(Class cls, SEL sel, IMP newImp, void *oldImp);
static BOOL YTNHookClassMethod(Class cls, SEL sel, IMP newImp, void *oldImp);
static id YTNBuildCompositionItem(void);
static BOOL YTNURLIsOursOrGoogle(NSURL *url);
static long long YTNParseLongParam(NSString *u, NSString *param);
static long long YTNParseCVerParam(NSString *u);
static NSString *YTNFindURLForItag(NSData *data, int itag);

static IMP YTNOriginalSetBody;
static IMP YTNOriginalSendAsync;
static IMP YTNOriginalSendSync;
static IMP YTNOriginalDataTaskCompletion;
static void (*YTNOriginalYTHTTPTaskConnectionDidReceiveData)(id, SEL, id, NSData *);
static void (*YTNOriginalYTHTTPTaskConnectionDidFinishLoading)(id, SEL, id);
static void (*YTNOriginalConnectionDidFailWithError)(id, SEL, id, NSError *);
static id (*YTNOriginalInitWithRequestDelegate)(id, SEL, id, id);
static id (*YTNOriginalInitWithRequestDelegateStart)(id, SEL, id, id, BOOL);

static BOOL YTNIsYTNineProcess(void) {
    dispatch_once(&YTNBundleGateOnce, ^{
      NSString *bundleId = [[NSBundle mainBundle] bundleIdentifier];
      YTNBundleGateResult = [bundleId isEqualToString:kYTNBundleIdentifier];
    });
    return YTNBundleGateResult;
}

static inline NSString *YTNVisitorInJSONObject(id json, NSUInteger depth) {
    if (depth > 5) return nil;
    if (![json isKindOfClass:[NSDictionary class]]) return nil;
    NSDictionary *dict = (NSDictionary *) json;
    id value = dict[@"visitorData"];
    if ([value isKindOfClass:[NSString class]] && [value length] >= 100) return value;
    for (id key in dict) {
        id v = dict[key];
        if ([v isKindOfClass:[NSDictionary class]]) {
            NSString *found = YTNVisitorInJSONObject(v, depth + 1);
            if (found) return found;
        } else if ([v isKindOfClass:[NSArray class]]) {
            for (id item in v) {
                NSString *found = YTNVisitorInJSONObject(item, depth + 1);
                if (found) return found;
            }
        }
    }
    return nil;
}

static BOOL YTNValidVisitor(NSString *visitor) {
    if (!visitor) return NO;
    NSUInteger len = [visitor length];
    if (len < 100 || len > 2000) return NO;
    const char *c = [visitor UTF8String];
    for (NSUInteger i = 0; i < len; i++) {
        char ch = c[i];
        if (!((ch >= 'A' && ch <= 'Z') || (ch >= 'a' && ch <= 'z') || (ch >= '0' && ch <= '9') || ch == '-' || ch == '_' || ch == '.' || ch == '=')) {
            return NO;
        }
    }
    return YES;
}

static NSString *YTNCurrentVisitor(void) {
    @synchronized(YTNLock) {
        if (YTNVisitor) return YTNVisitor;
        NSUserDefaults *defaults = [NSUserDefaults standardUserDefaults];
        NSString *stored = [defaults stringForKey:kYTNVisitorKey];
        if (YTNValidVisitor(stored)) {
            YTNVisitor = stored;
            return YTNVisitor;
        }
        if (stored) {
            YTNFixLog(@"dropping short visitor (%lu chars)", (unsigned long)[stored length]);
            [defaults removeObjectForKey:kYTNVisitorKey];
        }
        return nil;
    }
}

static BOOL YTNStoreVisitor(NSString *visitor) {
    if (!YTNValidVisitor(visitor)) return NO;
    @synchronized(YTNLock) {
        YTNVisitor = visitor;
        [[NSUserDefaults standardUserDefaults] setObject:visitor forKey:kYTNVisitorKey];
        [[NSUserDefaults standardUserDefaults] synchronize];
    }
    return YES;
}

static void YTNInvalidateVisitor(void) {
    @synchronized(YTNLock) {
        YTNVisitor = nil;
    }
    [[NSUserDefaults standardUserDefaults] removeObjectForKey:kYTNVisitorKey];
    [[NSUserDefaults standardUserDefaults] synchronize];
    YTNFixLog(@"visitor invalidated");
}

static void YTNFixLog(NSString *fmt, ...) {
    va_list args;
    va_start(args, fmt);
    NSString *msg = [[NSString alloc] initWithFormat:fmt arguments:args];
    va_end(args);
    NSDateFormatter *df = [[NSDateFormatter alloc] init];
    [df setDateFormat:@"hh:mm:ss a"];
    NSString *timestamp = [df stringFromDate:[NSDate date]];
    NSString *line = [NSString stringWithFormat:@"%@ %@", timestamp, msg];
    @synchronized(YTNLock) {
        NSFileHandle *fh = [NSFileHandle fileHandleForWritingAtPath:kYTNFixLogPath];
        if (!fh) {
            [[NSFileManager defaultManager] createFileAtPath:kYTNFixLogPath contents:nil attributes:nil];
            fh = [NSFileHandle fileHandleForWritingAtPath:kYTNFixLogPath];
        }
        if (fh) {
            [fh seekToEndOfFile];
            NSString *out = [line stringByAppendingString:@"\n"];
            [fh writeData:[out dataUsingEncoding:NSUTF8StringEncoding]];
            [fh closeFile];
        }
        YTNFixLogTruncate();
    }
}

static void YTNFixLogTruncate(void) {
    NSData *data = [NSData dataWithContentsOfFile:kYTNFixLogPath];
    if (!data) return;
    NSString *content = [[NSString alloc] initWithData:data encoding:NSUTF8StringEncoding];
    NSArray *lines = [content componentsSeparatedByString:@"\n"];
    if ([lines count] > 10000) {
        NSArray *trimmed = [lines subarrayWithRange:NSMakeRange([lines count] - 10000, 10000)];
        NSString *out = [trimmed componentsJoinedByString:@"\n"];
        [out writeToFile:kYTNFixLogPath atomically:YES encoding:NSUTF8StringEncoding error:nil];
    }
}

static void YTNFinishRefresh(BOOL success) {
    YTNFixLog(@"visitor refresh %@", success ? @"succeeded" : @"failed");
    @synchronized(YTNLock) {
        for (id waiter in YTNRefreshWaiters) {
            if ([waiter isKindOfClass:[NSBlockOperation class]]) {
                [waiter performSelectorOnMainThread:@selector(main) withObject:nil waitUntilDone:NO];
            } else if ([waiter isKindOfClass:[NSThread class]]) {
                [waiter performSelector:@selector(start) onThread:waiter withObject:nil waitUntilDone:NO];
            }
        }
        [YTNRefreshWaiters removeAllObjects];
    }
}

static BOOL YTNFetchVisitorNow(void);

static void YTNRequestRefresh(BOOL force, void (^completion)(BOOL)) {
    if (!force && YTNCurrentVisitor()) {
        if (completion) completion(YES);
        return;
    }
    if (completion) {
        @synchronized(YTNLock) {
            if (!YTNRefreshWaiters) YTNRefreshWaiters = [NSMutableArray array];
            [YTNRefreshWaiters addObject:[[NSBlockOperation alloc] initWithBlock:^{
                completion(YES);
            }]];
        }
    }
    YTNFetchVisitor();
}

static void YTNFetchVisitor(void) {
    dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^{
        BOOL success = YTNFetchVisitorNow();
        dispatch_async(dispatch_get_main_queue(), ^{
            YTNFinishRefresh(success);
        });
    });
}

static BOOL YTNFetchVisitorNow(void) {
    @autoreleasepool {
        NSDictionary *client = [NSDictionary dictionaryWithObjectsAndKeys:
            @"ANDROID", @"clientName",
            kYTNAndroidVersion, @"clientVersion",
            [NSNumber numberWithInt:34], @"androidSdkVersion",
            @"Android", @"osName",
            @"14", @"osVersion",
            @"es", @"hl",
            @"CO", @"gl",
            kYTNAndroidUserAgent, @"userAgent",
            nil];
        NSDictionary *payload = [NSDictionary dictionaryWithObject:
            [NSDictionary dictionaryWithObject:client forKey:@"context"]
            forKey:@"context"];
        NSData *body = [NSJSONSerialization dataWithJSONObject:payload options:0 error:nil];
        if (!body) return NO;
        id request = [NSClassFromString(@"NSMutableURLRequest")
            requestWithURL:[NSURL URLWithString:@"https://www.youtube.com/youtubei/v1/visitor_id?prettyPrint=false"]
            cachePolicy:NSURLRequestReloadIgnoringLocalCacheData
            timeoutInterval:8.0];
        if (!request) return NO;
        [request setHTTPMethod:@"POST"];
        [request setHTTPBody:body];
        [request setValue:@"application/json" forHTTPHeaderField:@"Content-Type"];
        [request setValue:kYTNAndroidUserAgent forHTTPHeaderField:@"User-Agent"];
        [request setValue:@"3" forHTTPHeaderField:@"X-YouTube-Client-Name"];
        [request setValue:kYTNAndroidVersion forHTTPHeaderField:@"X-YouTube-Client-Version"];
        [request setValue:@"2" forHTTPHeaderField:@"X-Goog-Api-Format-Version"];
        id response = nil;
        NSError *error = nil;
        NSData *data = ((id (*)(id,SEL,id,id*,id*))objc_msgSend)(NSClassFromString(@"NSURLConnection"), @selector(sendSynchronousRequest:returningResponse:error:), request, &response, &error);
        NSInteger status = 0;
        if ([response respondsToSelector:@selector(statusCode)]) {
            status = [(id)response statusCode];
        }
        YTNFixLog(@"visitor refresh response: status=%ld data_len=%lu error_code=%ld", (long) status, (unsigned long) [data length], error ? (long)[error code] : 0L);
        if (!error && status == 200 && [data length] > 0 && [data length] <= 1024 * 1024) {
            id json = [NSJSONSerialization JSONObjectWithData:data options:0 error:nil];
            if (json) {
                NSString *visitor = YTNVisitorInJSONObject(json, 0);
                if (YTNValidVisitor(visitor) && [visitor length] >= 100 && YTNStoreVisitor(visitor)) {
                    YTNFixLog(@"refreshed ANDROID visitor (%lu chars)", (unsigned long)[visitor length]);
                    return YES;
                }
                YTNFixLog(@"visitor refresh: no valid visitor in response");
            } else {
                YTNFixLog(@"visitor refresh: JSON parse failed");
            }
        }
        YTNFixLog(@"ANDROID visitorData refresh failed (status=%ld)", (long) status);
    }
    return NO;
}

static BOOL YTNEnsureFreshVisitorSync(void) {
    NSString *visitor = YTNCurrentVisitor();
    if (visitor) return YES;
    dispatch_semaphore_t sema = dispatch_semaphore_create(0);
    __block BOOL result = NO;
    dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^{
        result = YTNFetchVisitorNow();
        dispatch_semaphore_signal(sema);
    });
    dispatch_time_t timeout = dispatch_time(DISPATCH_TIME_NOW, 20 * NSEC_PER_SEC);
    if (dispatch_semaphore_wait(sema, timeout) != 0) {
        YTNFixLog(@"YTNEnsureFreshVisitorSync timeout");
    }
    return result;
}

static BOOL YTNVisitor403RefreshInFlight = NO;
static BOOL YTNVisitor403RefreshResult = NO;

static BOOL YTNRenewVisitorForGoogleVideo403(NSString *srcURL) {
    if (!srcURL || ([srcURL rangeOfString:@"googlevideo.com"].location == NSNotFound && [srcURL rangeOfString:@"videoplayback"].location == NSNotFound)) return NO;
    BOOL owner = NO;
    BOOL waited = NO;
    NSDate *deadline = [NSDate dateWithTimeIntervalSinceNow:15];
    for (;;) {
        @synchronized(YTNLock) {
            if (!YTNVisitor403RefreshInFlight) {
                if (waited) return YTNVisitor403RefreshResult;
                YTNVisitor403RefreshInFlight = YES;
                YTNVisitor403RefreshResult = NO;
                owner = YES;
            }
        }
        if (owner) break;
        waited = YES;
        if ([[NSDate date] compare:deadline] != NSOrderedAscending) return NO;
        [NSThread sleepForTimeInterval:0.1];
    }
    @synchronized(YTNLock) {
        [YTNLastVideoURL134 release];
        YTNLastVideoURL134 = nil;
        [YTNLastAudioURL140 release];
        YTNLastAudioURL140 = nil;
    }
    YTNInvalidateVisitor();
    YTNFixLog(@"googlevideo 403: cleared stream URLs and visitor; requesting ANDROID visitor");
    BOOL success = YTNFetchVisitorNow();
    @synchronized(YTNLock) {
        YTNVisitor403RefreshResult = success;
        YTNVisitor403RefreshInFlight = NO;
    }
    YTNFixLog(@"googlevideo 403 visitor renewal %@", success ? @"succeeded" : @"failed");
    return success;
}

static BOOL YTNHasProgressive18(NSData *responseData) {
    if (!responseData || [responseData length] == 0) return NO;
    id json = [NSJSONSerialization JSONObjectWithData:responseData options:0 error:nil];
    if (![json isKindOfClass:[NSDictionary class]]) return NO;
    NSDictionary *playability = json[@"playabilityStatus"];
    if (![playability isKindOfClass:[NSDictionary class]]) return NO;
    NSString *status = playability[@"status"];
    if (![status isKindOfClass:[NSString class]] || ![status isEqualToString:@"OK"]) return NO;
    NSDictionary *streamingData = json[@"streamingData"];
    if (![streamingData isKindOfClass:[NSDictionary class]]) return NO;
    NSDictionary *adaptiveFormats = streamingData[@"adaptiveFormats"];
    if (![adaptiveFormats isKindOfClass:[NSArray class]]) return NO;
    for (id fmt in adaptiveFormats) {
        if (![fmt isKindOfClass:[NSDictionary class]]) continue;
        NSString *mimeType = fmt[@"mimeType"];
        if (![mimeType isKindOfClass:[NSString class]]) continue;
        if ([mimeType hasPrefix:@"video/"] && [mimeType rangeOfString:@"avc1"].location != NSNotFound) {
            NSNumber *itagNum = fmt[@"itag"];
            if ([itagNum isKindOfClass:[NSNumber class]] && [itagNum integerValue] == 134) return YES;
        }
    }
    return NO;
}

static NSString *YTNActiveVideoID(void) {
    @synchronized(YTNLock) {
        return YTNLastVideoID ? [[YTNLastVideoID copy] autorelease] : nil;
    }
}

static void YTNMarkActiveVideo(NSString *videoId) {
    @synchronized(YTNLock) {
        if (videoId && [videoId length] > 0) {
            YTNLastVideoID = [[videoId copy] autorelease];
        }
    }
}

static void YTNInspectPlayerResponse(id response, NSData *data) {
    @try {
        if (![response isKindOfClass:[NSDictionary class]]) return;
        NSDictionary *dict = (NSDictionary *) response;
        NSString *status = dict[@"status"];
        if (![status isEqualToString:@"OK"]) {
            YTNFixLog(@"playabilityStatus status=%@, invalidating visitor", status);
            YTNInvalidateVisitor();
            return;
        }
        NSDictionary *streamingData = dict[@"streamingData"];
        if (!streamingData || ![streamingData isKindOfClass:[NSDictionary class]]) {
            YTNFixLog(@"no streamingData in response, invalidating visitor");
            YTNInvalidateVisitor();
            return;
        }
        NSDictionary *adaptiveFormats = [streamingData objectForKey:@"adaptiveFormats"];
        if (![adaptiveFormats isKindOfClass:[NSArray class]]) return;
        NSString *u134 = nil;
        NSString *u140 = nil;
        NSString *vid = nil;
        id vdObj = dict[@"videoDetails"];
        if ([vdObj isKindOfClass:[NSDictionary class]]) vid = ((NSDictionary *) vdObj)[@"videoId"];
        if (![vid isKindOfClass:[NSString class]] || [vid length] == 0) vid = nil;
        NSString *activeVid = YTNActiveVideoID();
        BOOL respIsActive = !vid || !activeVid || [activeVid isEqualToString:vid];
        if (respIsActive && vid) YTNMarkActiveVideo(vid);
        @synchronized(YTNLock) {
            u134 = [[YTNLastVideoURL134 copy] autorelease];
            u140 = [[YTNLastAudioURL140 copy] autorelease];
            vid = [[YTNLastVideoID copy] autorelease];
        }
        if (vid && u134 && u140 && respIsActive) return;
        if (!respIsActive || !vid) return;
        for (id fmt in adaptiveFormats) {
            if (![fmt isKindOfClass:[NSDictionary class]]) continue;
            NSNumber *itagNum = fmt[@"itag"];
            if (![itagNum isKindOfClass:[NSNumber class]]) continue;
            int itag = [itagNum integerValue];
            if (itag == 134) {
                id sig = fmt[@"signatureCipher"];
                if (![sig isKindOfClass:[NSString class]]) sig = fmt[@"url"];
                if ([sig isKindOfClass:[NSString class]]) u134 = sig;
            } else if (itag == 140) {
                id sig = fmt[@"signatureCipher"];
                if (![sig isKindOfClass:[NSString class]]) sig = fmt[@"url"];
                if ([sig isKindOfClass:[NSString class]]) u140 = sig;
            }
        }
        if (!u134 || !u140) {
            YTNFixLog(@"player response missing itag 134 or 140: u134=%@ u140=%@", u134 ? @"YES" : @"NO", u140 ? @"YES" : @"NO");
            YTNInvalidateVisitor();
            return;
        }
        @synchronized(YTNLock) {
            [YTNLastVideoURL134 release];
            YTNLastVideoURL134 = [[u134 copy] autorelease];
            [YTNLastAudioURL140 release];
            YTNLastAudioURL140 = [[u140 copy] autorelease];
        }
        YTNFixLog(@"updated local HLS: video=%@ audio=%@", u134 ? @"YES" : @"NO", u140 ? @"YES" : @"NO");
    } @catch (NSException *e) {
        YTNFixLog(@"YTNInspectPlayerResponse exception: %@", e);
    }
}

static BOOL YTNLocalHLSEnsureServer(void) {
    return YES;
}

static void YTNWriteHLSForVideo(NSString *videoId, NSString *url134, NSString *url140) {
    if (!videoId || [videoId length] == 0) return;
    @try {
        NSString *dir = [NSTemporaryDirectory() stringByAppendingPathComponent:@"YTNineHLS"];
        [[NSFileManager defaultManager] createDirectoryAtPath:dir withIntermediateDirectories:YES attributes:nil error:nil];
        NSString *masterPath = [dir stringByAppendingPathComponent:[NSString stringWithFormat:@"%@.m3u8", videoId]];
        BOOL isIOS7OrOlder = [[[UIDevice currentDevice] systemVersion] hasPrefix:@"6."] || [[[UIDevice currentDevice] systemVersion] hasPrefix:@"7."];
        NSString *hlsVersion = isIOS7OrOlder ? @"4" : @"7";
        NSString *master = [NSString stringWithFormat:
            @"#EXTM3U\n"
            @"#EXT-X-VERSION:%@\n"
            @"#EXT-X-MEDIA:TYPE=AUDIO,GROUP-ID=\"audio\",NAME=\"Original\",DEFAULT=YES,AUTOSELECT=YES,URI=\"audio.m3u8\"\n"
            @"#EXT-X-STREAM-INF:BANDWIDTH=16000000,AUDIO=\"audio\"\n"
            @"video.m3u8\n",
            hlsVersion];
        NSString *videoM3U8 = [NSString stringWithFormat:
            @"#EXTM3U\n"
            @"#EXT-X-VERSION:%@\n"
            @"#EXT-X-TARGETDURATION:10\n"
            @"#EXT-X-PLAYLIST-TYPE:VOD\n"
            @"#EXT-X-MAP:URI=\"init.mp4\",BYTERANGE=\"\"\n"
            @"#EXTINF:10.0,\n"
            @"segment.ts?cver=1.02&itag=134&clen=0\n"
            @"#EXT-X-ENDLIST\n",
            hlsVersion];
        NSString *audioM3U8 = [NSString stringWithFormat:
            @"#EXTM3U\n"
            @"#EXT-X-VERSION:%@\n"
            @"#EXT-X-TARGETDURATION:10\n"
            @"#EXT-X-PLAYLIST-TYPE:VOD\n"
            @"#EXT-X-MAP:URI=\"init.mp4\",BYTERANGE=\"\"\n"
            @"#EXTINF:10.0,\n"
            @"segment.ts?cver=1.02&itag=140&clen=0\n"
            @"#EXT-X-ENDLIST\n",
            hlsVersion];
        NSError *e = nil;
        [master writeToFile:masterPath atomically:YES encoding:NSUTF8StringEncoding error:&e];
        if (!e) {
            [videoM3U8 writeToFile:[dir stringByAppendingPathComponent:@"video.m3u8"] atomically:YES encoding:NSUTF8StringEncoding error:nil];
            [audioM3U8 writeToFile:[dir stringByAppendingPathComponent:@"audio.m3u8"] atomically:YES encoding:NSUTF8StringEncoding error:nil];
            @synchronized(YTNLock) {
                [YTNLastVideoURL134 release];
                YTNLastVideoURL134 = [[[NSString stringWithFormat:@"http://127.0.0.1:8888/%@/video.m3u8?cver=1.02&itag=134", videoId] copy] autorelease];
                [YTNLastAudioURL140 release];
                YTNLastAudioURL140 = [[[NSString stringWithFormat:@"http://127.0.0.1:8888/%@/audio.m3u8?cver=1.02&itag=140", videoId] copy] autorelease];
            }
            YTNFixLog(@"wrote local HLS byte-range (iOS10+) master=%@", masterPath);
        } else {
            YTNFixLog(@"HLS write error: %@", e);
        }
    } @catch (NSException *e) {
        YTNFixLog(@"HLS write exception: %@", e);
    }
}

static NSData *YTNMaybeInjectLocalHLS(NSData *data) {
    if (!data || [data length] == 0) return data;
    id json = [NSJSONSerialization JSONObjectWithData:data options:0 error:nil];
    if (![json isKindOfClass:[NSDictionary class]]) return data;
    NSDictionary *streamingData = json[@"streamingData"];
    if (![streamingData isKindOfClass:[NSDictionary class]]) return data;
    NSDictionary *adaptiveFormats = streamingData[@"adaptiveFormats"];
    if (![adaptiveFormats isKindOfClass:[NSArray class]]) return data;
    NSDictionary *d = (NSDictionary *) json;
    if (![d isKindOfClass:[NSDictionary class]]) return data;
    NSString *vid = d[@"videoDetails"][@"videoId"];
    if (!vid) return data;
    @synchronized(YTNLock) {
        NSString *u134 = [[YTNLastVideoURL134 copy] autorelease];
        NSString *u140 = [[YTNLastAudioURL140 copy] autorelease];
        if (u134 && u140) {
            NSMutableDictionary *root = [NSJSONSerialization JSONObjectWithData:data options:NSJSONReadingMutableContainers error:nil];
            if (![root isKindOfClass:[NSDictionary class]]) return data;
            NSMutableDictionary *sd = [root[@"streamingData"] mutableCopy];
            if (!sd) return data;
            NSMutableArray *newFormats = [NSMutableArray array];
            for (id fmt in [root[@"streamingData"][@"adaptiveFormats"] mutableCopy]) {
                if (![fmt isKindOfClass:[NSDictionary class]]) continue;
                NSNumber *itagNum = fmt[@"itag"];
                if ([itagNum isKindOfClass:[NSNumber class]] && [itagNum integerValue] == 134) {
                    NSMutableDictionary *f = [fmt mutableCopy];
                    [f setObject:[NSNumber numberWithLongLong:12800000] forKey:@"bitrate"];
                    [f setObject:@"134" forKey:@"itag"];
                    [f setObject:[NSNumber numberWithInt:640] forKey:@"width"];
                    [f setObject:[NSNumber numberWithInt:360] forKey:@"height"];
                    [f setObject:[NSNumber numberWithInt:134] forKey:@"itag"];
                    [f setObject:[NSString stringWithFormat:@"http://127.0.0.1:8888/%@/segment.ts?cver=1.02&itag=134&start=0&end=0", YTNLastVideoID] forKey:@"url"];
                    [newFormats addObject:f];
                    continue;
                }
                if ([itagNum isKindOfClass:[NSNumber class]] && [itagNum integerValue] == 140) {
                    NSMutableDictionary *f = [fmt mutableCopy];
                    [f setObject:[NSNumber numberWithLongLong:128000] forKey:@"bitrate"];
                    [f setObject:@"140" forKey:@"itag"];
                    [f setObject:[NSNumber numberWithInt:640] forKey:@"width"];
                    [f setObject:[NSNumber numberWithInt:360] forKey:@"height"];
                    [f setObject:[NSNumber numberWithInt:140] forKey:@"itag"];
                    [f setObject:[NSString stringWithFormat:@"http://127.0.0.1:8888/%@/segment.ts?cver=1.02&itag=140&start=0&end=0", YTNLastVideoID] forKey:@"url"];
                    [newFormats addObject:f];
                    continue;
                }
                [newFormats addObject:fmt];
            }
            sd = [root[@"streamingData"] mutableCopy];
            if (!sd) return data;
            sd[@"adaptiveFormats"] = [newFormats mutableCopy];
            root[@"streamingData"] = sd;
            NSData *out = [NSJSONSerialization dataWithJSONObject:root options:0 error:nil];
            if (out && [out length] > 0) {
                YTNFixLog(@"injected local HLS as itag 134/140 for %@", YTNLastVideoID);
                return out;
            }
        }
    }
    return data;
}

static NSString *YTNFindURLForItag(NSData *data, int itag) {
    id json = [NSJSONSerialization JSONObjectWithData:data options:0 error:nil];
    if (![json isKindOfClass:[NSDictionary class]]) return nil;
    NSDictionary *streamingData = json[@"streamingData"];
    if (![streamingData isKindOfClass:[NSDictionary class]]) return nil;
    NSDictionary *adaptiveFormats = streamingData[@"adaptiveFormats"];
    if (![adaptiveFormats isKindOfClass:[NSArray class]]) return nil;
    for (id fmt in adaptiveFormats) {
        if (![fmt isKindOfClass:[NSDictionary class]]) continue;
        NSNumber *itagNum = fmt[@"itag"];
        if ([itagNum isKindOfClass:[NSNumber class]] && [itagNum integerValue] == itag) {
            id sig = fmt[@"signatureCipher"];
            if (![sig isKindOfClass:[NSString class]]) sig = fmt[@"url"];
            if ([sig isKindOfClass:[NSString class]]) return sig;
        }
    }
    return nil;
}

static NSArray *YTNSelfFetchOnce(NSString *videoId, NSString *visitor, BOOL useVisionOS) {
    @try {
        NSDictionary *client =
            useVisionOS
                ? [NSDictionary
                      dictionaryWithObjectsAndKeys:@"VISIONOS", @"clientName", @"1.02", @"clientVersion", @"Apple",
                                                   @"deviceMake", @"RealityDevice14,1", @"deviceModel", @"en", @"hl",
                                                   @"US", @"gl", @"visionOS", @"osName", @"26.5.23O471", @"osVersion",
                                                   kYTNVisionOSUserAgent, @"userAgent", visitor, @"visitorData", nil]
                : [NSDictionary dictionaryWithObjectsAndKeys:@"ANDROID", @"clientName", kYTNAndroidVersion,
                                                               @"clientVersion", @"en", @"hl", @"US", @"gl", @"Android",
                                                               @"osName", @"14", @"osVersion",
                                                               [NSNumber numberWithInt:34], @"androidSdkVersion",
                                                               @"MOBILE", @"platform", visitor, @"visitorData", nil];
        NSMutableDictionary *body = [NSMutableDictionary
            dictionaryWithObjectsAndKeys:[NSDictionary dictionaryWithObject:client forKey:@"client"], @"context",
                                         videoId, @"videoId", [NSNumber numberWithBool:YES], @"contentCheckOk",
                                         [NSNumber numberWithBool:YES], @"racyCheckOk", nil];
        if (!useVisionOS) {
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
        [req setValue:(useVisionOS ? kYTNVisionOSUserAgent : kYTNAndroidUserAgent) forHTTPHeaderField:@"User-Agent"];
        [req setValue:(useVisionOS ? @"101" : @"3") forHTTPHeaderField:@"X-YouTube-Client-Name"];
        [req setValue:(useVisionOS ? @"1.02" : kYTNAndroidVersion) forHTTPHeaderField:@"X-YouTube-Client-Version"];
        [req setValue:@"2" forHTTPHeaderField:@"X-Goog-Api-Format-Version"];
        [req setValue:visitor forHTTPHeaderField:@"X-Goog-Visitor-Id"];
        [req setHTTPBody:payload];
        id resp = nil;
        NSError *err = nil;
        NSData *data = [NSClassFromString(@"NSURLConnection") sendSynchronousRequest:req returningResponse:&resp error:&err];
        if (err || !data) {
            YTNFixLog(@"self-fetch (%@) error code=%ld", useVisionOS ? @"VISIONOS" : @"ANDROID",
                      err ? (long) [err code] : -1);
            return nil;
        }
        NSString *u134 = YTNFindURLForItag(data, 134);
        NSString *u140 = YTNFindURLForItag(data, 140);
        YTNFixLog(@"self-fetch (%@) got %lu bytes itag134=%@ itag140=%@", useVisionOS ? @"VISIONOS" : @"ANDROID",
                  (unsigned long) [data length], u134 ? @"YES" : @"NO", u140 ? @"YES" : @"NO");
        if (u134 && u140) return [NSArray arrayWithObjects:u134, u140, nil];
        return nil;
    } @catch (NSException *e) {
        YTNFixLog(@"self-fetch (%@) exception: %@", useVisionOS ? @"VISIONOS" : @"ANDROID", e);
        return nil;
    }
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
                NSArray *urls = YTNSelfFetchOnce(videoId, visitor, YES);
                if (!urls) {
                    YTNFixLog(@"self-fetch VISIONOS failed, falling back to ANDROID");
                    urls = YTNSelfFetchOnce(videoId, visitor, NO);
                }
                if (urls) {
                    NSString *u134 = [urls objectAtIndex:0];
                    NSString *u140 = [urls objectAtIndex:1];
                    NSString *activeNow = YTNActiveVideoID();
                    if (activeNow && ![activeNow isEqualToString:videoId]) {
                        YTNFixLog(@"self-fetch discard stale result for %@ (active=%@)", videoId, activeNow);
                    } else {
                        @synchronized(YTNLock) {
                            [YTNLastVideoURL134 release];
                            YTNLastVideoURL134 = [u134 copy];
                            [YTNLastAudioURL140 release];
                            YTNLastAudioURL140 = [u140 copy];
                            YTNCacheIsProvisional = NO;
                            if (!YTNLastVideoID) YTNLastVideoID = [videoId copy];
                        }
                        YTNWriteHLSForVideo(videoId, u134, u140);
                    }
                }
            }
        } @catch (NSException *e) {
            YTNFixLog(@"self-fetch exception: %@", e);
        }
        @synchronized(YTNLock) {
            if (YTNSelfFetchInFlight && [YTNSelfFetchInFlight isEqualToString:videoId]) {
                [YTNSelfFetchInFlight release];
                YTNSelfFetchInFlight = nil;
            }
        }
    }
}

static void YTNReplaceSetBody(id self, SEL _cmd, NSData *body) {
    if (!YTNIsYTNineProcess()) goto original;
    NSString *urlString = [(NSURL *) [self valueForKey:@"URL"] absoluteString];
    if (!urlString || [urlString rangeOfString:@"/youtubei/v1/player"].location == NSNotFound) goto original;
    if (!body || [body length] == 0 || [body length] > 256 * 1024) goto original;

    {
        NSDictionary *hdrs = nil;
        @try {
            hdrs = [(id) self allHTTPHeaderFields];
        } @catch (NSException *e) {
            hdrs = nil;
        }
        NSString *cn = hdrs ? [hdrs objectForKey:@"X-YouTube-Client-Name"] : nil;
        NSString *ua = hdrs ? [hdrs objectForKey:@"User-Agent"] : nil;
        if ([cn isEqualToString:@"101"] || (ua && [ua rangeOfString:@"Version/26.0 Safari"].location != NSNotFound)) {
            ((void (*)(id, SEL, NSData *)) YTNOriginalSetBody)(self, _cmd, body);
            return;
        }
    }

    id json = [NSJSONSerialization JSONObjectWithData:body options:0 error:(NSError **) 0];
    if (![json isKindOfClass:[NSDictionary class]]) goto original;

    NSString *videoId = json[@"videoId"];
    if (![videoId isKindOfClass:[NSString class]] || [videoId length] == 0) goto original;
    BOOL shouldFetch = NO;
    YTNMarkActiveVideo(videoId);
    @synchronized(YTNLock) {
        if (!YTNLastVideoURL134 || !YTNLastAudioURL140) shouldFetch = YES;
    }
    if (shouldFetch) {
        NSString *vidCopy = [[videoId copy] autorelease];
        dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^{
          YTNFetchAdaptiveAndInject(vidCopy);
        });
    }

    NSString *visitor = YTNCurrentVisitor();
    if (!visitor) {
        visitor = YTNEnsureFreshVisitorSync() ? YTNCurrentVisitor() : nil;
    }
    if (!visitor) {
        YTNFixLog(@"setHTTPBody: no visitor available, passing original");
        goto original;
    }

    if ([json isKindOfClass:[NSDictionary class]]) {
        NSMutableDictionary *mutable = [json mutableCopy];

        NSMutableDictionary *context = [mutable[@"context"] mutableCopy];
        if (!context) context = [NSMutableDictionary dictionary];

        NSMutableDictionary *client = [context[@"client"] mutableCopy];
        if (!client) client = [NSMutableDictionary dictionary];
        [client setObject:@"VISIONOS" forKey:@"clientName"];
        [client setObject:@"1.02" forKey:@"clientVersion"];
        [client setObject:@"Apple" forKey:@"deviceMake"];
        [client setObject:@"RealityDevice14,1" forKey:@"deviceModel"];
        [client setObject:@"en" forKey:@"hl"];
        [client setObject:@"US" forKey:@"gl"];
        [client setObject:@"visionOS" forKey:@"osName"];
        [client setObject:@"26.5.23O471" forKey:@"osVersion"];
        [client setObject:kYTNVisionOSUserAgent forKey:@"userAgent"];
        [client setObject:visitor forKey:@"visitorData"];
        [context setObject:client forKey:@"client"];

        [mutable setObject:context forKey:@"context"];

        NSMutableDictionary *playbackContext = [NSMutableDictionary dictionary];
        NSMutableDictionary *contentPlaybackContext = [NSMutableDictionary dictionary];
        [contentPlaybackContext setObject:[NSNumber numberWithLongLong:20789] forKey:@"signatureTimestamp"];
        [playbackContext setObject:contentPlaybackContext forKey:@"contentPlaybackContext"];
        [mutable setObject:playbackContext forKey:@"playbackContext"];

        [mutable setObject:[NSNumber numberWithBool:YES] forKey:@"contentCheckOk"];
        [mutable setObject:[NSNumber numberWithBool:YES] forKey:@"racyCheckOk"];

        NSData *newBody = [NSJSONSerialization dataWithJSONObject:mutable options:0 error:nil];
        if (newBody && [newBody length] > 0 && [newBody length] <= 256 * 1024) {
            ((void (*)(id, SEL, NSData *)) YTNOriginalSetBody)(self, _cmd, newBody);

            [self setValue:kYTNVisionOSUserAgent forHTTPHeaderField:@"User-Agent"];
            [self setValue:@"101" forHTTPHeaderField:@"X-YouTube-Client-Name"];
            [self setValue:@"1.02" forHTTPHeaderField:@"X-YouTube-Client-Version"];
            [self setValue:@"2" forHTTPHeaderField:@"X-Goog-Api-Format-Version"];
            [self setValue:visitor forHTTPHeaderField:@"X-Goog-Visitor-Id"];
            YTNFixLog(@"setHTTPBody: visitor present videoId=%@ (VISIONOS normalized)", videoId);
            return;
        }
    }

    [self setValue:kYTNAndroidUserAgent forHTTPHeaderField:@"User-Agent"];
    [self setValue:@"3" forHTTPHeaderField:@"X-YouTube-Client-Name"];
    [self setValue:kYTNAndroidVersion forHTTPHeaderField:@"X-YouTube-Client-Version"];
    [self setValue:@"2" forHTTPHeaderField:@"X-Goog-Api-Format-Version"];
    [self setValue:visitor forHTTPHeaderField:@"X-Goog-Visitor-Id"];
    ((void (*)(id, SEL, NSData *)) YTNOriginalSetBody)(self, _cmd, body);
    return;

original:
    ((void (*)(id, SEL, NSData *)) YTNOriginalSetBody)(self, _cmd, body);
}

static BOOL YTNIsLocalFakeURLString(NSString *u) {
    return u && ([u rangeOfString:@"127.0.0.1:8888"].location != NSNotFound || [u rangeOfString:@"127.0.0.1"].location != NSNotFound);
}

static long long YTNParseCVerParam(NSString *u) {
    if (!u) return 0;
    NSRange r = [u rangeOfString:@"cver="];
    if (r.location == NSNotFound) return 0;
    NSUInteger start = r.location + r.length;
    if (start >= [u length]) return 0;
    NSUInteger end = start;
    while (end < [u length]) {
        unichar c = [u characterAtIndex:end];
        if (c < '0' || c > '9') break;
        end++;
    }
    if (end == start) return 0;
    NSString *num = [u substringWithRange:NSMakeRange(start, end - start)];
    return [num longLongValue];
}

static long long YTNLocalFakeContentLength(void) {
    NSString *u134 = nil;
    NSString *u140 = nil;
    @synchronized(YTNLock) {
        u134 = [[YTNLastVideoURL134 copy] autorelease];
        u140 = [[YTNLastAudioURL140 copy] autorelease];
    }
    long long n = YTNParseLongParam(u134, @"clen=");
    if (n <= 0) n = YTNParseLongParam(u140, @"clen=");
    return n;
}

static id YTNFakeLocalResponse(NSURL *url, long long len) {
    NSDictionary *h =
        [NSDictionary dictionaryWithObjectsAndKeys:[NSString stringWithFormat:@"%lld", len], @"Content-Length",
                                                    @"video/mp4", @"Content-Type", @"bytes", @"Accept-Ranges", nil];
    Class cls = NSClassFromString(@"NSHTTPURLResponse");
    if (!cls) return nil;
    return [[[cls alloc] initWithURL:url statusCode:200 HTTPVersion:@"HTTP/1.1"
                              headerFields:h] autorelease];
}

static void YTNReplaceSendAsync(id self, SEL _cmd, id request, NSOperationQueue *queue,
                                void (^handler)(id, NSData *, NSError *)) {
    @try {
        if (handler && YTNIsYTNineProcess()) {
            NSString *u = [[request URL] absoluteString];
            if (YTNIsLocalFakeURLString(u)) {
                long long len = YTNLocalFakeContentLength();
                if (len > 0) {
                    YTNFixLog(@"fake local probe async len=%lld", len);
                    NSHTTPURLResponse *resp = YTNFakeLocalResponse([request URL], len);
                    NSData *empty = [NSData data];
                    if (queue)
                        [queue addOperationWithBlock:^{
                          handler(resp, empty, nil);
                        }];
                    else
                        handler(resp, empty, nil);
                    return;
                }
            }
        }
    } @catch (NSException *e) {
    }
    void (^wrapped)(NSURLResponse *, NSData *, NSError *) = nil;
    if (handler && YTNIsYTNineProcess()) {
        NSString *url = [[request URL] absoluteString];
        if (url && [url rangeOfString:@"/youtubei/v1/player"].location != NSNotFound) {
            NSDictionary *headers = [request allHTTPHeaderFields];
            YTNFixLog(@"sendAsync OUTGOING: URL=%@", url);
            wrapped = ^(id response, NSData *data, NSError *error) {
              YTNFixLog(@"sendAsync completion: response=%p data_len=%lu error=%@", response,
                        data ? (unsigned long) [data length] : 0, error);
              YTNInspectPlayerResponse(response, data);
              NSData *injected = YTNMaybeInjectLocalHLS(data);
              handler(response, injected, error);
            };
        }
    }
    ((void (*)(id, SEL, id, NSOperationQueue *,
               void (^)(NSURLResponse *, NSData *, NSError *))) YTNOriginalSendAsync)(self, _cmd, request, queue,
                                                                                       wrapped ? wrapped : handler);
}

static NSData *YTNReplaceSendSync(id self, SEL _cmd, id request, id *responsePtr,
                                  NSError **errorPtr) {
    NSString *url = [[request URL] absoluteString];
    @try {
        if (YTNIsYTNineProcess() && YTNIsLocalFakeURLString(url)) {
            long long len = YTNLocalFakeContentLength();
            if (len > 0) {
                YTNFixLog(@"fake local probe sync len=%lld", len);
                if (responsePtr) *responsePtr = YTNFakeLocalResponse([request URL], len);
                if (errorPtr) *errorPtr = nil;
                return [NSData data];
            }
        }
    } @catch (NSException *e) {
    }
    if ([url rangeOfString:@"/youtubei/v1/player"].location != NSNotFound) {
        NSDictionary *headers = [request allHTTPHeaderFields];
        YTNFixLog(@"sendSync OUTGOING: URL=%@", url);
    }
    NSData *data = ((NSData * (*)(id, SEL, id, id *, NSError **) )
                        YTNOriginalSendSync)(self, _cmd, request, responsePtr, errorPtr);
    @try {
        if (YTNIsYTNineProcess() && data) {
            NSString *url = [[request URL] absoluteString];
            if ([url rangeOfString:@"/youtubei/v1/player"].location != NSNotFound) {
                id resp = responsePtr ? *responsePtr : nil;
                YTNFixLog(@"sendSync completion: response=%p data_len=%lu", resp, (unsigned long) [data length]);
                YTNInspectPlayerResponse(resp, data);
                NSData *injected = YTNMaybeInjectLocalHLS(data);
                if (injected != data) return injected;
            }
        }
    } @catch (NSException *e) {
    }
    return data;
}

static id YTNReplaceDataTaskCompletion(id self, SEL _cmd, id request,
                                       void (^handler)(NSData *, NSURLResponse *, NSError *)) {
    void (^wrapped)(NSData *, NSURLResponse *, NSError *) = nil;
    if (handler && YTNIsYTNineProcess()) {
        NSString *url = [[request URL] absoluteString];
        if ([url rangeOfString:@"/youtubei/v1/player"].location != NSNotFound) {
            NSDictionary *headers = [request allHTTPHeaderFields];
            YTNFixLog(@"dataTask OUTGOING: URL=%@", url);
            wrapped = ^(NSData *data, NSURLResponse *resp, NSError *error) {
              YTNFixLog(@"dataTask completion: response=%p data_len=%lu error=%@", resp,
                        data ? (unsigned long) [data length] : 0, error);
              YTNInspectPlayerResponse(resp, data);
              NSData *injected = YTNMaybeInjectLocalHLS(data);
              handler(injected, resp, error);
            };
        } else if (YTNIsLocalFakeURLString(url)) {
            long long len = YTNLocalFakeContentLength();
            if (len > 0) {
                wrapped = ^(NSData *data, NSURLResponse *resp, NSError *error) {
                  (void) data; (void) resp; (void) error;
                  YTNFixLog(@"fake local probe session len=%lld", len);
                  handler([NSData data], YTNFakeLocalResponse([NSURL URLWithString:url], len), nil);
                };
            }
        }
    }
    return ((id (*)(id, SEL, id, void (^)(NSData *, NSURLResponse *, NSError *)))
                YTNOriginalDataTaskCompletion)(self, _cmd, request, wrapped ? wrapped : handler);
}

static id YTNReplaceInitWithRequestDelegateHook(id self, SEL _cmd, id request, id delegate) {
    id result =
        ((id (*)(id, SEL, id, id)) YTNOriginalInitWithRequestDelegate)(self, _cmd, request, delegate);
    if (result && delegate && YTNIsYTNineProcess()) {
        Class delegateClass = object_getClass(delegate);
        if (delegateClass) {
            const char *className = class_getName(delegateClass);
            NSString *url = [[request URL] absoluteString];
            BOOL isPlayer = [url rangeOfString:@"/youtubei/v1/player"].location != NSNotFound;
            YTNFixLog(@"initWithRequest:delegate: called delegate=%s isPlayer=%d url=%@", className, isPlayer, url);
            if (isPlayer) {
                struct {
                    SEL sel;
                    void **orig;
                    IMP newImp;
                } methods[] = {
                    {@selector(connection:didReceiveData:), (void **) &YTNOriginalYTHTTPTaskConnectionDidReceiveData,
                     (IMP) YTNReplaceConnectionDidReceiveData},
                    {@selector(connectionDidFinishLoading:), (void **) &YTNOriginalYTHTTPTaskConnectionDidFinishLoading,
                     (IMP) YTNReplaceConnectionDidFinishLoading},
                    {@selector(connection:didFailWithError:), (void **) &YTNOriginalConnectionDidFailWithError,
                     (IMP) YTNReplaceConnectionDidFailWithError},
                };
                for (int i = 0; i < 3; i++) {
                    Method method = class_getInstanceMethod(delegateClass, methods[i].sel);
                    if (!method) {
                        YTNFixLog(@"method %s not found on delegate class %s", sel_getName(methods[i].sel), className);
                        continue;
                    }
                    BOOL changed = YTNHookMethod(delegateClass, methods[i].sel, methods[i].newImp, methods[i].orig);
                    YTNFixLog(@"%s %s on delegate class %s", changed ? "swizzled" : "already hooked",
                              sel_getName(methods[i].sel), className);
                }
                YTNFixLog(@"installed delegate hooks for class %s", className);
            }
        }
    }
    return result;
}

static id YTNReplaceInitWithRequestDelegateStartHook(id self, SEL _cmd, id request, id delegate,
                                                     BOOL startImmediately) {
    id result = ((id (*)(id, SEL, id, id, BOOL)) YTNOriginalInitWithRequestDelegateStart)(
        self, _cmd, request, delegate, startImmediately);
    if (result && delegate && YTNIsYTNineProcess()) {
        Class delegateClass = object_getClass(delegate);
        if (delegateClass) {
            const char *className = class_getName(delegateClass);
            NSString *url = [[request URL] absoluteString];
            BOOL isPlayer = [url rangeOfString:@"/youtubei/v1/player"].location != NSNotFound;
            YTNFixLog(@"initWithRequest:delegate:startImmediately: called delegate=%s isPlayer=%d url=%@", className, isPlayer, url);
            if (isPlayer) {
                struct {
                    SEL sel;
                    void **orig;
                    IMP newImp;
                } methods[] = {
                    {@selector(connection:didReceiveData:), (void **) &YTNOriginalYTHTTPTaskConnectionDidReceiveData,
                     (IMP) YTNReplaceConnectionDidReceiveData},
                    {@selector(connectionDidFinishLoading:), (void **) &YTNOriginalYTHTTPTaskConnectionDidFinishLoading,
                     (IMP) YTNReplaceConnectionDidFinishLoading},
                    {@selector(connection:didFailWithError:), (void **) &YTNOriginalConnectionDidFailWithError,
                     (IMP) YTNReplaceConnectionDidFailWithError},
                };
                for (int i = 0; i < 3; i++) {
                    Method method = class_getInstanceMethod(delegateClass, methods[i].sel);
                    if (!method) {
                        YTNFixLog(@"method %s not found on delegate class %s", sel_getName(methods[i].sel), className);
                        continue;
                    }
                    BOOL changed = YTNHookMethod(delegateClass, methods[i].sel, methods[i].newImp, methods[i].orig);
                    YTNFixLog(@"%s %s on delegate class %s", changed ? "swizzled" : "already hooked",
                              sel_getName(methods[i].sel), className);
                }
                YTNFixLog(@"installed delegate hooks for class %s", className);
            }
        }
    }
    return result;
}

static void YTNReplaceConnectionDidReceiveData(id delegate, SEL _cmd, id connection, NSData *data) {
    if (YTNOriginalYTHTTPTaskConnectionDidReceiveData)
        YTNOriginalYTHTTPTaskConnectionDidReceiveData(delegate, _cmd, connection, data);
}

static void YTNReplaceConnectionDidFinishLoading(id delegate, SEL _cmd, id connection) {
    @try {
        id data = [connection valueForKey:@"_responseData"];
        if (data && [data isKindOfClass:[NSData class]]) {
            NSString *url = [[connection valueForKey:@"_request"] valueForKey:@"URL"];
            if ([url isKindOfClass:[NSURL class]] && [[url absoluteString] rangeOfString:@"/youtubei/v1/player"].location != NSNotFound) {
                id response = [connection valueForKey:@"_response"];
                YTNInspectPlayerResponse(response, (NSData *) data);
                NSData *injected = YTNMaybeInjectLocalHLS((NSData *) data);
                if (injected != data) {
                    [connection setValue:injected forKey:@"_responseData"];
                }
            }
        }
    } @catch (NSException *e) {
    }
    if (YTNOriginalYTHTTPTaskConnectionDidFinishLoading)
        YTNOriginalYTHTTPTaskConnectionDidFinishLoading(delegate, _cmd, connection);
}

static void YTNReplaceConnectionDidFailWithError(id delegate, SEL _cmd, id connection, NSError *error) {
    if (YTNOriginalConnectionDidFailWithError)
        YTNOriginalConnectionDidFailWithError(delegate, _cmd, connection, error);
}

static void YTNHookYTHTTPTaskDirect(void) {
    Class cls = NSClassFromString(@"YTHTTPTask");
    if (!cls) {
        YTNFixLog(@"YTHTTPTask class not found");
        return;
    }
    struct {
        SEL sel;
        void **orig;
        IMP newImp;
    } methods[] = {
        {@selector(setHTTPBody:), (void **) &YTNOriginalSetBody, (IMP) YTNReplaceSetBody},
        {@selector(sendAsynchronousRequest:queue:completionHandler:), (void **) &YTNOriginalSendAsync, (IMP) YTNReplaceSendAsync},
        {@selector(sendSynchronousRequest:returningResponse:error:), (void **) &YTNOriginalSendSync, (IMP) YTNReplaceSendSync},
        {@selector(dataTaskWithRequest:completionHandler:), (void **) &YTNOriginalDataTaskCompletion, (IMP) YTNReplaceDataTaskCompletion},
        {@selector(initWithRequest:delegate:), (void **) &YTNOriginalInitWithRequestDelegate, (IMP) YTNReplaceInitWithRequestDelegateHook},
        {@selector(initWithRequest:delegate:startImmediately:), (void **) &YTNOriginalInitWithRequestDelegateStart, (IMP) YTNReplaceInitWithRequestDelegateStartHook},
    };
    for (int i = 0; i < 6; i++) {
        Method method = class_getInstanceMethod(cls, methods[i].sel);
        if (!method) {
            YTNFixLog(@"method %s not found on YTHTTPTask", sel_getName(methods[i].sel));
            continue;
        }
        BOOL changed = YTNHookMethod(cls, methods[i].sel, methods[i].newImp, methods[i].orig);
        YTNFixLog(@"%s %s on YTHTTPTask", changed ? "swizzled" : "already hooked", sel_getName(methods[i].sel));
    }
}

static void YTNInstallHooks(void) {
    YTNHookYTHTTPTaskDirect();
    Class cls = NSClassFromString(@"NSURLSession");
    if (cls) {
        Method method = class_getInstanceMethod(cls, @selector(dataTaskWithRequest:completionHandler:));
        if (method) {
            BOOL changed = YTNHookMethod(cls, @selector(dataTaskWithRequest:completionHandler:), (IMP) YTNReplaceDataTaskCompletion, (void *) &YTNOriginalDataTaskCompletion);
            YTNFixLog(@"%s dataTaskWithRequest:completionHandler: on NSURLSession", changed ? "swizzled" : "already hooked");
        }
    }
}

static NSString *YTNHookedMethodKey(Class cls, SEL sel, BOOL isClassMethod) {
    const char *clsName = class_getName(cls);
    const char *selName = sel_getName(sel);
    return [NSString stringWithFormat:@"%s.%s%s", clsName, isClassMethod ? "+" : "-", selName];
}

static BOOL YTNSafeHookMethod(Class cls, SEL sel, BOOL isClassMethod, IMP newImp, void *oldImp) {
    NSString *key = YTNHookedMethodKey(cls, sel, isClassMethod);
    @synchronized(YTNLock) {
        if (!YTNHookedMethods) YTNHookedMethods = [NSMutableSet set];
        if ([YTNHookedMethods containsObject:key]) return NO;
    }
    Method method = isClassMethod ? class_getClassMethod(cls, sel) : class_getInstanceMethod(cls, sel);
    if (!method) return NO;
    IMP original = method_getImplementation(method);
    if (original == newImp) return NO;
    if (class_addMethod(cls, sel, newImp, method_getTypeEncoding(method))) {
        method_setImplementation(method, newImp);
    } else {
        method_setImplementation(method, newImp);
    }
    if (oldImp) {
        *(IMP *) oldImp = original;
    }
    @synchronized(YTNLock) {
        [YTNHookedMethods addObject:key];
    }
    return YES;
}

static BOOL YTNHookMethod(Class cls, SEL sel, IMP newImp, void *oldImp) {
    return YTNSafeHookMethod(cls, sel, NO, newImp, oldImp);
}

static BOOL YTNHookClassMethod(Class cls, SEL sel, IMP newImp, void *oldImp) {
    return YTNSafeHookMethod(cls, sel, YES, newImp, oldImp);
}

static id YTNBuildCompositionItem(void) {
    Class cls = NSClassFromString(@"AVComposition");
    if (!cls) return nil;
    id item = [[cls alloc] init];
    return item;
}

static BOOL YTNURLIsOursOrGoogle(NSURL *url) {
    if (!url) return NO;
    NSString *host = [url host];
    if (!host) return NO;
    if ([host hasSuffix:@"ytnine.local"]) return YES;
    if ([host isEqualToString:@"127.0.0.1"]) return YES;
    if ([host hasSuffix:@".googlevideo.com"]) return YES;
    if ([host hasSuffix:@".youtube.com"]) return YES;
    if ([host hasSuffix:@".youtubei.googleapis.com"]) return YES;
    return NO;
}

static long long YTNParseLongParam(NSString *u, NSString *param) {
    if (!u || !param) return 0;
    NSRange r = [u rangeOfString:param];
    if (r.location == NSNotFound) return 0;
    NSUInteger start = r.location + r.length;
    if (start >= [u length]) return 0;
    NSUInteger end = start;
    while (end < [u length]) {
        unichar c = [u characterAtIndex:end];
        if (c < '0' || c > '9') break;
        end++;
    }
    if (end == start) return 0;
    NSString *num = [u substringWithRange:NSMakeRange(start, end - start)];
    return [num longLongValue];
}

__attribute__((constructor))
static void YTNConstructor(void) {
    @autoreleasepool {
        if (![[[NSBundle mainBundle] bundleIdentifier] isEqualToString:kYTNBundleIdentifier]) return;
        if (!YTNIsYTNineProcess()) return;
        YTNLock = [[NSObject alloc] init];
        YTNRefreshWaiters = [[NSMutableArray alloc] init];
        YTNFixLogTruncate();
        YTNFixLog(@"YTNinePlaybackFix v1.0.20 loaded");
        YTNCurrentVisitor();
        YTNInstallHooks();
    }
}