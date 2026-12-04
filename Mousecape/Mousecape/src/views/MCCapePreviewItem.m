//
//  MCCapePreviewItem.m
//  Mousecape
//
//  Created by Alex Zielenski on 3/10/14.
//  Copyright (c) 2014 Alex Zielenski. All rights reserved.
//

#import "MCCapePreviewItem.h"

@interface MCCapePreviewItem ()

@end

@implementation MCCapePreviewItem

- (void)loadView {
    NSView *container = [[NSView alloc] initWithFrame:NSMakeRect(0, 0, 40, 40)];
    MMAnimatingImageView *imageView = [[MMAnimatingImageView alloc] initWithFrame:container.bounds];
    imageView.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable;
    imageView.shouldAllowDragging = NO;
    [container addSubview:imageView];
    self.animatingImageView = imageView;
    self.view = container;

    [imageView bind:@"image" toObject:self withKeyPath:@"representedObject.imageWithAllReps" options:nil];
    [imageView bind:@"frameCount" toObject:self withKeyPath:@"representedObject.frameCount" options:nil];
    [imageView bind:@"frameDuration" toObject:self withKeyPath:@"representedObject.frameDuration" options:nil];
    [imageView bind:@"shouldFlipHorizontally"
          toObject:[NSUserDefaults standardUserDefaults]
       withKeyPath:MCPreferencesHandednessKey
           options:nil];
}

- (void)dealloc {
    [self.animatingImageView unbind:@"shouldFlipHorizontally"];
    [self.animatingImageView unbind:@"image"];
    [self.animatingImageView unbind:@"frameCount"];
    [self.animatingImageView unbind:@"frameDuration"];
}

@end
