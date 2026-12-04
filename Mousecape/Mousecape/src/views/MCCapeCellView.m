//
//  MCCapeCellView.m
//  Mousecape
//
//  Created by Alex Zielenski on 2/2/14.
//  Copyright (c) 2014 Alex Zielenski. All rights reserved.
//

#import "MCCapeCellView.h"
#import "MCCapePreviewItem.h"
#import "MCCursorLibrary.h"

static NSString * const MCCapePreviewIdentifier = @"MCCapePreview";
static void *MCCapeCursorsContext = &MCCapeCursorsContext;

@interface MCCapeCellView () <NSCollectionViewDataSource>
@property (nonatomic, copy) NSArray *previewCursors;
@property (nonatomic, assign) BOOL didConfigureCollectionView;
@property (nonatomic, assign) BOOL deallocating;
@property (nonatomic, weak) id observedCape;
@end

@interface MCSortValueTransformer : NSValueTransformer
@end

@implementation MCCapeCellView

- (void)dealloc {
    self.deallocating = YES;
    self.collectionView.dataSource = nil;
    [self stopObservingCape];
}

- (void)viewDidMoveToWindow {
    [super viewDidMoveToWindow];
    if (!self.window || self.deallocating) {
        return;
    }
    [self configureCollectionViewIfNeeded];
    [self reloadPreviews];
}

- (void)setObjectValue:(id)objectValue {
    if (self.deallocating) {
        [super setObjectValue:objectValue];
        return;
    }
    if (self.observedCape != objectValue) {
        [self stopObservingCape];
        [super setObjectValue:objectValue];
        [self startObservingCape:objectValue];
    } else {
        [super setObjectValue:objectValue];
    }
    if (self.window) {
        [self reloadPreviews];
    }
}

- (void)configureCollectionViewIfNeeded {
    if (self.didConfigureCollectionView || !self.collectionView) {
        return;
    }
    self.didConfigureCollectionView = YES;

    NSCollectionViewFlowLayout *layout = [[NSCollectionViewFlowLayout alloc] init];
    layout.scrollDirection = NSCollectionViewScrollDirectionHorizontal;
    layout.itemSize = NSMakeSize(40, 40);
    layout.minimumInteritemSpacing = 0;
    layout.minimumLineSpacing = 4;
    layout.sectionInset = NSEdgeInsetsMake(2, 0, 2, 0);
    self.collectionView.collectionViewLayout = layout;
    [self.collectionView registerClass:[MCCapePreviewItem class] forItemWithIdentifier:MCCapePreviewIdentifier];
    self.collectionView.dataSource = self;
    self.collectionView.selectable = NO;

    self.collectionView.backgroundColors = @[ NSColor.clearColor ];

    NSScrollView *scrollView = self.collectionView.enclosingScrollView;
    scrollView.drawsBackground = NO;
    scrollView.borderType = NSNoBorder;
    scrollView.scrollerStyle = NSScrollerStyleOverlay;
    scrollView.contentView.drawsBackground = NO;
}

- (void)startObservingCape:(id)cape {
    if (![cape isKindOfClass:[MCCursorLibrary class]]) {
        return;
    }
    self.observedCape = cape;
    [cape addObserver:self forKeyPath:@"cursors" options:0 context:MCCapeCursorsContext];
}

- (void)stopObservingCape {
    if (!self.observedCape) {
        return;
    }
    [self.observedCape removeObserver:self forKeyPath:@"cursors" context:MCCapeCursorsContext];
    self.observedCape = nil;
}

- (void)observeValueForKeyPath:(NSString *)keyPath ofObject:(id)object change:(NSDictionary *)change context:(void *)context {
    if (context == MCCapeCursorsContext) {
        [self reloadPreviews];
        return;
    }
    [super observeValueForKeyPath:keyPath ofObject:object change:change context:context];
}

- (void)reloadPreviews {
    [self configureCollectionViewIfNeeded];
    id cursors = [self.objectValue valueForKey:@"cursors"];
    if (![cursors isKindOfClass:[NSSet class]]) {
        self.previewCursors = @[];
    } else {
        self.previewCursors = [[(NSSet *)cursors allObjects] sortedArrayUsingComparator:^NSComparisonResult(id obj1, id obj2) {
            NSString *name1 = [obj1 valueForKey:@"name"] ?: @"";
            NSString *name2 = [obj2 valueForKey:@"name"] ?: @"";
            return [name1 caseInsensitiveCompare:name2];
        }];
    }
    [self.collectionView reloadData];
}

- (NSInteger)collectionView:(NSCollectionView *)collectionView numberOfItemsInSection:(NSInteger)section {
    return self.previewCursors.count;
}

- (NSCollectionViewItem *)collectionView:(NSCollectionView *)collectionView itemForRepresentedObjectAtIndexPath:(NSIndexPath *)indexPath {
    MCCapePreviewItem *item = [collectionView makeItemWithIdentifier:MCCapePreviewIdentifier forIndexPath:indexPath];
    item.representedObject = self.previewCursors[indexPath.item];
    return item;
}

@end

@implementation MCSortValueTransformer

+ (Class)transformedValueClass {
    return [NSSet class];
}

- (NSArray *)transformedValue:(NSSet *)value {
    return [value sortedArrayUsingDescriptors: @[ [NSSortDescriptor sortDescriptorWithKey:@"name" ascending:YES selector:@selector(caseInsensitiveCompare:)] ]];
}

@end

@implementation MCHDValueTransformer

+ (Class)transformedValueClass {
    return [NSImage class];
}

- (NSImage *)transformedValue:(NSNumber *)value {
    BOOL isHiDPI = value.boolValue;
    
    NSImage *image = isHiDPI ? [NSImage imageNamed:@"HDTemplate"] : [NSImage imageNamed:@"SDTemplate"];
    image.template = YES;
    
    return image;
}

@end
