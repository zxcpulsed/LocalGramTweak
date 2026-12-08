#import <UIKit/UIKit.h>
#import <objc/runtime.h>

@interface LocalGramBridge : NSObject
+ (void)openSettingsFrom:(UIViewController *)presenter;
@end

static BOOL isTelegramSettingsController(UIViewController *vc) {
    NSString *cls = NSStringFromClass([vc class]);
    NSString *title = vc.title ?: vc.navigationItem.title ?: @"";
    if ([cls containsString:@"Settings"] || [cls containsString:@"AccountSettings"]) {
        return YES;
    }
    if ([title isEqualToString:@"Settings"] || [title isEqualToString:@"Настройки"]) {
        return YES;
    }
    return NO;
}

%hook UIViewController

- (void)viewWillAppear:(BOOL)animated {
    %orig;
    if (isTelegramSettingsController(self)) {
        if (!objc_getAssociatedObject(self, "LocalGramButtonAdded")) {
            objc_setAssociatedObject(self, "LocalGramButtonAdded", @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            UIBarButtonItem *btn = [[UIBarButtonItem alloc]
                initWithTitle:@"LocalGram"
                        style:UIBarButtonItemStylePlain
                       target:self
                       action:@selector(localgram_openSettings)];
            if (self.navigationItem.leftBarButtonItem == nil) {
                self.navigationItem.leftBarButtonItem = btn;
            } else {
                NSMutableArray *items = [self.navigationItem.rightBarButtonItems mutableCopy] ?: [NSMutableArray array];
                [items addObject:btn];
                self.navigationItem.rightBarButtonItems = items;
            }
        }
    }
}

%new
- (void)localgram_openSettings {
    Class bridge = NSClassFromString(@"LocalGramBridge");
    SEL sel = NSSelectorFromString(@"openSettingsFrom:");
    if (bridge && [bridge respondsToSelector:sel]) {
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Warc-performSelector-leaks"
        [bridge performSelector:sel withObject:self];
#pragma clang diagnostic pop
    }
}

%end
