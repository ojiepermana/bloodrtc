#import "remote_input.h"

// Physical KeyboardEvent.code values map to macOS virtual keys. The Mac's
// selected input source determines the resulting characters.
static NSDictionary *keyCodes(void) {
    static NSDictionary *map;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        map = @{
            @"KeyA":@0,@"KeyS":@1,@"KeyD":@2,@"KeyF":@3,@"KeyH":@4,@"KeyG":@5,
            @"KeyZ":@6,@"KeyX":@7,@"KeyC":@8,@"KeyV":@9,@"IntlBackslash":@10,
            @"KeyB":@11,@"KeyQ":@12,@"KeyW":@13,@"KeyE":@14,@"KeyR":@15,
            @"KeyY":@16,@"KeyT":@17,@"Digit1":@18,@"Digit2":@19,@"Digit3":@20,
            @"Digit4":@21,@"Digit6":@22,@"Digit5":@23,@"Equal":@24,@"Digit9":@25,
            @"Digit7":@26,@"Minus":@27,@"Digit8":@28,@"Digit0":@29,@"BracketRight":@30,
            @"KeyO":@31,@"KeyU":@32,@"BracketLeft":@33,@"KeyI":@34,@"KeyP":@35,
            @"Enter":@36,@"KeyL":@37,@"KeyJ":@38,@"Quote":@39,@"KeyK":@40,
            @"Semicolon":@41,@"Backslash":@42,@"Comma":@43,@"Slash":@44,@"KeyN":@45,
            @"KeyM":@46,@"Period":@47,@"Tab":@48,@"Space":@49,@"Backquote":@50,
            @"Backspace":@51,@"Escape":@53,@"MetaRight":@54,@"MetaLeft":@55,
            @"ShiftLeft":@56,@"AltLeft":@58,@"ControlLeft":@59,@"ShiftRight":@60,
            @"AltRight":@61,@"ControlRight":@62,@"NumpadDecimal":@65,@"NumpadMultiply":@67,
            @"NumpadAdd":@69,@"NumpadDivide":@75,@"NumpadEnter":@76,@"NumpadSubtract":@78,
            @"NumpadEqual":@81,@"Numpad0":@82,@"Numpad1":@83,@"Numpad2":@84,
            @"Numpad3":@85,@"Numpad4":@86,@"Numpad5":@87,@"Numpad6":@88,
            @"Numpad7":@89,@"Numpad8":@91,@"Numpad9":@92,@"F5":@96,@"F6":@97,
            @"F7":@98,@"F3":@99,@"F8":@100,@"F9":@101,@"F11":@103,@"F10":@109,
            @"F12":@111,@"Home":@115,@"PageUp":@116,@"Delete":@117,@"F4":@118,
            @"End":@119,@"F2":@120,@"PageDown":@121,@"F1":@122,@"ArrowLeft":@123,
            @"ArrowRight":@124,@"ArrowDown":@125,@"ArrowUp":@126
        };
    });
    return map;
}

@implementation RemoteInput {
    CGRect screen;
    CGPoint cursor;
    BOOL held[128];
    unsigned buttons;
    int clicks[3];
}
- (instancetype)initWithBounds:(CGRect)bounds {
    if ((self = [super init])) screen = bounds;
    return self;
}
- (void)post:(CGEventRef)event {
    CGEventPost(kCGHIDEventTap,event);
}
- (void)emit:(CGEventRef)event {
    if (!event) return;
    CGEventFlags flags = 0;
    if (held[54] || held[55]) flags |= kCGEventFlagMaskCommand;
    if (held[56] || held[60]) flags |= kCGEventFlagMaskShift;
    if (held[58] || held[61]) flags |= kCGEventFlagMaskAlternate;
    if (held[59] || held[62]) flags |= kCGEventFlagMaskControl;
    CGEventSetFlags(event,flags);
    [self post:event];
    CFRelease(event);
}
- (void)key:(CGKeyCode)code down:(BOOL)down {
    if (!down && !held[code]) return;
    BOOL repeat = down && held[code];
    held[code] = down;
    CGEventRef event = CGEventCreateKeyboardEvent(NULL,code,down);
    if (repeat && event) CGEventSetIntegerValueField(event,kCGKeyboardEventAutorepeat,1);
    [self emit:event];
}
- (void)pointer:(unsigned)mask count:(int)count {
    const CGEventType press[] = {kCGEventLeftMouseDown,kCGEventRightMouseDown,kCGEventOtherMouseDown};
    const CGEventType lift[] = {kCGEventLeftMouseUp,kCGEventRightMouseUp,kCGEventOtherMouseUp};
    const CGEventType drag[] = {kCGEventLeftMouseDragged,kCGEventRightMouseDragged,kCGEventOtherMouseDragged};
    if (buttons == mask) {
        int i = mask & 1 ? 0 : mask & 2 ? 1 : 2;
        [self emit:CGEventCreateMouseEvent(NULL,mask ? drag[i] : kCGEventMouseMoved,cursor,mask ? i : 0)];
        return;
    }
    for (int i=0; i<3; i++) {
        if (!((buttons ^ mask) & (1u<<i))) continue;
        BOOL down = (mask & (1u<<i)) != 0;
        if (down) clicks[i] = MAX(1,MIN(3,count));
        CGEventRef event = CGEventCreateMouseEvent(NULL,down ? press[i] : lift[i],cursor,i);
        if (event) CGEventSetIntegerValueField(event,kCGMouseEventClickState,clicks[i]);
        [self emit:event];
    }
    buttons = mask;
}
// A committed string is independent of physical keys and their modifier flags.
- (BOOL)insertText:(NSString *)text {
    if (!text.length) return NO;
    for (NSUInteger start = 0; start < text.length;) {
        UniChar units[20];
        NSUInteger count = MIN(20, text.length - start);
        [text getCharacters:units range:NSMakeRange(start,count)];
        if (CFStringIsSurrogateHighCharacter(units[count-1])) count--;
        for (int down = 1; down >= 0; down--) {
            CGEventRef event = CGEventCreateKeyboardEvent(NULL,0,down);
            if (!event) return NO;
            CGEventSetFlags(event,0);
            CGEventKeyboardSetUnicodeString(event,count,units);
            [self post:event];
            CFRelease(event);
        }
        start += count;
    }
    return YES;
}
- (void)releaseAll {
    if (buttons) [self pointer:0 count:0];
    for (int i=0; i<128; i++) if (held[i]) [self key:i down:NO];
}
static uint16_t word(const uint8_t *p) { return ((uint16_t)p[0]<<8) | p[1]; }
- (BOOL)handle:(const uint8_t *)b length:(size_t)n {
    if (!n) return NO;
    switch (b[0]) {
        case 1:
            if (n != 7 || b[5] > 7) return NO;
            cursor = CGPointMake(screen.origin.x + word(b+1)*(screen.size.width-1)/65535.0,
                                 screen.origin.y + word(b+3)*(screen.size.height-1)/65535.0);
            [self pointer:b[5] count:b[6]];
            return YES;
        case 2: {
            if (n != 5) return NO;
            int x = (int16_t)word(b+1), y = (int16_t)word(b+3);
            if (abs(x)>2000 || abs(y)>2000) return NO;
            CGEventRef event = CGEventCreateScrollWheelEvent(NULL,kCGScrollEventUnitPixel,2,-y,-x);
            if (event) CGEventSetLocation(event,cursor);
            [self emit:event];
            return YES;
        }
        case 3: {
            if (n < 3 || n > 32 || b[1] > 1) return NO;
            NSString *name = [[NSString alloc] initWithBytes:b+2 length:n-2 encoding:NSASCIIStringEncoding];
            if (!name) return NO;
            NSNumber *code = keyCodes()[name];
            if (code) [self key:code.unsignedShortValue down:b[1]];
            return YES;
        }
        case 4:
            if (n != 1) return NO;
            [self releaseAll];
            return YES;
        case 10:
            if (n < 2 || n > 1024 || memchr(b+1,0,n-1)) return NO;
            return [self insertText:[[NSString alloc] initWithBytes:b+1 length:n-1 encoding:NSUTF8StringEncoding]];
        default: return NO;
    }
}
@end
