//
//  MCLibraryViewController.m
//  Mousecape
//
//  Created by Alex Zielenski on 2/2/14.
//  Copyright (c) 2014 Alex Zielenski. All rights reserved.
//

#import "MCLibraryViewController.h"
#import "MCCapeCellView.h"
#import "NSFileManager+DirectoryLocations.h"
#import "MCEditWindowController.h"
#import "NSOrderedSet+AZSortedInsert.h"

const char MCLibraryCapesContext;
const char MCLibraryNameContext;

@interface MCCapeRowView : NSTableRowView
@end

@implementation MCCapeRowView

- (void)drawSelectionInRect:(NSRect)dirtyRect {
    NSRect rect = NSInsetRect(self.bounds, 8, 3);
    NSBezierPath *path = [NSBezierPath bezierPathWithRoundedRect:rect xRadius:10 yRadius:10];
    // Dynamic system colors ignore colorWithAlphaComponent until they are resolved.
    NSColor *base = self.emphasized ? NSColor.controlAccentColor : NSColor.quaternaryLabelColor;
    NSColor *resolved = [base colorUsingType:NSColorTypeComponentBased] ?: base;
    [[resolved colorWithAlphaComponent:self.emphasized ? 0.20 : 0.10] setFill];
    [path fill];
}

- (void)drawSeparatorInRect:(NSRect)dirtyRect {
}

@end

@interface MCLibraryViewController ()
@property (strong) MCEditWindowController *editWindowController;
@property (readwrite, strong) NSMutableOrderedSet *capes;
@property (strong, readwrite) MCLibraryController *libraryController;
@property (strong) NSStackView *emptyStateView;
@property (strong) NSTextField *emptyTitleField;
@property (strong) NSTextField *emptyMessageField;
@property (strong) NSStackView *emptyButtonRow;
- (void)setupEnvironment;
- (void)doubleClick:(id)sender;
- (void)installEmptyState;
- (NSArray<MCCursorLibrary *> *)visibleCapes;
- (BOOL)isFiltering;
- (void)reloadVisibleRowsPreservingSelection;
- (void)refreshAppliedIndicators;
+ (NSString *)capesPath;
+ (NSComparator)sortComparator;
@end

@implementation MCLibraryViewController
@dynamic clickedCape, selectedCape, editingCape;

+ (NSComparator)sortComparator {
    static NSComparator sortComparator = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        sortComparator = ^NSComparisonResult(id obj1, id obj2) {
            NSComparisonResult result = [[obj1 valueForKey:@"name"] localizedCaseInsensitiveCompare:[obj2 valueForKey:@"name"]];
            if (result == NSOrderedSame)
                result = [[obj1 valueForKey:@"author"] localizedCaseInsensitiveCompare:[obj2 valueForKey:@"author"]];
            return result;
        };
    });
    
    return sortComparator;
}

- (id)initWithNibName:(NSString *)nibNameOrNil bundle:(NSBundle *)nibBundleOrNil {
    if ((self = [super initWithNibName:nibNameOrNil bundle:nibBundleOrNil])) {
        [self setupEnvironment];
    }
    return self;
}

- (id)initWithCoder:(NSCoder *)coder {
    if ((self = [super initWithCoder:coder])) {
        [self setupEnvironment];
    }
        
    return self;
}

- (void)dealloc {
    [self.libraryController removeObserver:self forKeyPath:@"appliedCape"];
    
    for (MCCursorLibrary *library in self.capes) {
        [library removeObserver:self forKeyPath:@"name" context:(void *)&MCLibraryNameContext];
    }
    
}

+ (NSString *)capesPath {
    return [[NSFileManager defaultManager] findOrCreateDirectory:NSApplicationSupportDirectory inDomain:NSUserDomainMask appendPathComponent:@"Mousecape/capes" error:NULL];
}

- (void)awakeFromNib {
    self.tableView.doubleAction = @selector(doubleClick:);
    self.tableView.target       = self;
    self.tableView.usesAlternatingRowBackgroundColors = NO;
    self.tableView.gridStyleMask = NSTableViewGridNone;
    self.tableView.selectionHighlightStyle = NSTableViewSelectionHighlightStyleRegular;
    self.tableView.backgroundColor = NSColor.clearColor;
    self.tableView.focusRingType = NSFocusRingTypeNone;
    self.tableView.intercellSpacing = NSMakeSize(0, 2);
    self.tableView.rowHeight = 92;
    self.tableView.enclosingScrollView.drawsBackground = NO;
    [self installEmptyState];
    [self refreshChrome];
}

- (BOOL)isFiltering {
    return self.searchQuery.length > 0;
}

- (NSArray<MCCursorLibrary *> *)visibleCapes {
    if (!self.capes) {
        return @[];
    }
    if (!self.isFiltering) {
        return self.capes.array;
    }
    NSString *query = self.searchQuery;
    NSMutableArray<MCCursorLibrary *> *matches = [NSMutableArray array];
    for (MCCursorLibrary *cape in self.capes) {
        NSString *name = cape.name ?: @"";
        NSString *author = cape.author ?: @"";
        NSString *identifier = cape.identifier ?: @"";
        if ([name localizedStandardContainsString:query] ||
            [author localizedStandardContainsString:query] ||
            [identifier localizedStandardContainsString:query]) {
            [matches addObject:cape];
        }
    }
    return matches;
}

- (void)setSearchQuery:(NSString *)searchQuery {
    NSString *normalized = [searchQuery stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]] ?: @"";
    NSString *current = _searchQuery ?: @"";
    if ([current isEqualToString:normalized]) {
        return;
    }
    MCCursorLibrary *selected = self.selectedCape;
    _searchQuery = [normalized copy];
    [self.tableView reloadData];
    NSUInteger index = selected ? [self.visibleCapes indexOfObject:selected] : NSNotFound;
    if (index != NSNotFound) {
        [self.tableView selectRowIndexes:[NSIndexSet indexSetWithIndex:index] byExtendingSelection:NO];
    }
    [self refreshAppliedIndicators];
    [self refreshChrome];
}

- (void)reloadVisibleRowsPreservingSelection {
    MCCursorLibrary *selected = self.selectedCape;
    [self.tableView reloadData];
    NSUInteger index = selected ? [self.visibleCapes indexOfObject:selected] : NSNotFound;
    if (index != NSNotFound) {
        [self.tableView selectRowIndexes:[NSIndexSet indexSetWithIndex:index] byExtendingSelection:NO];
    }
    [self refreshAppliedIndicators];
    [self refreshChrome];
}

- (void)refreshAppliedIndicators {
    for (NSUInteger row = 0; row < self.tableView.numberOfRows; row++) {
        MCCapeCellView *cell = [self.tableView viewAtColumn:0 row:row makeIfNecessary:NO];
        cell.appliedImageView.hidden = (cell.objectValue != self.libraryController.appliedCape);
    }
}

- (void)installEmptyState {
    if (self.emptyStateView) {
        return;
    }

    NSImage *icon = [NSImage imageWithSystemSymbolName:@"cursorarrow.rays" accessibilityDescription:nil];
    if (!icon) {
        icon = [NSImage imageWithSystemSymbolName:@"cursorarrow" accessibilityDescription:nil];
    }
    NSImageView *iconView = [NSImageView imageViewWithImage:icon ?: [NSImage imageNamed:NSImageNameApplicationIcon]];
    iconView.symbolConfiguration = [NSImageSymbolConfiguration configurationWithPointSize:42 weight:NSFontWeightLight];
    iconView.contentTintColor = NSColor.secondaryLabelColor;
    [iconView.widthAnchor constraintEqualToConstant:48].active = YES;
    [iconView.heightAnchor constraintEqualToConstant:48].active = YES;

    NSTextField *title = [NSTextField labelWithString:NSLocalizedString(@"No Capes Yet", @"Empty library title")];
    title.font = [NSFont systemFontOfSize:20 weight:NSFontWeightSemibold];
    title.alignment = NSTextAlignmentCenter;
    self.emptyTitleField = title;

    NSTextField *message = [NSTextField wrappingLabelWithString:@" "];
    message.font = [NSFont systemFontOfSize:13];
    message.textColor = NSColor.secondaryLabelColor;
    message.alignment = NSTextAlignmentCenter;
    message.preferredMaxLayoutWidth = 380;
    self.emptyMessageField = message;

    NSButton *newButton = [NSButton buttonWithTitle:NSLocalizedString(@"New Cape", @"Empty library button") target:nil action:@selector(newDocument:)];
    newButton.bezelStyle = NSBezelStyleRounded;
    NSButton *importButton = [NSButton buttonWithTitle:NSLocalizedString(@"Import…", @"Empty library button") target:nil action:@selector(openDocument:)];
    importButton.bezelStyle = NSBezelStyleRounded;
    NSStackView *buttons = [NSStackView stackViewWithViews:@[ newButton, importButton ]];
    buttons.orientation = NSUserInterfaceLayoutOrientationHorizontal;
    buttons.spacing = 12;
    self.emptyButtonRow = buttons;

    NSStackView *stack = [NSStackView stackViewWithViews:@[ iconView, title, message, buttons ]];
    stack.orientation = NSUserInterfaceLayoutOrientationVertical;
    stack.alignment = NSLayoutAttributeCenterX;
    stack.spacing = 8;
    [stack setCustomSpacing:14 afterView:message];
    stack.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:stack];
    [NSLayoutConstraint activateConstraints:@[
        [stack.centerXAnchor constraintEqualToAnchor:self.view.centerXAnchor],
        [stack.centerYAnchor constraintEqualToAnchor:self.view.centerYAnchor constant:-16],
        [stack.leadingAnchor constraintGreaterThanOrEqualToAnchor:self.view.leadingAnchor constant:32],
        [message.widthAnchor constraintLessThanOrEqualToConstant:380],
    ]];
    self.emptyStateView = stack;
}

- (void)refreshChrome {
    BOOL libraryEmpty = self.capes.count == 0;
    BOOL noMatches = !libraryEmpty && self.visibleCapes.count == 0;
    BOOL showEmpty = libraryEmpty || noMatches;
    self.emptyStateView.hidden = !showEmpty;
    self.tableView.enclosingScrollView.hidden = showEmpty;
    self.emptyButtonRow.hidden = !libraryEmpty;
    if (libraryEmpty) {
        self.emptyTitleField.stringValue = NSLocalizedString(@"No Capes Yet", @"Empty library title");
        self.emptyMessageField.stringValue = NSLocalizedString(@"Create a cape or import a .cape file. Select one and click Apply to use it.", @"Empty library message");
    } else if (noMatches) {
        self.emptyTitleField.stringValue = NSLocalizedString(@"No Matches", @"Empty search title");
        self.emptyMessageField.stringValue = NSLocalizedString(@"Nothing in your library matches that search.", @"Empty search message");
    }

    NSUInteger count = self.capes.count;
    NSString *countText;
    if (self.isFiltering) {
        countText = [NSString stringWithFormat:NSLocalizedString(@"%lu of %lu capes", @"Filtered library subtitle"), (unsigned long)self.visibleCapes.count, (unsigned long)count];
    } else if (count == 0) {
        countText = NSLocalizedString(@"No capes", @"Empty library subtitle");
    } else if (count == 1) {
        countText = NSLocalizedString(@"1 cape", @"Library subtitle count");
    } else {
        countText = [NSString stringWithFormat:NSLocalizedString(@"%lu capes", @"Library subtitle count"), (unsigned long)count];
    }

    NSString *appliedName = self.libraryController.appliedCape.name;
    NSString *subtitle = appliedName.length
        ? [NSString stringWithFormat:NSLocalizedString(@"%@  ·  In use: %@", @"Library subtitle with applied cape"), countText, appliedName]
        : [NSString stringWithFormat:NSLocalizedString(@"%@  ·  Nothing applied", @"Library subtitle with no cape"), countText];
    if (@available(macOS 11.0, *)) {
        self.view.window.subtitle = subtitle;
    }
}

- (void)setupEnvironment {
    [self addObserver:self forKeyPath:@"libraryController.capes" options:NSKeyValueObservingOptionNew | NSKeyValueObservingOptionOld context:(void *)&MCLibraryCapesContext];
    self.libraryController = [[MCLibraryController alloc] initWithURL:[NSURL fileURLWithPath:self.class.capesPath]];

    [self setRepresentedObject:self.libraryController];
    [self.libraryController addObserver:self forKeyPath:NSStringFromSelector(@selector(appliedCape)) options:0 context:NULL];
}

- (void)observeValueForKeyPath:(NSString *)keyPath ofObject:(id)object change:(NSDictionary *)change context:(void *)context {
    if ([keyPath isEqualToString:NSStringFromSelector(@selector(appliedCape))]) {
        [self refreshAppliedIndicators];
        [self refreshChrome];

    } else if (context == &MCLibraryCapesContext) {
        NSKeyValueChange kind = [change[NSKeyValueChangeKindKey] integerValue];
        BOOL filtering = self.isFiltering;
        if (!filtering) {
            [self.tableView beginUpdates];
        }

        if (kind ==  NSKeyValueChangeInsertion || kind == NSKeyValueChangeSetting) {
            
            if (kind == NSKeyValueChangeSetting) {
                self.capes = [NSMutableOrderedSet orderedSet];
            }
                
            for (MCCursorLibrary *lib in change[NSKeyValueChangeNewKey]) {
                NSUInteger index = [self.capes indexForInsertingObject:lib sortedUsingComparator:self.class.sortComparator];
                NSIndexSet *indices = [NSIndexSet indexSetWithIndex:index];
                
                [self willChange:NSKeyValueChangeInsertion valuesAtIndexes:indices forKey:@"capes"];
                [lib addObserver:self forKeyPath:@"name" options:0 context:(void *)&MCLibraryNameContext];
                [self.capes insertObject:lib atIndex:index];
                [self didChange:NSKeyValueChangeInsertion valuesAtIndexes:indices forKey:@"capes"];
                if (!filtering) {
                    [self.tableView insertRowsAtIndexes:indices withAnimation:NSTableViewAnimationSlideUp];
                }
            }

        } else if (kind ==  NSKeyValueChangeRemoval) {
            for (MCCursorLibrary *lib in change[NSKeyValueChangeOldKey]) {
                NSUInteger index = [self.capes indexOfObject:lib];
                NSIndexSet *indices = [NSIndexSet indexSetWithIndex:index];
                [self willChange:NSKeyValueChangeRemoval valuesAtIndexes:indices forKey:@"capes"];
                [lib removeObserver:self forKeyPath:@"name" context:(void *)&MCLibraryNameContext];
                [self.capes removeObjectAtIndex:index];
                [self didChange:NSKeyValueChangeRemoval valuesAtIndexes:indices forKey:@"capes"];
                
                if (!filtering) {
                    [self.tableView removeRowsAtIndexes:indices withAnimation:NSTableViewAnimationSlideUp | NSTableViewAnimationEffectFade];
                }

                if (self.editWindowController.cursorLibrary == lib) {
                    self.editWindowController.cursorLibrary = nil;
                    [self.editWindowController close];
                }
            }
        }
        
        if (!filtering) {
            [self.tableView endUpdates];
            [self refreshAppliedIndicators];
            [self refreshChrome];
        } else {
            [self reloadVisibleRowsPreservingSelection];
        }

    } else if (context == &MCLibraryNameContext) {
        // Reoder it
        MCCursorLibrary *cape = object;
        NSUInteger oldIndex = [self.capes indexOfObject:cape];
        if (oldIndex != NSNotFound) {
            [self.capes removeObjectAtIndex:oldIndex];
            NSUInteger newIndex = [self.capes indexForInsertingObject:cape sortedUsingComparator:self.class.sortComparator];
            [self.capes insertObject:cape atIndex:newIndex];
            if (self.isFiltering) {
                [self reloadVisibleRowsPreservingSelection];
            } else {
                [self.tableView moveRowAtIndex:oldIndex toIndex:newIndex];
            }
        }
    } else
        [super observeValueForKeyPath:keyPath ofObject:object change:change context:context];

}

- (MCCursorLibrary *)capeAtRow:(NSInteger)row {
    NSArray<MCCursorLibrary *> *visible = self.visibleCapes;
    if (row < 0 || row >= (NSInteger)visible.count) {
        return nil;
    }
    return visible[row];
}

- (void)doubleClick:(NSTableView *)sender {
    MCCursorLibrary *library = [self capeAtRow:sender.clickedRow];
    if (!library) {
        return;
    }
    if ([[NSUserDefaults standardUserDefaults] integerForKey:MCPreferencesDoubleActionKey] == 0)
        [self.libraryController applyCape:library];
    else {
        [self editCape:library];
    }
}

#pragma mark - Editing

+ (NSSet *)keyPathsForValuesAffectingEditingCape {
    return [NSSet setWithObject:@"editWindowController.cursorLibrary"];
}

- (MCCursorLibrary *)selectedCape {
    return [self capeAtRow:self.tableView.selectedRow];
}

- (MCCursorLibrary *)clickedCape {
    return [self capeAtRow:self.tableView.clickedRow];
}

- (MCCursorLibrary *)editingCape {
    return self.editWindowController.cursorLibrary;
}

- (void)editCape:(MCCursorLibrary *)library {
    if (!library)
        return;
    
    if (!self.editWindowController) {
        self.editWindowController = [[MCEditWindowController alloc] initWithWindowNibName:@"Edit"];
        [self.editWindowController loadWindow];
    }
    self.editWindowController.cursorLibrary = library;
    [self.editWindowController showWindow:self];
}

#pragma mark - NSTableViewDelegate

- (NSInteger)numberOfRowsInTableView:(NSTableView *)tableView {
    return self.visibleCapes.count;
}

- (id)tableView:(NSTableView *)tableView objectValueForTableColumn:(NSTableColumn *)tableColumn row:(NSInteger)row {
    return self.visibleCapes[row];
}

#pragma mark - NSTableViewDelegate

- (NSTableRowView *)tableView:(NSTableView *)tableView rowViewForRow:(NSInteger)row {
    return [[MCCapeRowView alloc] init];
}

- (NSView *)tableView:(NSTableView *)tableView viewForTableColumn:(NSTableColumn *)tableColumn row:(NSInteger)row {
    MCCapeCellView *cellView = (MCCapeCellView *)[tableView makeViewWithIdentifier:tableColumn.identifier owner:self];
    MCCursorLibrary *library = self.visibleCapes[row];
    cellView.appliedImageView.hidden = library != self.libraryController.appliedCape;
    NSImage *applied = [NSImage imageWithSystemSymbolName:@"checkmark.circle.fill" accessibilityDescription:NSLocalizedString(@"Applied", @"Applied cape badge")];
    if (applied) {
        cellView.appliedImageView.image = applied;
        cellView.appliedImageView.contentTintColor = NSColor.controlAccentColor;
    }
    cellView.appliedImageView.toolTip = NSLocalizedString(@"This cape is currently applied", @"Applied cape tooltip");
    cellView.resolutionImageView.hidden = !library.isHiDPI;
    cellView.resolutionImageView.toolTip = NSLocalizedString(@"Includes high-resolution artwork", @"HiDPI badge tooltip");
    cellView.titleField.font = [NSFont systemFontOfSize:15 weight:NSFontWeightSemibold];
    cellView.subtitleField.font = [NSFont systemFontOfSize:12];
    cellView.subtitleField.textColor = NSColor.secondaryLabelColor;
    cellView.subtitleField.lineBreakMode = NSLineBreakByTruncatingTail;
    return cellView;
}

//- (NSTableRowView *)tableView:(NSTableView *)tableView rowViewForRow:(NSInteger)row {
//    return nil;
//}

@end
