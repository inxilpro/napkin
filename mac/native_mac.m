// macOS services Blood's pkg/ui does not offer a custom editor: the pasteboard, time zone
// offsets, and Sparkle.
//
// Sparkle is loaded at runtime from Contents/Frameworks/Sparkle.framework instead of being
// linked, so a bare `blood build` binary (no bundle, no framework) still runs; it just has no
// updater. scripts/build-app.sh embeds the framework, and Info.plist supplies SUFeedURL and
// SUPublicEDKey.

#import <AppKit/AppKit.h>
#import <objc/message.h>
#include <stdatomic.h>
#include <stdint.h>
#include <stdlib.h>
#include <string.h>

// ---- Time zones ---------------------------------------------------------------------------

/// Seconds the zone with IANA name `name` is east of UTC right now, or INT64_MIN when macOS
/// does not know it.
int64_t napkin_zone_offset(const uint8_t *name, size_t len) {
    @autoreleasepool {
        NSString *s = [[NSString alloc] initWithBytes:name length:len encoding:NSUTF8StringEncoding];
        NSTimeZone *tz = s ? [NSTimeZone timeZoneWithName:s] : nil;
        if (tz == nil) return INT64_MIN;
        return (int64_t)[tz secondsFromGMTForDate:[NSDate date]];
    }
}

// ---- Pointer ------------------------------------------------------------------------------

/// Shows the arrow (0), the left-right resize pointer over the answer divider (1), the
/// I-beam over text (2), or the pointing hand over an answer (3).
int32_t napkin_set_cursor(int32_t kind) {
    @autoreleasepool {
        if (kind == 1) [NSCursor.resizeLeftRightCursor set];
        else if (kind == 2) [NSCursor.IBeamCursor set];
        else if (kind == 3) [NSCursor.pointingHandCursor set];
        else [NSCursor.arrowCursor set];
        return 1;
    }
}

// ---- Pasteboard ---------------------------------------------------------------------------

static NSData *pasteboard_utf8(void) {
    NSString *s = [NSPasteboard.generalPasteboard stringForType:NSPasteboardTypeString];
    return s ? [s dataUsingEncoding:NSUTF8StringEncoding] : nil;
}

/// Bumps whenever anything is copied, in any app; cheap enough to poll.
int64_t napkin_clipboard_change_count(void) {
    @autoreleasepool { return (int64_t)NSPasteboard.generalPasteboard.changeCount; }
}

/// Bytes of UTF-8 text on the pasteboard (0 when it holds no text).
uint64_t napkin_clipboard_len(void) {
    @autoreleasepool { return pasteboard_utf8().length; }
}

/// Copies up to `len` bytes of the pasteboard's text into `out`; returns how many it copied.
uint64_t napkin_clipboard_read(uint8_t *out, size_t len) {
    @autoreleasepool {
        NSData *d = pasteboard_utf8();
        size_t n = d.length < len ? d.length : len;
        if (n > 0) memcpy(out, d.bytes, n);
        return n;
    }
}

int32_t napkin_clipboard_write(const uint8_t *text, size_t len) {
    @autoreleasepool {
        NSString *s = [[NSString alloc] initWithBytes:text length:len encoding:NSUTF8StringEncoding];
        if (s == nil) return 0;
        NSPasteboard *pb = NSPasteboard.generalPasteboard;
        [pb clearContents];
        return [pb setString:s forType:NSPasteboardTypeString] ? 1 : 0;
    }
}

// The sheet as a card for sharing: rounded corners and a soft shadow on a transparent
// margin. `scale` is pixels per point.
static CGImageRef framed(CGImageRef img, CGFloat scale) {
    const CGFloat radius = 12 * scale, blur = 28 * scale, drop = 10 * scale, margin = 40 * scale;
    CGFloat w = CGImageGetWidth(img), h = CGImageGetHeight(img);
    CGColorSpaceRef space = CGColorSpaceCreateWithName(kCGColorSpaceSRGB);
    CGContextRef ctx = CGBitmapContextCreate(NULL, (size_t)(w + 2 * margin), (size_t)(h + 2 * margin), 8, 0, space,
                                             kCGImageAlphaPremultipliedLast);
    CGColorSpaceRelease(space);
    if (ctx == NULL) return NULL;
    // Core Graphics puts y up, so the shadow's negative offset falls below the card.
    CGRect card = CGRectMake(margin, margin, w, h);
    CGPathRef shape = CGPathCreateWithRoundedRect(card, radius, radius, NULL);
    CGContextSaveGState(ctx);
    CGColorRef shadow = CGColorCreateSRGB(0, 0, 0, 0.45);
    CGContextSetShadowWithColor(ctx, CGSizeMake(0, -drop), blur, shadow);
    CGColorRelease(shadow);
    CGContextAddPath(ctx, shape);
    CGContextSetRGBFillColor(ctx, 0, 0, 0, 1);
    CGContextFillPath(ctx);
    CGContextRestoreGState(ctx);
    CGContextAddPath(ctx, shape);
    CGContextClip(ctx);
    CGContextDrawImage(ctx, card, img);
    CGPathRelease(shape);
    CGImageRef out = CGBitmapContextCreateImage(ctx);
    CGContextRelease(ctx);
    return out;
}

// The sheet's text and answers with the same margin on every side. Rows have leading above
// and below their glyphs, so cropping by rows leaves more room at the top and bottom than at
// the sides; instead this finds the pixels that differ from the background (the top-left
// pixel) and pads their bounds by PAD (18 points, as in view.blood) in the background color.
static CGImageRef evenly_padded(CGImageRef img, CGFloat scale) {
    size_t w = CGImageGetWidth(img), h = CGImageGetHeight(img);
    CGColorSpaceRef space = CGColorSpaceCreateWithName(kCGColorSpaceSRGB);
    CGContextRef src = CGBitmapContextCreate(NULL, w, h, 8, w * 4, space, kCGImageAlphaPremultipliedLast);
    if (src == NULL) { CGColorSpaceRelease(space); return NULL; }
    CGContextDrawImage(src, CGRectMake(0, 0, w, h), img);
    const uint8_t *px = CGBitmapContextGetData(src);
    // Bitmap rows run top to bottom in memory.
    uint8_t br = px[0], bg = px[1], bb = px[2];
    size_t x0 = w, y0 = h, x1 = 0, y1 = 0;
    for (size_t y = 0; y < h; y++) {
        const uint8_t *row = px + y * w * 4;
        for (size_t x = 0; x < w; x++) {
            const uint8_t *p = row + x * 4;
            if (abs(p[0] - br) + abs(p[1] - bg) + abs(p[2] - bb) < 48) continue;
            if (x < x0) x0 = x;
            if (x > x1) x1 = x;
            if (y < y0) y0 = y;
            if (y > y1) y1 = y;
        }
    }
    CGImageRef out = NULL;
    if (x0 <= x1 && y0 <= y1) {
        size_t pad = (size_t)(18 * scale + 0.5);
        size_t iw = x1 - x0 + 1, ih = y1 - y0 + 1;
        CGImageRef ink = CGImageCreateWithImageInRect(img, CGRectMake(x0, y0, iw, ih));
        CGContextRef dst = CGBitmapContextCreate(NULL, iw + 2 * pad, ih + 2 * pad, 8, 0, space, kCGImageAlphaPremultipliedLast);
        if (ink != NULL && dst != NULL) {
            CGContextSetRGBFillColor(dst, br / 255.0, bg / 255.0, bb / 255.0, 1);
            CGContextFillRect(dst, CGRectMake(0, 0, iw + 2 * pad, ih + 2 * pad));
            CGContextDrawImage(dst, CGRectMake(pad, pad, iw, ih), ink);
            out = CGBitmapContextCreateImage(dst);
        }
        if (ink != NULL) CGImageRelease(ink);
        if (dst != NULL) CGContextRelease(dst);
    }
    CGContextRelease(src);
    CGColorSpaceRelease(space);
    return out;
}

// The PNG is the window's last frame at backing scale, so the crop scales points to pixels
// by the image height over the window height.
int32_t napkin_copy_snapshot(const uint8_t *path, size_t len, float y, float h, float win_h) {
    @autoreleasepool {
        NSString *p = [[NSString alloc] initWithBytes:path length:len encoding:NSUTF8StringEncoding];
        if (p == nil || win_h <= 0) return 0;
        NSData *data = [NSData dataWithContentsOfFile:p];
        [NSFileManager.defaultManager removeItemAtPath:p error:nil];
        NSBitmapImageRep *full = data ? [NSBitmapImageRep imageRepWithData:data] : nil;
        if (full == nil) return 0;
        CGFloat scale = (CGFloat)full.pixelsHigh / win_h;
        CGRect rect = CGRectIntegral(CGRectMake(0, y * scale, full.pixelsWide, h * scale));
        rect = CGRectIntersection(rect, CGRectMake(0, 0, full.pixelsWide, full.pixelsHigh));
        if (CGRectIsEmpty(rect)) return 0;
        CGImageRef cropped = CGImageCreateWithImageInRect(full.CGImage, rect);
        if (cropped == NULL) return 0;
        CGImageRef even = evenly_padded(cropped, scale);
        CGImageRelease(cropped);
        if (even == NULL) return 0;
        CGImageRef card = framed(even, scale);
        CGImageRelease(even);
        if (card == NULL) return 0;
        NSBitmapImageRep *rep = [[NSBitmapImageRep alloc] initWithCGImage:card];
        // Points, so the picture pastes at the size it had on screen.
        rep.size = NSMakeSize(CGImageGetWidth(card) / scale, CGImageGetHeight(card) / scale);
        CGImageRelease(card);
        NSData *png = [rep representationUsingType:NSBitmapImageFileTypePNG properties:@{}];
        if (png == nil) return 0;
        NSPasteboard *pb = NSPasteboard.generalPasteboard;
        [pb clearContents];
        return [pb setData:png forType:NSPasteboardTypePNG] ? 1 : 0;
    }
}

// ---- Inflation data --------------------------------------------------------------------

/// Writes the path of resource `name` in the app bundle into `out`, returning its length,
/// or 0 when the bundle has none (a build run outside its bundle).
uint64_t napkin_resource_path(const uint8_t *name, size_t name_len, uint8_t *out, size_t len) {
    @autoreleasepool {
        NSString *n = [[NSString alloc] initWithBytes:name length:name_len encoding:NSUTF8StringEncoding];
        NSString *path = n ? [NSBundle.mainBundle pathForResource:n ofType:nil] : nil;
        NSData *d = [path dataUsingEncoding:NSUTF8StringEncoding];
        if (d == nil || d.length > len) return 0;
        memcpy(out, d.bytes, d.length);
        return d.length;
    }
}

static _Atomic int32_t g_http_pending = 0;

/// Starts fetching `url` in the background; a successful response (HTTP 200) is written to
/// `path`. `napkin_http_pending` counts fetches that have not finished.
int32_t napkin_http_get(const uint8_t *url, size_t url_len, const uint8_t *path, size_t path_len) {
    @autoreleasepool {
        NSString *u = [[NSString alloc] initWithBytes:url length:url_len encoding:NSUTF8StringEncoding];
        NSString *p = [[NSString alloc] initWithBytes:path length:path_len encoding:NSUTF8StringEncoding];
        NSURL *link = u ? [NSURL URLWithString:u] : nil;
        if (link == nil || p == nil) return 0;
        g_http_pending++;
        NSURLRequest *req = [NSURLRequest requestWithURL:link cachePolicy:NSURLRequestReloadIgnoringLocalCacheData timeoutInterval:30];
        [[NSURLSession.sharedSession dataTaskWithRequest:req completionHandler:^(NSData *data, NSURLResponse *res, NSError *err) {
            NSInteger status = [res isKindOfClass:NSHTTPURLResponse.class] ? ((NSHTTPURLResponse *)res).statusCode : 0;
            if (err == nil && status == 200 && data.length > 0) [data writeToFile:p atomically:YES];
            g_http_pending--;
        }] resume];
        return 1;
    }
}

int32_t napkin_http_pending(void) { return g_http_pending; }

// ---- Menus -------------------------------------------------------------------------------

// pkg/ui sends Cmd shortcuts on the Edit menu to the app as key presses, not menu actions.
// So choosing Copy as Markdown posts its own shortcut (Opt-Cmd-C) to the window, and the
// app answers it the same way it answers the shortcut typed on the keyboard.
@interface NapkinMenuTarget : NSObject
- (void)sendShortcut:(NSMenuItem *)sender;
@end

static unsigned short key_code_for(NSString *c) {
    // kVK_ANSI_* for the letters the Edit menu uses.
    NSDictionary *codes = @{@"a": @0, @"c": @8, @"v": @9, @"x": @7, @"z": @6};
    return [codes[c] unsignedShortValue];
}

@implementation NapkinMenuTarget
/// Posts the item's own shortcut to the window, which reaches the app as that key press.
- (void)sendShortcut:(NSMenuItem *)sender {
    NSWindow *w = NSApp.keyWindow ?: NSApp.mainWindow ?: NSApp.windows.firstObject;
    if (w == nil) return;
    NSString *key = sender.keyEquivalent.lowercaseString;
    NSEventModifierFlags mods = sender.keyEquivalentModifierMask;
    NSString *chars = (mods & NSEventModifierFlagOption) && [key isEqualToString:@"c"] ? @"ç" : key;
    NSEventType types[2] = {NSEventTypeKeyDown, NSEventTypeKeyUp};
    for (int i = 0; i < 2; i++) {
        NSEvent *e = [NSEvent keyEventWithType:types[i] location:NSZeroPoint modifierFlags:mods
                                     timestamp:NSProcessInfo.processInfo.systemUptime windowNumber:w.windowNumber
                                       context:nil characters:chars charactersIgnoringModifiers:key
                                     isARepeat:NO keyCode:key_code_for(key)];
        [NSApp postEvent:e atStart:NO];
    }
}
@end

static NapkinMenuTarget *g_menu_target = nil;

static void add_edit_items(int attempts_left) {
    NSMenu *edit = nil;
    for (NSMenuItem *top in NSApp.mainMenu.itemArray) {
        if ([top.submenu.title isEqualToString:@"Edit"]) edit = top.submenu;
    }
    if (edit == nil) {
        if (attempts_left > 0) {
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 100 * NSEC_PER_MSEC), dispatch_get_main_queue(), ^{
                add_edit_items(attempts_left - 1);
            });
        }
        return;
    }
    // pkg/ui's items act on the first responder, which isn't the sheet, so they stay
    // greyed out. Point them at shortcuts the sheet answers instead.
    for (NSMenuItem *it in edit.itemArray) {
        if (it.isSeparatorItem || it.keyEquivalent.length == 0) continue;
        it.action = @selector(sendShortcut:);
        it.target = g_menu_target;
    }
    NSInteger copy = [edit indexOfItemWithTitle:@"Copy"];
    NSInteger at = copy >= 0 ? copy + 1 : edit.numberOfItems;
    NSMenuItem *md = [[NSMenuItem alloc] initWithTitle:@"Copy as Markdown" action:@selector(sendShortcut:) keyEquivalent:@"c"];
    md.keyEquivalentModifierMask = NSEventModifierFlagCommand | NSEventModifierFlagOption;
    md.target = g_menu_target;
    [edit insertItem:md atIndex:at];
    NSMenuItem *pic = [[NSMenuItem alloc] initWithTitle:@"Copy as Picture" action:@selector(sendShortcut:) keyEquivalent:@"c"];
    pic.keyEquivalentModifierMask = NSEventModifierFlagCommand | NSEventModifierFlagShift;
    pic.target = g_menu_target;
    [edit insertItem:pic atIndex:at + 1];

    NSMenu *app_menu = NSApp.mainMenu.itemArray.firstObject.submenu;
    if (app_menu != nil && [app_menu indexOfItemWithTitle:@"About Napkin"] < 0) {
        NSMenuItem *about = [[NSMenuItem alloc] initWithTitle:@"About Napkin" action:@selector(orderFrontStandardAboutPanel:) keyEquivalent:@""];
        about.target = NSApp;
        [app_menu insertItem:about atIndex:0];
        [app_menu insertItem:[NSMenuItem separatorItem] atIndex:1];
    }

    // The window keeps room for a few lines and their answers, and reopens where it was.
    NSWindow *w = NSApp.windows.firstObject;
    if (w != nil) {
        w.contentMinSize = NSMakeSize(420, 200);
        [w setFrameUsingName:@"NapkinMain"];
        w.frameAutosaveName = @"NapkinMain";
    }
}

/// Adds Edit > Copy as Markdown once pkg/ui has built the menu bar.
int32_t napkin_install_menus(void) {
    [NSApplication sharedApplication];
    g_menu_target = [[NapkinMenuTarget alloc] init];
    dispatch_async(dispatch_get_main_queue(), ^{
        add_edit_items(50);
    });
    return 1;
}

// ---- Sparkle ------------------------------------------------------------------------------

static id g_updater_controller = nil;

// pkg/ui builds the menu bar when its window opens, after main() has called
// napkin_updater_start, so wait for the app menu to exist.
static void add_check_for_updates_item(int attempts_left) {
    NSMenu *app_menu = NSApp.mainMenu.itemArray.firstObject.submenu;
    if (app_menu == nil) {
        if (attempts_left > 0) {
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 100 * NSEC_PER_MSEC), dispatch_get_main_queue(), ^{
                add_check_for_updates_item(attempts_left - 1);
            });
        }
        return;
    }
    NSMenuItem *item = [[NSMenuItem alloc] initWithTitle:@"Check for Updates…"
                                                  action:NSSelectorFromString(@"checkForUpdates:")
                                           keyEquivalent:@""];
    item.target = g_updater_controller;
    NSInteger about = [app_menu indexOfItemWithTitle:@"About Napkin"];
    [app_menu insertItem:item atIndex:about >= 0 ? about + 1 : 0];
    if (about < 0) [app_menu insertItem:[NSMenuItem separatorItem] atIndex:1];
}

/// Starts Sparkle. Returns 1 when the updater runs and 0 outside a bundle that embeds it.
int32_t napkin_updater_start(void) {
    NSBundle *main = NSBundle.mainBundle;
    if ([main objectForInfoDictionaryKey:@"SUFeedURL"] == nil) return 0;

    NSString *path = [main.privateFrameworksPath stringByAppendingPathComponent:@"Sparkle.framework"];
    NSBundle *sparkle = [NSBundle bundleWithPath:path];
    NSError *error = nil;
    if (sparkle == nil || ![sparkle loadAndReturnError:&error]) {
        NSLog(@"Napkin: Sparkle not loaded from %@: %@", path, error);
        return 0;
    }
    Class controller_class = NSClassFromString(@"SPUStandardUpdaterController");
    if (controller_class == Nil) {
        NSLog(@"Napkin: SPUStandardUpdaterController missing from %@", path);
        return 0;
    }

    [NSApplication sharedApplication];
    id (*init_controller)(id, SEL, BOOL, id, id) = (id (*)(id, SEL, BOOL, id, id))objc_msgSend;
    g_updater_controller = init_controller(
        [controller_class alloc],
        NSSelectorFromString(@"initWithStartingUpdater:updaterDelegate:userDriverDelegate:"),
        YES, nil, nil);
    if (g_updater_controller == nil) return 0;

    dispatch_async(dispatch_get_main_queue(), ^{
        add_check_for_updates_item(50);
    });
    return 1;
}
