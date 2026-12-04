//
//  MCLbraryWindowController.m
//  Mousecape
//
//  Created by Alex Zielenski on 2/2/14.
//  Copyright (c) 2014 Alex Zielenski. All rights reserved.
//

#import "MCLibraryWindowController.h"
#import "MCAppDelegate.h"

@interface MCLibraryWindowController () <NSSearchFieldDelegate>
@end

static NSString * const MCLibraryNewToolbarItemIdentifier = @"MCLibraryNewToolbarItem";
static NSString * const MCLibraryImportToolbarItemIdentifier = @"MCLibraryImportToolbarItem";
static NSString * const MCLibraryApplyToolbarItemIdentifier = @"MCLibraryApplyToolbarItem";
static NSString * const MCLibraryRestoreToolbarItemIdentifier = @"MCLibraryRestoreToolbarItem";
static NSString * const MCLibraryEditToolbarItemIdentifier = @"MCLibraryEditToolbarItem";
static NSString * const MCLibrarySearchToolbarItemIdentifier = @"MCLibrarySearchToolbarItem";

static NSImage *MCSymbol(NSString *name, NSString *fallback) {
    return [NSImage imageWithSystemSymbolName:name accessibilityDescription:nil] ?: [NSImage imageNamed:fallback];
}

@implementation MCLibraryWindowController

- (id)initWithWindow:(NSWindow *)window {
    if ((self = [super initWithWindow:window])) {
        
    }
    return self;
}

- (void)windowDidLoad {
    [super windowDidLoad];

    if (@available(macOS 11.0, *)) {
        self.window.toolbarStyle = NSWindowToolbarStyleExpanded;
        self.window.titlebarSeparatorStyle = NSTitlebarSeparatorStyleLine;
    }
    NSToolbar *toolbar = [[NSToolbar alloc] initWithIdentifier:@"MCLibraryToolbar.v3"];
    toolbar.delegate = self;
    toolbar.displayMode = NSToolbarDisplayModeIconAndLabel;
    toolbar.allowsUserCustomization = YES;
    toolbar.autosavesConfiguration = YES;
    self.window.toolbar = toolbar;
    self.window.initialFirstResponder = self.libraryViewController.tableView;
    [self.libraryViewController refreshChrome];
}

- (NSString *)windowNibName {
    return @"Library";
}

- (NSArray<NSString *> *)toolbarAllowedItemIdentifiers:(NSToolbar *)toolbar {
    return @[ MCLibraryNewToolbarItemIdentifier,
              MCLibraryImportToolbarItemIdentifier,
              MCLibraryApplyToolbarItemIdentifier,
              MCLibraryRestoreToolbarItemIdentifier,
              MCLibraryEditToolbarItemIdentifier,
              MCLibrarySearchToolbarItemIdentifier,
              NSToolbarFlexibleSpaceItemIdentifier,
              NSToolbarSpaceItemIdentifier ];
}

- (NSArray<NSString *> *)toolbarDefaultItemIdentifiers:(NSToolbar *)toolbar {
    return @[ MCLibraryNewToolbarItemIdentifier,
              MCLibraryImportToolbarItemIdentifier,
              NSToolbarFlexibleSpaceItemIdentifier,
              MCLibrarySearchToolbarItemIdentifier,
              MCLibraryApplyToolbarItemIdentifier,
              MCLibraryRestoreToolbarItemIdentifier,
              MCLibraryEditToolbarItemIdentifier ];
}

- (NSToolbarItem *)toolbar:(NSToolbar *)toolbar
     itemForItemIdentifier:(NSString *)itemIdentifier
 willBeInsertedIntoToolbar:(BOOL)flag {
    if ([itemIdentifier isEqualToString:MCLibrarySearchToolbarItemIdentifier]) {
        NSSearchToolbarItem *search = [[NSSearchToolbarItem alloc] initWithItemIdentifier:itemIdentifier];
        search.searchField.placeholderString = NSLocalizedString(@"Search", @"Library search field placeholder");
        search.searchField.sendsSearchStringImmediately = YES;
        search.searchField.delegate = self;
        return search;
    }

    NSToolbarItem *item = [[NSToolbarItem alloc] initWithItemIdentifier:itemIdentifier];

    if ([itemIdentifier isEqualToString:MCLibraryNewToolbarItemIdentifier]) {
        item.label = NSLocalizedString(@"New Cape", @"New cape toolbar item");
        item.paletteLabel = item.label;
        item.toolTip = NSLocalizedString(@"Create a new cape", @"New cape tooltip");
        item.image = MCSymbol(@"plus", NSImageNameAddTemplate);
        item.target = nil;
        item.action = @selector(newDocument:);
    } else if ([itemIdentifier isEqualToString:MCLibraryImportToolbarItemIdentifier]) {
        item.label = NSLocalizedString(@"Import", @"Import toolbar item");
        item.paletteLabel = item.label;
        item.toolTip = NSLocalizedString(@"Import a .cape file", @"Import tooltip");
        item.image = MCSymbol(@"square.and.arrow.down", NSImageNameFolder);
        item.target = nil;
        item.action = @selector(openDocument:);
    } else if ([itemIdentifier isEqualToString:MCLibraryApplyToolbarItemIdentifier]) {
        item.label = NSLocalizedString(@"Apply", @"Apply toolbar item");
        item.paletteLabel = item.label;
        item.toolTip = NSLocalizedString(@"Use the selected cape", @"Apply tooltip");
        item.image = MCSymbol(@"checkmark.circle", NSImageNameMenuOnStateTemplate);
        item.target = self;
        item.action = @selector(applyCapeAction:);
    } else if ([itemIdentifier isEqualToString:MCLibraryRestoreToolbarItemIdentifier]) {
        item.label = NSLocalizedString(@"Restore", @"Restore toolbar item");
        item.paletteLabel = item.label;
        item.toolTip = NSLocalizedString(@"Go back to the system pointers", @"Restore tooltip");
        item.image = MCSymbol(@"arrow.uturn.backward", NSImageNameRefreshTemplate);
        item.target = nil;
        item.action = @selector(restoreCape:);
    } else if ([itemIdentifier isEqualToString:MCLibraryEditToolbarItemIdentifier]) {
        item.label = NSLocalizedString(@"Edit", @"Edit toolbar item");
        item.paletteLabel = item.label;
        item.toolTip = NSLocalizedString(@"Edit the selected cape", @"Edit tooltip");
        item.image = MCSymbol(@"pencil", NSImageNameActionTemplate);
        item.target = self;
        item.action = @selector(editSelectedCape:);
    } else {
        return nil;
    }

    return item;
}

- (void)controlTextDidChange:(NSNotification *)notification {
    self.libraryViewController.searchQuery = ((NSSearchField *)notification.object).stringValue;
}

- (void)editSelectedCape:(id)sender {
    [self.libraryViewController editCape:self.libraryViewController.selectedCape];
}

- (BOOL)validateUserInterfaceItem:(id<NSValidatedUserInterfaceItem>)item {
    SEL action = item.action;
    BOOL needsSelection = action == @selector(editSelectedCape:) ||
        action == @selector(applyCapeAction:) ||
        action == @selector(editCapeAction:) ||
        action == @selector(removeCapeAction:) ||
        action == @selector(duplicateCapeAction:) ||
        action == @selector(showCapeAction:);
    if (needsSelection) {
        id sender = (id)item;
        if ([sender isKindOfClass:[NSMenuItem class]] && ((NSMenuItem *)sender).tag == -1) {
            return self.libraryViewController.tableView.clickedRow >= 0;
        }
        return self.libraryViewController.tableView.selectedRow >= 0;
    }
    if (action == @selector(restoreCape:)) {
        return self.libraryViewController.libraryController.appliedCape != nil;
    }
    return YES;
}

- (NSUndoManager *)windowWillReturnUndoManager:(NSWindow *)window {
    return self.libraryViewController.libraryController.undoManager;
}

#pragma mark - Menu Actions

- (IBAction)applyCapeAction:(NSMenuItem *)sender {
    MCCursorLibrary *cape = nil;
    if ([sender isKindOfClass:[NSMenuItem class]] && sender.tag == -1)
        cape = self.libraryViewController.clickedCape;
    else
        cape = self.libraryViewController.selectedCape;

    if (!cape) {
        return;
    }
    [self.libraryViewController.libraryController applyCape:cape];
}

- (IBAction)editCapeAction:(NSMenuItem *)sender {
    MCCursorLibrary *cape = nil;
    if (sender.tag == -1)
        cape = self.libraryViewController.clickedCape;
    else
        cape = self.libraryViewController.selectedCape;
    
    [self.libraryViewController editCape:cape];
}

- (IBAction)removeCapeAction:(NSMenuItem *)sender {
    MCCursorLibrary *cape = nil;
    if ([sender isKindOfClass:[NSMenuItem class]] && sender.tag == -1)
        cape = self.libraryViewController.clickedCape;
    else
        cape = self.libraryViewController.selectedCape;

    if (!cape) {
        return;
    }

    if (cape == self.libraryViewController.editingCape) {
        [[NSSound soundNamed:@"Funk"] play];
        [self.libraryViewController editCape:self.libraryViewController.editingCape];
        return;
    }

    if ([[NSUserDefaults standardUserDefaults] boolForKey:MCSuppressDeleteLibraryConfirmationKey]) {
        [self.libraryViewController.libraryController removeCape:cape];
        return;
    }

    NSAlert *alert = [[NSAlert alloc] init];
    alert.alertStyle = NSAlertStyleWarning;
    alert.messageText = [NSString stringWithFormat:NSLocalizedString(@"Remove “%@”?", @"Remove cape confirmation title"), cape.name ?: @""];
    alert.informativeText = NSLocalizedString(@"The cape will be moved to the Trash. You can undo this from the Edit menu.", @"Remove cape confirmation detail");
    alert.showsSuppressionButton = YES;
    alert.suppressionButton.title = NSLocalizedString(@"Don’t ask again", @"Delete confirmation suppression");
    [alert addButtonWithTitle:NSLocalizedString(@"Remove", @"Remove cape confirmation button")];
    [alert addButtonWithTitle:NSLocalizedString(@"Cancel", @"Remove cape confirmation cancel")];
    if (@available(macOS 11.0, *)) {
        alert.buttons.firstObject.hasDestructiveAction = YES;
    }
    [alert beginSheetModalForWindow:self.window completionHandler:^(NSModalResponse returnCode) {
        if (returnCode != NSAlertFirstButtonReturn) {
            return;
        }
        if (alert.suppressionButton.state == NSControlStateValueOn) {
            [[NSUserDefaults standardUserDefaults] setBool:YES forKey:MCSuppressDeleteLibraryConfirmationKey];
        }
        [self.libraryViewController.libraryController removeCape:cape];
    }];
}

- (IBAction)duplicateCapeAction:(NSMenuItem *)sender {
    MCCursorLibrary *cape = nil;
    if (sender.tag == -1)
        cape = self.libraryViewController.clickedCape;
    else
        cape = self.libraryViewController.selectedCape;
    
    [self.libraryViewController.libraryController importCape:cape.copy];
}

- (IBAction)checkCapeAction:(NSMenuItem *)sender {
    
}

- (IBAction)showCapeAction:(NSMenuItem *)sender {
    MCCursorLibrary *cape = nil;
    if (sender.tag == -1)
        cape = self.libraryViewController.clickedCape;
    else
        cape = self.libraryViewController.selectedCape;
    
    [[NSWorkspace sharedWorkspace] activateFileViewerSelectingURLs:@[ cape.fileURL ]];
}

- (IBAction)dumpCapeAction:(NSMenuItem *)sender {
    self.progressBar.window.title = NSLocalizedString(@"Dumping Cursors", @"Dump progress window title");
    [self.window beginSheet:self.progressBar.window completionHandler:nil];
    __weak MCLibraryWindowController *weakSelf = self;
    self.progressBar.doubleValue = 0.0;
    [self.progressBar setIndeterminate:NO];
    dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_BACKGROUND, 0), ^{
        [weakSelf.libraryViewController.libraryController dumpCursorsWithProgressBlock:^BOOL (NSUInteger current, NSUInteger total) {
            dispatch_sync(dispatch_get_main_queue(), ^{
                weakSelf.progressField.stringValue = [NSString stringWithFormat:@"%lu %@ %lu", (unsigned long)current, NSLocalizedString(@"of", @"Dump cursor progress separator (eg: 5 of 129)"), (unsigned long)total];
                weakSelf.progressBar.minValue = 0;
                weakSelf.progressBar.maxValue = total;
                weakSelf.progressBar.doubleValue = current;
            });
            return YES;
        }];

        dispatch_sync(dispatch_get_main_queue(), ^{
            [weakSelf.window endSheet:self.progressBar.window];
            [[NSCursor arrowCursor] set];
        });
    });

}

@end

@implementation MCAppliedCapeValueTransformer

+ (Class)transformedValueClass {
    return [NSString class];
}

- (id)transformedValue:(id)value {
    return [
            NSLocalizedString(@"Applied Cape: ", @"Accessory label for applied cape")
            stringByAppendingString:value ? value : NSLocalizedString(@"None", @"Window Titlebar Accessory label for when no cape is applied")];
}

@end
