// Independent control and observer for the disposable Mac runner.
#import <AppKit/AppKit.h>
#import <CoreGraphics/CoreGraphics.h>

@interface CGVirtualDisplayDescriptor : NSObject
@property(copy) NSString *name;
@property(strong) dispatch_queue_t queue;
@property unsigned int maxPixelsWide, maxPixelsHigh, vendorID, productID, serialNum, serialNumber;
@property CGSize sizeInMillimeters;
@property CGPoint whitePoint, redPrimary, greenPrimary, bluePrimary;
@end
@interface CGVirtualDisplaySettings : NSObject
@property unsigned int hiDPI;
@property(copy) NSArray *modes;
@end
@interface CGVirtualDisplayMode : NSObject
- (instancetype)initWithWidth:(unsigned int)width height:(unsigned int)height refreshRate:(double)hz;
@end
@interface CGVirtualDisplay : NSObject
- (instancetype)initWithDescriptor:(CGVirtualDisplayDescriptor *)descriptor;
- (BOOL)applySettings:(CGVirtualDisplaySettings *)settings;
@property(readonly) CGDirectDisplayID displayID;
@end

static NSArray *availableModes(CGDirectDisplayID id) {
    NSDictionary *options = @{(__bridge NSString *)kCGDisplayShowDuplicateLowResolutionModes: @YES};
    return CFBridgingRelease(CGDisplayCopyAllDisplayModes(id, (__bridge CFDictionaryRef)options));
}

static void selectMode(CGDirectDisplayID target, unsigned int w, unsigned int h) {
    if (CGDisplayVendorNumber(target) != 0x4E34 || CGDisplayModelNumber(target) != 0x0F4D) {
        puts("DISPLAY-PROBE select declined: identity mismatch");
        return;
    }
    for (id obj in availableModes(target)) {
        CGDisplayModeRef mode = (__bridge CGDisplayModeRef)obj;
        if (CGDisplayModeGetWidth(mode) == w && CGDisplayModeGetHeight(mode) == h &&
            CGDisplayModeGetPixelWidth(mode) == w && CGDisplayModeGetPixelHeight(mode) == h) {
            CGError result = CGDisplaySetDisplayMode(target, mode, NULL);
            printf("DISPLAY-PROBE select owned=%u requested=%ux%u result=%d\n", target, w, h, result);
            return;
        }
    }
    puts("DISPLAY-PROBE select: requested 1x mode missing");
}

static void snapshot(const char *label, CGDirectDisplayID target) {
    CGDirectDisplayID ids[32];
    uint32_t count = 0;
    CGError err = CGGetOnlineDisplayList(32, ids, &count);
    printf("DISPLAY-PROBE %s onlineList(%d)=", label, err);
    for (uint32_t i = 0; err == kCGErrorSuccess && i < count; i++) {
        printf("%u(model=%x),", ids[i], CGDisplayModelNumber(ids[i]));
    }
    printf(" NSScreens=");
    for (NSScreen *screen in NSScreen.screens) {
        printf("%u,", [screen.deviceDescription[@"NSScreenNumber"] unsignedIntValue]);
    }
    if (target) {
        NSArray *modes = availableModes(target);
        printf(" target=%u online=%u active=%u mirror=%u modes=%lu size=%zux%zu",
               target, CGDisplayIsOnline(target), CGDisplayIsActive(target), CGDisplayIsInMirrorSet(target),
               (unsigned long)modes.count, CGDisplayPixelsWide(target), CGDisplayPixelsHigh(target));
        for (id obj in modes) {
            CGDisplayModeRef m = (__bridge CGDisplayModeRef)obj;
            printf(" %zux%zu/%zux%zu", CGDisplayModeGetWidth(m),CGDisplayModeGetHeight(m),
                   CGDisplayModeGetPixelWidth(m),CGDisplayModeGetPixelHeight(m));
        }
    }
    printf("\n");
    fflush(stdout);
}

int main(int argc, const char **argv) {
    @autoreleasepool {
        [NSApplication sharedApplication];
        [NSApp finishLaunching];
        if ((argc == 3 || argc == 5) && strcmp(argv[1], "observe") == 0) {
            snapshot("fresh-process", (CGDirectDisplayID)strtoul(argv[2], NULL, 10));
            if (argc == 5) selectMode((CGDirectDisplayID)strtoul(argv[2], NULL, 10), atoi(argv[3]), atoi(argv[4]));
            return 0;
        }
        if (argc != 4) return 2;
        BOOL dualMode = strcmp(argv[3], "standard-first") == 0;
        BOOL staged = strcmp(argv[3], "staged") == 0;
        unsigned int w = atoi(argv[1]), h = atoi(argv[2]);
        snapshot("before", 0);
        Class descClass = NSClassFromString(@"CGVirtualDisplayDescriptor");
        CGVirtualDisplayDescriptor *d = [[descClass alloc] init];
        d.name = @"Offhand CI control";
        d.queue = dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0);
        d.vendorID = 0x4E34; d.productID = 0x0F4D; d.serialNum = w + h + dualMode;
        if ([d respondsToSelector:@selector(setSerialNumber:)]) d.serialNumber = d.serialNum;
        d.maxPixelsWide = w; d.maxPixelsHigh = h;
        d.sizeInMillimeters = CGSizeMake(w * .28, h * .28);
        d.whitePoint = CGPointMake(.3127,.3290); d.redPrimary = CGPointMake(.64,.33);
        d.greenPrimary = CGPointMake(.30,.60); d.bluePrimary = CGPointMake(.15,.06);
        __attribute__((objc_precise_lifetime)) CGVirtualDisplay *display =
            [[NSClassFromString(@"CGVirtualDisplay") alloc] initWithDescriptor:d];
        CGVirtualDisplayMode *mode = [[NSClassFromString(@"CGVirtualDisplayMode") alloc] initWithWidth:w height:h refreshRate:60];
        if (!display || !mode) { puts("DISPLAY-PROBE control initialization declined"); return 1; }
        CGVirtualDisplaySettings *settings = [[NSClassFromString(@"CGVirtualDisplaySettings") alloc] init];
        settings.hiDPI = 0;
        if (dualMode || staged) {
            CGVirtualDisplayMode *standard = [[NSClassFromString(@"CGVirtualDisplayMode") alloc] initWithWidth:1920 height:1080 refreshRate:60];
            settings.modes = staged ? @[standard] : @[standard, mode];
        } else { settings.modes = @[mode]; }
        BOOL applied = [display applySettings:settings];
        CGDirectDisplayID target = display.displayID;
        printf("DISPLAY-PROBE control requested=%ux%u applied=%d id=%u variant=%s\n", w, h, applied, target, argv[3]);
        if (!applied || !target) return 1;
        for (int i = 0; i <= 10; ++i) {
            if (i == 0 || i == 2 || i == 6 || i == 10) {
                char label[32]; snprintf(label,sizeof(label),"control-%ds",i);
                snapshot(label, target);
            }
            if (staged && i == 3) {
                snapshot("before-reapply", target);
                settings.modes = @[mode];
                printf("DISPLAY-PROBE reapply id=%u result=%d\n", target, [display applySettings:settings]);
            }
            if (i == 3 || i == 7) {
                NSTask *child = [[NSTask alloc] init];
                child.executableURL = [NSURL fileURLWithPath:[NSString stringWithUTF8String:argv[0]]];
                child.arguments = i == 3 ? @[@"observe", @(target).stringValue, @(w).stringValue, @(h).stringValue] :
                                           @[@"observe", @(target).stringValue];
                NSError *error = nil;
                if (![child launchAndReturnError:&error]) return 1;
                [child waitUntilExit];
                if (child.terminationStatus != 0) return 1;
            }
            if (i < 10) {
                NSDate *until = [NSDate dateWithTimeIntervalSinceNow:1];
                while (until.timeIntervalSinceNow > 0) {
                    NSEvent *event = [NSApp nextEventMatchingMask:NSEventMaskAny untilDate:until inMode:NSDefaultRunLoopMode dequeue:YES];
                    if (event) [NSApp sendEvent:event];
                }
            }
        }
    }
    snapshot("released", 0);
    return 0;
}
