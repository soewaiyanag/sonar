#import <AppKit/AppKit.h>

// Private AppKit API for system-modal Touch Bars, as used by MTMR and Pock.
// Declaring methods here needs no linking: they are resolved at runtime and probed with respondsToSelector.
@interface NSTouchBar (SonarPrivate)
+ (void)presentSystemModalTouchBar:(NSTouchBar *)touchBar placement:(long long)placement systemTrayItemIdentifier:(NSTouchBarItemIdentifier)identifier;
+ (void)presentSystemModalFunctionBar:(NSTouchBar *)touchBar placement:(long long)placement systemTrayItemIdentifier:(NSTouchBarItemIdentifier)identifier;
+ (void)dismissSystemModalTouchBar:(NSTouchBar *)touchBar;
+ (void)dismissSystemModalFunctionBar:(NSTouchBar *)touchBar;
@end

@interface NSTouchBarItem (SonarPrivate)
+ (void)addSystemTrayItem:(NSTouchBarItem *)item;
@end
