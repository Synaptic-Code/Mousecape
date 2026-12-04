//
//  MCAppDelegate.m
//  Mousecape
//
//  Created by Alex Zielenski on 2/1/14.
//  Copyright (c) 2014 Alex Zielenski. All rights reserved.
//

#import "MCAppDelegate.h"
#import <Security/Security.h>
#import <ServiceManagement/ServiceManagement.h>
#import <UniformTypeIdentifiers/UniformTypeIdentifiers.h>
#import <Sparkle/Sparkle.h>
#import "MCCursorLibrary.h"
#import "create.h"
#import "MASPreferencesWindowController.h"
#import "MCGeneralPreferencesController.h"

static NSString * const MCHelperIdentifier = @"com.alexzielenski.mousecloakhelper";

@interface MCAppDelegate () {
    MASPreferencesWindowController *_preferencesWindowController;
}
@property (readonly) MASPreferencesWindowController *preferencesWindowController;
- (void)configureHelperToolMenuItem;
@end

@implementation MCAppDelegate
@dynamic preferencesWindowController;

- (void)applicationWillFinishLaunching:(NSNotification *)notification {
    self.libraryWindowController = [[MCLibraryWindowController alloc] initWithWindowNibName:@"Library"];
    // Accessing the window runs windowWillLoad, loadWindow, and windowDidLoad.
    // Calling loadWindow directly skips windowDidLoad, so the toolbar never appears.
    (void)self.libraryWindowController.window;
}

- (void)applicationDidFinishLaunching:(NSNotification *)aNotification {
    [self configureHelperToolMenuItem];
    [self.libraryWindowController showWindow:self];
    
    // Re-apply currently applied cape
    if (self.libraryWindowController.libraryViewController.libraryController.appliedCape != NULL) {
        [self.libraryWindowController.libraryViewController.libraryController applyCape:self.libraryWindowController.libraryViewController.libraryController.appliedCape];
    }
}

- (BOOL)applicationShouldTerminateAfterLastWindowClosed:(NSApplication *)sender {
    return YES;
}

- (BOOL)application:(NSApplication *)sender openFile:(NSString *)filename {
    BOOL open = [filename.pathExtension.lowercaseString isEqualToString:@"cape"];
    NSURL *url = [NSURL fileURLWithPath:filename];
    if (open) {
        [self.libraryWindowController.libraryViewController.libraryController importCapeAtURL:url];
    }
    return open;
}

- (BOOL)helperToolIsEnabled {
    if (@available(macOS 13.0, *)) {
        SMAppService *service = [SMAppService loginItemServiceWithIdentifier:MCHelperIdentifier];
        return service.status == SMAppServiceStatusEnabled;
    }

#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wdeprecated-declarations"
    CFDictionaryRef job = SMJobCopyDictionary(kSMDomainUserLaunchd, CFSTR("com.alexzielenski.mousecloakhelper"));
#pragma clang diagnostic pop
    if (job) {
        CFRelease(job);
        return YES;
    }
    return NO;
}

- (void)presentAlertWithTitle:(NSString *)title message:(NSString *)message style:(NSAlertStyle)style {
    NSAlert *alert = [[NSAlert alloc] init];
    alert.alertStyle = style;
    alert.messageText = title;
    alert.informativeText = message;
    [alert addButtonWithTitle:NSLocalizedString(@"OK", @"Alert confirmation")];
    [alert runModal];
}

- (void)configureHelperToolMenuItem {
    BOOL enabled = [self helperToolIsEnabled];
    self.toggleHelperItem.tag = enabled ? 1 : 0;
    self.toggleHelperItem.title = enabled
        ? NSLocalizedString(@"Uninstall Helper Tool", "Uninstall Helper Tool Menu Item")
        : NSLocalizedString(@"Install Helper Tool", "Install Helper Tool Menu Item");
}

- (IBAction)toggleInstall:(NSMenuItem *)sender {
    BOOL shouldEnable = self.toggleHelperItem.tag == 0;
    NSError *error = nil;
    BOOL success = NO;
    BOOL needsApproval = NO;

    if (@available(macOS 13.0, *)) {
        SMAppService *service = [SMAppService loginItemServiceWithIdentifier:MCHelperIdentifier];
        success = shouldEnable ? [service registerAndReturnError:&error] : [service unregisterAndReturnError:&error];
        needsApproval = shouldEnable && service.status == SMAppServiceStatusRequiresApproval;
    } else {
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wdeprecated-declarations"
        success = SMLoginItemSetEnabled(CFSTR("com.alexzielenski.mousecloakhelper"), shouldEnable);
#pragma clang diagnostic pop
    }

    [self configureHelperToolMenuItem];

    if (needsApproval) {
        [self presentAlertWithTitle:NSLocalizedString(@"Approval Needed", @"Helper tool waiting for approval")
                             message:NSLocalizedString(@"macOS needs permission before the helper can run. In System Settings, open General, then Login Items, and allow Mousecape.", @"Helper tool approval instructions")
                               style:NSAlertStyleInformational];
    } else if (success && shouldEnable) {
        [self presentAlertWithTitle:NSLocalizedString(@"Helper Installed", @"Helper Tool Install Result Title Success")
                             message:NSLocalizedString(@"Mousecape will put your cape back when you log in, and whenever macOS resets the pointer.", @"Helper Tool Install Success")
                               style:NSAlertStyleInformational];
    } else if (success) {
        [self presentAlertWithTitle:NSLocalizedString(@"Helper Removed", @"Helper Tool Uninstall Result Title Success")
                             message:NSLocalizedString(@"Mousecape will no longer restore your cape at login.", @"Helper Tool Uninstall Success")
                               style:NSAlertStyleInformational];
    } else {
        NSString *message = error.localizedDescription.length
            ? error.localizedDescription
            : NSLocalizedString(@"macOS did not change the login item. If System Settings is waiting for approval, allow Mousecape and try again.", @"Helper Tool Result Failure Description");
        [self presentAlertWithTitle:NSLocalizedString(@"Couldn’t Update the Helper", @"Helper Tool Result Title Failure")
                             message:message
                               style:NSAlertStyleWarning];
    }
}

- (BOOL)validateUserInterfaceItem:(id<NSValidatedUserInterfaceItem>)item {
    if (item.action == @selector(restoreCape:)) {
        return self.libraryWindowController.libraryViewController.libraryController.appliedCape != nil;
    }
    return YES;
}

- (MASPreferencesWindowController *)preferencesWindowController {
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        NSViewController *general = [[MCGeneralPreferencesController alloc] init];
        _preferencesWindowController = [[MASPreferencesWindowController alloc] initWithViewControllers:@[ general ] title:NSLocalizedString(@"Settings", "Preferences Window Title")];
    });
    
    return _preferencesWindowController;
}

#pragma mark - Interface Actions

- (IBAction)restoreCape:(id)sender {
    [self.libraryWindowController.libraryViewController.libraryController restoreCape];
}

- (void)configureImportPanel:(NSOpenPanel *)panel extension:(NSString *)extension title:(NSString *)title message:(NSString *)message {
    UTType *type = [UTType typeWithFilenameExtension:extension];
    if (type) {
        panel.allowedContentTypes = @[ type ];
    }
    panel.canChooseFiles = YES;
    panel.canChooseDirectories = NO;
    panel.allowsMultipleSelection = NO;
    panel.title = title;
    panel.message = message;
    panel.prompt = NSLocalizedString(@"Import", "Import panel button");
}

- (IBAction)convertCape:(id)sender {
    NSOpenPanel *panel = [NSOpenPanel openPanel];
    [self configureImportPanel:panel
                     extension:@"MightyMouse"
                         title:NSLocalizedString(@"Import", "MightyMouse Import Panel Title")
                       message:NSLocalizedString(@"Choose a MightyMouse file to import", "MightyMouse Import Panel useless description")];
    if ([panel runModal] == NSModalResponseOK) {
        NSString *name = panel.URL.lastPathComponent.stringByDeletingPathExtension;
        NSDictionary *metadata = @{
                                   @"name": name,
                                   @"version": @1.0,
                                   @"author": NSLocalizedString(@"Unknown", "MightyMouse Import Default Author"),
                                   @"identifier": [NSString stringWithFormat:@"local.import.%@.%f", name, [NSDate timeIntervalSinceReferenceDate]]
                                   };
        
        NSDictionary *cape = createCapeFromMightyMouse([NSDictionary dictionaryWithContentsOfURL:panel.URL], metadata);
        MCCursorLibrary *library = [MCCursorLibrary cursorLibraryWithDictionary:cape];
        [self.libraryWindowController.libraryViewController.libraryController importCape:library];
    }
}

- (IBAction)newDocument:(id)sender {
    [self.libraryWindowController.libraryViewController.libraryController importCape:[[MCCursorLibrary alloc] init]];
}

- (IBAction)openDocument:(id)sender {
    NSOpenPanel *panel = [NSOpenPanel openPanel];
    [self configureImportPanel:panel
                     extension:@"cape"
                         title:NSLocalizedString(@"Import", "Mousecape Import Title")
                       message:NSLocalizedString(@"Choose a Mousecape to import", "Mousecape Import useless description")];
    if ([panel runModal] == NSModalResponseOK) {
        [self.libraryWindowController.libraryViewController.libraryController importCapeAtURL:panel.URL];
    }
}

- (IBAction)showPreferences:(id)sender {
    [self.preferencesWindowController showWindow:sender];
}

- (IBAction)checkForUpdates:(id)sender {
    NSString *key = [[NSBundle mainBundle] objectForInfoDictionaryKey:@"SUPublicEDKey"];
    BOOL configured = key.length > 0 && [key rangeOfString:@"BEGIN"].location == NSNotFound;
    if (!configured) {
        [self presentAlertWithTitle:NSLocalizedString(@"Updates Aren’t Available", @"Missing update key title")
                             message:NSLocalizedString(@"This copy of Mousecape does not have a Sparkle update key, so it can’t check for a newer version.", @"Missing update key message")
                               style:NSAlertStyleInformational];
        return;
    }

    // The update key is present, so Sparkle can start. It is created on demand so a bad key never interrupts launch.
    static SPUStandardUpdaterController *updaterController = nil;
    if (!updaterController) {
        updaterController = [[SPUStandardUpdaterController alloc] initWithStartingUpdater:YES updaterDelegate:nil userDriverDelegate:nil];
    }
    [updaterController checkForUpdates:sender];
}

@end
