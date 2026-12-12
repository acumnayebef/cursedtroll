#import "GameFeatures.h"
#import "MenuUI.h"
#import "ModState.h"
#import "imgui.h"
#import "imgui_internal.h"
#import "imgui_impl_metal.h"
#import <CoreText/CoreText.h>
#import <Metal/Metal.h>
#import <MetalKit/MetalKit.h>
#import <UIKit/UIKit.h>
#import <QuartzCore/QuartzCore.h>
#import <cfloat>
#import <cmath>

@interface CTImGuiOverlayView : MTKView <MTKViewDelegate>
@property (nonatomic, strong) id<MTLCommandQueue> commandQueue;
@end

@implementation CTImGuiOverlayView {
    CursedTroll::ModState _state;
    CursedTroll::GameFeatures _features;
    CursedTroll::MenuUI _menu;
    CFTimeInterval _lastTime;
    CFTimeInterval _startTime;
    BOOL _imguiReady;

    // Touch drag-scrolling & hover cleanup tracking
    CGPoint _touchStartPt;
    CGPoint _lastTouchPt;
    BOOL _isDraggingScroll;
    BOOL _clearHoverNextFrame;
}

- (instancetype)initWithFrame:(CGRect)frame device:(id<MTLDevice>)device {
    self = [super initWithFrame:frame device:device];
    if (self) {
        self.delegate = self;
        self.commandQueue = [device newCommandQueue];
        self.clearColor = MTLClearColorMake(0.0, 0.0, 0.0, 0.0);
        self.opaque = NO;
        self.backgroundColor = [UIColor clearColor];
        self.framebufferOnly = NO;
        self.preferredFramesPerSecond = 60;
        self.enableSetNeedsDisplay = NO;
        self.paused = NO;
        self.multipleTouchEnabled = NO;
        self.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;

        _lastTime = CACurrentMediaTime();
        _startTime = _lastTime;
        [self setupImGui];
    }
    return self;
}

- (void)setupImGui {
    IMGUI_CHECKVERSION();
    ImGui::CreateContext();
    ImGuiIO& io = ImGui::GetIO();
    io.IniFilename = nullptr;
    io.ConfigFlags |= ImGuiConfigFlags_IsTouchScreen;

    // Load Cyrillic-capable iOS system font via CoreText URL lookup
    ImFontConfig cfg;
    cfg.SizePixels = 15.0f;
    cfg.OversampleH = 2;
    cfg.OversampleV = 1;
    static const ImWchar ranges[] = {
        0x0020, 0x00FF,
        0x0400, 0x052F, // Cyrillic
        0,
    };

    bool loadedFont = false;
    CTFontRef sysFont = (__bridge CTFontRef)[UIFont systemFontOfSize:15.0];
    if (sysFont) {
        CFURLRef urlRef = static_cast<CFURLRef>(CTFontCopyAttribute(sysFont, kCTFontURLAttribute));
        if (urlRef) {
            NSURL* fontURL = CFBridgingRelease(urlRef);
            if (fontURL.isFileURL && fontURL.path) {
                const char* utf8Path = [fontURL.path UTF8String];
                if (utf8Path && [[NSFileManager defaultManager] fileExistsAtPath:fontURL.path]) {
                    if (io.Fonts->AddFontFromFileTTF(utf8Path, 15.0f, &cfg, ranges)) {
                        loadedFont = true;
                    }
                }
            }
        }
    }

    if (!loadedFont) {
        const char* fontPaths[] = {
            "/System/Library/Fonts/Core/HelveticaNeue.ttc",
            "/System/Library/Fonts/Core/Helvetica.ttc",
            "/System/Library/Fonts/CoreAddition/Arial.ttf",
            "/System/Library/Fonts/LanguageSupport/PingFang.ttc"
        };
        for (const char* path : fontPaths) {
            if ([[NSFileManager defaultManager] fileExistsAtPath:[NSString stringWithUTF8String:path]]) {
                if (io.Fonts->AddFontFromFileTTF(path, 15.0f, &cfg, ranges)) {
                    loadedFont = true;
                    break;
                }
            }
        }
    }
    if (!loadedFont) {
        io.Fonts->AddFontDefault(&cfg);
    }

    ImGui::StyleColorsDark();
    ImGuiStyle& style = ImGui::GetStyle();
    style.WindowRounding = 14.0f;
    style.FrameRounding = 8.0f;
    style.GrabRounding = 8.0f;
    style.GrabMinSize = 20.0f;
    style.ScrollbarSize = 8.0f;
    style.ScrollbarRounding = 4.0f;
    style.TouchExtraPadding = ImVec2(4.0f, 4.0f);
    style.Colors[ImGuiCol_FrameBg] = ImVec4(0.11f, 0.13f, 0.19f, 0.90f);
    style.Colors[ImGuiCol_FrameBgHovered] = ImVec4(0.16f, 0.20f, 0.28f, 0.95f);
    style.Colors[ImGuiCol_Button] = ImVec4(0.16f, 0.48f, 0.72f, 0.75f);
    style.Colors[ImGuiCol_ButtonHovered] = ImVec4(0.24f, 0.68f, 0.94f, 0.90f);
    style.Colors[ImGuiCol_SliderGrab] = ImVec4(0.28f, 0.81f, 1.00f, 1.00f);

    ImGui_ImplMetal_Init(self.device);
    _imguiReady = YES;
}

- (UIView*)hitTest:(CGPoint)point withEvent:(UIEvent*)event {
    if (!_imguiReady) return nil;
    ImGuiIO& io = ImGui::GetIO();
    io.AddMousePosEvent(static_cast<float>(point.x), static_cast<float>(point.y));

    if (_state.menuVisible) {
        return self;
    }

    for (ImGuiWindow* w : ImGui::GetCurrentContext()->Windows) {
        if (!w || !w->Active || w->Hidden) continue;
        if (point.x >= w->Pos.x - 10.0f && point.x <= w->Pos.x + w->Size.x + 10.0f &&
            point.y >= w->Pos.y - 10.0f && point.y <= w->Pos.y + w->Size.y + 10.0f) {
            return self;
        }
    }
    return nil; // Pass through to Unity
}

- (void)touchesBegan:(NSSet<UITouch*>*)touches withEvent:(UIEvent*)event {
    UITouch* touch = [touches anyObject];
    if (!touch) return;
    CGPoint pt = [touch locationInView:self];
    _touchStartPt = pt;
    _lastTouchPt = pt;
    _isDraggingScroll = NO;
    _clearHoverNextFrame = NO;

    ImGuiIO& io = ImGui::GetIO();
    io.AddMousePosEvent(static_cast<float>(pt.x), static_cast<float>(pt.y));
    io.AddMouseButtonEvent(0, true);
}

- (void)touchesMoved:(NSSet<UITouch*>*)touches withEvent:(UIEvent*)event {
    UITouch* touch = [touches anyObject];
    if (!touch) return;
    CGPoint pt = [touch locationInView:self];
    const float dy = static_cast<float>(pt.y - _lastTouchPt.y);
    const float totalDy = static_cast<float>(std::fabs(pt.y - _touchStartPt.y));
    const float totalDx = static_cast<float>(std::fabs(pt.x - _touchStartPt.x));
    _lastTouchPt = pt;

    ImGuiIO& io = ImGui::GetIO();
    io.AddMousePosEvent(static_cast<float>(pt.x), static_cast<float>(pt.y));

    // Finger drag-scrolling when menu is open and user is not dragging a horizontal slider/pill
    if (_state.menuVisible && !_isDraggingScroll) {
        // Only start scroll-drag if predominantly vertical and no slider/scrollbar is actively held
        if (totalDy > 10.0f && totalDy >= totalDx * 0.8f) {
            ImGuiContext* ctx = ImGui::GetCurrentContext();
            const bool isDraggingSliderOrScroll = (ctx && ctx->ActiveId != 0 &&
                (ctx->ActiveIdWindow == nullptr ||
                 std::strstr(ctx->ActiveIdWindow->Name, "TabBody") == nullptr));
            if (!isDraggingSliderOrScroll) {
                // Check if active item is a slider float (not a toggle/button)
                if (!ImGui::IsAnyItemActive() || totalDy > 14.0f) {
                    _isDraggingScroll = YES;
                    io.AddMouseButtonEvent(0, false); // Release click so lift doesn't toggle switches
                }
            }
        }
    }

    if (_isDraggingScroll && _state.menuVisible) {
        io.AddMouseWheelEvent(0.0f, dy / 14.0f);
    }
}

- (void)touchesEnded:(NSSet<UITouch*>*)touches withEvent:(UIEvent*)event {
    UITouch* touch = [touches anyObject];
    ImGuiIO& io = ImGui::GetIO();
    if (touch) {
        CGPoint pt = [touch locationInView:self];
        io.AddMousePosEvent(static_cast<float>(pt.x), static_cast<float>(pt.y));
    }
    if (!_isDraggingScroll) {
        io.AddMouseButtonEvent(0, false);
    }
    _isDraggingScroll = NO;
    _clearHoverNextFrame = YES;
}

- (void)touchesCancelled:(NSSet<UITouch*>*)touches withEvent:(UIEvent*)event {
    ImGuiIO& io = ImGui::GetIO();
    io.AddMouseButtonEvent(0, false);
    _isDraggingScroll = NO;
    _clearHoverNextFrame = YES;
}

- (void)mtkView:(MTKView*)view drawableSizeWillChange:(CGSize)size {
    (void)view;
    (void)size;
}

- (void)drawInMTKView:(MTKView*)view {
    if (!_imguiReady) return;
    MTLRenderPassDescriptor* rpd = view.currentRenderPassDescriptor;
    id<CAMetalDrawable> drawable = view.currentDrawable;
    if (!rpd || !drawable) return;

    const CFTimeInterval now = CACurrentMediaTime();
    const float dt = static_cast<float>(std::min(0.1, std::max(0.001, now - _lastTime)));
    const float elapsed = static_cast<float>(now - _startTime);
    _lastTime = now;

    const CGSize pts = self.bounds.size;
    const CGFloat scale = self.contentScaleFactor > 0.0 ? self.contentScaleFactor : 1.0;

    ImGuiIO& io = ImGui::GetIO();
    io.DisplaySize = ImVec2(static_cast<float>(pts.width), static_cast<float>(pts.height));
    io.DisplayFramebufferScale = ImVec2(static_cast<float>(scale), static_cast<float>(scale));
    io.DeltaTime = dt;

    // Tick game features on the main UI thread where Unity/IL2CPP lives
    _features.Update(_state, static_cast<float>(pts.width), static_cast<float>(pts.height), dt);

    id<MTLCommandBuffer> cmdBuf = [self.commandQueue commandBuffer];
    ImGui_ImplMetal_NewFrame(rpd);
    ImGui::NewFrame();

    _menu.DrawESP(ImGui::GetBackgroundDrawList(), _state);
    _menu.Render(_state, static_cast<float>(pts.width), static_cast<float>(pts.height), dt, elapsed);

    ImGui::Render();

    if (_clearHoverNextFrame) {
        io.AddMousePosEvent(-FLT_MAX, -FLT_MAX);
        _clearHoverNextFrame = NO;
    }

    id<MTLRenderCommandEncoder> enc = [cmdBuf renderCommandEncoderWithDescriptor:rpd];
    ImGui_ImplMetal_RenderDrawData(ImGui::GetDrawData(), cmdBuf, enc);
    [enc endEncoding];

    [cmdBuf presentDrawable:drawable];
    [cmdBuf commit];
}

@end

static UIWindow* FindKeyWindow() {
    for (UIScene* scene in [UIApplication sharedApplication].connectedScenes) {
        if (scene.activationState != UISceneActivationStateForegroundActive) continue;
        if ([scene isKindOfClass:[UIWindowScene class]]) {
            UIWindowScene* ws = static_cast<UIWindowScene*>(scene);
            for (UIWindow* w in ws.windows) {
                if (w.isKeyWindow) return w;
            }
            if (ws.windows.count > 0) return ws.windows.firstObject;
        }
    }
    return [UIApplication sharedApplication].keyWindow;
}

static void AttachOverlayWhenReady(int attempt) {
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.0 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        UIWindow* keyWin = FindKeyWindow();
        if (!keyWin) {
            if (attempt < 20) AttachOverlayWhenReady(attempt + 1);
            return;
        }
        id<MTLDevice> dev = MTLCreateSystemDefaultDevice();
        if (!dev) return;

        for (UIView* sub in keyWin.subviews) {
            if ([sub isKindOfClass:[CTImGuiOverlayView class]]) return;
        }
        CTImGuiOverlayView* overlay = [[CTImGuiOverlayView alloc] initWithFrame:keyWin.bounds device:dev];
        [keyWin addSubview:overlay];
    });
}

__attribute__((constructor))
static void CursedTrollEntry() {
    @autoreleasepool {
        AttachOverlayWhenReady(0);
    }
}
