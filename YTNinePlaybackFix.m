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
    return kYTNFixLogPath;
}

static void YTNFixLog(NSString *fmt, ...) {
    @autoreleasepool {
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
        FILE *f2 = fopen("/tmp/ytnine_fix.log", "a");
        if (f2) {
            fwrite([line UTF8String], 1, [line lengthOfBytesUsingEncoding:NSUTF8StringEncoding], f2);
            fclose(f2);
        }
        NSLog(@"%@", msg);
        [msg release];
        [df release];
    }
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
        [request setHTTPShouldHandleCookies:NO];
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
            [YTNLastVideoID release];
            YTNLastVideoID = [[videoId copy] retain];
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

static double YTNDoubleFromValue(id v) {
    if (!v) return 0.0;
    if ([v respondsToSelector:@selector(doubleValue)]) return [v doubleValue];
    if ([v isKindOfClass:[NSString class]]) return [(NSString *) v doubleValue];
    return 0.0;
}

static long long YTNLongLongFromValue(id v) {
    if (!v) return 0;
    if ([v respondsToSelector:@selector(longLongValue)]) return [v longLongValue];
    if ([v isKindOfClass:[NSString class]]) return (long long) [(NSString *) v longLongValue];
    return 0;
}

static double YTNDurationSecondsFromData(NSData *data, NSDictionary *format) {
    double dur = 0.0;
    if (format) {
        dur = YTNDoubleFromValue([format objectForKey:@"approxDurationMs"]) / 1000.0;
    }
    if (dur <= 0.0 && data) {
        @try {
            id obj = [NSJSONSerialization JSONObjectWithData:data options:0 error:(NSError **) 0];
            if ([obj isKindOfClass:[NSDictionary class]]) {
                id vd = ((NSDictionary *) obj)[@"videoDetails"];
                if ([vd isKindOfClass:[NSDictionary class]]) {
                    dur = YTNDoubleFromValue(((NSDictionary *) vd)[@"lengthSeconds"]);
                }
                if (dur <= 0.0) {
                    id sd = ((NSDictionary *) obj)[@"streamingData"];
                    if ([sd isKindOfClass:[NSDictionary class]]) {
                        NSArray *lists[2] = {((NSDictionary *) sd)[@"formats"], ((NSDictionary *) sd)[@"adaptiveFormats"]};
                        for (int li = 0; li < 2 && dur <= 0.0; li++) {
                            id list = lists[li];
                            if (![list isKindOfClass:[NSArray class]]) continue;
                            for (id item in (NSArray *) list) {
                                if (![item isKindOfClass:[NSDictionary class]]) continue;
                                double d = YTNDoubleFromValue(((NSDictionary *) item)[@"approxDurationMs"]) / 1000.0;
                                if (d > dur) dur = d;
                            }
                        }
                    }
                }
            }
        } @catch (NSException *e) {
        }
    }
    if (dur <= 0.0) dur = 1.0;
    return dur;
}

static NSDictionary *YTNFindFormatForItag(NSData *data, int targetItag) {
    if (!data || [data length] == 0) return nil;
    id obj = [NSJSONSerialization JSONObjectWithData:data options:0 error:(NSError **) 0];
    if (![obj isKindOfClass:[NSDictionary class]]) return nil;
    NSDictionary *sd = ((NSDictionary *) obj)[@"streamingData"];
    if (![sd isKindOfClass:[NSDictionary class]]) return nil;
    NSArray *lists[2] = {sd[@"formats"], sd[@"adaptiveFormats"]};
    NSDictionary *best = nil;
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
                id mt = f[@"mimeType"];
                if (![mt isKindOfClass:[NSString class]]) continue;
                NSString *mime = [(NSString *) mt lowercaseString];
                BOOL codecOK = NO;
                if (targetItag == 140) {
                    codecOK = [mime rangeOfString:@"audio/mp4"].location != NSNotFound
                              && [mime rangeOfString:@"mp4a"].location != NSNotFound;
                } else {
                    codecOK = [mime rangeOfString:@"video/mp4"].location != NSNotFound
                              && [mime rangeOfString:@"avc1"].location != NSNotFound;
                }
                if (!codecOK) continue;
                id url = f[@"url"];
                if ([url isKindOfClass:[NSString class]] && [(NSString *) url length] > 0) {
                    if (targetItag != 140) return f;
                    candCount++;
                    int sc = YTNScoreAudioFormat140(f);
                    if (sc > bestScore) {
                        bestScore = sc;
                        best = f;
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
    if (targetItag == 140 && best) {
        if (candCount > 1)
            YTNFixLog(@"audio140 pick candidates=%d score=%d name=%@ id=%@ default=%@ autoDub=%@", candCount, bestScore,
                      bestDisp, bestTid, bestDef, bestAutoDub);
        return best;
    }
    return nil;
}

static NSString *YTNFindURLForItag(NSData *data, int targetItag) {
    NSDictionary *f = YTNFindFormatForItag(data, targetItag);
    if (!f) return nil;
    id url = f[@"url"];
    if ([url isKindOfClass:[NSString class]] && [(NSString *) url length] > 0) return (NSString *) url;
    return nil;
}

static NSString *YTNItagsStringForList(id list) {
    if (![list isKindOfClass:[NSArray class]]) return nil;
    NSMutableString *out = [NSMutableString string];
    for (id item in (NSArray *) list) {
        if (![item isKindOfClass:[NSDictionary class]]) continue;
        id itag = ((NSDictionary *) item)[@"itag"];
        if (![itag respondsToSelector:@selector(intValue)]) continue;
        if ([out length] > 0) [out appendString:@","];
        [out appendFormat:@"%d", [itag intValue]];
    }
    return [out length] > 0 ? (NSString *) out : nil;
}

static void YTNLogPlayerItags(NSData *data, NSString *tag) {
    @try {
        if (!data || [data length] == 0) return;
        id obj = [NSJSONSerialization JSONObjectWithData:data options:0 error:(NSError **) 0];
        if (![obj isKindOfClass:[NSDictionary class]]) return;
        NSDictionary *sd = ((NSDictionary *) obj)[@"streamingData"];
        if (![sd isKindOfClass:[NSDictionary class]]) return;
        NSString *fmt = YTNItagsStringForList(sd[@"formats"]);
        NSString *adapt = YTNItagsStringForList(sd[@"adaptiveFormats"]);
        YTNFixLog(@"itags(%@) fmt=[%@] adapt=[%@]", tag, fmt ? fmt : @"-", adapt ? adapt : @"-");
    } @catch (NSException *e) {
    }
}

static NSDictionary *YTNFindNativeProg18(NSData *data) {
    NSDictionary *f = YTNFindFormatForItag(data, 18);
    if (!f) return nil;
    id mt = [f objectForKey:@"mimeType"];
    if (![mt isKindOfClass:[NSString class]]) return nil;
    NSString *mime = [(NSString *) mt lowercaseString];
    if ([mime rangeOfString:@"video/mp4"].location == NSNotFound) return nil;
    if ([mime rangeOfString:@"avc1"].location == NSNotFound) return nil;
    if ([mime rangeOfString:@"mp4a"].location == NSNotFound) return nil;
    id url = [f objectForKey:@"url"];
    if (![url isKindOfClass:[NSString class]] || [(NSString *) url length] == 0) return nil;
    return f;
}

static NSString *YTNFindHLSManifestUrl(NSData *data) {
    @try {
        id j = [NSJSONSerialization JSONObjectWithData:data options:0 error:nil];
        if ([j isKindOfClass:[NSDictionary class]]) {
            id sd = j[@"streamingData"];
            if ([sd isKindOfClass:[NSDictionary class]]) {
                id hls = sd[@"hlsManifestUrl"];
                if ([hls isKindOfClass:[NSString class]] && [(NSString *) hls length] > 0) {
                    return (NSString *) hls;
                }
            }
        }
    } @catch (NSException *e) {
    }
    return nil;
}

static BOOL YTNResponseUsable(NSData *data) {
    if (YTNFindNativeProg18(data)) return YES;
    if (YTNFindHLSManifestUrl(data)) return YES;
    return YTNFindURLForItag(data, 134) && YTNFindURLForItag(data, 140);
}

static BOOL YTNResponseHasNativePlayback(NSData *data) {
    if (YTNFindNativeProg18(data)) return YES;
    return NO;
}

static void YTNStoreProgForVideo(NSString *videoId, NSString *progURL) {
    if (!videoId || [videoId length] == 0) return;
    NSString *path = [NSString stringWithFormat:@"/tmp/ytn_%@_p.url", videoId];
    if ([progURL isKindOfClass:[NSString class]] && [progURL length] > 0) {
        [progURL writeToFile:path atomically:YES encoding:NSUTF8StringEncoding error:nil];
    } else {
        [[NSFileManager defaultManager] removeItemAtPath:path error:nil];
    }
}
static void YTNRangePair(NSDictionary *f, NSString *key, long long *start, long long *end, BOOL *ok) {
    *ok = NO;
    if (![f isKindOfClass:[NSDictionary class]]) return;
    id r = [f objectForKey:key];
    if (![r isKindOfClass:[NSDictionary class]]) return;
    long long s = YTNLongLongFromValue([r objectForKey:@"start"]);
    long long e = YTNLongLongFromValue([r objectForKey:@"end"]);
    if (e < s || s < 0) return;
    *start = s;
    *end = e;
    *ok = YES;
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
            NSString *audioSeg = [NSString stringWithFormat:@"http://127.0.0.1:8888/ytn_%@/audio", videoId];
            NSString *videoSeg = [NSString stringWithFormat:@"http://127.0.0.1:8888/ytn_%@/video", videoId];
            NSString *audio = nil;
            NSString *video = nil;
            long long vInitLen = (vInitE >= vInitS && vInitS >= 0) ? (vInitE - vInitS + 1) : 0;
            long long aInitLen = (aInitE >= aInitS && aInitS >= 0) ? (aInitE - aInitS + 1) : 0;
            long long vSegStart = vIdxE + 1;
            long long aSegStart = aIdxE + 1;
            long long vSegLen = (clenV > vSegStart && vIdxE > 0) ? (clenV - vSegStart) : 0;
            long long aSegLen = (clenA > aSegStart && aIdxE > 0) ? (clenA - aSegStart) : 0;
            if (vInitLen > 0 && vSegLen > 0 && aInitLen > 0 && aSegLen > 0) {
                video = [NSString
                    stringWithFormat:@"#EXTM3U\n#EXT-X-VERSION:7\n#EXT-X-TARGETDURATION:%d\n#EXT-X-MEDIA-SEQUENCE:0\n#"
                                     @"EXT-X-PLAYLIST-TYPE:VOD\n#EXT-X-MAP:URI=\"%@\",BYTERANGE=\"%lld@%lld\"\n#EXTINF:%.3f,\n#EXT-X-BYTERANGE:%lld@%lld\n%@\n#EXT-X-ENDLIST\n",
                                      target, videoSeg, vInitLen, vInitS, dur, vSegLen, vSegStart, videoSeg];
                audio = [NSString
                    stringWithFormat:@"#EXTM3U\n#EXT-X-VERSION:7\n#EXT-X-TARGETDURATION:%d\n#EXT-X-MEDIA-SEQUENCE:0\n#"
                                     @"EXT-X-PLAYLIST-TYPE:VOD\n#EXT-X-MAP:URI=\"%@\",BYTERANGE=\"%lld@%lld\"\n#EXTINF:%.3f,\n#EXT-X-BYTERANGE:%lld@%lld\n%@\n#EXT-X-ENDLIST\n",
                                      target, audioSeg, aInitLen, aInitS, dur, aSegLen, aSegStart, audioSeg];
                YTNFixLog(@"sub-playlists init+segment map v(init=%lld@%lld seg=%lld@%lld) a(init=%lld@%lld seg=%lld@%lld)",
                          vInitLen, vInitS, vSegLen, vSegStart, aInitLen, aInitS, aSegLen, aSegStart);
            } else if (clenA > 0 && clenV > 0) {
                audio = [NSString
                    stringWithFormat:@"#EXTM3U\n#EXT-X-VERSION:4\n#EXT-X-TARGETDURATION:%d\n#EXT-X-MEDIA-SEQUENCE:0\n#"
                                     @"EXT-X-PLAYLIST-TYPE:VOD\n#EXTINF:%.3f,\n#EXT-X-BYTERANGE:%lld@0\n%@\n#EXT-X-ENDLIST\n",
                                      target, dur, clenA, audioSeg];
                video = [NSString
                    stringWithFormat:@"#EXTM3U\n#EXT-X-VERSION:4\n#EXT-X-TARGETDURATION:%d\n#EXT-X-MEDIA-SEQUENCE:0\n#"
                                     @"EXT-X-PLAYLIST-TYPE:VOD\n#EXTINF:%.3f,\n#EXT-X-BYTERANGE:%lld@0\n%@\n#EXT-X-ENDLIST\n",
                                      target, dur, clenV, videoSeg];
                YTNFixLog(@"sub-playlists whole-file byterange v=%lld a=%lld", clenV, clenA);
            } else {
                audio = [NSString
                    stringWithFormat:@"#EXTM3U\n#EXT-X-VERSION:4\n#EXT-X-TARGETDURATION:%d\n#EXT-X-MEDIA-SEQUENCE:0\n#"
                                     @"EXT-X-PLAYLIST-TYPE:VOD\n#EXTINF:%.3f,\n%@\n#EXT-X-ENDLIST\n",
                                      target, dur, audioSeg];
                video = [NSString
                    stringWithFormat:@"#EXTM3U\n#EXT-X-VERSION:4\n#EXT-X-TARGETDURATION:%d\n#EXT-X-MEDIA-SEQUENCE:0\n#"
                                     @"EXT-X-PLAYLIST-TYPE:VOD\n#EXTINF:%.3f,\n%@\n#EXT-X-ENDLIST\n",
                                      target, dur, videoSeg];
                YTNFixLog(@"sub-playlists plain (no byterange)");
            }
            NSString *master =
                [NSString stringWithFormat:@"#EXTM3U\n#EXT-X-VERSION:4\n#EXT-X-MEDIA:TYPE=AUDIO,GROUP-ID=\"a\",NAME="
                                           @"\"audio\",DEFAULT=YES,AUTOSELECT=YES,URI=\"%@\"\n#EXT-X-STREAM-INF:"
                                           @"BANDWIDTH=800000,CODECS=\"avc1.4d401e,mp4a.40.2\",AUDIO=\"a\"\n%@\n",
                                           audioURL, videoURL];
            [audio writeToFile:audioPath atomically:YES encoding:NSUTF8StringEncoding error:nil];
            [video writeToFile:videoPath atomically:YES encoding:NSUTF8StringEncoding error:nil];
            [master writeToFile:masterPath atomically:YES encoding:NSUTF8StringEncoding error:nil];
            YTNFixLog(@"wrote local HLS master=%@ dur=%.3f vlen=%lld alen=%lld", masterPath, dur, clenV, clenA);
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
            if (bodyStart < hdrLen) {
                long long ahead = (long long) (hdrLen - bodyStart);
                if (YTNGVSendClient(fd, hdr + bodyStart, (size_t) ahead) < 0) {
                    YTNGVClose(&gv);
                    return;
                }
                bytes += ahead;
            }
            char buf[32768];
            BOOL clientGone = NO;
            long long nextMark = 1048576;
            for (;;) {
                @autoreleasepool {
                    long r = YTNGVRecv(&gv, buf, sizeof(buf));
                    if (r <= 0) break;
                    if (YTNGVSendClient(fd, buf, (size_t) r) < 0) {
                        clientGone = YES;
                        break;
                    }
                    bytes += (long long) r;
                    if (bytes >= nextMark) {
                        YTNFixLog(@"proxy progress %lld bytes", bytes);
                        nextMark += 4194304;
                    }
                }
            }
            YTNGVClose(&gv);
            if (clientGone) {
                YTNFixLog(@"proxy client closed http=%ld bytes=%lld", httpStatus, bytes);
            } else {
                YTNFixLog(@"proxy done http=%ld bytes=%lld", httpStatus, bytes);
            }
            return;
        }
    }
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
                    NSString *uprog = [urls count] > 5 ? [urls objectAtIndex:5] : nil;
                    if (![uprog isKindOfClass:[NSString class]] || [uprog length] == 0) uprog = nil;
                    NSString *hlsManifest = [urls count] > 13 ? [urls objectAtIndex:13] : nil;
                    if (![hlsManifest isKindOfClass:[NSString class]] || [hlsManifest length] == 0) hlsManifest = nil;
                    NSString *activeNow = YTNActiveVideoID();
                    if (activeNow && ![activeNow isEqualToString:videoId]) {
                        YTNFixLog(@"self-fetch discard stale result for %@ (active=%@)", videoId, activeNow);
                    } else {
                        @synchronized(YTNLock) {
                            if (u134) {
                                [YTNLastVideoURL134 release];
                                YTNLastVideoURL134 = [u134 copy];
                            }
                            if (u140) {
                                [YTNLastAudioURL140 release];
                                YTNLastAudioURL140 = [u140 copy];
                            }
                            [YTNLastProgURL18 release];
                            YTNLastProgURL18 = [uprog copy];
                            YTNCacheIsProvisional = NO;
                            if (!YTNLastVideoID) YTNLastVideoID = [videoId copy];
                        }
                        if (uprog) YTNStoreProgForVideo(videoId, uprog);
                        double dur = [(NSNumber *) [urls objectAtIndex:2] doubleValue];
                        long long clen134 = [(NSNumber *) [urls objectAtIndex:3] longLongValue];
                        long long clen140 = [(NSNumber *) [urls objectAtIndex:4] longLongValue];
                        BOOL hasNativeProg18 = (uprog != nil);
                        BOOL hasHLSManifest = (hlsManifest != nil);
                        if (!YTNIsiOS10OrLater() && !hasNativeProg18 && !hasHLSManifest) {
                            YTNFixLog(@"iOS<10: no native itag18 or hlsManifestUrl, skipping fMP4 injection to avoid AVPlayer crash");
                        } else if (u134 && u140) {
                            long long vInitS = [urls count] > 7 ? [[urls objectAtIndex:7] longLongValue] : -1;
                            long long vInitE = [urls count] > 8 ? [[urls objectAtIndex:8] longLongValue] : -1;
                            long long vIdxE = [urls count] > 9 ? [[urls objectAtIndex:9] longLongValue] : -1;
                            long long aInitS = [urls count] > 10 ? [[urls objectAtIndex:10] longLongValue] : -1;
                            long long aInitE = [urls count] > 11 ? [[urls objectAtIndex:11] longLongValue] : -1;
                            long long aIdxE = [urls count] > 12 ? [[urls objectAtIndex:12] longLongValue] : -1;
                            YTNWriteHLSForVideo(videoId, u134, u140, dur, clen134, clen140, vInitS, vInitE, vIdxE, aInitS, aInitE, aIdxE);
                        } else if (hasHLSManifest) {
                            YTNFixLog(@"using hlsManifestUrl for playback: %@", hlsManifest);
                        }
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
static BOOL YTNNormalizePlayerRequest(id request) {
    if (!YTNIsYTNineProcess()) return NO;
    @try {
        NSString *urlString = [(NSURL *) [request valueForKey:@"URL"] absoluteString];
        if (!urlString || [urlString rangeOfString:@"/youtubei/v1/player"].location == NSNotFound) return NO;
        NSDictionary *hdrs = nil;
        @try {
            hdrs = [(id) request allHTTPHeaderFields];
        } @catch (NSException *e) {
            hdrs = nil;
        }
        NSString *cn = hdrs ? [hdrs objectForKey:@"X-YouTube-Client-Name"] : nil;
        NSString *ua = hdrs ? [hdrs objectForKey:@"User-Agent"] : nil;
        NSString *vgid = hdrs ? [hdrs objectForKey:@"X-Goog-Visitor-Id"] : nil;
        NSData *body = [(NSMutableURLRequest *) request HTTPBody];
        YTNFixLog(@"normalize enter cn=%@ visitor=%@ body_len=%lu", cn, (vgid && [vgid length] > 0) ? @"YES" : @"NO", body ? (unsigned long) [body length] : 0);
        if ([cn isEqualToString:@"101"] ||
            (vgid && [vgid length] > 0)) {
            YTNFixLog(@"normalize skip: already visitor-normalized");
            return NO;
        }
        if (!body || [body length] == 0 || [body length] > 256 * 1024) {
            YTNFixLog(@"normalize skip: body vacio o grande");
            return NO;
        }
        id json = [NSJSONSerialization JSONObjectWithData:body options:0 error:(NSError **) 0];
        if (![json isKindOfClass:[NSDictionary class]]) return NO;
        NSString *videoId = json[@"videoId"];
        if (![videoId isKindOfClass:[NSString class]] || [videoId length] == 0) return NO;
        YTNMarkActiveVideo(videoId);
        NSString *visitor = YTNCurrentVisitor();
        if (!visitor) {
            visitor = YTNEnsureFreshVisitorSync() ? YTNCurrentVisitor() : nil;
        }
        if (!visitor) {
            YTNFixLog(@"normalize: no visitor available, passing original");
            return NO;
        }
        NSMutableDictionary *mutable = [NSMutableDictionary dictionary];
        [mutable setObject:videoId forKey:@"videoId"];
        NSMutableDictionary *client = [NSMutableDictionary dictionary];
        [client setObject:@"VISIONOS" forKey:@"clientName"];
        [client setObject:@"1.02" forKey:@"clientVersion"];
        [client setObject:@"Apple" forKey:@"deviceMake"];
        [client setObject:@"RealityDevice14,1" forKey:@"deviceModel"];
        [client setObject:@"visionOS" forKey:@"osName"];
        [client setObject:@"1.0.2.21O209" forKey:@"osVersion"];
        NSMutableDictionary *context = [NSMutableDictionary dictionary];
        [context setObject:client forKey:@"client"];
        [context setObject:visitor forKey:@"visitorData"];
        [mutable setObject:context forKey:@"context"];
        NSMutableDictionary *playbackContext = [NSMutableDictionary dictionary];
        NSMutableDictionary *contentPlaybackContext = [NSMutableDictionary dictionary];
        [contentPlaybackContext setObject:@"HTML5_PREF_WANTS" forKey:@"html5Preference"];
        [playbackContext setObject:contentPlaybackContext forKey:@"contentPlaybackContext"];
        [mutable setObject:playbackContext forKey:@"playbackContext"];
        NSString *newURLString = [urlString stringByReplacingOccurrencesOfString:@"youtubei.googleapis.com" withString:@"www.youtube.com"];
        if (![newURLString isEqualToString:urlString]) {
            [(NSMutableURLRequest *) request setURL:[NSURL URLWithString:newURLString]];
        }
        NSData *newBody = [NSJSONSerialization dataWithJSONObject:mutable options:0 error:(NSError **) 0];
        if (!newBody || [newBody length] == 0 || [newBody length] > 256 * 1024) return NO;
        [(NSMutableURLRequest *) request setHTTPBody:newBody];
        NSDictionary *cleanHeaders = [NSDictionary dictionaryWithObjectsAndKeys:
                                      kYTNVisionOSUserAgent, @"User-Agent",
                                      @"101", @"X-YouTube-Client-Name",
                                      @"1.02", @"X-YouTube-Client-Version",
                                      visitor, @"X-Goog-Visitor-Id",
                                      @"application/json", @"Content-Type",
                                      @"es", @"Accept-Language",
                                      nil];
        [(NSMutableURLRequest *) request setAllHTTPHeaderFields:cleanHeaders];
        [(NSMutableURLRequest *) request setHTTPShouldHandleCookies:NO];
        [(NSMutableURLRequest *) request setValue:nil forHTTPHeaderField:@"Cookie"];
        YTNFixLog(@"normalized player request videoId=%@ (VISIONOS dataTask path, cookies off)", videoId);
        return YES;
    } @catch (NSException *e) {
        YTNFixLog(@"normalize exc: %@", e);
    }
    return NO;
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

static void YTNReplaceSendAsync(id self, SEL _cmd, id request, NSOperationQueue *queue,
                                void (^handler)(id, NSData *, NSError *)) {
    void (^wrapped)(NSURLResponse *, NSData *, NSError *) = nil;
    if (handler && YTNIsYTNineProcess()) {
        NSString *url = [[request URL] absoluteString];
        if (url && [url rangeOfString:@"/youtubei/v1/player"].location != NSNotFound) {
            YTNNormalizePlayerRequest(request);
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
    if ([url rangeOfString:@"/youtubei/v1/player"].location != NSNotFound) {
        YTNNormalizePlayerRequest(request);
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
            NSString *videoId = nil;
            id j = nil;
            NSData *origBody = [(NSURLRequest *) request HTTPBody];
            if (origBody) {
                j = [NSJSONSerialization JSONObjectWithData:origBody options:0 error:nil];
                if ([j isKindOfClass:[NSDictionary class]]) videoId = j[@"videoId"];
                if (![videoId isKindOfClass:[NSString class]] || [videoId length] == 0) videoId = nil;
            }
            if (videoId) {
                NSString *cn = nil;
                @try {
                    NSDictionary *ctx = [j objectForKey:@"context"];
                    NSDictionary *cl = [ctx objectForKey:@"client"];
                    cn = [cl objectForKey:@"clientName"];
                } @catch (NSException *e) {
                }
                YTNFixLog(@"dataTask player request video=%@ client=%@", videoId,
                          [cn isKindOfClass:[NSString class]] ? cn : @"?");
                NSString *visitor = YTNCurrentVisitor();
                if (!visitor) visitor = YTNEnsureFreshVisitorSync() ? YTNCurrentVisitor() : nil;
                if (visitor) {
                    @try {
                        id warmReq = [NSClassFromString(@"NSMutableURLRequest")
                            requestWithURL:[NSURL URLWithString:@"https://www.youtube.com/"]
                            cachePolicy:NSURLRequestReloadIgnoringLocalCacheData timeoutInterval:10.0];
                        [warmReq setHTTPShouldHandleCookies:YES];
                        [NSClassFromString(@"NSURLConnection") sendSynchronousRequest:warmReq returningResponse:nil error:nil];
                    } @catch (NSException *e) {
                    }
                    NSData *fetched = nil;
                    BOOL hasNativeV0 = NO;
                    BOOL loginRequired = NO;
                    if (!YTNIsiOS10OrLater()) {
                        fetched = YTNSelfFetchData(videoId, visitor, 4);
                        YTNLogPlayerItags(fetched, @"IOS");
                        hasNativeV0 = YTNResponseHasNativePlayback(fetched);
                        if (!hasNativeV0) {
                            YTNFixLog(@"self-fetch IOS failed, falling back to VISIONOS");
                            fetched = YTNSelfFetchData(videoId, visitor, 0);
                            YTNLogPlayerItags(fetched, @"VISIONOS");
                            hasNativeV0 = YTNResponseHasNativePlayback(fetched);
                        }
                        if (!hasNativeV0) {
                            YTNFixLog(@"self-fetch VISIONOS failed, falling back to ANDROID");
                            NSData *f2 = YTNSelfFetchData(videoId, visitor, 1);
                            YTNLogPlayerItags(f2, @"ANDROID");
                            BOOL hasNativeV1 = YTNResponseHasNativePlayback(f2);
                            if (f2 && hasNativeV1) {
                                fetched = f2;
                                hasNativeV0 = YES;
                            }
                        }
                        if (!hasNativeV0) {
                            YTNFixLog(@"self-fetch ANDROID failed, falling back to MWEB");
                            NSData *f5 = YTNSelfFetchData(videoId, visitor, 5);
                            YTNLogPlayerItags(f5, @"MWEB");
                            BOOL hasNativeV5 = YTNResponseHasNativePlayback(f5);
                            if (f5 && hasNativeV5) {
                                fetched = f5;
                                hasNativeV0 = YES;
                            }
                        }
                        if (!hasNativeV0) {
                            YTNFixLog(@"self-fetch MWEB failed, falling back to WEB");
                            NSData *f6 = YTNSelfFetchData(videoId, visitor, 6);
                            YTNLogPlayerItags(f6, @"WEB");
                            BOOL hasNativeV6 = YTNResponseHasNativePlayback(f6);
                            if (f6 && hasNativeV6) {
                                fetched = f6;
                                hasNativeV0 = YES;
                            }
                        }
                    } else {
                        fetched = YTNSelfFetchData(videoId, visitor, 0);
                        YTNLogPlayerItags(fetched, @"VISIONOS");
                        @try {
                            id jf = [NSJSONSerialization JSONObjectWithData:fetched options:0 error:nil];
                            if ([jf isKindOfClass:[NSDictionary class]]) {
                                id ps = jf[@"playabilityStatus"];
                                if ([ps isKindOfClass:[NSDictionary class]]) {
                                    NSString *st = ps[@"status"];
                                    if ([st isKindOfClass:[NSString class]] && [st isEqualToString:@"LOGIN_REQUIRED"]) loginRequired = YES;
                                }
                            }
                        } @catch (NSException *e) {
                        }
                        hasNativeV0 = YTNResponseHasNativePlayback(fetched);
                        if (!hasNativeV0) {
                            NSData *f2 = YTNSelfFetchData(videoId, visitor, 1);
                            YTNLogPlayerItags(f2, @"ANDROID");
                            BOOL hasNativeV1 = YTNResponseHasNativePlayback(f2);
                            if (f2 && hasNativeV1) {
                                fetched = f2;
                                hasNativeV0 = YES;
                            }
                        }
                        if (!hasNativeV0) {
                            NSData *f4 = YTNSelfFetchData(videoId, visitor, 4);
                            YTNLogPlayerItags(f4, @"IOS");
                            BOOL hasNativeV4 = YTNResponseHasNativePlayback(f4);
                            if (f4 && hasNativeV4) {
                                fetched = f4;
                                hasNativeV0 = YES;
                            }
                        }
                        if (!hasNativeV0) {
                            NSData *f5 = YTNSelfFetchData(videoId, visitor, 5);
                            YTNLogPlayerItags(f5, @"MWEB");
                            BOOL hasNativeV5 = YTNResponseHasNativePlayback(f5);
                            if (f5 && hasNativeV5) {
                                fetched = f5;
                                hasNativeV0 = YES;
                            }
                        }
                        if (!hasNativeV0) {
                            NSData *f6 = YTNSelfFetchData(videoId, visitor, 6);
                            YTNLogPlayerItags(f6, @"WEB");
                            BOOL hasNativeV6 = YTNResponseHasNativePlayback(f6);
                            if (f6 && hasNativeV6) {
                                fetched = f6;
                                hasNativeV0 = YES;
                            }
                        }
                    }
                    BOOL hasNativePlayback = hasNativeV0;
                    if (!hasNativePlayback && !YTNIsiOS10OrLater()) {
                        YTNFixLog(@"iOS<10: no native itag18 or hlsManifestUrl found in any client, skipping injection to avoid AVPlayer crash");
                    } else if (!hasNativePlayback && !YTNResponseUsable(fetched)) {
                        NSData *f5 = YTNSelfFetchAuthenticated(request, YES);
                        YTNLogPlayerItags(f5, @"SESSION-IOS");
                        if (YTNResponseUsable(f5)) fetched = f5;
                    }
                    if (!hasNativePlayback && !YTNResponseUsable(fetched) && loginRequired) {
                        YTNFixLog(@"self-fetch anonymous bot-wall, retrying with YTNine session headers");
                        NSData *f3 = YTNSelfFetchAuthenticated(request, NO);
                        YTNLogPlayerItags(f3, @"SESSION");
                        if (YTNResponseUsable(f3)) fetched = f3;
                        if (!YTNResponseUsable(fetched)) {
                            NSData *f4 = YTNSelfFetchAuthenticated(request, YES);
                            YTNLogPlayerItags(f4, @"SESSION-IOS2");
                            if (YTNResponseUsable(f4)) fetched = f4;
                        }
                    }
                    if ((hasNativePlayback || YTNResponseUsable(fetched)) && (YTNIsiOS10OrLater() || hasNativePlayback)) {
                        YTNFixLog(@"dataTask self-fetch OK for %@ (%lu bytes)", videoId, (unsigned long) [fetched length]);
                        NSData *injected = YTNMaybeInjectLocalHLS(fetched);
                        NSURL *u2 = [NSURL URLWithString:url];
                        NSHTTPURLResponse *resp2 = [[[NSClassFromString(@"NSHTTPURLResponse") alloc]
                            initWithURL:u2 statusCode:200 HTTPVersion:@"HTTP/1.1"
                            headerFields:[NSDictionary dictionary]] autorelease];
                        handler(injected, resp2, nil);
                        return nil;
                    }
                    YTNFixLog(@"dataTask self-fetch sin prog18/134/140, fallback al flujo original");
                } else {
                    YTNFixLog(@"dataTask: sin visitor, fallback al flujo original");
                }
            }
            YTNFixLog(@"dataTask OUTGOING: URL=%@", url);
            wrapped = ^(NSData *data, id response, NSError *error) {
              YTNFixLog(@"dataTask completion: response=%p data_len=%lu error=%@", response,
                        data ? (unsigned long) [data length] : 0, error);
              YTNInspectPlayerResponse(response, data);
              NSData *injected = YTNMaybeInjectLocalHLS(data);
              handler(injected, response, error);
            };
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
        YTNLogC("YTNinePlaybackFix 1.0.26 loaded");
        YTNCurrentVisitor();
        YTNInstallHooks();
    }
}