#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#import <objc/message.h>
#import <dlfcn.h>

static NSString *const kYTNFixLogPath = @"/var/mobile/ytnine_fix.log";
static NSString *const kYTNVisitorKey = @"YTNineVisitorData";
static NSString *const kYTNAndroidVersion = @"19.09.37";
static NSString *const kYTNAndroidUserAgent = @"com.google.android.youtube/19.09.37 (Linux; U; Android 14) gzip";
static NSString *const kYTNVisionOSUserAgent = @"com.google.ios.youtube/19.09.37 (iPhone; U; CPU iOS 17_0 like Mac OS X)";

static int YTNFixLogTruncateMaxLines = 10000;

typedef void (^YTNRefreshCompletion)(BOOL success);

static NSObject *YTNLock;
static NSMutableSet *YTNHookedMethods;
static dispatch_once_t YTNBundleGateOnce;
static BOOL YTNBundleGateResult;
static NSString *YTNLastVideoURL134 = nil;
static NSString *YTNLastAudioURL140 = nil;
static NSString *YTNLastVideoID = nil;
static NSString *YTNVisitor = nil;
static BOOL YTNCacheIsProvisional = NO;
static BOOL YTNVisitor403RefreshInFlight = NO;
static BOOL YTNVisitor403RefreshResult = NO;
static NSString *YTNSelfFetchInFlight = nil;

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
static void YTNReplaceSendAsync(id self, SEL _cmd, id request, NSOperationQueue *queue, void (^handler)(id, NSData *, NSError *));
static NSData *YTNReplaceSendSync(id self, SEL _cmd, id request, id *responsePtr, NSError **errorPtr);
static id YTNReplaceDataTaskCompletion(id self, SEL _cmd, id request, void (^handler)(NSData *, NSURLResponse *, NSError *));
static id YTNReplaceInitWithRequestDelegateHook(id self, SEL _cmd, id request, id delegate);
static id YTNReplaceInitWithRequestDelegateStartHook(id self, SEL _cmd, id request, id delegate, BOOL startImmediately);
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
static BOOL YTNIsYTNineProcess(void);
static BOOL YTNIsIOS6(void);
static inline NSString *YTNVisitorInJSONObject(id json, NSUInteger depth);
static BOOL YTNValidVisitor(NSString *visitor);
static NSString *YTNCurrentVisitor(void);
static BOOL YTNStoreVisitor(NSString *visitor);
static void YTNInvalidateVisitor(void);
static void YTNFetchVisitor(void);
static BOOL YTNFetchVisitorNow(void);
static BOOL YTNEnsureFreshVisitorSync(void);
static BOOL YTNRenewVisitorForGoogleVideo403(NSString *srcURL);
static void YTNMarkActiveVideo(NSString *videoId);
static void YTNInspectPlayerResponse(id response, NSData *data);
static BOOL YTNLocalHLSEnsureServer(void);
static void YTNReplaceSetBody(id self, SEL _cmd, NSData *body);
static void YTNReplaceSendAsync(id self, SEL _cmd, id request, NSOperationQueue *queue, void (^handler)(id, NSData *, NSError *));
static NSData *YTNReplaceSendSync(id self, SEL _cmd, id request, id *responsePtr, NSError **errorPtr);
static id YTNReplaceDataTaskCompletion(id self, SEL _cmd, id request, void (^handler)(NSData *, NSURLResponse *, NSError *));
static id YTNReplaceInitWithRequestDelegateHook(id self, SEL _cmd, id request, id delegate);
static id YTNReplaceInitWithRequestDelegateStartHook(id self, SEL _cmd, id request, id delegate, BOOL startImmediately);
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
static BOOL YTNIsYTNineProcess(void);
static BOOL YTNIsIOS6(void);

static id (*YTNOriginalSendSynchronousRequest)(id, SEL, id, id *, id *);
static void (*YTNOriginalSendAsync)(id, SEL, id, NSOperationQueue *, void (^)(id, NSData *, NSError *));
static id (*YTNOriginalDataTaskCompletion)(id, SEL, id, void (^)(NSData *, NSURLResponse *, NSError *));
static id (*YTNOriginalInitWithRequestDelegate)(id, SEL, id, id);
static id (*YTNOriginalInitWithRequestDelegateStart)(id, SEL, id, id, BOOL);
static void (*YTNOriginalConnectionDidReceiveData)(id, SEL, id, NSData *);
static void (*YTNOriginalConnectionDidFinishLoading)(id, SEL, id);
static void (*YTNOriginalConnectionDidFailWithError)(id, SEL, id, NSError *);

static inline double YTNTimeoutForCurrentDevice(double baseTimeout) {
    if (YTNIsIOS6()) return baseTimeout * 2.5;
    return baseTimeout;
}

static inline dispatch_queue_t YTNNetworkQueue(void) {
    static dispatch_queue_t queue;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        queue = dispatch_queue_create("com.nir.ytnine.network", DISPATCH_QUEUE_CONCURRENT);
    });
    return queue;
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
    if ([lines count] > YTNFixLogTruncateMaxLines) {
        NSArray *trimmed = [lines subarrayWithRange:NSMakeRange([lines count] - YTNFixLogTruncateMaxLines, YTNFixLogTruncateMaxLines)];
        NSString *out = [trimmed componentsJoinedByString:@"\n"];
        [out writeToFile:kYTNFixLogPath atomically:YES encoding:NSUTF8StringEncoding error:nil];
    }
}

static void YTNFinishRefresh(BOOL success) {
    YTNFixLog(@"visitor refresh %@", success ? @"succeeded" : @"failed");
}

static void YTNRequestRefresh(BOOL force, void (^completion)(BOOL)) {
    if (!force && YTNCurrentVisitor()) {
        if (completion) completion(YES);
        return;
    }
    YTNFetchVisitor();
    if (completion) completion(YES);
}

static void YTNFetchVisitor(void) {
    dispatch_async(YTNNetworkQueue(), ^{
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
            timeoutInterval:YTNTimeoutForCurrentDevice(15.0)];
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
    dispatch_async(YTNNetworkQueue(), ^{
        result = YTNFetchVisitorNow();
        dispatch_semaphore_signal(sema);
    });
    dispatch_time_t timeout = dispatch_time(DISPATCH_TIME_NOW, (int64_t)(YTNTimeoutForCurrentDevice(20.0) * NSEC_PER_SEC));
    if (dispatch_semaphore_wait(sema, timeout) != 0) {
        YTNFixLog(@"YTNEnsureFreshVisitorSync timeout");
    }
    return result;
}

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
                NSDictionary *sig = fmt[@"signatureCipher"];
                if (![sig isKindOfClass:[NSString class]]) sig = fmt[@"url"];
                if ([sig isKindOfClass:[NSString class]]) u134 = sig;
            } else if (itag == 140) {
                NSDictionary *sig = fmt[@"signatureCipher"];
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

static BOOL YTNLocalHLSEnsureServer(void) { return YES; }

static void YTNReplaceSetBody(id self, SEL _cmd, NSData *body) {
    if (!body || [body length] == 0) {
        if (YTNOriginalSendSynchronousRequest) YTNOriginalSendSynchronousRequest(self, _cmd, body, nil, nil);
        return;
    }
    id json = [NSJSONSerialization JSONObjectWithData:body options:0 error:nil];
    if (![json isKindOfClass:[NSDictionary class]]) {
        if (YTNOriginalSendSynchronousRequest) YTNOriginalSendSynchronousRequest(self, _cmd, body, nil, nil);
        return;
    }
    NSString *videoId = json[@"videoId"];
    if (![videoId isKindOfClass:[NSString class]] || [videoId length] == 0) {
        if (YTNOriginalSendSynchronousRequest) YTNOriginalSendSynchronousRequest(self, _cmd, body, nil, nil);
        return;
    }
    BOOL shouldFetch = NO;
    YTNMarkActiveVideo(videoId);
    @synchronized(YTNLock) {
        if (!YTNLastVideoURL134 || !YTNLastAudioURL140) shouldFetch = YES;
    }
    if (shouldFetch) {
        NSString *vidCopy = [[videoId copy] autorelease];
        dispatch_async(YTNNetworkQueue(), ^{
            YTNFetchAdaptiveAndInject(vidCopy);
        });
    }
    NSString *visitor = YTNCurrentVisitor();
    if (!visitor) {
        visitor = YTNEnsureFreshVisitorSync() ? YTNCurrentVisitor() : nil;
    }
    if (!visitor) {
        YTNFixLog(@"setHTTPBody: no visitor available, passing original");
        if (YTNOriginalSendSynchronousRequest) YTNOriginalSendSynchronousRequest(self, _cmd, body, nil, nil);
        return;
    }
    if ([json isKindOfClass:[NSDictionary class]]) {
        NSMutableDictionary *mutable = [json mutableCopy];
        NSDictionary *client = [NSDictionary dictionaryWithObjectsAndKeys:
            @"ANDROID", @"clientName",
            kYTNAndroidVersion, @"clientVersion",
            [NSNumber numberWithInt:34], @"androidSdkVersion",
            @"MOBILE", @"platform",
            visitor, @"visitorData",
            nil];
        mutable[@"context"] = client;
        NSData *newBody = [NSJSONSerialization dataWithJSONObject:mutable options:0 error:nil];
        if (newBody && [newBody length] > 0) {
            YTNFixLog(@"setHTTPBody: injected ANDROID visitor for %@", videoId);
            if (YTNOriginalSendSynchronousRequest) YTNOriginalSendSynchronousRequest(self, _cmd, newBody, nil, nil);
            return;
        }
    }
    if (YTNOriginalSendSynchronousRequest) YTNOriginalSendSynchronousRequest(self, _cmd, body, nil, nil);
}

static void YTNReplaceSendAsync(id self, SEL _cmd, id request, NSOperationQueue *queue, void (^handler)(id, NSData *, NSError *)) {
    if (YTNOriginalSendAsync) YTNOriginalSendAsync(self, _cmd, request, queue, handler);
}

static NSData *YTNReplaceSendSync(id self, SEL _cmd, id request, id *responsePtr, NSError **errorPtr) {
    NSURL *url = [request URL];
    if (![url isKindOfClass:[NSURL class]] || !YTNURLIsOursOrGoogle(url)) {
        return YTNOriginalSendSynchronousRequest ? YTNOriginalSendSynchronousRequest(self, _cmd, request, responsePtr, errorPtr) : nil;
    }
    NSError *err = nil;
    id response = nil;
    NSData *data = YTNOriginalSendSynchronousRequest ? YTNOriginalSendSynchronousRequest(self, _cmd, request, &response, &err) : nil;
    if (err) {
        YTNFixLog(@"sendSync error code=%ld", (long)[err code]);
        if (errorPtr) *errorPtr = err;
    } else {
        YTNFixLog(@"sendSync completion: response=%p data_len=%lu", response, (unsigned long)[data length]);
    }
    if (responsePtr) *responsePtr = response;
    if (errorPtr && !err) *errorPtr = nil;
    return data;
}

static id YTNReplaceDataTaskCompletion(id self, SEL _cmd, id request, void (^handler)(NSData *, NSURLResponse *, NSError *)) {
    void (^wrappedHandler)(NSData *, NSURLResponse *, NSError *) = ^(NSData *data, NSURLResponse *resp, NSError *err) {
        if (err) {
            YTNFixLog(@"dataTask completion: response=%p data_len=%lu error=%@", resp, (unsigned long)[data length], err);
        } else {
            YTNFixLog(@"dataTask completion: response=%p data_len=%lu", resp, (unsigned long)[data length]);
        }
        if (handler) handler(data, resp, err);
    };
    if (YTNOriginalDataTaskCompletion) return YTNOriginalDataTaskCompletion(self, _cmd, request, wrappedHandler);
    return nil;
}

static id YTNReplaceInitWithRequestDelegateHook(id self, SEL _cmd, id request, id delegate) {
    if (YTNOriginalInitWithRequestDelegate) return YTNOriginalInitWithRequestDelegate(self, _cmd, request, delegate);
    return nil;
}

static id YTNReplaceInitWithRequestDelegateStartHook(id self, SEL _cmd, id request, id delegate, BOOL startImmediately) {
    if (YTNOriginalInitWithRequestDelegateStart) return YTNOriginalInitWithRequestDelegateStart(self, _cmd, request, delegate, startImmediately);
    return nil;
}

static void YTNReplaceConnectionDidReceiveData(id delegate, SEL _cmd, id connection, NSData *data) {
    if (YTNOriginalConnectionDidReceiveData) YTNOriginalConnectionDidReceiveData(delegate, _cmd, connection, data);
}

static void YTNReplaceConnectionDidFinishLoading(id delegate, SEL _cmd, id connection) {
    if (YTNOriginalConnectionDidFinishLoading) YTNOriginalConnectionDidFinishLoading(delegate, _cmd, connection);
}

static void YTNReplaceConnectionDidFailWithError(id delegate, SEL _cmd, id connection, NSError *error) {
    if (YTNOriginalConnectionDidFailWithError) YTNOriginalConnectionDidFailWithError(delegate, _cmd, connection, error);
}

static void YTNHookYTHTTPTaskDirect(void) {
    Class cls = NSClassFromString(@"YTHTTPTask");
    if (!cls) return;
    Method m = class_getInstanceMethod(cls, @selector(sendSynchronousRequest:returningResponse:error:));
    if (m) YTNHookMethod(cls, @selector(sendSynchronousRequest:returningResponse:error:), (IMP)YTNReplaceSendSync, (void **)&YTNOriginalSendSynchronousRequest);
    m = class_getInstanceMethod(cls, @selector(sendAsyncRequest:queue:completionHandler:));
    if (m) YTNHookMethod(cls, @selector(sendAsyncRequest:queue:completionHandler:), (IMP)YTNReplaceSendAsync, (void **)&YTNOriginalSendAsync);
    m = class_getInstanceMethod(cls, @selector(dataTaskWithRequest:completionHandler:));
    if (m) YTNHookMethod(cls, @selector(dataTaskWithRequest:completionHandler:), (IMP)YTNReplaceDataTaskCompletion, (void **)&YTNOriginalDataTaskCompletion);
}

static void YTNInstallHooks(void) {
    YTNHookYTHTTPTaskDirect();
    Class connCls = NSClassFromString(@"NSURLConnection");
    if (connCls) {
        Method m = class_getInstanceMethod(connCls, @selector(sendSynchronousRequest:returningResponse:error:));
        if (m) YTNHookMethod(connCls, @selector(sendSynchronousRequest:returningResponse:error:), (IMP)YTNReplaceSendSync, (void **)&YTNOriginalSendSynchronousRequest);
        m = class_getInstanceMethod(connCls, @selector(sendAsyncRequest:queue:completionHandler:));
        if (m) YTNHookMethod(connCls, @selector(sendAsyncRequest:queue:completionHandler:), (IMP)YTNReplaceSendAsync, (void **)&YTNOriginalSendAsync);
        m = class_getInstanceMethod(connCls, @selector(initWithRequest:delegate:));
        if (m) YTNHookMethod(connCls, @selector(initWithRequest:delegate:), (IMP)YTNReplaceInitWithRequestDelegateHook, (void **)&YTNOriginalInitWithRequestDelegate);
        m = class_getInstanceMethod(connCls, @selector(initWithRequest:delegate:startImmediately:));
        if (m) YTNHookMethod(connCls, @selector(initWithRequest:delegate:startImmediately:), (IMP)YTNReplaceInitWithRequestDelegateStartHook, (void **)&YTNOriginalInitWithRequestDelegateStart);
    }
    Class sessionCls = NSClassFromString(@"NSURLSession");
    if (sessionCls) {
        Method m = class_getInstanceMethod(sessionCls, @selector(dataTaskWithRequest:completionHandler:));
        if (m) YTNHookMethod(sessionCls, @selector(dataTaskWithRequest:completionHandler:), (IMP)YTNReplaceDataTaskCompletion, (void **)&YTNOriginalDataTaskCompletion);
    }
    Class connDelCls = NSClassFromString(@"NSURLConnectionDelegate");
    if (connDelCls) {
        Method m = class_getInstanceMethod(connDelCls, @selector(connection:didReceiveData:));
        if (m) YTNHookMethod(connDelCls, @selector(connection:didReceiveData:), (IMP)YTNReplaceConnectionDidReceiveData, (void **)&YTNOriginalConnectionDidReceiveData);
        m = class_getInstanceMethod(connDelCls, @selector(connectionDidFinishLoading:));
        if (m) YTNHookMethod(connDelCls, @selector(connectionDidFinishLoading:), (IMP)YTNReplaceConnectionDidFinishLoading, (void **)&YTNOriginalConnectionDidFinishLoading);
        m = class_getInstanceMethod(connDelCls, @selector(connection:didFailWithError:));
        if (m) YTNHookMethod(connDelCls, @selector(connection:didFailWithError:), (IMP)YTNReplaceConnectionDidFailWithError, (void **)&YTNOriginalConnectionDidFailWithError);
    }
    YTNHookYTHTTPTaskDirect();
}

static NSString *YTNHookedMethodKey(Class cls, SEL sel, BOOL isClassMethod) {
    return [NSString stringWithFormat:@"%s%s%c", class_getName(cls), isClassMethod ? "+" : "-", sel_getName(sel)[0]];
}

static BOOL YTNSafeHookMethod(Class cls, SEL sel, BOOL isClassMethod, IMP newImp, void *oldImp) {
    NSString *key = YTNHookedMethodKey(cls, sel, isClassMethod);
    @synchronized(YTNHookedMethods) {
        if ([YTNHookedMethods containsObject:key]) return NO;
        [YTNHookedMethods addObject:key];
    }
    return class_replaceMethod(cls, sel, newImp, method_getTypeEncoding(class_getInstanceMethod(cls, sel))) != NULL;
}

static BOOL YTNHookMethod(Class cls, SEL sel, IMP newImp, void *oldImp) {
    return YTNSafeHookMethod(cls, sel, NO, newImp, oldImp);
}

static BOOL YTNHookClassMethod(Class cls, SEL sel, IMP newImp, void *oldImp) {
    return YTNSafeHookMethod(cls, sel, YES, newImp, oldImp);
}

static id YTNBuildCompositionItem(void) { return nil; }

static BOOL YTNURLIsOursOrGoogle(NSURL *url) {
    if (![url isKindOfClass:[NSURL class]]) return NO;
    NSString *host = [url host];
    if (!host) return NO;
    if ([host hasSuffix:@"youtube.com"] || [host hasSuffix:@"youtubei.googleapis.com"] || [host hasSuffix:@"googlevideo.com"]) return YES;
    return NO;
}

static BOOL YTNIsYTNineProcess(void) {
    NSString *bundleId = [[NSBundle mainBundle] bundleIdentifier];
    if (!bundleId) return NO;
    return [bundleId isEqualToString:@"com.himais0giiiin.ytnine"];
}

static BOOL YTNIsIOS6(void) {
    static BOOL checked = NO;
    static BOOL isIOS6 = NO;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        NSString *sysVer = [[UIDevice currentDevice] systemVersion];
        isIOS6 = [sysVer hasPrefix:@"6."];
    });
    return isIOS6;
}

__attribute__((constructor))
static void YTNConstructor(void) {
    @autoreleasepool {
        if (!YTNIsYTNineProcess()) return;
        YTNLock = [[NSObject alloc] init];
        YTNHookedMethods = [[NSMutableSet alloc] init];
        YTNFixLog(@"YTNinePlaybackFix v1.0.18 constructor: bundle=%@ pid=%d iOS6=%d", [[NSBundle mainBundle] bundleIdentifier], getpid(), YTNIsIOS6());
        if (!YTNIsYTNineProcess()) return;
        dispatch_async(YTNNetworkQueue(), ^{
            YTNRequestRefresh(YES, nil);
        });
        YTNInstallHooks();
    }
}