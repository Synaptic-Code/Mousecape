//
//  MCLbraryWindowController.m
//  Mousecape
//
//  Created by Alex Zielenski on 2/2/14.
//  Copyright (c) 2014 Alex Zielenski. All rights reserved.
//

#import "MCLibraryWindowController.h"

static NSString * const MCLibraryNewToolbarItemIdentifier = @"MCLibraryNewToolbarItem";
static NSString * const MCLibraryImportToolbarItemIdentifier = @"MCLibraryImportToolbarItem";
static NSString * const MCLibraryEditToolbarItemIdentifier = @"MCLibraryEditToolbarItem";

@implementation MCLibraryWindowController

- (id)initWithWindow:(NSWindow *)window {
    if ((self = [super initWithWindow:window])) {
        
    }
    return self;
}

- (void)windowDidLoad {
    [super windowDidLoad];

    self.window.titlebarAppearsTransparent = YES;
    self.window.toolbar = [[NSToolbar alloc] initWithIdentifier:@"MCLibraryToolbar"];
    self.window.toolbar.delegate = self;
    self.window.toolbar.displayMode = NSToolbarDisplayModeIconAndLabel;
    self.window.toolbar.allowsUserCustomization = YES;
    self.window.toolbar.autosavesConfiguration = YES;
    if (@available(macOS 10.15, *)) {
        self.window.toolbarStyle = NSWindowToolbarStyleUnified;
    }

    NSTitlebarAccessoryViewController *accessoryController = [[NSTitlebarAccessoryViewController alloc] init];
    accessoryController.view = self.appliedAccessory;
    accessoryController.layoutAttribute = NSLayoutAttributeRight;
    [self.window addTitlebarAccessoryViewController:accessoryController];
}

- (NSString *)windowNibName {
    return @"Library";
}

- (NSArray<NSString *> *)toolbarAllowedItemIdentifiers:(NSToolbar *)toolbar {
    return @[ MCLibraryNewToolbarItemIdentifier,
              MCLibraryImportToolbarItemIdentifier,
              MCLibraryEditToolbarItemIdentifier,
              NSToolbarFlexibleSpaceItemIdentifier ];
}

- (NSArray<NSString *> *)toolbarDefaultItemIdentifiers:(NSToolbar *)toolbar {
    return @[ MCLibraryNewToolbarItemIdentifier,
              MCLibraryImportToolbarItemIdentifier,
              NSToolbarFlexibleSpaceItemIdentifier,
              MCLibraryEditToolbarItemIdentifier ];
}

- (NSToolbarItem *)toolbar:(NSToolbar *)toolbar
     itemForItemIdentifier:(NSString *)itemIdentifier
 willBeInsertedIntoToolbar:(BOOL)flag {
    NSToolbarItem *item = [[NSToolbarItem alloc] initWithItemIdentifier:itemIdentifier];

    if ([itemIdentifier isEqualToString:MCLibraryNewToolbarItemIdentifier]) {
        item.label = NSLocalizedString(@"New Cape", @"New cape toolbar item");
        item.paletteLabel = item.label;
        item.image = [NSImage imageNamed:NSImageNameAddTemplate];
        item.target = nil;
        item.action = @selector(newDocument:);
    } else if ([itemIdentifier isEqualToString:MCLibraryImportToolbarItemIdentifier]) {
        item.label = NSLocalizedString(@"Import", @"Import toolbar item");
        item.paletteLabel = item.label;
        item.image = [NSImage imageNamed:NSImageNameFolder];
        item.target = nil;
        item.action = @selector(openDocument:);
    } else if ([itemIdentifier isEqualToString:MCLibraryEditToolbarItemIdentifier]) {
        item.label = NSLocalizedString(@"Edit", @"Edit toolbar item");
        item.paletteLabel = item.label;
        item.image = [NSImage imageNamed:NSImageNameActionTemplate];
        item.target = self;
        item.action = @selector(editSelectedCape:);
    } else {
        return nil;
    }

    return item;
}

- (void)editSelectedCape:(id)sender {
    [self.libraryViewController editCape:self.libraryViewController.selectedCape];
}

- (BOOL)validateUserInterfaceItem:(id<NSValidatedUserInterfaceItem>)item {
    if (item.action == @selector(editSelectedCape:)) {
        return self.libraryViewController.tableView.selectedRow >= 0;
    }
    return YES;
}

- (NSUndoManager *)windowWillReturnUndoManager:(NSWindow *)window {
    return self.libraryViewController.libraryController.undoManager;
}

#pragma mark - Menu Actions

- (IBAction)applyCapeAction:(NSMenuItem *)sender {
    MCCursorLibrary *cape = nil;
    if (sender.tag == -1)
        cape = self.libraryViewController.clickedCape;
    else
        cape = self.libraryViewController.selectedCape;
    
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
    if (sender.tag == -1)
        cape = self.libraryViewController.clickedCape;
    else
        cape = self.libraryViewController.selectedCape;
    
    if (cape != self.libraryViewController.editingCape) {
        [self.libraryViewController.libraryController removeCape:cape];
    } else {
        [[NSSound soundNamed:@"Funk"] play];
        [self.libraryViewController editCape:self.libraryViewController.editingCape];
    }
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
