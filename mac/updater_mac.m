// Starts Sparkle's standard updater and adds "Check for Updates…" to the app menu.
//
// Sparkle is loaded at runtime from Contents/Frameworks/Sparkle.framework instead of being
// linked, so a bare `blood build` binary (no bundle, no framework) still runs; it just has no
// updater. scripts/build-app.sh embeds the framework, and Info.plist supplies SUFeedURL and
// SUPublicEDKey.

#import <AppKit/AppKit.h>
#import <objc/message.h>
#include <stdint.h>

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
    [app_menu insertItem:item atIndex:0];
    [app_menu insertItem:[NSMenuItem separatorItem] atIndex:1];
}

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
