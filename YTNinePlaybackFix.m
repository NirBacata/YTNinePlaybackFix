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
#import <netinet/in.h>
#import <objc/message.h>
#import <objc/runtime.h>
#import <pthread.h>
#import <signal.h>
#import <string.h>
#import <sys/socket.h>
#import <unistd.h>

// C-only log for constructor/early initialization (no Foundation)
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

static BOOL YTNIsiOS10OrLater(void) {
    return ([[[UIDevice currentDevice] systemVersion] compare:@"10.0.0" options:NSNumericSearch] != NSOrderedAscending);
}

static inline NSString *YTNVisitorInJSONObject(id json, NSUInteger depth) {
    if (depth > 8) return nil;
    if ([json isKindOfClass:[NSDictionary class]]) {
        NSDictionary *dict = (NSDictionary *) json;
        id value = dict[@"visitorData"];
        if ([value isKindOfClass:[NSString class]] && [value length] >= 100 && [value length] <= 4096) {
            return (NSString *) value;
        }
        for (id key in dict) {
            NSString *found = YTNVisitorInJSONObject(dict[key], depth + 1);
            if (found) return found;
        }
    } else if ([json isKindOfClass:[NSArray class]]) {
        for (id v in (NSArray *) json) {
            NSString *found = YTNVisitorInJSONObject(v, depth + 1);
            if (found) return found;
        }
    }
    return nil;
}

static BOOL YTNValidVisitor(NSString *visitor) {
    if (!visitor) return NO;
    NSUInteger len = [visitor length];
    if (len < 100 || len > 4096) return NO;
    const char *c = [visitor UTF8String];
    if (!c) return NO;
    for (NSUInteger i = 0; i < len; i++) {
        if (c[i] == ' ' || c[i] == '\n' || c[i] == '\r' || c[i] == '\t') return NO;
    }
    return YES;
}

static NSString *YTNCurrentVisitor(void) {
    @synchronized(YTNLock) {
        if (YTNVisitor) return YTNVisitor;
        NSUserDefaults *defaults = [NSUserDefaults standardUserDefaults];
        NSString *stored = [defaults stringForKey:kYTNVisitorKey];
        if (YTNValidVisitor(stored)) {
            [YTNVisitor release];
            YTNVisitor = [stored copy];
            return YTNVisitor;
        }
        if (stored && [stored length] > 0 && [stored length] < 100) {
            NSLog(@"YTNinePlaybackFix: dropping short visitor (%lu chars)", (unsigned long) [stored length]);
            [defaults removeObjectForKey:kYTNVisitorKey];
            [defaults synchronize];
        }
        return nil;
    }
}

static BOOL YTNStoreVisitor(NSString *visitor) {
    if (!YTNValidVisitor(visitor)) return NO;
    @synchronized(YTNLock) {
        NSString *copy = [visitor copy];
        [YTNVisitor release];
        YTNVisitor = copy;
        NSUserDefaults *defaults = [NSUserDefaults standardUserDefaults];
        [defaults setObject:copy forKey:kYTNVisitorKey];
        return [defaults synchronize];
    }
}

static void YTNInvalidateVisitor(void) {
    @synchronized(YTNLock) {
        [YTNVisitor release];
        YTNVisitor = nil;
    }
    NSUserDefaults *defaults = [NSUserDefaults standardUserDefaults];
    [defaults removeObjectForKey:kYTNVisitorKey];
    [defaults synchronize];
    YTNFixLog(@"visitor invalidated");
}

static NSString *YTNLogPath(void) {
    return [NSTemporaryDirectory() stringByAppendingPathComponent:@"ytnine_fix.log"];
}

static void YTNFixLog(NSString *fmt, ...) {
    va_list args;
    va_start(args, fmt);
    NSString *msg = [[NSString alloc] initWithFormat:fmt arguments:args];
    va_end(args);
    NSDateFormatter *df = [[NSDateFormatter alloc] init];
    [df setDateFormat:@"HH:mm:ss"];
    NSString *ts = [df stringFromDate:[NSDate date]];
    NSString *line = [NSString stringWithFormat:@"%@ %@\n", ts, msg];
    NSString *path = YTNLogPath();
    FILE *f = fopen([path UTF8String], "a");
    if (f) {
        fwrite([line UTF8String], 1, [line lengthOfBytesUsingEncoding:NSUTF8StringEncoding], f);
        fclose(f);
    }
    // Also write to /tmp as fallback
    FILE *f2 = fopen("/tmp/ytnine_fix.log", "a");
    if (f2) {
        fwrite([line UTF8String], 1, [line lengthOfBytesUsingEncoding:NSUTF8StringEncoding], f2);
        fclose(f2);
    }
    NSLog(@"%@", msg);
}

static void YTNFixLogTruncate(void) {
    NSString *path = YTNLogPath();
    FILE *f = fopen([path UTF8String], "w");
    if (f) fclose(f);
    FILE *f2 = fopen("/tmp/ytnine_fix.log", "w");
    if (f2) fclose(f2);
}

static void YTNFinishRefresh(BOOL success) {
    NSArray *waiters = nil;
    @synchronized(YTNLock) {
        YTNRefreshInFlight = NO;
        waiters = [YTNRefreshWaiters copy];
        [YTNRefreshWaiters removeAllObjects];
    }
    for (YTNRefreshCompletion block in waiters) {
        if (block) block(success);
    }
}

static void YTNFetchVisitor(void);

static void YTNRequestRefresh(BOOL force, YTNRefreshCompletion completion) {
    BOOL start = NO;
    BOOL satisfyNow = NO;
    BOOL successNow = NO;
    if (!force) {
        (void) YTNCurrentVisitor();
    }
    @synchronized(YTNLock) {
        if (!YTNRefreshInFlight) {
            BOOL hasVisitor = (YTNVisitor != nil);
            if (force || !hasVisitor) {
                YTNRefreshInFlight = YES;
                start = YES;
                if (completion) [YTNRefreshWaiters addObject:completion];
            } else {
                satisfyNow = YES;
                successNow = hasVisitor;
            }
        } else {
            if (completion) [YTNRefreshWaiters addObject:completion];
        }
    }
    if (start) {
        dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^{
          YTNFetchVisitor();
        });
    } else if (satisfyNow && completion) {
        completion(successNow);
    }
}

static BOOL YTNFetchVisitorNow(void);

static BOOL YTNEnsureFreshVisitorSync(void) {
    NSString *visitor = YTNCurrentVisitor();
    if (visitor) return YES;
    return YTNFetchVisitorNow();
}

static void YTNFetchVisitor(void) {
    BOOL success = YTNFetchVisitorNow();
    YTNFinishRefresh(success);
}

static BOOL YTNFetchVisitorNow(void) {
    @autoreleasepool {
        NSDictionary *client =
            [NSDictionary dictionaryWithObjectsAndKeys:@"ANDROID", @"clientName", kYTNAndroidVersion, @"clientVersion",
                                                       [NSNumber numberWithInt:34], @"androidSdkVersion", @"Android",
                                                       @"osName", @"14", @"osVersion", @"es", @"hl", @"CO", @"gl",
                                                       kYTNAndroidUserAgent, @"userAgent", nil];
        NSDictionary *payload = [NSDictionary dictionaryWithObject:[NSDictionary dictionaryWithObject:client
                                                                                            forKey:@"client"]
                                                            forKey:@"context"];
        NSData *body = [NSJSONSerialization dataWithJSONObject:payload options:0 error:(NSError **) 0];
        id request = [NSClassFromString(@"NSMutableURLRequest")
             requestWithURL:[NSURL URLWithString:@"https://www.youtube.com/youtubei/v1/visitor_id?prettyPrint=false"]
            cachePolicy:NSURLRequestReloadIgnoringLocalCacheData
        timeoutInterval:8.0];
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
        YTNFixLog(@"visitor refresh response: status=%ld data_len=%lu error_code=%ld", (long) status,
                  (unsigned long) [data length], error ? (long) [error code] : 0L);
        if (!error && status == 200 && [data length] > 0 && [data length] <= 1024 * 1024) {
            id json = [NSJSONSerialization JSONObjectWithData:data options:0 error:(NSError **) 0];
            if (json) {
                NSString *visitor = YTNVisitorInJSONObject(json, 0);
                if (YTNValidVisitor(visitor) && [visitor length] >= 100 && YTNStoreVisitor(visitor)) {
                    YTNFixLog(@"refreshed ANDROID visitor (%lu chars)", (unsigned long) [visitor length]);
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

static BOOL YTNVisitor403RefreshInFlight = NO;
static BOOL YTNVisitor403RefreshResult = NO;

static BOOL YTNRenewVisitorForGoogleVideo403(NSString *srcURL) {
    if (!srcURL || ([srcURL rangeOfString:@"googlevideo.com"].location == NSNotFound &&
                    [srcURL rangeOfString:@"videoplayback"].location == NSNotFound))
        return NO;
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
        YTNCacheIsProvisional = NO;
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
    id json = [NSJSONSerialization JSONObjectWithData:responseData options:0 error:(NSError **) 0];
    if (![json isKindOfClass:[NSDictionary class]]) return NO;
    NSDictionary *playability = json[@"playabilityStatus"];
    if (![playability isKindOfClass:[NSDictionary class]]) return NO;
    NSString *status = playability[@"status"];
    if (![status isKindOfClass:[NSString class]] || ![status isEqualToString:@"OK"]) return NO;

    NSDictionary *streamingData = json[@"streamingData"];
    if (![streamingData isKindOfClass:[NSDictionary class]]) return NO;
    NSArray *formats = streamingData[@"formats"];
    if (![formats isKindOfClass:[NSArray class]]) return NO;

    for (id item in formats) {
        if (![item isKindOfClass:[NSDictionary class]]) continue;
        NSDictionary *f = (NSDictionary *) item;
        id itag = f[@"itag"];
        if ([itag isKindOfClass:[NSNumber class]] && [(NSNumber *) itag intValue] == 18) {
            return YES;
        }
    }
    return NO;
}

static void YTNInspectPlayerResponse(id response, NSData *data) {
    YTNFixLog(@"YTNInspectPlayerResponse called: response=%p data=%p", response, data);
    @try {
        if (![response respondsToSelector:@selector(statusCode)]) {
            YTNFixLog(@"response does not respond to statusCode");
            return;
        }
        id http = response;
        long statusCode = [http statusCode];
        YTNFixLog(@"player response status %ld", (long) [http statusCode]);
        if (statusCode != 200) {
            YTNFixLog(@"player response status %ld, skipping", (long) statusCode);
            return;
        }
        NSString *url = [[http URL] absoluteString];
        if ([url rangeOfString:@"/youtubei/v1/player"].location == NSNotFound) {
            YTNFixLog(@"URL does not contain /youtubei/v1/player: %@", url);
            return;
        }
        if (!data || [data length] == 0 || [data length] > kYTNMaximumPlayerResponse) {
            YTNFixLog(@"player response empty or too large, skipping");
            return;
        }
        BOOL has18 = YTNHasProgressive18(data);
        YTNFixLog(@"player response has itag 18: %d", has18);
        if (has18) {
            YTNFixLog(@"player response OK with itag 18");
        } else {
            YTNFixLog(@"player response has no itag 18 (formats: check log)");
        }
    } @catch (NSException *e) {
        YTNFixLog(@"YTNInspectPlayerResponse exception: %@", e);
    }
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

static int YTNScoreAudioFormat140(NSDictionary *f) {
    int score = 0;
    id atObj = [f objectForKey:@"audioTrack"];
    if (![atObj isKindOfClass:[NSDictionary class]]) return 0;
    NSDictionary *at = (NSDictionary *) atObj;
    NSString *disp = [at objectForKey:@"displayName"];
    NSString *tid = [at objectForKey:@"id"];
    if ([disp isKindOfClass:[NSString class]]) {
        if ([[(NSString *) disp lowercaseString] rangeOfString:@"original"].location != NSNotFound) score += 1000;
    }
    if ([tid isKindOfClass:[NSString class]]) {
        if ([[(NSString *) tid lowercaseString] rangeOfString:@"original"].location != NSNotFound) score += 900;
        if ([(NSString *) tid hasSuffix:@".4"])
            score += 400;
        else if ([(NSString *) tid hasSuffix:@".3"])
            score -= 400;
    }
    id ad = [at objectForKey:@"isAutoDubbed"];
    if (ad && [ad respondsToSelector:@selector(boolValue)]) score += [ad boolValue] ? -1000 : 200;
    id def = [at objectForKey:@"audioIsDefault"];
    if (def && [def respondsToSelector:@selector(boolValue)] && [def boolValue]) score += 50;

    id urlObj = [f objectForKey:@"url"];
    if ([urlObj isKindOfClass:[NSString class]]) {
        NSString *url = (NSString *) urlObj;
        if ([url rangeOfString:@"acont=original"].location != NSNotFound)
            score += 800;
        else if ([url rangeOfString:@"acont=dub"].location != NSNotFound)
            score -= 800;
        else if ([url rangeOfString:@"acont=descriptive"].location != NSNotFound)
            score -= 600;
    }

    return score;
}

static NSString *YTNFindURLForItag(NSData *data, int targetItag) {
    if (!data || [data length] == 0) return nil;
    id obj = [NSJSONSerialization JSONObjectWithData:data options:0 error:(NSError **) 0];
    if (![obj isKindOfClass:[NSDictionary class]]) return nil;
    NSDictionary *sd = ((NSDictionary *) obj)[@"streamingData"];
    if (![sd isKindOfClass:[NSDictionary class]]) return nil;
    NSArray *lists[2] = {sd[@"formats"], sd[@"adaptiveFormats"]};
    NSString *bestURL = nil;
    int bestScore = -2000000;
    int candCount = 0;
    NSString *bestDisp = nil;
    NSString *bestTid = nil;
    id bestDef = nil;
    id bestAutoDub = nil;
    for (int li = 0; li < 2; li++) {
        id list = lists[li];
        if (![list isKindOfClass:[NSArray class]]) continue;
        for (id item in (NSArray *) list) {
            if (![item isKindOfClass:[NSDictionary class]]) continue;
            NSDictionary *f = (NSDictionary *) item;
            id itag = f[@"itag"];
            if ([itag respondsToSelector:@selector(intValue)] && [itag intValue] == targetItag) {
                id url = f[@"url"];
                if ([url isKindOfClass:[NSString class]] && [(NSString *) url length] > 0) {
                    if (targetItag != 140) return (NSString *) url;
                    candCount++;
                    int sc = YTNScoreAudioFormat140(f);
                    if (sc > bestScore) {
                        bestScore = sc;
                        bestURL = (NSString *) url;
                        id atObj = [f objectForKey:@"audioTrack"];
                        if ([atObj isKindOfClass:[NSDictionary class]]) {
                            bestDisp = [((NSDictionary *) atObj) objectForKey:@"displayName"];
                            bestTid = [((NSDictionary *) atObj) objectForKey:@"id"];
                            bestDef = [((NSDictionary *) atObj) objectForKey:@"audioIsDefault"];
                            bestAutoDub = [((NSDictionary *) atObj) objectForKey:@"isAutoDubbed"];
                        } else {
                            bestDisp = nil;
                            bestTid = nil;
                            bestDef = nil;
                            bestAutoDub = nil;
                        }
                    }
                }
            }
        }
    }
    if (targetItag == 140 && bestURL) {
        if (candCount > 1)
            YTNFixLog(@"audio140 pick candidates=%d score=%d name=%@ id=%@ default=%@ autoDub=%@", candCount, bestScore,
                      bestDisp, bestTid, bestDef, bestAutoDub);
        return bestURL;
    }
    return nil;
}
static void YTNWriteHLSForVideo(NSString *videoId, NSString *url134, NSString *url140) {
    if (!videoId || !url134 || !url140) return;
    @try {
        NSString *audioPath = [NSString stringWithFormat:@"/tmp/ytn_%@_audio.m3u8", videoId];
        NSString *videoPath = [NSString stringWithFormat:@"/tmp/ytn_%@_video.m3u8", videoId];
        NSString *masterPath = [NSString stringWithFormat:@"/tmp/ytn_%@_master.m3u8", videoId];
        NSString *audioURL = [NSString stringWithFormat:@"http://127.0.0.1:8888/ytn_%@_audio.m3u8", videoId];
        NSString *videoURL = [NSString stringWithFormat:@"http://127.0.0.1:8888/ytn_%@_video.m3u8", videoId];

        if (YTNIsiOS10OrLater()) {

            NSString *audioBR = [NSString
                stringWithFormat:@"#EXTM3U\n#EXT-X-VERSION:7\n#EXT-X-TARGETDURATION:36000\n#EXT-X-MEDIA-SEQUENCE:0\n#"
                                 @"EXT-X-PLAYLIST-TYPE:VOD\n#EXT-X-MAP:URI=\"%@\",BYTERANGE=\"0@0\"\n#EXTINF:36000.0,"
                                 @"\n#EXT-X-BYTERANGE:3600000000@0\n%@\n#EXT-X-ENDLIST\n",
                                  [url140 stringByAddingPercentEscapesUsingEncoding:NSUTF8StringEncoding], url140];
            NSString *videoBR = [NSString
                stringWithFormat:@"#EXTM3U\n#EXT-X-VERSION:7\n#EXT-X-TARGETDURATION:36000\n#EXT-X-MEDIA-SEQUENCE:0\n#"
                                 @"EXT-X-PLAYLIST-TYPE:VOD\n#EXT-X-MAP:URI=\"%@\",BYTERANGE=\"0@0\"\n#EXTINF:36000.0,"
                                 @"\n#EXT-X-BYTERANGE:3600000000@0\n%@\n#EXT-X-ENDLIST\n",
                                  [url134 stringByAddingPercentEscapesUsingEncoding:NSUTF8StringEncoding], url134];

            NSString *masterBR =
                [NSString stringWithFormat:@"#EXTM3U\n#EXT-X-VERSION:7\n#EXT-X-MEDIA:TYPE=AUDIO,GROUP-ID=\"a\",NAME="
                                           @"\"Original\",DEFAULT=YES,AUTOSELECT=YES,URI=\"%@\"\n#EXT-X-STREAM-INF:"
                                           @"BANDWIDTH=800000,CODECS=\"avc1.4d401e,mp4a.40.2\",AUDIO=\"a\"\n%@\n",
                                           audioURL, videoURL];
            [audioBR writeToFile:audioPath atomically:YES encoding:NSUTF8StringEncoding error:nil];
            [videoBR writeToFile:videoPath atomically:YES encoding:NSUTF8StringEncoding error:nil];
            [masterBR writeToFile:masterPath atomically:YES encoding:NSUTF8StringEncoding error:nil];
            YTNFixLog(@"wrote local HLS byte-range (iOS10+) master=%@", masterPath);
        } else {

            NSString *audio = [NSString
                stringWithFormat:@"#EXTM3U\n#EXT-X-VERSION:7\n#EXT-X-TARGETDURATION:36000\n#EXT-X-MEDIA-SEQUENCE:0\n#"
                                 @"EXT-X-PLAYLIST-TYPE:VOD\n#EXTINF:36000.0,\n%@\n#EXT-X-ENDLIST\n",
                                  url140];
            NSString *video = [NSString
                stringWithFormat:@"#EXTM3U\n#EXT-X-VERSION:7\n#EXT-X-TARGETDURATION:36000\n#EXT-X-MEDIA-SEQUENCE:0\n#"
                                 @"EXT-X-PLAYLIST-TYPE:VOD\n#EXTINF:36000.0,\n%@\n#EXT-X-ENDLIST\n",
                                  url134];
            NSString *master =
                [NSString stringWithFormat:@"#EXTM3U\n#EXT-X-VERSION:7\n#EXT-X-MEDIA:TYPE=AUDIO,GROUP-ID=\"a\",NAME="
                                           @"\"audio\",DEFAULT=YES,AUTOSELECT=YES,URI=\"%@\"\n#EXT-X-STREAM-INF:"
                                           @"BANDWIDTH=800000,CODECS=\"avc1.4d401e,mp4a.40.2\",AUDIO=\"a\"\n%@\n",
                                           audioURL, videoURL];
            [audio writeToFile:audioPath atomically:YES encoding:NSUTF8StringEncoding error:nil];
            [video writeToFile:videoPath atomically:YES encoding:NSUTF8StringEncoding error:nil];
            [master writeToFile:masterPath atomically:YES encoding:NSUTF8StringEncoding error:nil];
            YTNFixLog(@"wrote local HLS master=%@", masterPath);
        }
    } @catch (NSException *e) {
        YTNFixLog(@"HLS write exception: %@", e);
    }
}

static NSData *YTNMaybeInjectLocalHLS(NSData *data) {
    if (!data || [data length] == 0) return data;
    @try {
        id obj = [NSJSONSerialization JSONObjectWithData:data options:0 error:(NSError **) 0];
        if (![obj isKindOfClass:[NSDictionary class]]) return data;
        NSMutableDictionary *root = [NSMutableDictionary dictionaryWithDictionary:(NSDictionary *) obj];
        NSDictionary *playability = root[@"playabilityStatus"];
        if (![playability isKindOfClass:[NSDictionary class]]) return data;
        NSString *status = playability[@"status"];
        if (![status isKindOfClass:[NSString class]] || ![status isEqualToString:@"OK"]) {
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
                    if ([itag respondsToSelector:@selector(intValue)] && [itag intValue] == 18) return data;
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
        if (!u134 || !u140) {

            u134 = YTNFindURLForItag(data, 134);
            u140 = YTNFindURLForItag(data, 140);
            if (!u134 || !u140) {
                YTNFixLog(@"player response missing itag 134 or 140: u134=%@ u140=%@", u134 ? @"YES" : @"NO", u140 ? @"YES" : @"NO");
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
                [YTNLastVideoID release];
                YTNLastVideoID = [vid copy];
                if (parsedFallback) YTNCacheIsProvisional = YES;
            }
        }
        YTNWriteHLSForVideo(vid, u134, u140);
        NSString *masterPath = [NSString stringWithFormat:@"/tmp/ytn_%@_master.m3u8", vid];
        if (![[NSFileManager defaultManager] fileExistsAtPath:masterPath]) return data;

        NSString *localURL = [NSString stringWithFormat:@"http://127.0.0.1:8888/ytn_%@_master.m3u8", vid];

        NSDictionary *fake18 = [NSDictionary
            dictionaryWithObjectsAndKeys:[NSNumber numberWithInt:18], @"itag", localURL, @"url",
                                         @"video/mp4; codecs=\"avc1.42001E, mp4a.40.2\"", @"mimeType",
                                         [NSNumber numberWithInt:360], @"height", [NSNumber numberWithInt:640],
                                         @"width", @"360p", @"qualityLabel", @"360p", @"quality", @"audio/video",
                                         @"projectionType", [NSNumber numberWithInt:30], @"fps", nil];
        NSMutableArray *newFormats = [NSMutableArray array];
        [newFormats addObject:fake18];
        if ([formats isKindOfClass:[NSArray class]]) [newFormats addObjectsFromArray:(NSArray *) formats];
        sd[@"formats"] = newFormats;
        root[@"streamingData"] = sd;
        NSData *out = [NSJSONSerialization dataWithJSONObject:root options:0 error:nil];
        if (out && [out length] > 0) {
            YTNFixLog(@"injected local HLS as itag 18 for %@ (url=%@)", vid, localURL);
            return out;
        }
    } @catch (NSException *e) {
        YTNFixLog(@"inject exc: %@", e);
    }
    return data;
}

static NSArray *YTNSelfFetchOnce(NSString *videoId, NSString *visitor, BOOL useVisionOS) {
    @try {
        NSDictionary *client =
            useVisionOS
                ? [NSDictionary
                      dictionaryWithObjectsAndKeys:@"VISIONOS", @"clientName", @"1.02", @"clientVersion", @"Apple",
                                                   @"deviceMake", @"RealityDevice17,1", @"deviceModel", @"en", @"hl",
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
        [client setObject:@"ANDROID" forKey:@"clientName"];
        [client setObject:kYTNAndroidVersion forKey:@"clientVersion"];
        [client setObject:[NSNumber numberWithInt:34] forKey:@"androidSdkVersion"];
        [client setObject:@"Android" forKey:@"osName"];
        [client setObject:@"14" forKey:@"osVersion"];
        [client setObject:@"es" forKey:@"hl"];
        [client setObject:@"CO" forKey:@"gl"];
        [client setObject:kYTNAndroidUserAgent forKey:@"userAgent"];
        [context setObject:client forKey:@"client"];

        [context setObject:visitor forKey:@"visitorData"];
        [mutable setObject:context forKey:@"context"];

        NSMutableDictionary *playbackContext = [NSMutableDictionary dictionary];
        NSMutableDictionary *contentPlaybackContext = [NSMutableDictionary dictionary];
        [contentPlaybackContext setObject:[NSNumber numberWithLongLong:20789] forKey:@"signatureTimestamp"];
        [playbackContext setObject:contentPlaybackContext forKey:@"contentPlaybackContext"];
        [mutable setObject:playbackContext forKey:@"playbackContext"];

        [mutable setObject:[NSNumber numberWithBool:YES] forKey:@"contentCheckOk"];
        [mutable setObject:[NSNumber numberWithBool:YES] forKey:@"racyCheckOk"];

        NSData *newBody = [NSJSONSerialization dataWithJSONObject:mutable options:0 error:(NSError **) 0];
        if (newBody && [newBody length] > 0 && [newBody length] <= 256 * 1024) {
            ((void (*)(id, SEL, NSData *)) YTNOriginalSetBody)(self, _cmd, newBody);

            [self setValue:kYTNAndroidUserAgent forHTTPHeaderField:@"User-Agent"];
            [self setValue:@"3" forHTTPHeaderField:@"X-YouTube-Client-Name"];
            [self setValue:kYTNAndroidVersion forHTTPHeaderField:@"X-YouTube-Client-Version"];
            [self setValue:@"2" forHTTPHeaderField:@"X-Goog-Api-Format-Version"];
            [self setValue:visitor forHTTPHeaderField:@"X-Goog-Visitor-Id"];
            YTNFixLog(@"setHTTPBody: visitor present videoId=%@ (ANDROID normalized)", videoId);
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
    return u && [u rangeOfString:@"127.0.0.1:8888"].location != NSNotFound;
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
            wrapped = ^(NSData *data, id response, NSError *error) {
              YTNFixLog(@"dataTask completion: response=%p data_len=%lu error=%@", response,
                        data ? (unsigned long) [data length] : 0, error);
              YTNInspectPlayerResponse(response, data);
              NSData *injected = YTNMaybeInjectLocalHLS(data);
              handler(injected, response, error);
            };
        } else if (YTNIsLocalFakeURLString(url)) {
            long long len = YTNLocalFakeContentLength();
            if (len > 0) {
                wrapped = ^(NSData *data, id response, NSError *error) {
                  (void) data; (void) response; (void) error;
                  YTNFixLog(@"fake local probe session len=%lld", len);
                  handler([NSData data], YTNFakeLocalResponse([NSURL URLWithString:url], len), nil);
                };
            }
        }
    }
    return ((id (*)(id, SEL, id, void (^)(NSData *, id, NSError *)))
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
        YTNLogC("YTNinePlaybackFix v1.0.21 loaded");
        YTNCurrentVisitor();
        YTNInstallHooks();
    }
}