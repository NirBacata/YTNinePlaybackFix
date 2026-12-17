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
        if ([value isKindOfClass:[NSString class]] && [value length] >= 8 && [value length] <= 4096) {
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

static void YTNFixLog(NSString *fmt, ...) {
    va_list args;
    va_start(args, fmt);
    NSString *msg = [[NSString alloc] initWithFormat:fmt arguments:args];
    va_end(args);
    NSDateFormatter *df = [[NSDateFormatter alloc] init];
    [df setDateFormat:@"HH:mm:ss"];
    NSString *ts = [df stringFromDate:[NSDate date]];
    NSString *line = [NSString stringWithFormat:@"%@ %@\n", ts, msg];
    FILE *f = fopen([kYTNFixLogPath UTF8String], "a");
    if (f) {
        fwrite([line UTF8String], 1, [line lengthOfBytesUsingEncoding:NSUTF8StringEncoding], f);
        fclose(f);
    }
    NSLog(@"%@", msg);
}

static void YTNFixLogTruncate(void) {
    FILE *f = fopen([kYTNFixLogPath UTF8String], "w");
    if (f) fclose(f);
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

static void YTNFetchVisitor(void) {
    BOOL success = YTNFetchVisitorNow();
    YTNFinishRefresh(success);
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
        if (![status isKindOfClass:[NSString class]] || ![status isEqualToString:@"OK"]) return data;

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
            if (!u134 || !u140) return data;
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
                YTNFixLog(@"self-fetch: no visitor");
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
            YTNFixLog(@"initWithRequest:delegate:startImmediately: called delegate=%s isPlayer=%d url=%@", className,
                      isPlayer, url);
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

static void YTNReplaceConnectionDidFailWithError(id self, SEL _cmd, id connection, NSError *error) {
    objc_setAssociatedObject(self, kYTNFixLogKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    ((void (*)(id, SEL, id, NSError *)) YTNOriginalConnectionDidFailWithError)(self, _cmd, connection,
                                                                                              error);
}

static void YTNReplaceConnectionDidReceiveData(id self, SEL _cmd, id connection, NSData *data) {
    @try {
        if (YTNIsYTNineProcess() && data && [data length] > 0) {
            NSMutableData *buf = objc_getAssociatedObject(self, kYTNFixLogKey);
            if (!buf) {
                buf = [NSMutableData data];
                objc_setAssociatedObject(self, kYTNFixLogKey, buf, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            }
            [buf appendData:data];
            if ([buf length] > kYTNMaximumPlayerResponse) [buf setLength:kYTNMaximumPlayerResponse];
        }
    } @catch (NSException *e) {
    }
    ((void (*)(id, SEL, id, NSData *)) YTNOriginalYTHTTPTaskConnectionDidReceiveData)(self, _cmd,
                                                                                                     connection, data);
}

static void YTNReplaceConnectionDidFinishLoading(id self, SEL _cmd, id connection) {
    @try {
        if (YTNIsYTNineProcess()) {
            NSMutableData *buf = objc_getAssociatedObject(self, kYTNFixLogKey);
            if (buf && [buf length] > 0) {
                id req = [connection originalRequest];
                if (req) {
                    NSString *url = [[req URL] absoluteString];
                    if ([url rangeOfString:@"/youtubei/v1/player"].location != NSNotFound) {
                        NSString *jsonStr = [[NSString alloc] initWithData:buf encoding:NSUTF8StringEncoding];
                        BOOL hasPlayability = [jsonStr rangeOfString:@"playabilityStatus"].location != NSNotFound;
                        BOOL hasItag18 = [jsonStr rangeOfString:@"\"itag\":18"].location != NSNotFound ||
                                         [jsonStr rangeOfString:@"\"itag\": 18"].location != NSNotFound;
                        if (hasPlayability && !hasItag18) {
                            YTNFixLog(@"player response has playabilityStatus but NO itag 18 -> invalidating visitor");
                            YTNInvalidateVisitor();
                            YTNRequestRefresh(YES, nil);
                        } else if (hasPlayability) {
                            YTNFixLog(@"player response OK with itag 18");
                        }
                    }
                }
                objc_setAssociatedObject(self, kYTNFixLogKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            }
        }
    } @catch (NSException *e) {
    }
    ((void (*)(id, SEL, id)) YTNOriginalYTHTTPTaskConnectionDidFinishLoading)(self, _cmd, connection);
}

static void YTNHookYTHTTPTaskDirect(void) {
    Class cls = objc_getClass("YTHTTPTask");
    if (!cls) {
        YTNFixLog(@"YTHTTPTask class not found");
        return;
    }

    BOOL ok1 = YTNHookMethod(cls, @selector(connection:didReceiveData:), (IMP) YTNReplaceConnectionDidReceiveData,
                             (void *) &YTNOriginalYTHTTPTaskConnectionDidReceiveData);
    BOOL ok2 = YTNHookMethod(cls, @selector(connectionDidFinishLoading:), (IMP) YTNReplaceConnectionDidFinishLoading,
                             (void *) &YTNOriginalYTHTTPTaskConnectionDidFinishLoading);
    BOOL ok3 = YTNHookMethod(cls, @selector(connection:didFailWithError:), (IMP) YTNReplaceConnectionDidFailWithError,
                             (void *) &YTNOriginalConnectionDidFailWithError);

    YTNFixLog(@"YTHTTPTask hook attempt: data=%d finish=%d err=%d", ok1, ok2, ok3);

    if (ok1 || ok2 || ok3) {
        YTNFixLog(@"YTHTTPTask hooked: data=%d finish=%d err=%d", ok1, ok2, ok3);
    } else {
        YTNFixLog(@"YTHTTPTask hook FAILED (expected - delegate hooks handle this)");
    }
}

static NSString *YTNHookedMethodKey(Class cls, SEL sel, BOOL isClassMethod) {
    return [NSString stringWithFormat:@"%c%s|%s", isClassMethod ? '+' : '-', class_getName(cls), sel_getName(sel)];
}

static BOOL YTNSafeHookMethod(Class cls, SEL sel, BOOL isClassMethod, IMP newImp, void *oldImp) {
    if (!cls || !sel || !newImp) return NO;
    NSString *key = YTNHookedMethodKey(cls, sel, isClassMethod);
    @synchronized(YTNLock) {
        if (!YTNHookedMethods) YTNHookedMethods = [[NSMutableSet alloc] init];
        if ([YTNHookedMethods containsObject:key]) return NO;
        Method method = isClassMethod ? class_getClassMethod(cls, sel) : class_getInstanceMethod(cls, sel);
        if (!method) return NO;
        IMP current = method_getImplementation(method);
        if (current == newImp) {
            [YTNHookedMethods addObject:key];
            return NO;
        }
        if (oldImp) *(IMP *) oldImp = current;
        method_setImplementation(method, newImp);
        [YTNHookedMethods addObject:key];
        return YES;
    }
}

static BOOL YTNHookMethod(Class cls, SEL sel, IMP newImp, void *oldImp) {
    return YTNSafeHookMethod(cls, sel, NO, newImp, oldImp);
}

static BOOL YTNHookClassMethod(Class cls, SEL sel, IMP newImp, void *oldImp) {
    return YTNSafeHookMethod(cls, sel, YES, newImp, oldImp);
}

static NSURL *YTNMaybeSwapGoogleVideoURL(NSURL *url, NSString *source) {
    if (!YTNIsYTNineProcess() || !url) return url;
    @try {
        NSString *u = [url absoluteString];
        if (u && ([u rangeOfString:@"googlevideo.com"].location != NSNotFound ||
                  [u rangeOfString:@"videoplayback"].location != NSNotFound)) {
            NSString *u134 = nil;
            NSString *u140 = nil;
            NSString *vid = nil;
            @synchronized(YTNLock) {
                u134 = [[YTNLastVideoURL134 copy] autorelease];
                u140 = [[YTNLastAudioURL140 copy] autorelease];
                vid = [[YTNLastVideoID copy] autorelease];
            }
            YTNFixLog(@"%@ saw googlevideo url (vid=%@ have134=%@ have140=%@)", source, vid, u134 ? @"Y" : @"N",
                      u140 ? @"Y" : @"N");
            if (vid && u134 && u140) {
                NSString *masterPath = [NSString stringWithFormat:@"/tmp/ytn_%@_master.m3u8", vid];
                if (![[NSFileManager defaultManager] fileExistsAtPath:masterPath]) YTNWriteHLSForVideo(vid, u134, u140);
                if ([[NSFileManager defaultManager] fileExistsAtPath:masterPath]) {
                    YTNFixLog(@"%@ swap -> local HLS %@", source, vid);
                    NSString *masterURL = [NSString stringWithFormat:@"http://127.0.0.1:8888/ytn_%@_master.m3u8", vid];
                    return [NSURL URLWithString:masterURL];
                }
            }
        }
    } @catch (NSException *e) {
        YTNFixLog(@"swap exc %@: %@", source, e);
    }
    return url;
}

static IMP YTNOriginalURLWithString = NULL;
static id YTNReplaceURLWithString(id self, SEL _cmd, NSString *str) {
    @try {
        if (YTNIsYTNineProcess() && str && [str isKindOfClass:[NSString class]]) {
            if ([str rangeOfString:@"googlevideo.com/videoplayback"].location != NSNotFound ||
                ([str rangeOfString:@"googlevideo.com"].location != NSNotFound &&
                 [str rangeOfString:@"videoplayback"].location != NSNotFound)) {
                NSString *u134 = nil;
                NSString *u140 = nil;
                NSString *vid = nil;
                @synchronized(YTNLock) {
                    u134 = [[YTNLastVideoURL134 copy] autorelease];
                    u140 = [[YTNLastAudioURL140 copy] autorelease];
                    vid = [[YTNLastVideoID copy] autorelease];
                }
                if (vid && u134 && u140) {
                    static NSString *lastLogged = nil;
                    @synchronized(YTNLock) {
                        if (!YTNLocalHLSEnsureServer()) {
                            if (!lastLogged || ![lastLogged isEqualToString:vid]) {
                                [lastLogged release];
                                lastLogged = [vid copy];
                                YTNFixLog(@"NSURL URLWithString: server not ready for %@", vid);
                            }
                        } else {
                            if (!lastLogged || ![lastLogged isEqualToString:vid]) {
                                [lastLogged release];
                                lastLogged = [vid copy];
                                YTNFixLog(@"NSURL URLWithString swap -> local HLS byte-range %@", vid);
                            }
                            NSString *mediaPath = YTNIsiOS10OrLater()
                                                  ? [NSString stringWithFormat:@"/br/%@/master.m3u8", vid]
                                                  : [NSString stringWithFormat:@"/%@/index.m3u8", vid];
                            NSInteger port = 0;
                            @synchronized(YTNLock) {
                                port = YTNHTTPPort;
                            }
                            if (port > 0) {
                                str = [NSString stringWithFormat:@"http://127.0.0.1:%ld%@", (long) port, mediaPath];
                            }
                        }
                    }
                } else {
                    static NSTimeInterval lastNo = 0;
                    NSTimeInterval now = [[NSDate date] timeIntervalSince1970];
                    if (now - lastNo > 5) {
                        lastNo = now;
                        YTNFixLog(@"NSURL URLWithString saw googlevideo but no HLS ready (vid=%@)", vid);
                    }
                }
            }
        }
    } @catch (NSException *e) {
    }
    return ((id (*)(id, SEL, NSString *)) YTNOriginalURLWithString)(self, _cmd, str);
}

static double YTNParseDurFromURLString(NSString *u) {
    if (!u) return 0;
    @try {
        NSRange r = [u rangeOfString:@"dur="];
        if (r.location == NSNotFound) return 0;
        NSUInteger start = r.location + 4;
        if (start >= [u length]) return 0;
        NSUInteger end = start;
        while (end < [u length]) {
            unichar c = [u characterAtIndex:end];
            if ((c >= '0' && c <= '9') || c == '.')
                end++;
            else
                break;
        }
        if (end == start) return 0;
        NSString *num = [u substringWithRange:NSMakeRange(start, end - start)];
        return [num doubleValue];
    } @catch (NSException *e) {
        return 0;
    }
}

static BOOL YTNURLIsOursOrGoogle(NSURL *url) {
    if (!url) return NO;
    @try {
        NSString *u = [url absoluteString];
        if (!u) return NO;
        if ([u rangeOfString:@"_master.m3u8"].location != NSNotFound) return YES;
        if ([u rangeOfString:@"127.0.0.1:8888"].location != NSNotFound) return YES;
        if ([u rangeOfString:@"googlevideo.com"].location != NSNotFound) return YES;
        if ([u rangeOfString:@"videoplayback"].location != NSNotFound) return YES;
    } @catch (NSException *e) {
    }
    return NO;
}

static long long YTNParseLongParam(NSString *u, NSString *param) {
    if (!u || !param) return 0;
    @try {
        NSRange r = [u rangeOfString:param];
        if (r.location == NSNotFound) return 0;
        NSUInteger start = r.location + [param length];
        if (start >= [u length]) return 0;
        NSUInteger end = start;
        while (end < [u length]) {
            unichar c = [u characterAtIndex:end];
            if (c >= '0' && c <= '9')
                end++;
            else
                break;
        }
        if (end == start) return 0;
        return [[u substringWithRange:NSMakeRange(start, end - start)] longLongValue];
    } @catch (NSException *e) {
        return 0;
    }
}

static NSData *YTNFetchBoundedRange(NSString *srcURL, unsigned long long offset, unsigned long long len, NSInteger *outStatus) {
    @try {
        if (outStatus) *outStatus = 0;
        if (!srcURL || len == 0) return nil;
        unsigned long long end = offset + len - 1;
        NSString *rangeVal = [NSString stringWithFormat:@"bytes=%llu-%llu", offset, end];

        NSURL *srcNSURL = [[NSURL alloc] initWithString:srcURL];
        id req = [NSClassFromString(@"NSMutableURLRequest") requestWithURL:srcNSURL
                                                           cachePolicy:NSURLRequestReloadIgnoringLocalCacheData
                                                       timeoutInterval:20];
        [srcNSURL release];
        [req setValue:rangeVal forHTTPHeaderField:@"Range"];
        id resp = nil;
        NSError *err = nil;
        NSData *data = [NSClassFromString(@"NSURLConnection") sendSynchronousRequest:req returningResponse:&resp error:&err];
        if (err) {
            YTNFixLog(@"fetchRange err off=%llu len=%llu: %@", offset, len, err);
            return nil;
        }
        Class httpCls = NSClassFromString(@"NSHTTPURLResponse");
            if (httpCls && [resp isKindOfClass:httpCls]) {
            NSInteger code = [(id)resp statusCode];
            if (outStatus) *outStatus = code;
            if (code != 206 && code != 200) {
                YTNFixLog(@"fetchRange status %ld off=%llu len=%llu", (long) code, offset, len);
                if (code == 403) YTNRenewVisitorForGoogleVideo403(srcURL);
                return nil;
            }
        }
        return data;
    } @catch (NSException *e) {
        YTNFixLog(@"fetchRange exc %@", e);
        return nil;
    }
}

typedef struct {
    uint32_t timescale;
    uint32_t trexDur, trexSize, trexFlags;
    uint32_t width, height;
    uint32_t channels, sampleRate;
    uint32_t lenSize;
    NSMutableArray *sps;
    NSMutableArray *pps;
} YTNInitInfo;

typedef struct {
    uint64_t offset;
    uint32_t size;
    uint32_t duration;
} YTNSidxRef;
typedef struct {
    uint32_t timescale;
    uint64_t firstOffset;
    NSUInteger count;
    YTNSidxRef *refs;
} YTNSidx;
typedef struct {
    uint64_t dts;
    uint32_t dur;
    uint32_t size;
    uint32_t flags;
    int32_t cto;
    uint64_t pos;
} YTNSample;

@interface YTNHLSSession : NSObject {
  @public
    NSString *videoId;
    NSString *videoSrc;
    NSString *audioSrc;
    YTNInitInfo vInfo;
    YTNInitInfo aInfo;
    YTNSidx vSidx;
    YTNSidx aSidx;
    uint64_t vInitSize;
    uint64_t aInitSize;
    NSInteger targetDuration;
    double durationSec;
    NSMutableDictionary *segCache;
    NSData *lastAudioRefData;
    uint64_t lastAudioRefOffset;
    BOOL lastAudioRefValid;
    NSObject *buildLock;
}
@end

@implementation YTNHLSSession
- (id)init {
    self = [super init];
    if (self) {
        buildLock = [[NSObject alloc] init];
        lastAudioRefValid = NO;
    }
    return self;
}
- (void)dealloc {
    [videoId release];
    [videoSrc release];
    [audioSrc release];
    [vInfo.sps release];
    [vInfo.pps release];
    [aInfo.sps release];
    [aInfo.pps release];
    free(vSidx.refs);
    free(aSidx.refs);
    [segCache release];
    [lastAudioRefData release];
    [buildLock release];
    [super dealloc];
}
@end

static uint32_t YTNReadU32(const uint8_t *p) {
    return ((uint32_t) p[0] << 24) | ((uint32_t) p[1] << 16) | ((uint32_t) p[2] << 8) | (uint32_t) p[3];
}
static uint64_t YTNReadU64(const uint8_t *p) {
    return (((uint64_t) YTNReadU32(p)) << 32) | (uint64_t) YTNReadU32(p + 4);
}
static uint16_t YTNReadU16(const uint8_t *p) {
    return (uint16_t) (((uint16_t) p[0] << 8) | (uint16_t) p[1]);
}

typedef struct {
    uint64_t size;
    char type[5];
    NSUInteger header;
} YTNBoxInfo;
static BOOL YTNNextBox(const uint8_t *base, NSUInteger start, NSUInteger end, NSUInteger *outOff, YTNBoxInfo *out) {
    if (start + 8 > end) return NO;
    uint32_t sz32 = YTNReadU32(base + start);
    memcpy(out->type, base + start + 4, 4);
    out->type[4] = 0;
    out->header = 8;
    uint64_t sz = sz32;
    if (sz32 == 1) {
        if (start + 16 > end) return NO;
        sz = YTNReadU64(base + start + 8);
        out->header = 16;
    } else if (sz32 == 0) {
        sz = end - start;
    }
    if (sz < out->header || sz > end - start) return NO;
    out->size = sz;
    *outOff = start;
    return YES;
}

static uint64_t YTNInitLengthFromHead(NSData *head) {
    if (!head) return 0;
    const uint8_t *base = (const uint8_t *) [head bytes];
    NSUInteger len = [head length];
    NSUInteger off = 0;
    YTNBoxInfo box;
    while (YTNNextBox(base, off, len, &off, &box)) {
        if (strcmp(box.type, "sidx") == 0) return off;
        if (box.size < box.header || off + box.size <= off) break;
        off += (NSUInteger) box.size;
    }
    return 0;
}

static void YTNParseStsdEntry(const uint8_t *base, NSUInteger entryOff, NSUInteger entryEnd, const char *etype,
                              YTNInitInfo *info) {
    if (strcmp(etype, "avc1") == 0) {
        if (entryOff + 36 <= entryEnd) {
            info->width = YTNReadU16(base + entryOff + 32);
            info->height = YTNReadU16(base + entryOff + 34);
        }
        NSUInteger ix = 0;
        BOOL found = NO;
        for (NSUInteger i = entryOff; i + 4 < entryEnd; i++) {
            if (memcmp(base + i, "avcC", 4) == 0) {
                ix = i;
                found = YES;
                break;
            }
        }
        if (!found || ix < 4) return;
        uint32_t csz = YTNReadU32(base + ix - 4);
        NSUInteger coff = ix + 4;
        if (csz < 8 || coff + (csz - 8) > entryEnd) return;
        const uint8_t *c = base + coff;
        NSUInteger clen = csz - 8;
        if (clen < 7) return;
        info->lenSize = (c[4] & 3) + 1;
        if (!info->sps) info->sps = [[NSMutableArray alloc] init];
        if (!info->pps) info->pps = [[NSMutableArray alloc] init];
        NSUInteger q = 6;
        unsigned nsps = c[5] & 31;
        for (unsigned k = 0; k < nsps && q + 2 <= clen; k++) {
            uint16_t ln = YTNReadU16(c + q);
            q += 2;
            if (q + ln > clen) break;
            [info->sps addObject:[NSData dataWithBytes:c + q length:ln]];
            q += ln;
        }
        if (q >= clen) return;
        unsigned npp = c[q];
        q++;
        for (unsigned k = 0; k < npp && q + 2 <= clen; k++) {
            uint16_t ln = YTNReadU16(c + q);
            q += 2;
            if (q + ln > clen) break;
            [info->pps addObject:[NSData dataWithBytes:c + q length:ln]];
            q += ln;
        }
    } else if (strcmp(etype, "mp4a") == 0) {
        if (entryOff + 36 <= entryEnd) {
            info->channels = YTNReadU16(base + entryOff + 24);
            info->sampleRate = YTNReadU32(base + entryOff + 32) >> 16;
        }
    }
}

static void YTNParseInitLevel(const uint8_t *base, NSUInteger start, NSUInteger end, YTNInitInfo *info) {
    NSUInteger off = start;
    YTNBoxInfo box;
    while (YTNNextBox(base, off, end, &off, &box)) {
        NSUInteger body = off + box.header;
        NSUInteger boxEnd = (NSUInteger) (off + box.size);
        if (strcmp(box.type, "moov") == 0 || strcmp(box.type, "mvex") == 0 || strcmp(box.type, "trak") == 0 ||
            strcmp(box.type, "mdia") == 0 || strcmp(box.type, "minf") == 0 || strcmp(box.type, "stbl") == 0) {
            YTNParseInitLevel(base, body, boxEnd, info);
        } else if (strcmp(box.type, "mdhd") == 0 && boxEnd - body >= 4) {
            if (base[body] == 1 && boxEnd - body >= 24)
                info->timescale = YTNReadU32(base + body + 20);
            else if (boxEnd - body >= 16)
                info->timescale = YTNReadU32(base + body + 12);
        } else if (strcmp(box.type, "trex") == 0 && boxEnd - body >= 24) {
            info->trexDur = YTNReadU32(base + body + 12);
            info->trexSize = YTNReadU32(base + body + 16);
            info->trexFlags = YTNReadU32(base + body + 20);
        } else if (strcmp(box.type, "stsd") == 0 && boxEnd - body >= 8) {
            NSUInteger eoff = body + 8;
            YTNBoxInfo ebox;
            while (YTNNextBox(base, eoff, boxEnd, &eoff, &ebox)) {
                YTNParseStsdEntry(base, eoff, (NSUInteger) (eoff + ebox.size), ebox.type, info);
                eoff = (NSUInteger) (eoff + ebox.size);
            }
        }
        off = boxEnd;
    }
}

static BOOL YTNParseSidx(const uint8_t *base, NSUInteger len, YTNSidx *out) {
    memset(out, 0, sizeof(*out));
    NSUInteger off = 0;
    YTNBoxInfo box;
    while (YTNNextBox(base, off, len, &off, &box)) {
        NSUInteger body = off + box.header;
        NSUInteger boxEnd = (NSUInteger) (off + box.size);
        if (strcmp(box.type, "sidx") == 0 && boxEnd - body >= 16) {
            NSUInteger p = body + 4;
            p += 4;
            out->timescale = YTNReadU32(base + p);
            p += 4;
            if (base[body] == 1)
                p += 8;
            else
                p += 4;
            if (p + 8 > boxEnd) return NO;
            out->firstOffset = YTNReadU32(base + p);
            p += 4;
            NSUInteger cnt = YTNReadU16(base + p + 2);
            p += 4;
            if (cnt == 0 || p + cnt * 12 > boxEnd) return NO;
            out->refs = (YTNSidxRef *) malloc(sizeof(YTNSidxRef) * cnt);
            if (!out->refs) return NO;
            out->count = cnt;
            uint64_t anchor = (uint64_t) boxEnd + out->firstOffset;
            uint64_t cum = 0;
            for (NSUInteger i = 0; i < cnt; i++) {
                out->refs[i].size = YTNReadU32(base + p);
                out->refs[i].duration = YTNReadU32(base + p + 4);
                out->refs[i].offset = anchor + cum;
                cum += out->refs[i].size;
                p += 12;
            }
            return YES;
        }
        off = boxEnd;
    }
    return NO;
}

static NSData *YTNFetchFullRange(NSString *src, unsigned long long off, unsigned long long len, NSInteger *outStatus) {
    if (outStatus) *outStatus = 0;
    if (!src || len == 0) return nil;
    NSMutableData *acc = [NSMutableData dataWithCapacity:(NSUInteger) MIN(len, 1048576ULL)];
    unsigned long long done = 0;
    while (done < len) {
        unsigned long long want = len - done;
        if (want > 131072ULL) want = 131072ULL;
        NSInteger st = 0;
        NSData *data = YTNFetchBoundedRange(src, off + done, want, &st);
        if (outStatus && st != 0) *outStatus = st;
        if ((!data || [data length] == 0) && st == 0) {
            [NSThread sleepForTimeInterval:0.2];
            st = 0;
            data = YTNFetchBoundedRange(src, off + done, want, &st);
            if (outStatus && st != 0) *outStatus = st;
        }
        if (!data || [data length] == 0) {
            YTNFixLog(@"localHLS fetchFull failed off=%llu len=%llu done=%llu status=%ld", off, len, done, (long) st);
            return nil;
        }
        if ([data length] > want) data = [data subdataWithRange:NSMakeRange(0, (NSUInteger) want)];
        [acc appendData:data];
        done += [data length];
    }
    return acc;
}

static NSData *YTNFetchRefBytes(YTNHLSSession *sess, BOOL isVideo, YTNSidxRef *ref) {
    NSString *src = nil;
    @synchronized(YTNLock) {
        src = [[(isVideo ? sess->videoSrc : sess->audioSrc) copy] autorelease];
    }
    if (!src) return nil;
    if (!isVideo) {
        @synchronized(YTNLock) {
            if (sess->lastAudioRefValid && sess->lastAudioRefOffset == ref->offset && sess->lastAudioRefData)
                return [[sess->lastAudioRefData retain] autorelease];
        }
    }
    NSInteger st = 0;
    NSData *d = YTNFetchFullRange(src, ref->offset, ref->size, &st);
    if (d) {
        if (!isVideo) {
            @synchronized(YTNLock) {
                [sess->lastAudioRefData release];
                sess->lastAudioRefData = [d copy];
                sess->lastAudioRefOffset = ref->offset;
                sess->lastAudioRefValid = YES;
            }
        }
        return d;
    }
    if (st == 403 || st == 0) {
        for (int attempt = 0; attempt < 4 && !d; attempt++) {
            @try {
                YTNFixLog(@"localHLS ref status=%ld attempt=%d, refreshing urls vid=%@", (long) st, attempt + 1, sess->videoId);
                @synchronized(YTNLock) {
                    if (YTNSelfFetchInFlight && sess->videoId && [YTNSelfFetchInFlight isEqualToString:sess->videoId]) {
                        [YTNSelfFetchInFlight release];
                        YTNSelfFetchInFlight = nil;
                    }
                }
                YTNFetchAdaptiveAndInject(sess->videoId);
                NSDate *deadline = [NSDate dateWithTimeIntervalSinceNow:10];
                BOOL gotNew = NO;
                while ([[NSDate date] compare:deadline] == NSOrderedAscending) {
                    [NSThread sleepForTimeInterval:0.25];
                    NSString *ns = nil;
                    @synchronized(YTNLock) {
                        ns = [[(isVideo ? YTNLastVideoURL134 : YTNLastAudioURL140) copy] autorelease];
                    }
                    if (ns && [ns length] > 0 && ![ns isEqualToString:src]) {
                        src = ns;
                        gotNew = YES;
                        break;
                    }
                }
                if (!gotNew) {
                    NSString *latest = nil;
                    @synchronized(YTNLock) {
                        latest = [[(isVideo ? YTNLastVideoURL134 : YTNLastAudioURL140) copy] autorelease];
                    }
                    if (latest && [latest length] > 0) src = latest;
                }
                @synchronized(YTNLock) {
                    if (isVideo) {
                        [sess->videoSrc release];
                        sess->videoSrc = [src copy];
                    } else {
                        [sess->audioSrc release];
                        sess->audioSrc = [src copy];
                    }
                }
                st = 0;
                d = YTNFetchFullRange(src, ref->offset, ref->size, &st);
                if (d) break;
                if (st != 403 && st != 0) break;
            } @catch (NSException *e) {
                YTNFixLog(@"localHLS refresh exc: %@", e);
            }
        }
    }
    if (d && !isVideo) {
        @synchronized(YTNLock) {
            [sess->lastAudioRefData release];
            sess->lastAudioRefData = [d copy];
            sess->lastAudioRefOffset = ref->offset;
            sess->lastAudioRefValid = YES;
        }
    }
    return d;
}

static BOOL YTNParseMoofSamples(NSData *refData, YTNInitInfo *info, YTNSample **outSamples, NSUInteger *outCount) {
    *outSamples = NULL;
    *outCount = 0;
    if (!refData || [refData length] < 16) return NO;
    const uint8_t *base = (const uint8_t *) [refData bytes];
    NSUInteger len = [refData length];
    uint64_t tfdt = 0;
    BOOL haveTfdt = NO;
    uint32_t dfltDur = info->trexDur, dfltSize = info->trexSize, dfltFlags = info->trexFlags;
    YTNSample *samples = NULL;
    NSUInteger count = 0;
    int64_t dataOffset = -1;
    NSUInteger off = 0;
    YTNBoxInfo box;
    BOOL ok = NO;
    while (YTNNextBox(base, off, len, &off, &box)) {
        NSUInteger body = off + box.header;
        NSUInteger boxEnd = (NSUInteger) (off + box.size);
        if (strcmp(box.type, "mdat") == 0) {

        } else if (strcmp(box.type, "moof") == 0) {
            NSUInteger toff = body;
            YTNBoxInfo tbox;
            while (YTNNextBox(base, toff, boxEnd, &toff, &tbox)) {
                if (strcmp(tbox.type, "traf") == 0) {
                    NSUInteger eoff = toff + tbox.header;
                    NSUInteger trafEnd = (NSUInteger) (toff + tbox.size);
                    YTNBoxInfo ebox;
                    while (YTNNextBox(base, eoff, trafEnd, &eoff, &ebox)) {
                        NSUInteger eb = eoff + ebox.header;
                        NSUInteger eEnd = (NSUInteger) (eoff + ebox.size);
                        if (strcmp(ebox.type, "tfhd") == 0 && eEnd - eb >= 8) {
                            uint32_t fl = YTNReadU32(base + eb) & 0xFFFFFF;
                            NSUInteger q = eb + 8;
                            if (fl & 0x000001) q += 8;
                            if (fl & 0x000002) q += 4;
                            if ((fl & 0x000008) && q + 4 <= eEnd) {
                                dfltDur = YTNReadU32(base + q);
                                q += 4;
                            }
                            if ((fl & 0x000010) && q + 4 <= eEnd) {
                                dfltSize = YTNReadU32(base + q);
                                q += 4;
                            }
                            if ((fl & 0x000020) && q + 4 <= eEnd) {
                                dfltFlags = YTNReadU32(base + q);
                                q += 4;
                            }
                        } else if (strcmp(ebox.type, "tfdt") == 0 && eEnd - eb >= 8) {
                            if (base[eb] == 1 && eEnd - eb >= 12)
                                tfdt = YTNReadU64(base + eb + 4);
                            else
                                tfdt = YTNReadU32(base + eb + 4);
                            haveTfdt = YES;
                        } else if (strcmp(ebox.type, "trun") == 0 && eEnd - eb >= 8) {
                            uint8_t ver = base[eb];
                            uint32_t fl = YTNReadU32(base + eb) & 0xFFFFFF;
                            uint32_t cnt = YTNReadU32(base + eb + 4);
                            NSUInteger q = eb + 8;
                            if (fl & 0x000001) {
                                if (q + 4 > eEnd) break;
                                dataOffset = (int32_t) YTNReadU32(base + q);
                                q += 4;
                            }
                            if (fl & 0x000004) q += 4;
                            if (cnt > 8192) break;
                            samples = (YTNSample *) malloc(sizeof(YTNSample) * (cnt ? cnt : 1));
                            if (!samples) break;
                            count = cnt;
                            uint64_t tacc = tfdt;
                            for (uint32_t i = 0; i < cnt; i++) {
                                uint32_t dur = dfltDur, sz = dfltSize, sfl = dfltFlags;
                                int32_t cto = 0;
                                if (fl & 0x000100) {
                                    if (q + 4 > eEnd) {
                                        count = i;
                                        break;
                                    }
                                    dur = YTNReadU32(base + q);
                                    q += 4;
                                }
                                if (fl & 0x000200) {
                                    if (q + 4 > eEnd) {
                                        count = i;
                                        break;
                                    }
                                    sz = YTNReadU32(base + q);
                                    q += 4;
                                }
                                if (fl & 0x000400) {
                                    if (q + 4 > eEnd) {
                                        count = i;
                                        break;
                                    }
                                    sfl = YTNReadU32(base + q);
                                    q += 4;
                                }
                                if (fl & 0x000800) {
                                    if (q + 4 > eEnd) {
                                        count = i;
                                        break;
                                    }
                                    cto = (ver == 1) ? (int32_t) YTNReadU32(base + q) : (int32_t) YTNReadU32(base + q);
                                    q += 4;
                                }
                                samples[i].dts = tacc;
                                samples[i].dur = dur;
                                samples[i].size = sz;
                                samples[i].flags = sfl;
                                samples[i].cto = cto;
                                samples[i].pos = 0;
                                tacc += dur;
                            }
                        }
                        eoff = eEnd;
                    }
                }
                toff = (NSUInteger) (toff + tbox.size);
            }
        }
        off = boxEnd;
    }
    if (!haveTfdt || !samples || count == 0) {
        free(samples);
        return NO;
    }

    uint64_t mdatPayload = 0;
    BOOL foundMdat = NO;
    {
        NSUInteger o2 = 0;
        YTNBoxInfo b2;
        while (YTNNextBox(base, o2, len, &o2, &b2)) {
            if (strcmp(b2.type, "mdat") == 0) {
                mdatPayload = o2 + b2.header;
                foundMdat = YES;
                break;
            }
            o2 = (NSUInteger) (o2 + b2.size);
        }
    }
    if (!foundMdat && dataOffset > 0) {
        mdatPayload = (uint64_t) dataOffset;
        foundMdat = YES;
    }
    if (!foundMdat) {
        free(samples);
        return NO;
    }
    uint64_t pos = mdatPayload;
    for (NSUInteger i = 0; i < count; i++) {
        samples[i].pos = pos;
        pos += samples[i].size;
    }
    if (pos > len) {
        free(samples);
        return NO;
    }
    ok = YES;
    *outSamples = samples;
    *outCount = count;
    return ok;
}

static uint32_t YTNCrcTableArr[256];
static BOOL YTNCrcReady = NO;
static void YTNInitCrc(void) {
    @synchronized(YTNLock) {
        if (YTNCrcReady) return;
        for (int n = 0; n < 256; n++) {
            uint32_t c = (uint32_t) n << 24;
            for (int k = 0; k < 8; k++)
                c = (c & 0x80000000) ? ((c << 1) ^ 0x04C11DB7) : (c << 1);
            YTNCrcTableArr[n] = c;
        }
        YTNCrcReady = YES;
    }
}
static uint32_t YTNCrcMPEG(const uint8_t *data, NSUInteger len) {
    YTNInitCrc();
    uint32_t crc = 0xFFFFFFFF;
    for (NSUInteger i = 0; i < len; i++)
        crc = ((crc << 8) & 0xFFFFFFFF) ^ YTNCrcTableArr[((crc >> 24) ^ data[i]) & 0xFF];
    return crc;
}

static void YTNAppendU32(NSMutableData *d, uint32_t v) {
    uint8_t b[4] = {(uint8_t) (v >> 24), (uint8_t) (v >> 16), (uint8_t) (v >> 8), (uint8_t) v};
    [d appendBytes:b length:4];
}

static NSData *YTNPATPacket(int cc) {
    NSMutableData *sec = [NSMutableData data];
    uint8_t head[12] = {0x00, 0xB0, 0x0D, 0x00, 0x01, 0xC1, 0x00, 0x00, 0x00, 0x01, 0xF0, 0x00};
    [sec appendBytes:head length:12];
    YTNAppendU32(sec, YTNCrcMPEG((const uint8_t *) [sec bytes], [sec length]));
    NSMutableData *pkt = [NSMutableData dataWithCapacity:188];
    uint8_t hdr[4] = {0x47, 0x40, 0x00, (uint8_t) (0x10 | (cc & 0xF))};
    [pkt appendBytes:hdr length:4];
    uint8_t ptr = 0x00;
    [pkt appendBytes:&ptr length:1];
    [pkt appendData:sec];
    while ([pkt length] < 188) {
        uint8_t ff = 0xFF;
        [pkt appendBytes:&ff length:1];
    }
    return pkt;
}

static NSData *YTNPMTpacket(int cc);
static NSData *YTNPMTpacket(int cc) {
    NSMutableData *sec = [NSMutableData data];
    uint8_t head[22] = {0x02, 0xB0, 0x17, 0x00, 0x01, 0xC1, 0x00, 0x00, 0xE1, 0x00, 0xF0,
                        0x00, 0x1B, 0xE1, 0x00, 0xF0, 0x00, 0x0F, 0xE1, 0x01, 0xF0, 0x00};
    [sec appendBytes:head length:22];
    YTNAppendU32(sec, YTNCrcMPEG((const uint8_t *) [sec bytes], [sec length]));
    NSMutableData *pkt = [NSMutableData dataWithCapacity:188];
    uint8_t hdr[4] = {0x47, 0x50, 0x00, (uint8_t) (0x10 | (cc & 0xF))};
    [pkt appendBytes:hdr length:4];
    uint8_t ptr = 0x00;
    [pkt appendBytes:&ptr length:1];
    [pkt appendData:sec];
    while ([pkt length] < 188) {
        uint8_t ff = 0xFF;
        [pkt appendBytes:&ff length:1];
    }
    return pkt;
}

static void YTNAppendTSPackets(NSMutableData *out, uint16_t pid, const uint8_t *payload, NSUInteger len, BOOL pusi,
                               BOOL discontinuity, int64_t pcr90, int *ccPtr) {
    NSUInteger off = 0;
    BOOL first = YES;
    while (off < len) {
        NSUInteger remaining = len - off;
        uint8_t pkt[188];
        NSUInteger pktLen = 0;
        BOOL wantPCR = (first && pcr90 >= 0);
        BOOL wantDisc = (first && discontinuity);
        uint32_t fixed = 0;
        uint8_t flags = 0;
        if (wantPCR) {
            fixed = 7;
            flags |= 0x10;
        }
        if (wantDisc) {
            flags |= 0x80;
            fixed = MAX(fixed, 1u);
        }
        memset(pkt, 0xFF, sizeof(pkt));
        pkt[0] = 0x47;
        pkt[1] = (uint8_t) (((pusi && first) ? 0x40 : 0) | ((pid >> 8) & 0x1F));
        pkt[2] = (uint8_t) (pid & 0xFF);
        NSUInteger take = 0;
        if (fixed > 0) {
            NSUInteger cap = 188 - 4 - 1 - fixed;
            take = MIN(remaining, cap);
            NSUInteger stuff = cap - take;
            pkt[3] = (uint8_t) (0x30 | (*ccPtr & 0xF));
            pkt[4] = (uint8_t) (fixed + stuff);
            pkt[5] = flags;
            NSUInteger q = 6;
            if (wantPCR) {
                uint64_t b = (uint64_t) pcr90 / 50;
                uint64_t ext = (uint64_t) pcr90 % 50;
                pkt[q++] = (uint8_t) (b >> 25);
                pkt[q++] = (uint8_t) (b >> 17);
                pkt[q++] = (uint8_t) (b >> 9);
                pkt[q++] = (uint8_t) (b >> 1);
                pkt[q++] = (uint8_t) (((b & 1) << 7) | 0x7E | ((ext >> 8) & 1));
                pkt[q++] = (uint8_t) (ext & 0xFF);
            }
            while (stuff > 0) {
                pkt[q++] = 0xFF;
                stuff--;
            }
            memcpy(pkt + q, payload + off, take);
            pktLen = q + take;
        } else if (remaining >= 184) {
            take = 184;
            pkt[3] = (uint8_t) (0x10 | (*ccPtr & 0xF));
            memcpy(pkt + 4, payload + off, take);
            pktLen = 188;
        } else {
            take = remaining;
            NSUInteger afTotal = 184 - take;
            pkt[3] = (uint8_t) (0x30 | (*ccPtr & 0xF));
            NSUInteger q = 4;
            if (afTotal == 1) {
                pkt[q++] = 0;
            } else {
                pkt[q++] = (uint8_t) (afTotal - 1);
                pkt[q++] = 0x00;
                while (q < 4 + afTotal)
                    pkt[q++] = 0xFF;
            }
            memcpy(pkt + q, payload + off, take);
            pktLen = q + take;
        }
        if (pktLen != 188) {
            YTNFixLog(@"localHLS TS packet len %lu pid=%x", (unsigned long) pktLen, pid);
            return;
        }
        [out appendBytes:pkt length:188];
        off += take;
        (*ccPtr) = ((*ccPtr) + 1) & 0xF;
        first = FALSE;
    }
}

static void YTNEncodeTimestamp(uint8_t prefix, uint64_t v33, uint8_t out[5]) {
    v33 &= 0x1FFFFFFFFULL;
    out[0] = (uint8_t) ((prefix << 4) | (((v33 >> 30) & 7) << 1) | 1);
    out[1] = (uint8_t) ((v33 >> 22) & 0xFF);
    out[2] = (uint8_t) (((v33 >> 15) & 0x7F) << 1 | 1);
    out[3] = (uint8_t) ((v33 >> 7) & 0xFF);
    out[4] = (uint8_t) (((v33 & 0x7F) << 1) | 1);
}

static NSData *YTNPESWrap(uint8_t streamId, NSData *payload, uint64_t pts90, int64_t dts90, BOOL isVideo) {
    NSMutableData *pes = [NSMutableData dataWithCapacity:[payload length] + 32];
    uint8_t hdrData[10];
    NSUInteger hdrLen = 0;
    uint8_t flagsByte;
    if (isVideo && dts90 >= 0) {
        YTNEncodeTimestamp(0x3, pts90, hdrData);
        YTNEncodeTimestamp(0x1, (uint64_t) dts90, hdrData + 5);
        hdrLen = 10;
        flagsByte = 0xC0;
    } else {
        YTNEncodeTimestamp(0x2, pts90, hdrData);
        hdrLen = 5;
        flagsByte = 0x80;
    }
    uint16_t pesLen = isVideo ? 0 : (uint16_t) (3 + hdrLen + [payload length]);
    uint8_t head[9] = {
        0, 0, 1, streamId, (uint8_t) (pesLen >> 8), (uint8_t) (pesLen & 0xFF), 0x80, flagsByte, (uint8_t) hdrLen};
    [pes appendBytes:head length:9];
    [pes appendBytes:hdrData length:hdrLen];
    [pes appendData:payload];
    return pes;
}

static void YTNAdtsHeader(uint8_t out[7], NSUInteger payloadLen, uint32_t rate, uint32_t channels) {
    uint32_t sf = 4;
    switch (rate) {
    case 96000:
        sf = 0;
        break;
    case 88200:
        sf = 1;
        break;
    case 64000:
        sf = 2;
        break;
    case 48000:
        sf = 3;
        break;
    case 44100:
        sf = 4;
        break;
    case 32000:
        sf = 5;
        break;
    case 24000:
        sf = 6;
        break;
    case 22050:
        sf = 7;
        break;
    case 16000:
        sf = 8;
        break;
    case 12000:
        sf = 9;
        break;
    case 11025:
        sf = 10;
        break;
    case 8000:
        sf = 11;
        break;
    default:
        sf = 4;
        break;
    }
    if (channels == 0) channels = 2;
    uint32_t fl = (uint32_t) (7 + payloadLen);
    uint32_t profile = 1;
    out[0] = 0xFF;
    out[1] = 0xF1;
    out[2] = (uint8_t) ((profile << 6) | (sf << 2) | (channels >> 2));
    out[3] = (uint8_t) (((channels & 3) << 6) | (fl >> 11));
    out[4] = (uint8_t) ((fl >> 3) & 0xFF);
    out[5] = (uint8_t) (((fl & 7) << 5) | 0x1F);
    out[6] = 0xFC;
}

static BOOL YTNSampleHasIDR(const uint8_t *s, NSUInteger len, uint32_t lenSize) {
    NSUInteger q = 0;
    while (q + lenSize < len) {
        uint32_t nal = 0;
        for (uint32_t i = 0; i < lenSize; i++)
            nal = (nal << 8) | s[q + i];
        q += lenSize;
        if (nal == 0 || q + nal > len) break;
        if ((s[q] & 0x1F) == 5) return YES;
        q += nal;
    }
    return NO;
}

static NSData *YTNAnnexBConvert(const uint8_t *s, NSUInteger len, YTNInitInfo *vi, BOOL isKey) {
    NSMutableData *out = [NSMutableData dataWithCapacity:len + 128];
    uint8_t sc[4] = {0, 0, 0, 1};
    static const uint8_t kAUD[6] = {0, 0, 0, 1, 0x09, 0xF0};
    [out appendBytes:kAUD length:6];
    if (isKey) {
        for (NSData *n in vi->sps) {
            [out appendBytes:sc length:4];
            [out appendData:n];
        }
        for (NSData *n in vi->pps) {
            [out appendBytes:sc length:4];
            [out appendData:n];
        }
    }
    uint32_t ls = vi->lenSize ? vi->lenSize : 4;
    NSUInteger q = 0;
    while (q + ls <= len) {
        uint32_t nal = 0;
        for (uint32_t i = 0; i < ls; i++)
            nal = (nal << 8) | s[q + i];
        q += ls;
        if (nal == 0 || q + nal > len) break;
        [out appendBytes:sc length:4];
        [out appendBytes:s + q length:nal];
        q += nal;
    }
    return out;
}

static NSData *YTNBuildTSSegmentInternal(YTNHLSSession *sess, NSInteger segIdx) {
    @try {
        if (segIdx < 0 || sess->vSidx.count == 0 || sess->vSidx.timescale == 0) return nil;
        if ((NSUInteger) segIdx >= sess->vSidx.count) return nil;
        @synchronized(sess->segCache) {
            NSData *c = [sess->segCache objectForKey:[NSNumber numberWithInteger:segIdx]];
            if (c) return c;
        }
        uint64_t winStartU = 0, winEndU = 0;
        for (NSUInteger i = 0; i <= (NSUInteger) segIdx && i < sess->vSidx.count; i++) {
            if (i == (NSUInteger) segIdx) winStartU = winEndU;
            winEndU += sess->vSidx.refs[i].duration;
        }
        double winStart = (double) winStartU / (double) sess->vSidx.timescale;
        double winEnd = (double) winEndU / (double) sess->vSidx.timescale;
        NSMutableArray *units = [NSMutableArray array];

        {
            uint64_t cum = 0;
            for (NSUInteger i = 0; i < sess->vSidx.count; i++) {
                YTNSidxRef *ref = &sess->vSidx.refs[i];
                uint64_t rStart = cum, rEnd = cum + ref->duration;
                cum = rEnd;
                if (rEnd <= winStartU || rStart >= winEndU) continue;
                NSData *refData = YTNFetchRefBytes(sess, YES, ref);
                if (!refData) {
                    YTNFixLog(@"localHLS video ref fetch failed seg=%ld ref=%lu", (long) segIdx, (unsigned long) i);
                    return nil;
                }
                YTNSample *samps = NULL;
                NSUInteger ns = 0;
                if (!YTNParseMoofSamples(refData, &sess->vInfo, &samps, &ns)) {
                    YTNFixLog(@"localHLS video moof parse failed seg=%ld", (long) segIdx);
                    return nil;
                }
                const uint8_t *rb = (const uint8_t *) [refData bytes];
                for (NSUInteger k = 0; k < ns; k++) {
                    YTNSample *s = &samps[k];
                    double dtsSec = sess->vInfo.timescale ? (double) s->dts / (double) sess->vInfo.timescale : 0;
                    if (dtsSec < winStart - 0.001 || dtsSec >= winEnd) continue;
                    if (s->pos + s->size > [refData length]) continue;
                    const uint8_t *raw = rb + s->pos;
                    BOOL isKey = YTNSampleHasIDR(raw, s->size, sess->vInfo.lenSize ? sess->vInfo.lenSize : 4) ||
                                 ((s->flags & 0x10000) == 0);
                    NSData *payload = YTNAnnexBConvert(raw, s->size, &sess->vInfo, isKey);
                    int64_t ptsU = (int64_t) s->dts + (int64_t) s->cto;
                    uint64_t pts90 = sess->vInfo.timescale
                                         ? (uint64_t) llround((double) ptsU * 90000.0 / (double) sess->vInfo.timescale)
                                         : 0;
                    uint64_t dts90 =
                        sess->vInfo.timescale
                            ? (uint64_t) llround((double) s->dts * 90000.0 / (double) sess->vInfo.timescale)
                            : 0;
                    NSData *pes = YTNPESWrap(0xE0, payload, pts90, (int64_t) dts90, YES);
                    [units addObject:[NSDictionary
                                         dictionaryWithObjectsAndKeys:[NSNumber numberWithDouble:dtsSec], @"t",
                                                                      [NSNumber numberWithInt:0], @"o", pes, @"pes",
                                                                      [NSNumber numberWithInt:0x100], @"pid",
                                                                      [NSNumber numberWithLongLong:(long long) dts90],
                                                                      @"pcr", nil]];
                }
                free(samps);
            }
        }

        {
            uint64_t cum = 0;
            for (NSUInteger i = 0; i < sess->aSidx.count; i++) {
                YTNSidxRef *ref = &sess->aSidx.refs[i];
                double rStart = sess->aSidx.timescale ? (double) cum / (double) sess->aSidx.timescale : 0;
                cum += ref->duration;
                double rEnd = sess->aSidx.timescale ? (double) cum / (double) sess->aSidx.timescale : 0;
                if (rEnd <= winStart || rStart >= winEnd) continue;
                NSData *refData = YTNFetchRefBytes(sess, NO, ref);
                if (!refData) {
                    YTNFixLog(@"localHLS audio ref fetch failed seg=%ld ref=%lu", (long) segIdx, (unsigned long) i);
                    return nil;
                }
                YTNSample *samps = NULL;
                NSUInteger ns = 0;
                if (!YTNParseMoofSamples(refData, &sess->aInfo, &samps, &ns)) {
                    YTNFixLog(@"localHLS audio moof parse failed seg=%ld", (long) segIdx);
                    return nil;
                }
                const uint8_t *rb = (const uint8_t *) [refData bytes];
                for (NSUInteger k = 0; k < ns; k++) {
                    YTNSample *s = &samps[k];
                    double tSec = sess->aInfo.timescale ? (double) s->dts / (double) sess->aInfo.timescale : 0;
                    if (tSec < winStart - 0.001 || tSec >= winEnd) continue;
                    if (s->pos + s->size > [refData length]) continue;
                    uint8_t adts[7];
                    YTNAdtsHeader(adts, s->size, sess->aInfo.sampleRate, sess->aInfo.channels);
                    NSMutableData *payload = [NSMutableData dataWithCapacity:s->size + 7];
                    [payload appendBytes:adts length:7];
                    [payload appendBytes:rb + s->pos length:s->size];
                    uint64_t pts90 =
                        sess->aInfo.timescale
                            ? (uint64_t) llround((double) s->dts * 90000.0 / (double) sess->aInfo.timescale)
                            : 0;
                    NSData *pes = YTNPESWrap(0xC0, payload, pts90, -1, NO);
                    [units addObject:[NSDictionary
                                         dictionaryWithObjectsAndKeys:[NSNumber numberWithDouble:tSec], @"t",
                                                                      [NSNumber numberWithInt:1], @"o", pes, @"pes",
                                                                      [NSNumber numberWithInt:0x101], @"pid",
                                                                      [NSNumber numberWithLongLong:-1], @"pcr", nil]];
                }
                free(samps);
            }
        }
        NSArray *sorted = [units sortedArrayUsingComparator:^NSComparisonResult(id a, id b) {
          double ta = [[a objectForKey:@"t"] doubleValue], tb = [[b objectForKey:@"t"] doubleValue];
          if (ta < tb - 0.000001) return NSOrderedAscending;
          if (ta > tb + 0.000001) return NSOrderedDescending;
          int oa = [[a objectForKey:@"o"] intValue], ob = [[b objectForKey:@"o"] intValue];
          return (oa < ob) ? NSOrderedAscending : (oa > ob ? NSOrderedDescending : NSOrderedSame);
        }];
        NSMutableData *ts = [NSMutableData dataWithCapacity:786432];
        int ccPAT = 0, ccPMT = 0, ccV = 0, ccA = 0;
        NSUInteger sincePAT = 1000;
        BOOL discV = YES, discA = YES;
        for (NSDictionary *u in sorted) {
            if (sincePAT >= 40) {
                [ts appendData:YTNPATPacket(ccPAT)];
                ccPAT = (ccPAT + 1) & 0xF;
                [ts appendData:YTNPMTpacket(ccPMT)];
                ccPMT = (ccPMT + 1) & 0xF;
                sincePAT = 0;
            }
            NSData *pes = [u objectForKey:@"pes"];
            int pid = [[u objectForKey:@"pid"] intValue];
            long long pcr = [[u objectForKey:@"pcr"] longLongValue];
            NSUInteger before = [ts length];
            if (pid == 0x100)
                YTNAppendTSPackets(ts, (uint16_t) pid, (const uint8_t *) [pes bytes], [pes length], YES, discV, pcr,
                                   &ccV);
            else
                YTNAppendTSPackets(ts, (uint16_t) pid, (const uint8_t *) [pes bytes], [pes length], YES, discA, pcr,
                                   &ccA);
            if (pid == 0x100)
                discV = NO;
            else
                discA = NO;
            sincePAT += ([ts length] - before) / 188;
        }
        YTNFixLog(@"localHLS seg %ld built %.3f-%.3f bytes=%lu units=%lu", (long) segIdx, winStart, winEnd,
                  (unsigned long) [ts length], (unsigned long) [sorted count]);
        @synchronized(sess->segCache) {
            if ([sess->segCache count] > 3) [sess->segCache removeAllObjects];
            [sess->segCache setObject:ts forKey:[NSNumber numberWithInteger:segIdx]];
        }
        return ts;
    } @catch (NSException *e) {
        YTNFixLog(@"localHLS seg exc: %@", e);
        return nil;
    }
}

static NSLock *YTNSegmentBuildLock = nil;
static NSData *YTNBuildTSSegment(YTNHLSSession *sess, NSInteger segIdx) {
    NSLock *lk = nil;
    @synchronized(YTNLock) {
        if (!YTNSegmentBuildLock) YTNSegmentBuildLock = [[NSLock alloc] init];
        lk = YTNSegmentBuildLock;
    }
    [lk lock];
    NSData *r = nil;
    @try {
        r = YTNBuildTSSegmentInternal(sess, segIdx);
    } @catch (NSException *e) {
        YTNFixLog(@"localHLS seg lock exc: %@", e);
    }
    [lk unlock];
    return r;
}

static NSString *YTNPlaylistForSession(YTNHLSSession *sess) {
    NSMutableString *pl = [NSMutableString string];
    [pl appendString:@"#EXTM3U\n#EXT-X-VERSION:7\n"];
    [pl appendFormat:@"#EXT-X-TARGETDURATION:%ld\n", (long) sess->targetDuration];
    [pl appendString:@"#EXT-X-MEDIA-SEQUENCE:0\n#EXT-X-PLAYLIST-TYPE:VOD\n"];
    for (NSUInteger i = 0; i < sess->vSidx.count; i++) {
        double d = sess->vSidx.timescale ? (double) sess->vSidx.refs[i].duration / (double) sess->vSidx.timescale : 0;
        [pl appendFormat:@"#EXTINF:%.3f,\nseg_%lu.ts\n", d, (unsigned long) i];
    }
    [pl appendString:@"#EXT-X-ENDLIST\n"];
    return pl;
}

static NSString *YTNByteRangeMasterPlaylist(YTNHLSSession *sess) {
    (void) sess;
    return [NSString stringWithString:@"#EXTM3U\n#EXT-X-VERSION:7\n"
                                       @"#EXT-X-MEDIA:TYPE=AUDIO,GROUP-ID=\"a\",NAME=\"Original\",DEFAULT=YES,"
                                       @"AUTOSELECT=YES,URI=\"audio.m3u8\"\n"
                                       @"#EXT-X-STREAM-INF:BANDWIDTH=800000,CODECS=\"avc1.4d401e,mp4a.40.2\","
                                       @"AUDIO=\"a\"\nvideo.m3u8\n"];
}

static NSString *YTNByteRangeMediaPlaylist(YTNHLSSession *sess, BOOL isVideo) {
    YTNSidx *sidx = isVideo ? &sess->vSidx : &sess->aSidx;
    uint64_t initSize = isVideo ? sess->vInitSize : sess->aInitSize;
    NSString *initName = isVideo ? @"video_init.mp4" : @"audio_init.mp4";
    NSString *mediaName = isVideo ? @"video.mp4" : @"audio.mp4";
    NSInteger target = 1;
    for (NSUInteger i = 0; i < sidx->count; i++) {
        NSInteger d = sidx->timescale ? (NSInteger) ceil((double) sidx->refs[i].duration / (double) sidx->timescale) : 1;
        if (d > target) target = d;
    }
    NSMutableString *pl = [NSMutableString string];
    [pl appendString:@"#EXTM3U\n#EXT-X-VERSION:7\n"];
    [pl appendFormat:@"#EXT-X-TARGETDURATION:%ld\n#EXT-X-MEDIA-SEQUENCE:0\n#EXT-X-PLAYLIST-TYPE:VOD\n",
                     (long) target];
    [pl appendFormat:@"#EXT-X-MAP:URI=\"%@\",BYTERANGE=\"%llu@0\"\n", initName, initSize];
    for (NSUInteger i = 0; i < sidx->count; i++) {
        double duration = sidx->timescale ? (double) sidx->refs[i].duration / (double) sidx->timescale : 0;
        [pl appendFormat:@"#EXTINF:%.3f,\n#EXT-X-BYTERANGE:%u@%llu\n%@\n", duration, sidx->refs[i].size,
                         sidx->refs[i].offset, mediaName];
    }
    [pl appendString:@"#EXT-X-ENDLIST\n"];
    return pl;
}

static YTNHLSSession *YTNBuildHLSSession(NSString *vid, NSString *vSrc, NSString *aSrc) {
    @try {
        NSInteger _st = 0;
        NSData *vHead = YTNFetchFullRange(vSrc, 0, 262144, &_st);
        NSData *aHead = YTNFetchFullRange(aSrc, 0, 262144, &_st);
        if (!vHead || !aHead) {
            YTNFixLog(@"localHLS head fetch failed vid=%@", vid);
            return nil;
        }
        YTNHLSSession *sess = [[YTNHLSSession alloc] init];
        sess->videoId = [vid copy];
        sess->videoSrc = [vSrc copy];
        sess->audioSrc = [aSrc copy];
        sess->segCache = [[NSMutableDictionary alloc] init];
        memset(&sess->vInfo, 0, sizeof(sess->vInfo));
        memset(&sess->aInfo, 0, sizeof(sess->aInfo));
        YTNParseInitLevel((const uint8_t *) [vHead bytes], 0, [vHead length], &sess->vInfo);
        YTNParseInitLevel((const uint8_t *) [aHead bytes], 0, [aHead length], &sess->aInfo);
        BOOL vok = YTNParseSidx((const uint8_t *) [vHead bytes], [vHead length], &sess->vSidx);
        BOOL aok = YTNParseSidx((const uint8_t *) [aHead bytes], [aHead length], &sess->aSidx);
        if (!vok || !aok || sess->vInfo.timescale == 0 || sess->aInfo.timescale == 0 || [sess->vInfo.sps count] == 0 ||
            sess->aInfo.sampleRate == 0) {
            YTNFixLog(@"localHLS parse failed vid=%@ vok=%d aok=%d vts=%u ats=%u sps=%lu rate=%u", vid, vok, aok,
                      sess->vInfo.timescale, sess->aInfo.timescale, (unsigned long) [sess->vInfo.sps count],
                      sess->aInfo.sampleRate);
            [sess release];
            return nil;
        }
        sess->vInitSize = YTNInitLengthFromHead(vHead);
        sess->aInitSize = YTNInitLengthFromHead(aHead);
        if (sess->vInitSize == 0 || sess->vInitSize > sess->vSidx.refs[0].offset)
            sess->vInitSize = sess->vSidx.refs[0].offset;
        if (sess->aInitSize == 0 || sess->aInitSize > sess->aSidx.refs[0].offset)
            sess->aInitSize = sess->aSidx.refs[0].offset;
        double maxd = 0, tot = 0;
        for (NSUInteger i = 0; i < sess->vSidx.count; i++) {
            double d = (double) sess->vSidx.refs[i].duration / (double) sess->vSidx.timescale;
            if (d > maxd) maxd = d;
            tot += d;
        }
        sess->targetDuration = (NSInteger) ceil(maxd);
        if (sess->targetDuration < 1) sess->targetDuration = 1;
        sess->durationSec = tot;
        YTNFixLog(@"localHLS session vid=%@ vrefs=%lu arefs=%lu vts=%u lenSize=%u sps=%lu pps=%lu ach=%u arate=%u "
                  @"target=%ld dur=%.3f",
                  vid, (unsigned long) sess->vSidx.count, (unsigned long) sess->aSidx.count, sess->vInfo.timescale,
                  sess->vInfo.lenSize, (unsigned long) [sess->vInfo.sps count], (unsigned long) [sess->vInfo.pps count],
                  sess->aInfo.channels, sess->aInfo.sampleRate, (long) sess->targetDuration, tot);
        return sess;
    } @catch (NSException *e) {
        YTNFixLog(@"localHLS build exc: %@", e);
        return nil;
    }
}

static int YTNHTTPFd = -1;
static NSMutableDictionary *YTNHLSSessions = nil;

static BOOL YTNSendAll(int fd, const void *buf, NSUInteger len) {
    const uint8_t *p = (const uint8_t *) buf;
    NSUInteger sent = 0;
    while (sent < len) {
        ssize_t n = send(fd, p + sent, len - sent, 0);
        if (n <= 0) return NO;
        sent += (NSUInteger) n;
    }
    return YES;
}

static void YTNHandleHTTPClient(int fd) {
    struct timeval tv;
    tv.tv_sec = 15;
    tv.tv_usec = 0;
    setsockopt(fd, SOL_SOCKET, SO_RCVTIMEO, &tv, sizeof(tv));
    setsockopt(fd, SOL_SOCKET, SO_SNDTIMEO, &tv, sizeof(tv));
    NSMutableData *req = [NSMutableData data];
    uint8_t buf[1024];
    BOOL gotHead = NO;
    while ([req length] < 16384) {
        ssize_t n = recv(fd, buf, sizeof(buf), 0);
        if (n <= 0) break;
        [req appendBytes:buf length:(NSUInteger) n];
        const uint8_t *b = (const uint8_t *) [req bytes];
        NSUInteger l = [req length];
        for (NSUInteger i = 0; i + 3 < l; i++) {
            if (b[i] == '\r' && b[i + 1] == '\n' && b[i + 2] == '\r' && b[i + 3] == '\n') {
                gotHead = YES;
                break;
            }
        }
        if (gotHead) break;
    }
    if (!gotHead || [req length] == 0) return;
    NSString *reqStr = [[NSString alloc] initWithData:req encoding:NSISOLatin1StringEncoding];
    NSArray *lines = [reqStr componentsSeparatedByString:@"\r\n"];
    [reqStr release];
    if ([lines count] == 0) return;
    NSArray *parts = [[lines objectAtIndex:0] componentsSeparatedByString:@" "];
    if ([parts count] < 2) return;
    NSString *method = [parts objectAtIndex:0];
    NSString *rawPath = [parts objectAtIndex:1];
    NSRange qm = [rawPath rangeOfString:@"?"];
    NSString *path = (qm.location != NSNotFound) ? [rawPath substringToIndex:qm.location] : rawPath;
    NSArray *comps = [path componentsSeparatedByString:@"/"];

    NSData *body = nil;
    const char *ctype = "application/octet-stream";
    int status = 200;
    BOOL isHead = [method isEqualToString:@"HEAD"];
    BOOL partial = NO;
    unsigned long long rangeStart = 0;
    unsigned long long rangeEnd = 0;
    unsigned long long totalLength = 0;
    if ([path hasPrefix:@"/ytn_"] && [path hasSuffix:@".m3u8"]) {
        NSString *name = [path substringFromIndex:1];
        if ([name rangeOfString:@"/"].location == NSNotFound) {
            NSString *filePath = [NSString stringWithFormat:@"/tmp/%@", name];
            body = [NSData dataWithContentsOfFile:filePath];
            ctype = "application/vnd.apple.mpegurl";
        }
        if (!body) status = 404;
    } else if ([comps count] >= 4 && [[comps objectAtIndex:1] isEqualToString:@"br"]) {
        NSString *vid = [comps objectAtIndex:2];
        NSString *fname = [comps objectAtIndex:3];
        YTNHLSSession *sess = nil;
        @synchronized(YTNLock) {
            if (YTNHLSSessions) sess = [[YTNHLSSessions objectForKey:vid] retain];
        }
        if (!sess) {
            status = 404;
        } else if ([fname isEqualToString:@"master.m3u8"]) {
            body = [YTNByteRangeMasterPlaylist(sess) dataUsingEncoding:NSUTF8StringEncoding];
            ctype = "application/vnd.apple.mpegurl";
        } else if ([fname isEqualToString:@"video.m3u8"] || [fname isEqualToString:@"audio.m3u8"]) {
            BOOL isVideo = [fname hasPrefix:@"video"];
            body = [YTNByteRangeMediaPlaylist(sess, isVideo) dataUsingEncoding:NSUTF8StringEncoding];
            ctype = "application/vnd.apple.mpegurl";
        } else if ([fname isEqualToString:@"video.mp4"] || [fname isEqualToString:@"audio.mp4"] ||
                   [fname isEqualToString:@"video_init.mp4"] || [fname isEqualToString:@"audio_init.mp4"]) {
            BOOL isVideo = [fname hasPrefix:@"video"];
            BOOL isInit = [fname hasSuffix:@"_init.mp4"];
            uint64_t initSize = isVideo ? sess->vInitSize : sess->aInitSize;
            NSString *src = nil;
            @synchronized(YTNLock) {
                src = [[(isVideo ? sess->videoSrc : sess->audioSrc) copy] autorelease];
            }
            totalLength = (unsigned long long) YTNParseLongParam(src, @"clen=");
            unsigned long long len = 0;
            BOOL hasRange = NO;
            for (NSString *line in lines) {
                NSRange bytesRange = [line rangeOfString:@"bytes=" options:NSCaseInsensitiveSearch];
                if (bytesRange.location == NSNotFound) continue;
                NSString *spec = [line substringFromIndex:bytesRange.location + bytesRange.length];
                NSArray *bounds = [spec componentsSeparatedByString:@"-"];
                if ([bounds count] < 2) continue;
                rangeStart = (unsigned long long) [[bounds objectAtIndex:0] longLongValue];
                NSString *endString = [[bounds objectAtIndex:1]
                    stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
                if ([endString length] > 0) {
                    unsigned long long requestedEnd = (unsigned long long) [endString longLongValue];
                    if (requestedEnd >= rangeStart) len = requestedEnd - rangeStart + 1;
                }
                hasRange = YES;
                break;
            }
            if (isInit) {
                rangeStart = 0;
                if (len == 0 || len > initSize) len = initSize;
            } else if (len == 0) {
                len = 2097152ULL;
            }
            if (len > 8388608ULL) len = 8388608ULL;
            if (totalLength > 0 && rangeStart < totalLength && len > totalLength - rangeStart)
                len = totalLength - rangeStart;
            if (!hasRange && !isInit) rangeStart = 0;
            if (len > 0 && (totalLength == 0 || rangeStart < totalLength)) {
                YTNSidxRef rangeRef;
                memset(&rangeRef, 0, sizeof(rangeRef));
                rangeRef.offset = rangeStart;
                rangeRef.size = (uint32_t) len;
                body = YTNFetchRefBytes(sess, isVideo, &rangeRef);
                ctype = isVideo ? "video/mp4" : "audio/mp4";
                if (body) {
                    status = 206;
                    partial = YES;
                    rangeEnd = rangeStart + [body length] - 1;
                } else {
                    status = 503;
                }
            } else {
                status = 404;
            }
        } else {
            status = 404;
        }
        [sess release];
    } else {
        YTNHLSSession *sess = nil;
        NSString *fname = nil;
        if ([comps count] >= 3) {
            NSString *vid = [comps objectAtIndex:1];
            fname = [comps objectAtIndex:2];
            @synchronized(YTNLock) {
                if (YTNHLSSessions) sess = [[YTNHLSSessions objectForKey:vid] retain];
            }
        }
        if (!sess || !fname) {
            status = 404;
        } else if ([fname isEqualToString:@"index.m3u8"]) {
            body = [YTNPlaylistForSession(sess) dataUsingEncoding:NSUTF8StringEncoding];
            ctype = "application/vnd.apple.mpegurl";
        } else if ([fname hasPrefix:@"seg_"] && [fname hasSuffix:@".ts"]) {
            NSString *num = [[fname substringFromIndex:4] substringToIndex:[fname length] - 7];
            NSInteger idx = [num integerValue];
            body = YTNBuildTSSegment(sess, idx);
            ctype = "video/mp2t";
            if (!body) status = 503;
        } else {
            status = 404;
        }
        [sess release];
    }
    if (!body) body = [NSData data];
    NSString *statusText = @"OK";
    if (status == 206) statusText = @"Partial Content";
    else if (status == 404) statusText = @"Not Found";
    else if (status == 503) statusText = @"Service Unavailable";
    else if (status != 200) statusText = @"Error";
    NSMutableString *hdr =
        [NSMutableString stringWithFormat:@"HTTP/1.1 %d %@\r\nContent-Type: %s\r\nContent-Length: %lu\r\nConnection: "
                                          @"close\r\nCache-Control: no-cache\r\n",
                                          status, statusText, ctype, (unsigned long) [body length]];
    if (partial) {
        [hdr appendString:@"Accept-Ranges: bytes\r\n"];
        if (totalLength > 0)
            [hdr appendFormat:@"Content-Range: bytes %llu-%llu/%llu\r\n", rangeStart, rangeEnd, totalLength];
    } else {
        [hdr appendString:@"Accept-Ranges: none\r\n"];
    }
    if (status == 503) [hdr appendString:@"Retry-After: 1\r\n"];
    [hdr appendString:@"\r\n"];
    NSData *hdrData = [hdr dataUsingEncoding:NSISOLatin1StringEncoding];
    if (YTNSendAll(fd, [hdrData bytes], [hdrData length]) && !isHead) {
        YTNSendAll(fd, [body bytes], [body length]);
    }
}

static void *YTNHTTPClientMain(void *arg) {
    @autoreleasepool {
        @try {
            YTNHandleHTTPClient((int) (intptr_t) arg);
        } @catch (NSException *e) {
        }
        close((int) (intptr_t) arg);
    }
    return NULL;
}

static void *YTNHTTPAcceptMain(void *arg) {
    (void) arg;
    @autoreleasepool {
        while (YTNHTTPFd >= 0) {
            struct sockaddr_in cli;
            socklen_t clen = sizeof(cli);
            int cfd = accept(YTNHTTPFd, (struct sockaddr *) &cli, &clen);
            if (cfd < 0) {
                if (errno == EINTR) continue;
                break;
            }
            pthread_t th;
            if (pthread_create(&th, NULL, YTNHTTPClientMain, (void *) (intptr_t) cfd) == 0)
                pthread_detach(th);
            else
                close(cfd);
        }
    }
    return NULL;
}

static BOOL YTNLocalHLSEnsureServer(void) {
    @synchronized(YTNLock) {
        if (YTNHTTPFd >= 0) return YES;
        signal(SIGPIPE, SIG_IGN);
        int fd = socket(AF_INET, SOCK_STREAM, 0);
        if (fd < 0) {
            YTNFixLog(@"localHLS socket failed errno=%d", errno);
            return NO;
        }
        int one = 1;
        setsockopt(fd, SOL_SOCKET, SO_REUSEADDR, &one, sizeof(one));
        struct sockaddr_in addr;
        memset(&addr, 0, sizeof(addr));
        addr.sin_family = AF_INET;
        addr.sin_port = 0;
        addr.sin_addr.s_addr = htonl(INADDR_LOOPBACK);
        if (bind(fd, (struct sockaddr *) &addr, sizeof(addr)) != 0) {
            YTNFixLog(@"localHLS bind failed errno=%d", errno);
            close(fd);
            return NO;
        }
        if (listen(fd, 16) != 0) {
            YTNFixLog(@"localHLS listen failed errno=%d", errno);
            close(fd);
            return NO;
        }
        struct sockaddr_in bound;
        socklen_t blen = sizeof(bound);
        memset(&bound, 0, sizeof(bound));
        if (getsockname(fd, (struct sockaddr *) &bound, &blen) != 0) {
            close(fd);
            return NO;
        }
        YTNHTTPFd = fd;
        YTNHTTPPort = ntohs(bound.sin_port);
        if (!YTNHLSSessions) YTNHLSSessions = [[NSMutableDictionary alloc] init];
        pthread_t th;
        if (pthread_create(&th, NULL, YTNHTTPAcceptMain, NULL) == 0) pthread_detach(th);
        YTNFixLog(@"localHLS server listening 127.0.0.1:%ld", (long) YTNHTTPPort);
        return YES;
    }
}

static void YTNActivatePlaybackAudio(void) {
    @try {
        [[AVAudioSession sharedInstance] setCategory:AVAudioSessionCategoryPlayback error:nil];
        [[AVAudioSession sharedInstance] setActive:YES error:nil];
    } @catch (NSException *e) {
        YTNFixLog(@"localHLS audio session exc: %@", e);
    }
}

static BOOL YTNURLIsLocalHLS(NSURL *url) {
    if (!url) return NO;
    @try {
        if (![[url host] isEqualToString:@"127.0.0.1"]) return NO;
        NSInteger port = [[url port] integerValue];
        if (port == 8888 || port == 0) return NO;
        NSString *p = [url path];
        return p && ([p hasSuffix:@".m3u8"] || [p hasSuffix:@".ts"]);
    } @catch (NSException *e) {
        return NO;
    }
}

static void YTNMarkActiveVideo(NSString *videoId) {
    if (![videoId isKindOfClass:[NSString class]] || [videoId length] == 0) return;
    @try {
        @synchronized(YTNLock) {
            if (YTNLastVideoID && [YTNLastVideoID isEqualToString:videoId]) return;
            BOOL hadPrev = (YTNLastVideoID != nil);
            [YTNLastVideoID release];
            YTNLastVideoID = [videoId copy];
            [YTNLastVideoURL134 release];
            YTNLastVideoURL134 = nil;
            [YTNLastAudioURL140 release];
            YTNLastAudioURL140 = nil;
            YTNCacheIsProvisional = NO;
            if (YTNHLSSessions) [YTNHLSSessions removeAllObjects];
            if (hadPrev) YTNFixLog(@"active video -> %@ (cleared stale media cache/sessions)", videoId);
        }
    } @catch (NSException *e) {
    }
}

static NSURL *YTNLocalHLSURLForCurrentVideo(void) {
    @try {
        NSString *u134 = nil, *u140 = nil, *vid = nil;
        BOOL provisional = NO;
        @synchronized(YTNLock) {
            u134 = [[YTNLastVideoURL134 copy] autorelease];
            u140 = [[YTNLastAudioURL140 copy] autorelease];
            vid = [[YTNLastVideoID copy] autorelease];
            provisional = YTNCacheIsProvisional;
        }
        if (!u134 || !u140 || !vid || provisional) {
            NSDate *deadline = [NSDate dateWithTimeIntervalSinceNow:8];
            while ((!u134 || !u140 || !vid || provisional) && [[NSDate date] compare:deadline] == NSOrderedAscending) {
                if ([NSThread isMainThread])
                    [[NSRunLoop currentRunLoop] runMode:NSDefaultRunLoopMode
                                             beforeDate:[NSDate dateWithTimeIntervalSinceNow:0.1]];
                else
                    [NSThread sleepForTimeInterval:0.1];
                @synchronized(YTNLock) {
                    NSString *n134 = [[YTNLastVideoURL134 copy] autorelease];
                    NSString *n140 = [[YTNLastAudioURL140 copy] autorelease];
                    NSString *nvid = [[YTNLastVideoID copy] autorelease];
                    provisional = YTNCacheIsProvisional;
                    if (nvid && ![nvid isEqualToString:vid]) {

                        vid = nvid;
                        u134 = nil;
                        u140 = nil;
                    }
                    if (n134 && n140 && nvid && vid && [nvid isEqualToString:vid]) {
                        u134 = [[YTNLastVideoURL134 copy] autorelease];
                        u140 = [[YTNLastAudioURL140 copy] autorelease];
                    }
                }
            }
        }
        if (provisional && u134 && u140)
            YTNFixLog(@"localHLS proceeding with provisional parsed-response urls vid=%@", vid);
        if (!vid || !u134 || !u140) {
            YTNFixLog(@"localHLS no cache (vid=%@)", vid);
            return nil;
        }
        if (!YTNLocalHLSEnsureServer()) return nil;
        YTNHLSSession *sess = nil;
        @synchronized(YTNLock) {
            sess = [[YTNHLSSessions objectForKey:vid] retain];
        }
        if (sess) {
            BOOL same = NO;
            @synchronized(YTNLock) {
                same = [sess->videoSrc isEqualToString:u134] && [sess->audioSrc isEqualToString:u140];
            }
            if (!same) {
                [sess release];
                sess = nil;
            }
        }
        if (!sess) {
            sess = YTNBuildHLSSession(vid, u134, u140);
            if (!sess) return nil;
            @synchronized(YTNLock) {
                if (!YTNHLSSessions) YTNHLSSessions = [[NSMutableDictionary alloc] init];
                if ([YTNHLSSessions count] > 2) [YTNHLSSessions removeAllObjects];
                [YTNHLSSessions setObject:sess forKey:vid];
            }
        } else {
            [sess release];
        }
        YTNActivatePlaybackAudio();
        NSString *mediaPath = YTNIsiOS10OrLater()
                                  ? [NSString stringWithFormat:@"/br/%@/master.m3u8", vid]
                                  : [NSString stringWithFormat:@"/%@/index.m3u8", vid];
        NSString *urlStr = [NSString stringWithFormat:@"http://127.0.0.1:%ld%@", (long) YTNHTTPPort, mediaPath];
        YTNFixLog(@"localHLS %@ url %@ for %@", YTNIsiOS10OrLater() ? @"byte-range" : @"MPEG-TS", urlStr, vid);
        return [[[NSURL alloc] initWithString:urlStr] autorelease];
    } @catch (NSException *e) {
        YTNFixLog(@"localHLS url exc: %@", e);
        return nil;
    }
}

static NSMutableSet *YTNCancelledLoaderRequests(void) {
    static NSMutableSet *set = nil;
    @synchronized(YTNLock) {
        if (!set) set = [[NSMutableSet alloc] init];
    }
    return set;
}
static BOOL YTNLoadingRequestCancelled(AVAssetResourceLoadingRequest *r) {
    if (!r) return YES;
    @try {
        if ([r respondsToSelector:@selector(isCancelled)]) {
            if ([r isCancelled]) return YES;
        } else if ([r respondsToSelector:@selector(cancelled)]) {
            if ([r cancelled]) return YES;
        }
    } @catch (NSException *e) {
    } @synchronized(YTNLock) {
        return [YTNCancelledLoaderRequests() containsObject:[NSValue valueWithPointer:r]];
    }
}
static void YTNMarkLoadingRequestCancelled(AVAssetResourceLoadingRequest *r) {
    if (!r) return;
    @synchronized(YTNLock) {
        [YTNCancelledLoaderRequests() addObject:[NSValue valueWithPointer:r]];
    }
}
static void YTNForgetLoadingRequest(AVAssetResourceLoadingRequest *r) {
    if (!r) return;
    @synchronized(YTNLock) {
        [YTNCancelledLoaderRequests() removeObject:[NSValue valueWithPointer:r]];
    }
}

@interface YTNResourceLoader : NSObject <AVAssetResourceLoaderDelegate>
@end

@implementation YTNResourceLoader
- (BOOL)resourceLoader:(AVAssetResourceLoader *)resourceLoader
    shouldWaitForLoadingOfRequestedResource:(AVAssetResourceLoadingRequest *)loadingRequest {
    (void) resourceLoader;
    @autoreleasepool {
        @try {
            if (YTNLoadingRequestCancelled(loadingRequest)) {
                YTNForgetLoadingRequest(loadingRequest);
                return YES;
            }
            NSURL *reqURL = loadingRequest.request.URL;
            NSString *host = [reqURL host];
            NSString *src = nil;
            @synchronized(YTNLock) {
                if ([host isEqualToString:@"a"])
                    src = [[YTNLastAudioURL140 copy] autorelease];
                else
                    src = [[YTNLastVideoURL134 copy] autorelease];
            }
            if (!src) {
                YTNFixLog(@"loader: no src for host=%@", host);
                return NO;
            }
            long long clen = YTNParseLongParam(src, @"clen=");
            AVAssetResourceLoadingContentInformationRequest *ci = loadingRequest.contentInformationRequest;
            if (ci) {
                ci.contentType = @"public.mpeg-4";
                if (clen > 0) ci.contentLength = clen;
                ci.byteRangeAccessSupported = YES;
            }
            AVAssetResourceLoadingDataRequest *dr = loadingRequest.dataRequest;
            if (dr) {
                const unsigned long long CHUNK = 524288ULL;
                const unsigned long long CALLCAP = 2097152ULL;
                unsigned long long offset = (unsigned long long) dr.currentOffset;
                unsigned long long total = 0;
                BOOL allData = NO;
                @try {
                    if ([dr respondsToSelector:@selector(requestsAllDataToEndOfResource)])
                        allData = [dr requestsAllDataToEndOfResource];
                } @catch (NSException *eReq) {
                }
                if (allData) {
                    total = CALLCAP;
                } else {
                    long reqLen = (long) dr.requestedLength;
                    total = (reqLen > 0) ? (unsigned long long) reqLen : CHUNK;
                }
                if (total > CALLCAP) total = CALLCAP;
                if (clen > 0) {
                    if (offset >= (unsigned long long) clen) {
                        [loadingRequest finishLoading];
                        return YES;
                    }
                    unsigned long long remain = (unsigned long long) clen - offset;
                    if (total > remain) total = remain;
                }
                if (total == 0) total = CHUNK;
                unsigned long long served = 0;
                BOOL cancelled = NO;
                BOOL failed = NO;
                while (served < total) {
                    if (YTNLoadingRequestCancelled(loadingRequest)) {
                        cancelled = YES;
                        break;
                    }
                    @autoreleasepool {
                        @try {
                            unsigned long long want = CHUNK;
                            if (want > total - served) want = total - served;
                            NSInteger _st = 0;
                            NSData *data = YTNFetchBoundedRange(src, offset + served, want, &_st);
                            if (!data || [data length] == 0) {
                                failed = YES;
                                break;
                            }
                            if ([data length] > want) data = [data subdataWithRange:NSMakeRange(0, (NSUInteger) want)];
                            if (YTNLoadingRequestCancelled(loadingRequest)) {
                                cancelled = YES;
                                break;
                            }
                            unsigned long long chunkOff = offset + served;
                            [dr respondWithData:data];
                            served += [data length];
                            YTNFixLog(@"loader serve host=%@ off=%llu want=%llu got=%lu clen=%lld", host, chunkOff,
                                      want, (unsigned long) [data length], clen);
                        } @catch (NSException *e) {
                            YTNFixLog(@"loader chunk exc: %@", e);
                            failed = YES;
                            break;
                        }
                    }
                    if (cancelled || failed) break;
                }
                if (cancelled) {

                    YTNForgetLoadingRequest(loadingRequest);
                    YTNFixLog(@"loader cancelled host=%@ served=%llu", host, served);
                    return YES;
                }
                if (failed) YTNFixLog(@"loader fetch failed host=%@ off=%llu served=%llu", host, offset, served);
            }
            if (YTNLoadingRequestCancelled(loadingRequest)) {
                YTNForgetLoadingRequest(loadingRequest);
                return YES;
            }
            [loadingRequest finishLoading];
            return YES;
        } @catch (NSException *e) {
            YTNFixLog(@"loader exc: %@", e);
            @try {
                if (!YTNLoadingRequestCancelled(loadingRequest)) [loadingRequest finishLoading];
            } @catch (NSException *e2) {
            }
            return YES;
        }
    }
}
- (void)resourceLoader:(AVAssetResourceLoader *)resourceLoader
    didCancelLoadingRequest:(AVAssetResourceLoadingRequest *)loadingRequest {
    (void) resourceLoader;
    @try {
        YTNMarkLoadingRequestCancelled(loadingRequest);
        YTNFixLog(@"loader didCancel host=%@", [loadingRequest.request.URL host]);
    } @catch (NSException *e) {
    }
}
@end

static YTNResourceLoader *YTNSharedLoaderInstance(void) {
    static YTNResourceLoader *inst = nil;
    @synchronized(YTNLock) {
        if (!inst) inst = [[YTNResourceLoader alloc] init];
    }
    return inst;
}
static dispatch_queue_t YTNLoaderQueueInstance(void) {
    static dispatch_queue_t q = NULL;
    @synchronized(YTNLock) {
        if (!q) q = dispatch_queue_create("com.nir.ytnine.loader", DISPATCH_QUEUE_SERIAL);
    }
    return q;
}
static void YTNAttachLoader(id asset) {
    @try {
        if (!asset) return;
        id rl = nil;
        @try {
            rl = [asset performSelector:@selector(resourceLoader)];
        } @catch (NSException *e) {
        }
        if (!rl) {
            YTNFixLog(@"attachLoader: no resourceLoader");
            return;
        }
        YTNResourceLoader *loader = YTNSharedLoaderInstance();
        dispatch_queue_t q = YTNLoaderQueueInstance();
        YTNFixLog(@"attachLoader rl=%@ loader=%@", [rl class], loader);
        ((void (*)(id, SEL, id, dispatch_queue_t)) objc_msgSend)(rl, @selector(setDelegate:queue:), loader, q);
        @try {
            id del = [rl performSelector:@selector(delegate)];
            YTNFixLog(@"attachLoader delegate now=%@", del);
        } @catch (NSException *e4) {
            YTNFixLog(@"attachLoader getdel exc %@", e4);
        }
    } @catch (NSException *e) {
        YTNFixLog(@"attachLoader exc %@", e);
    }
}

static id YTNBuildCompositionItem(void) {
    NSString *u134 = nil;
    NSString *u140 = nil;
    NSString *vid = nil;
    BOOL provisional = NO;
    @synchronized(YTNLock) {
        u134 = [[YTNLastVideoURL134 copy] autorelease];
        u140 = [[YTNLastAudioURL140 copy] autorelease];
        vid = [[YTNLastVideoID copy] autorelease];
        provisional = YTNCacheIsProvisional;
    }
    if (!u134 || !u140 || !vid || provisional) {

        YTNFixLog(@"composition: waiting for self-fetch cache (vid=%@)", vid);
        NSDate *cacheDeadline = [NSDate dateWithTimeIntervalSinceNow:8];
        while ((!u134 || !u140 || !vid || provisional) && [[NSDate date] compare:cacheDeadline] == NSOrderedAscending) {
            if ([NSThread isMainThread])
                [[NSRunLoop currentRunLoop] runMode:NSDefaultRunLoopMode
                                         beforeDate:[NSDate dateWithTimeIntervalSinceNow:0.1]];
            else
                [NSThread sleepForTimeInterval:0.1];
            @synchronized(YTNLock) {
                NSString *n134 = [[YTNLastVideoURL134 copy] autorelease];
                NSString *n140 = [[YTNLastAudioURL140 copy] autorelease];
                NSString *nvid = [[YTNLastVideoID copy] autorelease];
                provisional = YTNCacheIsProvisional;
                if (nvid && ![nvid isEqualToString:vid]) {

                    vid = nvid;
                    u134 = nil;
                    u140 = nil;
                }
                if (n134 && n140 && nvid && vid && [nvid isEqualToString:vid]) {
                    u134 = [[YTNLastVideoURL134 copy] autorelease];
                    u140 = [[YTNLastAudioURL140 copy] autorelease];
                }
            }
        }
    }
    if (!u134 || !u140) {
        YTNFixLog(@"composition: no cached urls (vid=%@)", vid);
        return nil;
    }
    @try {
        Class AVURLAssetClass = objc_getClass("AVURLAsset");
        Class AVMutableCompositionClass = objc_getClass("AVMutableComposition");
        Class AVPlayerItemClass = objc_getClass("AVPlayerItem");
        if (!AVURLAssetClass || !AVMutableCompositionClass || !AVPlayerItemClass) {
            YTNFixLog(@"composition: missing classes");
            return nil;
        }
        NSURL *vURL = [NSURL URLWithString:@"ytp://v"];
        NSURL *aURL = [NSURL URLWithString:@"ytp://a"];
        if (!vURL || !aURL) {
            YTNFixLog(@"composition: bad urls");
            return nil;
        }
        id videoAsset = ((id (*)(id, SEL, NSURL *, id)) objc_msgSend)((id) AVURLAssetClass,
                                                                      @selector(URLAssetWithURL:options:), vURL, nil);
        id audioAsset = ((id (*)(id, SEL, NSURL *, id)) objc_msgSend)((id) AVURLAssetClass,
                                                                      @selector(URLAssetWithURL:options:), aURL, nil);
        if (!videoAsset || !audioAsset) {
            YTNFixLog(@"composition: asset nil");
            return nil;
        }
        YTNAttachLoader(videoAsset);
        YTNAttachLoader(audioAsset);

        {
            dispatch_group_t grp = dispatch_group_create();
            NSArray *loadKeys = [NSArray arrayWithObjects:@"tracks", @"duration", nil];
            dispatch_group_enter(grp);
            [videoAsset loadValuesAsynchronouslyForKeys:loadKeys
                                      completionHandler:^{
                                        dispatch_group_leave(grp);
                                      }];
            dispatch_group_enter(grp);
            [audioAsset loadValuesAsynchronouslyForKeys:loadKeys
                                      completionHandler:^{
                                        dispatch_group_leave(grp);
                                      }];
            long wres = 0;
            if ([NSThread isMainThread]) {

                NSDate *loadDeadline = [NSDate dateWithTimeIntervalSinceNow:12];
                while (dispatch_group_wait(grp, dispatch_time(DISPATCH_TIME_NOW, 0)) != 0) {
                    if ([[NSDate date] compare:loadDeadline] != NSOrderedAscending) break;
                    [[NSRunLoop currentRunLoop] runMode:NSDefaultRunLoopMode
                                             beforeDate:[NSDate dateWithTimeIntervalSinceNow:0.05]];
                }
                wres = dispatch_group_wait(grp, dispatch_time(DISPATCH_TIME_NOW, 0));
                if (wres != 0) wres = 1;
            } else {
                wres = dispatch_group_wait(grp, dispatch_time(DISPATCH_TIME_NOW, 12ull * NSEC_PER_SEC));
            }
            YTNFixLog(@"composition load wait result=%ld (main=%d)", wres, [NSThread isMainThread] ? 1 : 0);
            if (wres != 0) {
                YTNFixLog(@"composition: asset load timeout");
                return nil;
            }
            dispatch_release(grp);
            NSError *verr = nil;
            NSError *aerr = nil;
            NSInteger vstatus = [videoAsset statusOfValueForKey:@"tracks" error:&verr];
            NSInteger astatus = [audioAsset statusOfValueForKey:@"tracks" error:&aerr];
            YTNFixLog(@"composition track status: v=%ld (%@) a=%ld (%@)", (long) vstatus, verr, (long) astatus, aerr);
            if (vstatus != 2 || astatus != 2) {
                YTNFixLog(@"composition: tracks not loaded");
                return nil;
            }
        }
        NSArray *vtracks = (NSArray *) [videoAsset performSelector:@selector(tracks)];
        NSArray *atracks = (NSArray *) [audioAsset performSelector:@selector(tracks)];
        id vtrack = nil;
        id atrack = nil;
        for (id t in vtracks) {
            NSString *mt = nil;
            @try {
                mt = (NSString *) [t performSelector:@selector(mediaType)];
            } @catch (NSException *e3) {
            }
            if (mt && [mt isEqualToString:@"vide"]) {
                vtrack = t;
                break;
            }
        }
        for (id t in atracks) {
            NSString *mt = nil;
            @try {
                mt = (NSString *) [t performSelector:@selector(mediaType)];
            } @catch (NSException *e3) {
            }
            if (mt && [mt isEqualToString:@"soun"]) {
                atrack = t;
                break;
            }
        }
        YTNFixLog(@"composition tracks: v=%@ a=%@ vcount=%lu acount=%lu", vtrack ? @"Y" : @"N", atrack ? @"Y" : @"N",
                  (unsigned long) [vtracks count], (unsigned long) [atracks count]);
        if (!vtrack || !atrack) return nil;
        double vdur = YTNParseDurFromURLString(u134);
        double adur = YTNParseDurFromURLString(u140);
        double useDur = 0;
        if (vdur > 0 && adur > 0)
            useDur = vdur < adur ? vdur : adur;
        else
            useDur = vdur > 0 ? vdur : adur;
        if (useDur > 1.0) useDur -= 0.5;
        if (useDur <= 0) useDur = 3600;
        id comp = ((id (*)(id, SEL)) objc_msgSend)((id) AVMutableCompositionClass, @selector(composition));
        if (!comp) {
            YTNFixLog(@"composition: comp nil");
            return nil;
        }
        id cVideo = ((id (*)(id, SEL, NSString *, CMPersistentTrackID)) objc_msgSend)(
            comp, @selector(addMutableTrackWithMediaType:preferredTrackID:), @"vide", (CMPersistentTrackID) 0);
        id cAudio = ((id (*)(id, SEL, NSString *, CMPersistentTrackID)) objc_msgSend)(
            comp, @selector(addMutableTrackWithMediaType:preferredTrackID:), @"soun", (CMPersistentTrackID) 0);
        if (!cVideo || !cAudio) {
            YTNFixLog(@"composition: comp track nil");
            return nil;
        }
        CMTimeRange vr = CMTimeRangeMake(kCMTimeZero, CMTimeMakeWithSeconds(useDur, 600));
        CMTimeRange ar = CMTimeRangeMake(kCMTimeZero, CMTimeMakeWithSeconds(useDur, 600));
        NSError *err1 = nil;
        NSError *err2 = nil;
        BOOL ok1 = ((BOOL (*)(id, SEL, CMTimeRange, id, CMTime, NSError **)) objc_msgSend)(
            cVideo, @selector(insertTimeRange:ofTrack:atTime:error:), vr, vtrack, kCMTimeZero, &err1);
        BOOL ok2 = ((BOOL (*)(id, SEL, CMTimeRange, id, CMTime, NSError **)) objc_msgSend)(
            cAudio, @selector(insertTimeRange:ofTrack:atTime:error:), ar, atrack, kCMTimeZero, &err2);
        YTNFixLog(@"composition insert: v=%d (%@) a=%d (%@) dur=%.3f", ok1, err1, ok2, err2, useDur);
        if (!ok1 || !ok2) return nil;
        id item = ((id (*)(id, SEL, id)) objc_msgSend)((id) AVPlayerItemClass, @selector(playerItemWithAsset:), comp);
        if (item) YTNFixLog(@"composition item built for %@", vid);
        return item;
    } @catch (NSException *e) {
        YTNFixLog(@"composition exc: %@", e);
        return nil;
    }
}

static IMP YTNOriginalPlayerItemWithURL = NULL;
static id YTNReplacePlayerItemWithURL(id self, SEL _cmd, NSURL *url) {
    @try {
        if (YTNIsYTNineProcess() && url && YTNURLIsOursOrGoogle(url) && !YTNURLIsLocalHLS(url)) {
            NSURL *hls = YTNLocalHLSURLForCurrentVideo();
            if (hls) {
                YTNFixLog(@"playerItemWithURL -> localHLS item %@", hls);
                return ((id (*)(id, SEL, NSURL *)) YTNOriginalPlayerItemWithURL)(self, _cmd, hls);
            }
            id compItem = YTNBuildCompositionItem();
            if (compItem) {
                YTNFixLog(@"playerItemWithURL -> composition item (was %@)", [url absoluteString]);
                return compItem;
            }
            YTNFixLog(@"playerItemWithURL composition failed, falling back to HLS url");
        }
    } @catch (NSException *e) {
    }
    url = YTNMaybeSwapGoogleVideoURL(url, @"AVPlayerItem+playerItemWithURL:");
    return ((id (*)(id, SEL, NSURL *)) YTNOriginalPlayerItemWithURL)(self, _cmd, url);
}
static IMP YTNOriginalPlayerItemWithAsset = NULL;
static id YTNReplacePlayerItemWithAsset(id self, SEL _cmd, id asset) {
    @try {
        Class AVURLAssetClass = objc_getClass("AVURLAsset");
        if (YTNIsYTNineProcess() && AVURLAssetClass && [asset isKindOfClass:AVURLAssetClass]) {
            NSURL *u = nil;
            @try {
                u = (NSURL *) [asset performSelector:@selector(URL)];
            } @catch (NSException *e2) {
                u = nil;
            }
            if (u && YTNURLIsOursOrGoogle(u) && !YTNURLIsLocalHLS(u)) {
                NSURL *hls = YTNLocalHLSURLForCurrentVideo();
                if (hls) {
                    id newAsset = ((id (*)(id, SEL, NSURL *, id)) objc_msgSend)(
                        (id) AVURLAssetClass, @selector(URLAssetWithURL:options:), hls, nil);
                    if (newAsset) {
                        YTNFixLog(@"playerItemWithAsset -> localHLS asset");
                        return ((id (*)(id, SEL, id)) YTNOriginalPlayerItemWithAsset)(self, _cmd, newAsset);
                    }
                }
                id compItem = YTNBuildCompositionItem();
                if (compItem) {
                    YTNFixLog(@"playerItemWithAsset -> composition item (was %@)", [u absoluteString]);
                    return compItem;
                }
                YTNFixLog(@"playerItemWithAsset composition failed, falling back to HLS asset");
            }
            NSURL *swapped = YTNMaybeSwapGoogleVideoURL(u, @"AVPlayerItem+playerItemWithAsset:");
            if (swapped != u && swapped) {
                id newAsset = ((id (*)(id, SEL, NSURL *, id)) objc_msgSend)(
                    (id) AVURLAssetClass, @selector(URLAssetWithURL:options:), swapped, nil);
                if (newAsset) asset = newAsset;
            }
        }
    } @catch (NSException *e) {
    }
    return ((id (*)(id, SEL, id)) YTNOriginalPlayerItemWithAsset)(self, _cmd, asset);
}
static IMP YTNOriginalReplaceCurrentItem = NULL;
static void YTNReplaceReplaceCurrentItem(id self, SEL _cmd, id item) {
    @try {
        if (YTNIsYTNineProcess() && item) {
            id asset = nil;
            @try {
                asset = [item performSelector:@selector(asset)];
            } @catch (NSException *e2) {
                asset = nil;
            }
            Class AVURLAssetClass = objc_getClass("AVURLAsset");
            if (asset && AVURLAssetClass && [asset isKindOfClass:AVURLAssetClass]) {
                NSURL *u = nil;
                @try {
                    u = (NSURL *) [asset performSelector:@selector(URL)];
                } @catch (NSException *e3) {
                    u = nil;
                }
                if (u && YTNURLIsOursOrGoogle(u) && !YTNURLIsLocalHLS(u)) {
                    NSURL *hls = YTNLocalHLSURLForCurrentVideo();
                    BOOL doneHLS = NO;
                    if (hls) {
                        Class AVPlayerItemClass2 = objc_getClass("AVPlayerItem");
                        if (AVPlayerItemClass2 && YTNOriginalPlayerItemWithURL) {
                            id ni = ((id (*)(id, SEL, NSURL *)) YTNOriginalPlayerItemWithURL)(
                                (id) AVPlayerItemClass2, @selector(playerItemWithURL:), hls);
                            if (ni) {
                                YTNFixLog(@"AVPlayer replaceCurrentItem -> localHLS item on same player");
                                item = ni;
                                doneHLS = YES;
                            }
                        }
                    }
                    if (!doneHLS) {
                        id compItem = YTNBuildCompositionItem();
                        if (compItem) {
                            YTNFixLog(@"AVPlayer replaceCurrentItem -> composition item (was %@)", [u absoluteString]);
                            item = compItem;
                        } else {
                            NSURL *swapped = YTNMaybeSwapGoogleVideoURL(u, @"AVPlayer-replaceCurrentItem:");
                            if (swapped != u && swapped) {
                                Class AVPlayerItemClass = objc_getClass("AVPlayerItem");
                                if (AVPlayerItemClass) {
                                    id ni = ((id (*)(id, SEL, NSURL *)) objc_msgSend)(
                                        (id) AVPlayerItemClass, @selector(playerItemWithURL:), swapped);
                                    if (ni) {
                                        YTNFixLog(@"AVPlayer replaced item with local HLS");
                                        item = ni;
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    } @catch (NSException *e) {
        YTNFixLog(@"replaceCurrentItem exc: %@", e);
    }
    ((void (*)(id, SEL, id)) YTNOriginalReplaceCurrentItem)(self, _cmd, item);
}
static IMP YTNOriginalMPSetContentURL = NULL;
static void YTNReplaceMPSetContentURL(id self, SEL _cmd, NSURL *url) {
    @try {
        if (YTNIsYTNineProcess()) {
            NSString *u134 = nil;
            NSString *u140 = nil;
            NSString *vid = nil;
            @synchronized(YTNLock) {
                u134 = [[YTNLastVideoURL134 copy] autorelease];
                u140 = [[YTNLastAudioURL140 copy] autorelease];
                vid = [[YTNLastVideoID copy] autorelease];
            }
            if (url && YTNURLIsOursOrGoogle(url) && !YTNURLIsLocalHLS(url)) {
                NSURL *hls = YTNLocalHLSURLForCurrentVideo();
                if (hls) {
                    YTNFixLog(@"MPMoviePlayer setContentURL -> localHLS");
                    url = hls;
                }
            }
            if (!YTNURLIsLocalHLS(url) && vid && u134 && u140) {
                NSString *masterPath = [NSString stringWithFormat:@"/tmp/ytn_%@_master.m3u8", vid];
                if (![[NSFileManager defaultManager] fileExistsAtPath:masterPath]) YTNWriteHLSForVideo(vid, u134, u140);
                if ([[NSFileManager defaultManager] fileExistsAtPath:masterPath]) {
                    YTNFixLog(@"MPMoviePlayer swap -> local HLS (was %@)", [url absoluteString]);
                    url = [NSURL fileURLWithPath:masterPath];
                }
            }
        }
    } @catch (NSException *e) {
    }
    if (YTNOriginalMPSetContentURL) ((void (*)(id, SEL, NSURL *)) YTNOriginalMPSetContentURL)(self, _cmd, url);
}

static IMP YTNOriginalPlayerWithURL = NULL;
static IMP YTNOriginalPlayerInitWithURL = NULL;
static IMP YTNOriginalPlayerItemInitWithURL = NULL;

static id YTNReplacePlayerWithURL(id self, SEL _cmd, NSURL *url) {
    @try {
        if (YTNIsYTNineProcess() && url && YTNURLIsOursOrGoogle(url) && !YTNURLIsLocalHLS(url)) {
            NSURL *hls = YTNLocalHLSURLForCurrentVideo();
            if (hls) {
                YTNFixLog(@"AVPlayer playerWithURL -> localHLS player (same AVPlayer creation)");
                return ((id (*)(id, SEL, NSURL *)) YTNOriginalPlayerWithURL)(self, _cmd, hls);
            }
            id compItem = YTNBuildCompositionItem();
            if (compItem) {
                Class avp = objc_getClass("AVPlayer");
                id player = ((id (*)(id, SEL, id)) objc_msgSend)((id) avp, @selector(playerWithPlayerItem:), compItem);
                if (player) {
                    YTNFixLog(@"AVPlayer playerWithURL -> composition player (was %@)", [url absoluteString]);
                    return player;
                }
            }
            YTNFixLog(@"AVPlayer playerWithURL composition failed, falling back to HLS url");
        }
    } @catch (NSException *e) {
    }
    url = YTNMaybeSwapGoogleVideoURL(url, @"AVPlayer+playerWithURL:");
    return ((id (*)(id, SEL, NSURL *)) YTNOriginalPlayerWithURL)(self, _cmd, url);
}
static id YTNReplacePlayerInitWithURL(id self, SEL _cmd, NSURL *url) {
    @try {
        if (YTNIsYTNineProcess() && url && YTNURLIsOursOrGoogle(url) && !YTNURLIsLocalHLS(url)) {
            NSURL *hls = YTNLocalHLSURLForCurrentVideo();
            if (hls) {
                YTNFixLog(@"AVPlayer initWithURL -> localHLS (same AVPlayer object)");
                return ((id (*)(id, SEL, NSURL *)) YTNOriginalPlayerInitWithURL)(self, _cmd, hls);
            }
            id compItem = YTNBuildCompositionItem();
            if (compItem) {
                id r = ((id (*)(id, SEL, id)) objc_msgSend)(self, @selector(initWithPlayerItem:), compItem);
                if (r) {
                    YTNFixLog(@"AVPlayer initWithURL -> composition player (was %@)", [url absoluteString]);
                    return r;
                }
            }
            YTNFixLog(@"AVPlayer initWithURL composition failed, falling back to HLS url");
        }
    } @catch (NSException *e) {
    }
    url = YTNMaybeSwapGoogleVideoURL(url, @"AVPlayer-initWithURL:");
    return ((id (*)(id, SEL, NSURL *)) YTNOriginalPlayerInitWithURL)(self, _cmd, url);
}
static id YTNReplacePlayerItemInitWithURL(id self, SEL _cmd, NSURL *url) {
    @try {
        if (YTNIsYTNineProcess() && url && YTNURLIsOursOrGoogle(url) && !YTNURLIsLocalHLS(url)) {
            NSURL *hls = YTNLocalHLSURLForCurrentVideo();
            if (hls) {
                YTNFixLog(@"AVPlayerItem initWithURL -> localHLS item");
                return ((id (*)(id, SEL, NSURL *)) YTNOriginalPlayerItemInitWithURL)(self, _cmd, hls);
            }
            id compItem = YTNBuildCompositionItem();
            if (compItem) {
                id asset = nil;
                @try {
                    asset = [compItem performSelector:@selector(asset)];
                } @catch (NSException *e2) {
                }
                if (asset) {
                    id r = ((id (*)(id, SEL, id)) objc_msgSend)(self, @selector(initWithAsset:), asset);
                    if (r) {
                        YTNFixLog(@"AVPlayerItem initWithURL -> composition item (was %@)", [url absoluteString]);
                        return r;
                    }
                }
            }
            YTNFixLog(@"AVPlayerItem initWithURL composition failed, falling back to HLS url");
        }
    } @catch (NSException *e) {
    }
    url = YTNMaybeSwapGoogleVideoURL(url, @"AVPlayerItem-initWithURL:");
    return ((id (*)(id, SEL, NSURL *)) YTNOriginalPlayerItemInitWithURL)(self, _cmd, url);
}

static IMP YTNOriginalURLAssetWithURL = NULL;
static id YTNReplaceURLAssetWithURL(id self, SEL _cmd, NSURL *url, id options) {
    @try {
        if (YTNIsYTNineProcess() && url && YTNURLIsOursOrGoogle(url) && !YTNURLIsLocalHLS(url)) {
            NSURL *hls = YTNLocalHLSURLForCurrentVideo();
            if (hls) {
                YTNFixLog(@"AVURLAsset URLAssetWithURL -> localHLS");
                return ((id (*)(id, SEL, NSURL *, id)) YTNOriginalURLAssetWithURL)(self, _cmd, hls, options);
            }
        }
    } @catch (NSException *e) {
    }
    return ((id (*)(id, SEL, NSURL *, id)) YTNOriginalURLAssetWithURL)(self, _cmd, url, options);
}
static IMP YTNOriginalPlayerItemInitWithAsset = NULL;
static id YTNReplacePlayerItemInitWithAsset(id self, SEL _cmd, id asset) {
    @try {
        Class AVURLAssetClass = objc_getClass("AVURLAsset");
        if (YTNIsYTNineProcess() && asset && AVURLAssetClass && [asset isKindOfClass:AVURLAssetClass]) {
            NSURL *u = nil;
            @try {
                u = (NSURL *) [asset performSelector:@selector(URL)];
            } @catch (NSException *e2) {
                u = nil;
            }
            if (u && YTNURLIsOursOrGoogle(u) && !YTNURLIsLocalHLS(u)) {
                NSURL *hls = YTNLocalHLSURLForCurrentVideo();
                if (hls) {
                    id na = ((id (*)(id, SEL, NSURL *, id)) objc_msgSend)(
                        (id) AVURLAssetClass, @selector(URLAssetWithURL:options:), hls, nil);
                    if (na) {
                        YTNFixLog(@"AVPlayerItem initWithAsset -> localHLS asset");
                        return ((id (*)(id, SEL, id)) YTNOriginalPlayerItemInitWithAsset)(self, _cmd, na);
                    }
                }
                id compItem = YTNBuildCompositionItem();
                if (compItem) {
                    id ca = nil;
                    @try {
                        ca = [compItem performSelector:@selector(asset)];
                    } @catch (NSException *e3) {
                    }
                    if (ca) return ((id (*)(id, SEL, id)) YTNOriginalPlayerItemInitWithAsset)(self, _cmd, ca);
                }
            }
        }
    } @catch (NSException *e) {
    }
    return ((id (*)(id, SEL, id)) YTNOriginalPlayerItemInitWithAsset)(self, _cmd, asset);
}
static IMP YTNOriginalSetPlayerItem = NULL;
static void YTNReplaceSetPlayerItem(id self, SEL _cmd, id item) {
    @try {
        if (YTNIsYTNineProcess() && item) {
            id asset = nil;
            @try {
                asset = [item performSelector:@selector(asset)];
            } @catch (NSException *e2) {
            }
            Class AVURLAssetClass = objc_getClass("AVURLAsset");
            if (asset && AVURLAssetClass && [asset isKindOfClass:AVURLAssetClass]) {
                NSURL *u = nil;
                @try {
                    u = (NSURL *) [asset performSelector:@selector(URL)];
                } @catch (NSException *e3) {
                }
                if (u && YTNURLIsOursOrGoogle(u) && !YTNURLIsLocalHLS(u)) {
                    NSURL *hls = YTNLocalHLSURLForCurrentVideo();
                    BOOL doneHLS = NO;
                    if (hls) {
                        Class AVPlayerItemClass3 = objc_getClass("AVPlayerItem");
                        if (AVPlayerItemClass3 && YTNOriginalPlayerItemWithURL) {
                            id ni = ((id (*)(id, SEL, NSURL *)) YTNOriginalPlayerItemWithURL)(
                                (id) AVPlayerItemClass3, @selector(playerItemWithURL:), hls);
                            if (ni) {
                                YTNFixLog(@"AVPlayer setPlayerItem -> localHLS item on same player");
                                item = ni;
                                doneHLS = YES;
                            }
                        }
                    }
                    if (!doneHLS) {
                        id compItem = YTNBuildCompositionItem();
                        if (compItem) item = compItem;
                    }
                }
            }
        }
    } @catch (NSException *e) {
        YTNFixLog(@"setPlayerItem exc: %@", e);
    }
    ((void (*)(id, SEL, id)) YTNOriginalSetPlayerItem)(self, _cmd, item);
}

static void YTNInstallHooks(void) {
    Class requestClass = objc_getClass("NSMutableURLRequest");
    if (!YTNHookMethod(requestClass, @selector(setHTTPBody:), (IMP) YTNReplaceSetBody, (IMP *) &YTNOriginalSetBody)) {
        YTNFixLog(@"could not install setHTTPBody hook");
        return;
    }

    Class urlConn = objc_getClass("NSURLConnection");
    if (urlConn) {
        YTNHookClassMethod(urlConn, @selector(sendAsynchronousRequest:queue:completionHandler:),
                           (IMP) YTNReplaceSendAsync, (IMP *) &YTNOriginalSendAsync);
        YTNHookClassMethod(urlConn, @selector(sendSynchronousRequest:returningResponse:error:),
                           (IMP) YTNReplaceSendSync, (IMP *) &YTNOriginalSendSync);
        BOOL ok =
            YTNHookMethod(urlConn, @selector(initWithRequest:delegate:), (IMP) YTNReplaceInitWithRequestDelegateHook,
                          (void *) &YTNOriginalInitWithRequestDelegate);
        YTNFixLog(@"initWithRequest:delegate: hook %s", ok ? "OK" : "FAILED");
        BOOL ok2 = YTNHookMethod(urlConn, @selector(initWithRequest:delegate:startImmediately:),
                                 (IMP) YTNReplaceInitWithRequestDelegateStartHook,
                                 (void *) &YTNOriginalInitWithRequestDelegateStart);
        YTNFixLog(@"initWithRequest:delegate:startImmediately: hook %s", ok2 ? "OK" : "FAILED");
    }

    Class session = objc_getClass("NSURLSession");
    if (session) {
        YTNHookMethod(session, @selector(dataTaskWithRequest:completionHandler:), (IMP) YTNReplaceDataTaskCompletion,
                      (IMP) &YTNOriginalDataTaskCompletion);
    }

    YTNHookYTHTTPTaskDirect();

    YTNFixLog(@"YTNinePlaybackFix 1.0.13 loaded (strict bundle gate + original-audio acont scoring + hybrid iOS10 "
              @"byte-range HLS, MPEG-TS fallback <iOS10) (per-video cache isolation + original-audio selection) "
              @"(adaptive unlock + local HLS MPEG-TS server with AUD NALs via VISIONOS urls, loader hardening) "
              @"(idempotent swizzles: safe against iOS 6 delegate re-hooking)");
    @try {
        [[NSUserDefaults standardUserDefaults] setBool:YES forKey:@"YTNineAllowAdaptiveQuality"];
        [[NSUserDefaults standardUserDefaults] synchronize];
        YTNFixLog(@"set YTNineAllowAdaptiveQuality=YES");
    } @catch (NSException *e) {
    } @try {
        Class qm = objc_getClass("YTQualityManager");
        if (qm) {
            Method m = class_getClassMethod(qm, @selector(adaptiveQualityAllowedForVideo:));
            if (m) {
                method_setImplementation(m, imp_implementationWithBlock(^BOOL(id _self, id video) {
                                           (void) _self; (void) video;
                                           YTNFixLog(@"adaptiveQualityAllowedForVideo: -> YES");
                                           return YES;
                                         }));
                YTNFixLog(@"hooked YTQualityManager adaptiveQualityAllowedForVideo:");
            }
            Method m2 = class_getInstanceMethod(qm, @selector(adaptiveQualityAllowedForVideo:));
            if (m2) {
                method_setImplementation(m2, imp_implementationWithBlock(^BOOL(id _self, id video) {
                                           (void) _self; (void) video;
                                           YTNFixLog(@"adaptiveQualityAllowedForVideo:(inst) -> YES");
                                           return YES;
                                         }));
                YTNFixLog(@"hooked YTQualityManager adaptiveQualityAllowedForVideo: (inst)");
            }
            Method m3 = class_getInstanceMethod(qm, @selector(supportsAdaptiveStreaming));
            if (m3) {
                method_setImplementation(m3, imp_implementationWithBlock(^BOOL(id _self) {
                                           (void) _self;
                                           YTNFixLog(@"supportsAdaptiveStreaming -> YES");
                                           return YES;
                                         }));
                YTNFixLog(@"hooked YTQualityManager supportsAdaptiveStreaming");
            }
            Method m4 = class_getClassMethod(qm, @selector(supportsAdaptiveStreaming));
            if (m4) {
                method_setImplementation(m4, imp_implementationWithBlock(^BOOL(id _self) {
                                           (void) _self;
                                           YTNFixLog(@"supportsAdaptiveStreaming(class) -> YES");
                                           return YES;
                                         }));
                YTNFixLog(@"hooked YTQualityManager supportsAdaptiveStreaming (class)");
            }
        }

        int numClasses = objc_getClassList(NULL, 0);
        if (numClasses > 0) {
            Class *classes = (Class *) malloc(sizeof(Class) * numClasses);
            numClasses = objc_getClassList(classes, numClasses);
            for (int i = 0; i < numClasses; i++) {
                Class c = classes[i];
                if (!c) continue;
                const char *name = class_getName(c);
                if (!name) continue;

                if (!(name[0] == 'Y' && name[1] == 'T')) continue;
                unsigned int mc = 0;
                Method *ml = class_copyMethodList(c, &mc);
                if (ml) {
                    for (unsigned int j = 0; j < mc; j++) {
                        SEL sel = method_getName(ml[j]);
                        const char *sn = sel_getName(sel);
                        if (!sn) continue;
                        if (strcmp(sn, "adaptiveQualityAllowedForVideo:") == 0) {
                            method_setImplementation(ml[j], imp_implementationWithBlock(^BOOL(id _self, id video) {
                                                       (void) _self; (void) video;
                                                       YTNFixLog(@"[%s adaptiveQualityAllowedForVideo:] -> YES", name);
                                                       return YES;
                                                     }));
                            YTNFixLog(@"hooked %s adaptiveQualityAllowedForVideo:", name);
                        } else if (strcmp(sn, "supportsAdaptiveStreaming") == 0) {
                            method_setImplementation(ml[j], imp_implementationWithBlock(^BOOL(id _self) {
                                                       (void) _self;
                                                       YTNFixLog(@"[%s supportsAdaptiveStreaming] -> YES", name);
                                                       return YES;
                                                     }));
                            YTNFixLog(@"hooked %s supportsAdaptiveStreaming", name);
                        } else if (strcmp(sn, "isIOS9") == 0 || strcmp(sn, "isIOS9OrNewer") == 0) {
                        }
                    }
                    free(ml);
                }
                unsigned int cmc = 0;
                Method *cml = class_copyMethodList(object_getClass(c), &cmc);
                if (cml) {
                    for (unsigned int j = 0; j < cmc; j++) {
                        SEL sel = method_getName(cml[j]);
                        const char *sn = sel_getName(sel);
                        if (!sn) continue;
                        if (strcmp(sn, "adaptiveQualityAllowedForVideo:") == 0) {
                            method_setImplementation(cml[j], imp_implementationWithBlock(^BOOL(id _self, id video) {
                                                       (void) _self; (void) video;
                                                       YTNFixLog(@"[%s +adaptiveQualityAllowedForVideo:] -> YES", name);
                                                       return YES;
                                                     }));
                            YTNFixLog(@"hooked %s +adaptiveQualityAllowedForVideo:", name);
                        } else if (strcmp(sn, "supportsAdaptiveStreaming") == 0) {
                            method_setImplementation(cml[j], imp_implementationWithBlock(^BOOL(id _self) {
                                                       (void) _self;
                                                       YTNFixLog(@"[%s +supportsAdaptiveStreaming] -> YES", name);
                                                       return YES;
                                                     }));
                            YTNFixLog(@"hooked %s +supportsAdaptiveStreaming", name);
                        }
                    }
                    free(cml);
                }
            }
            free(classes);
        }
    } @catch (NSException *e) {
        YTNFixLog(@"adaptive hook exc: %@", e);
    } @try {
        Class nsurl = objc_getClass("NSURL");
        if (nsurl) {
            Method m = class_getClassMethod(nsurl, @selector(URLWithString:));
            if (m) {
                YTNOriginalURLWithString = method_setImplementation(m, (IMP) YTNReplaceURLWithString);
                YTNFixLog(@"hooked NSURL URLWithString:");
            }
        }
    } @catch (NSException *e) {
    } @try {
        Class ai = objc_getClass("AVPlayerItem");
        if (ai) {
            Method m = class_getClassMethod(ai, @selector(playerItemWithURL:));
            if (m) {
                YTNOriginalPlayerItemWithURL = method_setImplementation(m, (IMP) YTNReplacePlayerItemWithURL);
                YTNFixLog(@"hooked AVPlayerItem playerItemWithURL:");
            }
            Method m2 = class_getClassMethod(ai, @selector(playerItemWithAsset:));
            if (m2) {
                YTNOriginalPlayerItemWithAsset = method_setImplementation(m2, (IMP) YTNReplacePlayerItemWithAsset);
                YTNFixLog(@"hooked AVPlayerItem playerItemWithAsset:");
            }
        }
    } @catch (NSException *e) {
    } @try {
        Class ai2 = objc_getClass("AVPlayerItem");
        if (ai2) {
            Method mi = class_getInstanceMethod(ai2, @selector(initWithURL:));
            if (mi) {
                YTNOriginalPlayerItemInitWithURL = method_setImplementation(mi, (IMP) YTNReplacePlayerItemInitWithURL);
                YTNFixLog(@"hooked AVPlayerItem initWithURL:");
            }
        }
    } @catch (NSException *e) {
    } @try {
        Class avp = objc_getClass("AVPlayer");
        if (avp) {
            Method m = class_getInstanceMethod(avp, @selector(replaceCurrentItemWithPlayerItem:));
            if (m) {
                YTNOriginalReplaceCurrentItem = method_setImplementation(m, (IMP) YTNReplaceReplaceCurrentItem);
                YTNFixLog(@"hooked AVPlayer replaceCurrentItemWithPlayerItem:");
            }
            Method m2 = class_getClassMethod(avp, @selector(playerWithURL:));
            if (m2) {
                YTNOriginalPlayerWithURL = method_setImplementation(m2, (IMP) YTNReplacePlayerWithURL);
                YTNFixLog(@"hooked AVPlayer playerWithURL:");
            }
            Method m3 = class_getInstanceMethod(avp, @selector(initWithURL:));
            if (m3) {
                YTNOriginalPlayerInitWithURL = method_setImplementation(m3, (IMP) YTNReplacePlayerInitWithURL);
                YTNFixLog(@"hooked AVPlayer initWithURL:");
            }
        }
    } @catch (NSException *e) {
    } @try {
        Class mp = objc_getClass("MPMoviePlayerController");
        if (mp) {
            Method m = class_getInstanceMethod(mp, @selector(setContentURL:));
            if (m) {
                YTNOriginalMPSetContentURL = method_setImplementation(m, (IMP) YTNReplaceMPSetContentURL);
                YTNFixLog(@"hooked MPMoviePlayerController setContentURL:");
            }
            Method m2 = class_getInstanceMethod(mp, @selector(initWithContentURL:));
            if (m2) {
                IMP orig = method_getImplementation(m2);
                method_setImplementation(
                    m2, imp_implementationWithBlock(^id(id _self, NSURL *url) {
                      @try {
                          if (url && YTNURLIsOursOrGoogle(url) && !YTNURLIsLocalHLS(url)) {
                              NSURL *hls = YTNLocalHLSURLForCurrentVideo();
                              if (hls) {
                                  YTNFixLog(@"MPMoviePlayer initWithContentURL -> localHLS");
                                  return ((id (*)(id, SEL, NSURL *)) orig)(_self, @selector(initWithContentURL:), hls);
                              }
                          }
                      } @catch (NSException *e) {
                      }
                      url = YTNMaybeSwapGoogleVideoURL(url, @"MPMoviePlayer initWithContentURL:");
                      return ((id (*)(id, SEL, NSURL *)) orig)(_self, @selector(initWithContentURL:), url);
                    }));
                YTNFixLog(@"hooked MPMoviePlayerController initWithContentURL:");
            }
        }
    } @catch (NSException *e) {
    } @try {
        Class ua = objc_getClass("AVURLAsset");
        if (ua) {
            Method m = class_getClassMethod(ua, @selector(URLAssetWithURL:options:));
            if (m) {
                YTNOriginalURLAssetWithURL = method_setImplementation(m, (IMP) YTNReplaceURLAssetWithURL);
                YTNFixLog(@"hooked AVURLAsset URLAssetWithURL:options:");
            }
        }
    } @catch (NSException *e) {
    } @try {
        Class ai3 = objc_getClass("AVPlayerItem");
        if (ai3) {
            Method m = class_getInstanceMethod(ai3, @selector(initWithAsset:));
            if (m) {
                YTNOriginalPlayerItemInitWithAsset =
                    method_setImplementation(m, (IMP) YTNReplacePlayerItemInitWithAsset);
                YTNFixLog(@"hooked AVPlayerItem initWithAsset:");
            }
        }
    } @catch (NSException *e) {
    } @try {
        Class avp2 = objc_getClass("AVPlayer");
        if (avp2) {
            Method m = class_getInstanceMethod(avp2, @selector(setPlayerItem:));
            if (m) {
                YTNOriginalSetPlayerItem = method_setImplementation(m, (IMP) YTNReplaceSetPlayerItem);
                YTNFixLog(@"hooked AVPlayer setPlayerItem:");
            } else {
                YTNFixLog(@"AVPlayer setPlayerItem: not found (replaceCurrentItem covers it)");
            }
        }
    } @catch (NSException *e) {
    }
}

__attribute__((constructor)) static void YTNInitialize(void) {
    @autoreleasepool {

        if (![[[NSBundle mainBundle] bundleIdentifier] isEqualToString:@"com.himais0giiiin.ytnine"]) {
            YTNFixLog(@"Bundle %@ no es YTNine, saliendo sin modificar nada.",
                      [[NSBundle mainBundle] bundleIdentifier]);
            return;
        }
        if (!YTNIsYTNineProcess()) return;
        YTNFixLogTruncate();
        YTNLock = [[NSObject alloc] init];
        YTNRefreshWaiters = [[NSMutableArray alloc] init];
        YTNCurrentVisitor();
        YTNInstallHooks();
        @try {
            [[NSNotificationCenter defaultCenter]
                addObserverForName:AVPlayerItemFailedToPlayToEndTimeNotification
                            object:nil
                             queue:nil
                        usingBlock:^(NSNotification *n) {
                          @try {
                              id it = [n object];
                              id asset = nil;
                              NSURL *u = nil;
                              NSError *err = nil;
                              @try {
                                  asset = [it performSelector:@selector(asset)];
                              } @catch (NSException *e2) {
                              } @try {
                                  u = (NSURL *) [asset performSelector:@selector(URL)];
                              } @catch (NSException *e3) {
                              } @try {
                                  err = (NSError *) [it performSelector:@selector(error)];
                              } @catch (NSException *e4) {
                              }
                              YTNFixLog(@"DIAG itemFailed url=%@ errDomain=%@ errCode=%ld errDesc=%@ userInfo=%@", u,
                                        [err domain], (long) [err code], [err localizedDescription], [err userInfo]);
                          } @catch (NSException *e) {
                              YTNFixLog(@"DIAG itemFailed exc %@", e);
                          }
                        }];
            [[NSNotificationCenter defaultCenter]
                addObserverForName:AVPlayerItemPlaybackStalledNotification
                            object:nil
                             queue:nil
                        usingBlock:^(NSNotification *n) {
                          @try {
                              id it = [n object];
                              id asset = nil;
                              NSURL *u = nil;
                              @try {
                                  asset = [it performSelector:@selector(asset)];
                              } @catch (NSException *e2) {
                              } @try {
                                  u = (NSURL *) [asset performSelector:@selector(URL)];
                              } @catch (NSException *e3) {
                              }
                              YTNFixLog(@"DIAG itemStalled url=%@", u);
                          } @catch (NSException *e) {
                          }
                        }];
            [[NSNotificationCenter defaultCenter]
                addObserverForName:MPMoviePlayerLoadStateDidChangeNotification
                            object:nil
                             queue:nil
                        usingBlock:^(NSNotification *n) {
                          @try {
                              YTNFixLog(@"DIAG mpLoadState obj=%@ userInfo=%@", [n object], [n userInfo]);
                          } @catch (NSException *e) {
                          }
                        }];
            [[NSNotificationCenter defaultCenter]
                addObserverForName:MPMoviePlayerPlaybackStateDidChangeNotification
                            object:nil
                             queue:nil
                        usingBlock:^(NSNotification *n) {
                          @try {
                              YTNFixLog(@"DIAG mpPlayState obj=%@ userInfo=%@", [n object], [n userInfo]);
                          } @catch (NSException *e) {
                          }
                        }];
            YTNFixLog(@"DIAG observers registered");
        } @catch (NSException *e) {
            YTNFixLog(@"DIAG observer reg exc: %@", e);
        }
        dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^{
          NSString *visitor = YTNCurrentVisitor();
          if (!visitor || [visitor length] < 100) YTNRequestRefresh(YES, nil);
        });
    }
}