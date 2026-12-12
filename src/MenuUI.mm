#import "MenuUI.h"
#import "Offsets.h"
#import "imgui.h"
#import "imgui_internal.h"
#import <UIKit/UIKit.h>
#import <algorithm>
#import <cmath>
#import <cstdio>
#import <string>

namespace CursedTroll {

namespace {

// Minimalist 3D Obsidian + Neon Cyan/Violet palette
constexpr ImU32 kColBgTop       = IM_COL32(15, 17, 25, 244);
constexpr ImU32 kColBgBottom    = IM_COL32(9, 11, 17, 248);
constexpr ImU32 kColCardTop     = IM_COL32(25, 29, 43, 235);
constexpr ImU32 kColCardBottom  = IM_COL32(17, 20, 31, 240);
constexpr ImU32 kColSpecular    = IM_COL32(130, 215, 255, 65);
constexpr ImU32 kColShadow      = IM_COL32(0, 0, 0, 130);
constexpr ImU32 kColAccent      = IM_COL32(72, 208, 255, 255);
constexpr ImU32 kColAccentSoft  = IM_COL32(72, 208, 255, 52);
constexpr ImU32 kColViolet      = IM_COL32(154, 118, 255, 255);
constexpr ImU32 kColTextPrimary = IM_COL32(240, 244, 252, 255);
constexpr ImU32 kColTextMuted   = IM_COL32(142, 152, 176, 255);

ImU32 ScaleAlpha(ImU32 col, float alpha) {
    const float a = ((col >> 24) & 0xFF) * Math::Clamp(alpha, 0.0f, 1.0f);
    return (col & 0x00FFFFFFU) | (static_cast<ImU32>(a) << 24);
}

void OpenTelegramUrl(const char* handle) {
    NSString* urlStr = [NSString stringWithFormat:@"https://t.me/%s", handle];
    NSURL* url = [NSURL URLWithString:urlStr];
    if (!url) return;
    dispatch_async(dispatch_get_main_queue(), ^{
        [[UIApplication sharedApplication] openURL:url options:@{} completionHandler:nil];
    });
}

void Draw3DCardBackground(ImDrawList* dl, ImVec2 pMin, ImVec2 pMax, float rounding, float alpha, ImU32 accentEdge = 0) {
    dl->AddRectFilled(
        ImVec2(pMin.x + 2.0f, pMin.y + 4.0f),
        ImVec2(pMax.x + 2.0f, pMax.y + 5.0f),
        ScaleAlpha(kColShadow, alpha), rounding);

    dl->AddRectFilledMultiColor(
        pMin, pMax,
        ScaleAlpha(kColCardTop, alpha),
        ScaleAlpha(kColCardTop, alpha),
        ScaleAlpha(kColCardBottom, alpha),
        ScaleAlpha(kColCardBottom, alpha));

    dl->AddRect(pMin, pMax, ScaleAlpha(IM_COL32(255, 255, 255, 24), alpha), rounding, 0, 1.0f);
    dl->AddLine(
        ImVec2(pMin.x + rounding, pMin.y + 1.0f),
        ImVec2(pMax.x - rounding, pMin.y + 1.0f),
        ScaleAlpha(accentEdge ? accentEdge : kColSpecular, alpha), 1.4f);
}

struct DynamicCard3D {
    ImDrawListSplitter splitter;
    ImVec2 pMin;
    float width;
    float rounding;
    float alpha;
    ImU32 accentEdge;
};

void Begin3DCard(DynamicCard3D& card, float rounding, float alpha, ImU32 accentEdge = 0) {
    ImDrawList* dl = ImGui::GetWindowDrawList();
    card.splitter.Split(dl, 2);
    card.splitter.SetCurrentChannel(dl, 1);
    card.pMin = ImGui::GetCursorScreenPos();
    card.width = ImGui::GetContentRegionAvail().x;
    card.rounding = rounding;
    card.alpha = alpha;
    card.accentEdge = accentEdge;

    ImGui::BeginGroup();
    ImGui::Dummy(ImVec2(0.0f, 6.0f));
    ImGui::Indent(8.0f);
}

void End3DCard(DynamicCard3D& card) {
    ImGui::Unindent(8.0f);
    ImGui::Dummy(ImVec2(0.0f, 6.0f));
    ImGui::EndGroup();

    const float endY = ImGui::GetItemRectMax().y;
    const ImVec2 pMax(card.pMin.x + card.width, endY);

    ImDrawList* dl = ImGui::GetWindowDrawList();
    card.splitter.SetCurrentChannel(dl, 0);
    Draw3DCardBackground(dl, card.pMin, pMax, card.rounding, card.alpha, card.accentEdge);
    card.splitter.Merge(dl);
}

void DrawSpinning3DCube(ImDrawList* dl, ImVec2 center, float size, float t, float alpha) {
    static constexpr float kVerts[8][3] = {
        {-1, -1, -1}, {1, -1, -1}, {1, 1, -1}, {-1, 1, -1},
        {-1, -1,  1}, {1, -1,  1}, {1, 1,  1}, {-1, 1,  1}
    };
    static constexpr int kEdges[12][2] = {
        {0,1},{1,2},{2,3},{3,0},
        {4,5},{5,6},{6,7},{7,4},
        {0,4},{1,5},{2,6},{3,7}
    };

    const float ay = t * 1.15f;
    const float ax = std::sin(t * 0.7f) * 0.55f + 0.45f;
    const float cy = std::cos(ay), sy = std::sin(ay);
    const float cx = std::cos(ax), sx = std::sin(ax);

    ImVec2 proj[8];
    for (int i = 0; i < 8; ++i) {
        const float vx = kVerts[i][0];
        const float vy = kVerts[i][1];
        const float vz = kVerts[i][2];

        const float rx = vx * cy + vz * sy;
        const float rz1 = -vx * sy + vz * cy;
        const float ry = vy * cx - rz1 * sx;
        const float rz = vy * sx + rz1 * cx;

        const float persp = size / (3.2f - rz * 0.65f);
        proj[i] = ImVec2(center.x + rx * persp, center.y + ry * persp);
    }

    const ImU32 lineCol = ScaleAlpha(kColAccent, alpha);
    const ImU32 glowCol = ScaleAlpha(kColViolet, alpha * 0.65f);
    for (int e = 0; e < 12; ++e) {
        const ImU32 col = (e >= 4 && e < 8) ? glowCol : lineCol;
        dl->AddLine(proj[kEdges[e][0]], proj[kEdges[e][1]], col, 1.5f);
    }
}

bool ToggleSwitch3D(const char* id, const char* label, const char* desc, bool* v, float alpha) {
    ImGuiWindow* win = ImGui::GetCurrentWindow();
    if (!win || win->SkipItems) return false;

    const float w = std::max(80.0f, ImGui::GetContentRegionAvail().x - 8.0f);
    const float h = desc ? 46.0f : 36.0f;
    const ImVec2 pos = ImGui::GetCursorScreenPos();
    const ImRect bb(pos, ImVec2(pos.x + w, pos.y + h));

    ImGui::ItemSize(bb);
    const ImGuiID gid = ImGui::GetID(id);
    if (!ImGui::ItemAdd(bb, gid)) return false;

    bool hovered = false, held = false;
    const bool pressed = ImGui::ButtonBehavior(bb, gid, &hovered, &held);
    if (pressed) *v = !(*v);

    ImDrawList* dl = ImGui::GetWindowDrawList();
    const float padX = 6.0f;
    if (hovered || held) {
        dl->AddRectFilled(bb.Min, bb.Max, ScaleAlpha(IM_COL32(255, 255, 255, 14), alpha), 9.0f);
    }

    const float textY = desc ? (pos.y + 6.0f) : (pos.y + (h - ImGui::GetFontSize()) * 0.5f);
    dl->AddText(ImVec2(pos.x + padX, textY), ScaleAlpha(*v ? kColTextPrimary : IM_COL32(210, 218, 232, 235), alpha), label);
    if (desc) {
        dl->AddText(ImVec2(pos.x + padX, textY + 18.0f), ScaleAlpha(kColTextMuted, alpha), desc);
    }

    const float trackW = 42.0f;
    const float trackH = 22.0f;
    const ImVec2 trMin(pos.x + w - trackW - padX, pos.y + (h - trackH) * 0.5f);
    const ImVec2 trMax(trMin.x + trackW, trMin.y + trackH);

    const ImU32 trackCol = *v ? ScaleAlpha(kColAccent, alpha * 0.85f) : ScaleAlpha(IM_COL32(42, 47, 66, 255), alpha);
    dl->AddRectFilled(trMin, trMax, trackCol, trackH * 0.5f);
    dl->AddRect(trMin, trMax, ScaleAlpha(IM_COL32(255, 255, 255, *v ? 90 : 25), alpha), trackH * 0.5f, 0, 1.0f);

    const float knobR = 8.0f;
    const float knobX = *v ? (trMax.x - knobR - 3.0f) : (trMin.x + knobR + 3.0f);
    const float knobY = (trMin.y + trMax.y) * 0.5f;
    dl->AddCircleFilled(ImVec2(knobX, knobY + 1.5f), knobR, ScaleAlpha(kColShadow, alpha), 18);
    dl->AddCircleFilled(ImVec2(knobX, knobY), knobR, ScaleAlpha(IM_COL32(250, 252, 255, 255), alpha), 18);

    return pressed;
}

bool Slider3D(const char* label, float* val, float vmin, float vmax, const char* fmt, float alpha) {
    const float avail = std::max(80.0f, ImGui::GetContentRegionAvail().x - 8.0f);
    ImGui::PushStyleColor(ImGuiCol_Text, ScaleAlpha(kColTextMuted, alpha));
    ImGui::TextUnformatted(label);
    ImGui::PopStyleColor();
    ImGui::SameLine();
    char buf[32];
    std::snprintf(buf, sizeof(buf), fmt, *val);
    const float textW = ImGui::CalcTextSize(buf).x;
    ImGui::SetCursorPosX(ImGui::GetCursorPosX() + std::max(0.0f, ImGui::GetContentRegionAvail().x - textW - 10.0f));
    ImGui::PushStyleColor(ImGuiCol_Text, ScaleAlpha(kColAccent, alpha));
    ImGui::TextUnformatted(buf);
    ImGui::PopStyleColor();

    std::string hidden = std::string("##") + label;
    ImGui::SetNextItemWidth(avail);
    const bool changed = ImGui::SliderFloat(hidden.c_str(), val, vmin, vmax, "");
    ImGui::Dummy(ImVec2(0.0f, 4.0f));
    return changed;
}

} // namespace

void MenuUI::Render(ModState& state, float dispW, float dispH, float dt, float elapsed) {
    // Animate open/close smoothly
    const float speed = 5.8f;
    if (state.menuVisible) {
        state.menuAnimProgress = std::min(1.0f, state.menuAnimProgress + dt * speed);
    } else {
        state.menuAnimProgress = std::max(0.0f, state.menuAnimProgress - dt * speed);
    }

    // Draggable + tappable floating toggle pill
    static bool sPillInit = false;
    static ImVec2 sPillPos(18.0f, 90.0f);
    static bool sPillDragging = false;
    static ImVec2 sPillDragStart(0.0f, 0.0f);

    if (!sPillInit) {
        sPillPos = ImVec2(18.0f, std::max(64.0f, dispH * 0.14f));
        sPillInit = true;
    }
    sPillPos.x = Math::Clamp(sPillPos.x, 8.0f, std::max(8.0f, dispW - 62.0f));
    sPillPos.y = Math::Clamp(sPillPos.y, 14.0f, std::max(14.0f, dispH - 68.0f));

    ImGui::SetNextWindowPos(sPillPos, ImGuiCond_Always);
    ImGui::SetNextWindowSize(ImVec2(54.0f, 54.0f), ImGuiCond_Always);
    ImGui::PushStyleVar(ImGuiStyleVar_WindowPadding, ImVec2(0, 0));
    ImGui::PushStyleVar(ImGuiStyleVar_WindowRounding, 27.0f);
    ImGui::PushStyleVar(ImGuiStyleVar_WindowBorderSize, 0.0f);
    ImGui::PushStyleColor(ImGuiCol_WindowBg, IM_COL32(0, 0, 0, 0));

    ImGuiWindowFlags pillFlags = ImGuiWindowFlags_NoTitleBar | ImGuiWindowFlags_NoResize |
                                 ImGuiWindowFlags_NoScrollbar | ImGuiWindowFlags_NoCollapse |
                                 ImGuiWindowFlags_NoMove;
    if (ImGui::Begin("##CT_TogglePill", nullptr, pillFlags)) {
        const ImVec2 center = ImVec2(sPillPos.x + 27.0f, sPillPos.y + 27.0f);
        ImDrawList* dl = ImGui::GetWindowDrawList();

        dl->AddCircleFilled(ImVec2(center.x, center.y + 3.0f), 24.0f, IM_COL32(0, 0, 0, 145), 32);
        dl->AddCircleFilled(center, 23.0f, state.menuVisible ? IM_COL32(25, 36, 54, 245) : IM_COL32(15, 18, 28, 238), 32);
        dl->AddCircle(center, 23.0f, state.menuVisible ? kColAccent : IM_COL32(120, 200, 255, 110), 32, 1.8f);
        DrawSpinning3DCube(dl, center, 10.5f, elapsed, 0.95f);

        ImGui::InvisibleButton("##CT_PillBtn", ImVec2(54.0f, 54.0f));
        if (ImGui::IsItemActivated()) {
            sPillDragging = false;
            sPillDragStart = sPillPos;
        }
        if (ImGui::IsItemActive()) {
            const ImVec2 delta = ImGui::GetMouseDragDelta(0, 0.0f);
            if (std::fabs(delta.x) > 6.0f || std::fabs(delta.y) > 6.0f) {
                sPillDragging = true;
            }
            if (sPillDragging) {
                sPillPos.x = Math::Clamp(sPillDragStart.x + delta.x, 8.0f, std::max(8.0f, dispW - 62.0f));
                sPillPos.y = Math::Clamp(sPillDragStart.y + delta.y, 14.0f, std::max(14.0f, dispH - 68.0f));
            }
        }
        if (ImGui::IsItemDeactivated() && !sPillDragging) {
            state.menuVisible = !state.menuVisible;
        }
    }
    ImGui::End();
    ImGui::PopStyleColor();
    ImGui::PopStyleVar(3);

    // Toast notification banner (works even while menu is closed)
    if (state.statusToastTimer > 0.0f && !state.statusToast.empty()) {
        const float toastAlpha = Math::Clamp(state.statusToastTimer * 1.5f, 0.0f, 1.0f);
        const ImVec2 textSz = ImGui::CalcTextSize(state.statusToast.c_str());
        const float bw = textSz.x + 36.0f;
        const float bh = 36.0f;
        const ImVec2 bMin((dispW - bw) * 0.5f, 26.0f);
        const ImVec2 bMax(bMin.x + bw, bMin.y + bh);
        ImDrawList* fg = ImGui::GetForegroundDrawList();
        Draw3DCardBackground(fg, bMin, bMax, 18.0f, toastAlpha, kColAccent);
        fg->AddText(ImVec2(bMin.x + 18.0f, bMin.y + (bh - textSz.y) * 0.5f),
                    ScaleAlpha(kColTextPrimary, toastAlpha), state.statusToast.c_str());
    }

    if (state.menuAnimProgress <= 0.01f) {
        return;
    }

    const float eased = Math::EaseOutCubic(state.menuAnimProgress);
    const float alpha = eased;
    const float scale = Math::Lerp(0.86f, 1.0f, eased);
    const float slideY = Math::Lerp(28.0f, 0.0f, eased);

    const float baseW = std::min(580.0f, dispW * 0.90f);
    const float baseH = std::min(370.0f, dispH * 0.84f);
    const float curW = baseW * scale;
    const float curH = baseH * scale;
    const ImVec2 winPos((dispW - curW) * 0.5f, (dispH - curH) * 0.5f + slideY);

    // Dim backdrop & close menu if tapping outside main window & pill
    ImGui::GetBackgroundDrawList()->AddRectFilled(
        ImVec2(0.0f, 0.0f), ImVec2(dispW, dispH),
        ScaleAlpha(IM_COL32(4, 6, 12, 115), alpha));

    if (state.menuVisible && ImGui::IsMouseClicked(0)) {
        const ImVec2 mp = ImGui::GetMousePos();
        const bool insideMenu = (mp.x >= winPos.x && mp.x <= winPos.x + curW &&
                                 mp.y >= winPos.y && mp.y <= winPos.y + curH);
        const bool insidePill = (mp.x >= sPillPos.x - 4.0f && mp.x <= sPillPos.x + 58.0f &&
                                 mp.y >= sPillPos.y - 4.0f && mp.y <= sPillPos.y + 58.0f);
        if (!insideMenu && !insidePill) {
            state.menuVisible = false;
        }
    }

    ImGui::SetNextWindowPos(winPos, ImGuiCond_Always);
    ImGui::SetNextWindowSize(ImVec2(curW, curH), ImGuiCond_Always);

    ImGui::PushStyleVar(ImGuiStyleVar_Alpha, alpha);
    ImGui::PushStyleVar(ImGuiStyleVar_WindowRounding, 16.0f);
    ImGui::PushStyleVar(ImGuiStyleVar_WindowBorderSize, 0.0f);
    ImGui::PushStyleVar(ImGuiStyleVar_WindowPadding, ImVec2(14.0f, 12.0f));
    ImGui::PushStyleColor(ImGuiCol_WindowBg, IM_COL32(0, 0, 0, 0));

    ImGuiWindowFlags winFlags = ImGuiWindowFlags_NoTitleBar | ImGuiWindowFlags_NoResize |
                                ImGuiWindowFlags_NoMove | ImGuiWindowFlags_NoCollapse |
                                ImGuiWindowFlags_NoScrollbar;

    if (ImGui::Begin("##CursedTrollMain", nullptr, winFlags)) {
        ImDrawList* dl = ImGui::GetWindowDrawList();
        const ImVec2 pMin = ImGui::GetWindowPos();
        const ImVec2 pMax = ImVec2(pMin.x + curW, pMin.y + curH);

        dl->AddRectFilled(ImVec2(pMin.x + 4.0f, pMin.y + 8.0f),
                          ImVec2(pMax.x + 4.0f, pMax.y + 10.0f),
                          ScaleAlpha(IM_COL32(0, 0, 0, 175), alpha), 16.0f);
        dl->AddRectFilledMultiColor(pMin, pMax,
                                    ScaleAlpha(kColBgTop, alpha), ScaleAlpha(kColBgTop, alpha),
                                    ScaleAlpha(kColBgBottom, alpha), ScaleAlpha(kColBgBottom, alpha));
        dl->AddRect(pMin, pMax, ScaleAlpha(IM_COL32(120, 200, 255, 55), alpha), 16.0f, 0, 1.2f);
        dl->AddLine(ImVec2(pMin.x + 20.0f, pMin.y + 1.0f), ImVec2(pMax.x - 20.0f, pMin.y + 1.0f),
                    ScaleAlpha(kColSpecular, alpha), 1.6f);

        // Header bar
        const float headerH = 44.0f;
        DrawSpinning3DCube(dl, ImVec2(pMin.x + 30.0f, pMin.y + 28.0f), 11.5f, elapsed, alpha);

        dl->AddText(ImVec2(pMin.x + 52.0f, pMin.y + 15.0f), ScaleAlpha(kColTextPrimary, alpha), "CURSED TROLL");
        dl->AddText(ImVec2(pMin.x + 52.0f, pMin.y + 31.0f), ScaleAlpha(kColTextMuted, alpha), state.runtimeSummary.c_str());

        ImGui::SetCursorScreenPos(ImVec2(pMax.x - 42.0f, pMin.y + 14.0f));
        if (ImGui::Button("X##CloseMenu", ImVec2(28.0f, 26.0f))) {
            state.menuVisible = false;
        }

        ImGui::SetCursorScreenPos(ImVec2(pMin.x + 14.0f, pMin.y + headerH + 10.0f));
        dl->AddLine(ImVec2(pMin.x + 14.0f, pMin.y + headerH + 6.0f),
                    ImVec2(pMax.x - 14.0f, pMin.y + headerH + 6.0f),
                    ScaleAlpha(IM_COL32(255, 255, 255, 20), alpha), 1.0f);

        const float navW = 114.0f;
        const float contentH = curH - headerH - 26.0f;

        ImGui::BeginChild("##NavRail", ImVec2(navW, contentH), false);
        static constexpr const char* kTabs[6] = {
            "Player", "ESP", "Items", "Combat / AI", "Visuals", "Creators"
        };
        for (int i = 0; i < 6; ++i) {
            const bool active = (state.activeTab == i);
            const ImVec2 bPos = ImGui::GetCursorScreenPos();
            const ImVec2 bSize(navW - 6.0f, 38.0f);
            if (active) {
                Draw3DCardBackground(dl, bPos, ImVec2(bPos.x + bSize.x, bPos.y + bSize.y), 9.0f, alpha, kColAccent);
                dl->AddRectFilled(ImVec2(bPos.x + 2.0f, bPos.y + 8.0f),
                                  ImVec2(bPos.x + 5.5f, bPos.y + bSize.y - 8.0f),
                                  ScaleAlpha(kColAccent, alpha), 2.0f);
            }
            ImGui::PushStyleColor(ImGuiCol_Button, IM_COL32(0, 0, 0, 0));
            ImGui::PushStyleColor(ImGuiCol_ButtonHovered, ScaleAlpha(IM_COL32(255, 255, 255, 16), alpha));
            ImGui::PushStyleColor(ImGuiCol_ButtonActive, ScaleAlpha(kColAccentSoft, alpha));
            ImGui::PushStyleColor(ImGuiCol_Text, ScaleAlpha(active ? kColTextPrimary : kColTextMuted, alpha));
            if (ImGui::Button(kTabs[i], bSize)) {
                state.activeTab = i;
            }
            ImGui::PopStyleColor(4);
            ImGui::Spacing();
        }
        ImGui::EndChild();

        ImGui::SameLine();

        ImGui::BeginChild("##TabBody", ImVec2(0.0f, contentH), false);

        if (state.activeTab == 0) {
            DynamicCard3D card;
            Begin3DCard(card, 12.0f, alpha);
            ToggleSwitch3D("##spd", "Speed Multiplier", "Boost survivor & enemy walk/sprint speed", &state.speedEnabled, alpha);
            if (state.speedEnabled) {
                Slider3D("Speed Factor", &state.speedMultiplier, 1.0f, 5.0f, "%.1fx", alpha);
            }
            ToggleSwitch3D("##noclip", "Noclip (Walk Through Walls)", "Disable CharacterController + fly with joystick", &state.noclipEnabled, alpha);
            if (state.noclipEnabled) {
                Slider3D("Flight Speed", &state.noclipSpeed, 2.0f, 20.0f, "%.1f m/s", alpha);
            }
            ToggleSwitch3D("##grav", "Custom Gravity", "Override survivor gravity multiplier", &state.gravityEnabled, alpha);
            if (state.gravityEnabled) {
                Slider3D("Gravity Scale", &state.gravityValue, 0.0f, 2.0f, "%.2f", alpha);
            }
            ToggleSwitch3D("##god", "God Mode", "Block local player caught/hit flags", &state.godModeEnabled, alpha);
            ToggleSwitch3D("##trap", "Anti Bear Trap", "Force bear traps closed on map", &state.antiBearTrapEnabled, alpha);
            End3DCard(card);
        } else if (state.activeTab == 1) {
            DynamicCard3D card;
            Begin3DCard(card, 12.0f, alpha);
            ToggleSwitch3D("##espMaster", "2D ESP Overlay", "Draw boxes, snaplines & distances on screen", &state.espEnabled, alpha);
            ToggleSwitch3D("##espEnemy", "Show Enemies (Granny / Grandpa)", nullptr, &state.espEnemies, alpha);
            ToggleSwitch3D("##espPly", "Show Other Players", nullptr, &state.espPlayers, alpha);
            ToggleSwitch3D("##espItem", "Show Items", nullptr, &state.espItems, alpha);
            ToggleSwitch3D("##espBox", "2D Corner Boxes", nullptr, &state.espBoxes, alpha);
            ToggleSwitch3D("##espLine", "Snaplines", nullptr, &state.espSnaplines, alpha);
            ToggleSwitch3D("##espDist", "Show Distance (m)", nullptr, &state.espDistance, alpha);
            Slider3D("Item ESP Max Distance", &state.espItemMaxDist, 10.0f, 120.0f, "%.0f m", alpha);
            ToggleSwitch3D("##itemOutline", "Native Item Outline Glow", "Enable game ItemToggleOutline on all items", &state.itemOutlineEnabled, alpha);
            End3DCard(card);
        } else if (state.activeTab == 2) {
            // ITEMS TAB — category filter buttons + Bring All Keys + scrollable list
            static int sItemCatFilter = -1; // -1 = All
            DynamicCard3D topCard;
            Begin3DCard(topCard, 12.0f, alpha);
            if (ImGui::Button("Bring All Keys Near Me", ImVec2(-8.0f, 30.0f))) {
                state.pendingBringAllKeys = true;
            }
            ImGui::Dummy(ImVec2(0.0f, 4.0f));
            struct CatBtn { const char* label; int cat; };
            static constexpr CatBtn kCats[] = {
                {"All", -1}, {"Keys", 0}, {"Weapons", 1}, {"Tools", 2}, {"Escape", 3}, {"Other", 4}
            };
            for (int c = 0; c < 6; ++c) {
                if (c > 0 && c != 3) ImGui::SameLine();
                const bool sel = (sItemCatFilter == kCats[c].cat);
                if (sel) ImGui::PushStyleColor(ImGuiCol_Button, ScaleAlpha(kColAccent, alpha * 0.85f));
                if (ImGui::Button(kCats[c].label, ImVec2(76.0f, 26.0f))) {
                    sItemCatFilter = kCats[c].cat;
                }
                if (sel) ImGui::PopStyleColor();
            }
            End3DCard(topCard);
            ImGui::Dummy(ImVec2(0.0f, 8.0f));

            for (std::size_t id = 1; id < Offsets::kPickUpObjectCount; ++id) {
                const auto u8id = static_cast<std::uint8_t>(id);
                if (sItemCatFilter >= 0 && static_cast<int>(Offsets::GetPickUpCategory(u8id)) != sItemCatFilter) {
                    continue;
                }
                const char* name = Offsets::GetPickUpObjectName(u8id);

                const ImVec2 rMin = ImGui::GetCursorScreenPos();
                const float rowW = ImGui::GetContentRegionAvail().x - 4.0f;
                const ImVec2 rMax(rMin.x + rowW, rMin.y + 34.0f);
                Draw3DCardBackground(ImGui::GetWindowDrawList(), rMin, rMax, 8.0f, alpha);

                ImGui::GetWindowDrawList()->AddText(
                    ImVec2(rMin.x + 10.0f, rMin.y + 9.0f),
                    ScaleAlpha(kColTextPrimary, alpha), name);
                ImGui::SetCursorScreenPos(ImVec2(rMax.x - 86.0f, rMin.y + 5.0f));
                char btnId[32];
                std::snprintf(btnId, sizeof(btnId), "Spawn##it%zu", id);
                if (ImGui::Button(btnId, ImVec2(76.0f, 24.0f))) {
                    state.pendingSpawnItemId = static_cast<int>(id);
                }
                ImGui::SetCursorScreenPos(ImVec2(rMin.x, rMax.y + 6.0f));
                ImGui::Dummy(ImVec2(0, 0));
            }
        } else if (state.activeTab == 3) {
            DynamicCard3D card;
            Begin3DCard(card, 12.0f, alpha);
            ToggleSwitch3D("##infSg", "Infinite Shotgun Ammo", "Keep ShotgunManager loaded every frame", &state.infShotgunAmmo, alpha);
            ToggleSwitch3D("##infCb", "Infinite Crossbow / No Cooldown", "Keep syringe loaded & reset fire state", &state.infCrossbowAmmo, alpha);
            ToggleSwitch3D("##blindAi", "Blind Granny & Grandpa AI", "Zero EnemyEye & EnemyEyeGrandpa sight range", &state.blindEnemyAI, alpha);
            End3DCard(card);
        } else if (state.activeTab == 4) {
            DynamicCard3D card;
            Begin3DCard(card, 12.0f, alpha);
            ToggleSwitch3D("##fovOn", "Custom Camera FOV", "Override main camera field of view", &state.fovEnabled, alpha);
            if (state.fovEnabled) {
                Slider3D("FOV Degrees", &state.customFov, 60.0f, 120.0f, "%.0f deg", alpha);
            }
            ToggleSwitch3D("##noFog", "Remove Fog", "Disable RenderSettings fog & density", &state.noFogEnabled, alpha);
            ToggleSwitch3D("##noShake", "No Camera Shake", "Zero ShakePlayerCam duration & magnitude", &state.noCamShakeEnabled, alpha);
            End3DCard(card);
        } else if (state.activeTab == 5) {
            DynamicCard3D c1;
            Begin3DCard(c1, 12.0f, alpha, kColAccent);
            ImGui::TextColored(ImVec4(0.28f, 0.81f, 1.0f, alpha), "@xantapers");
            ImGui::TextWrapped("Лучшие читы и моды на iOS в этом ТГК");
            ImGui::Dummy(ImVec2(0.0f, 4.0f));
            if (ImGui::Button("Open @xantapers##tg1", ImVec2(180.0f, 30.0f))) {
                OpenTelegramUrl("xantapers");
            }
            End3DCard(c1);

            ImGui::Dummy(ImVec2(0.0f, 10.0f));

            DynamicCard3D c2;
            Begin3DCard(c2, 12.0f, alpha, kColViolet);
            ImGui::TextColored(ImVec4(0.60f, 0.46f, 1.0f, alpha), "@carboniosdev");
            ImGui::TextWrapped("Интересные IPA файлы и релизы для iOS");
            ImGui::Dummy(ImVec2(0.0f, 4.0f));
            if (ImGui::Button("Open @carboniosdev##tg2", ImVec2(180.0f, 30.0f))) {
                OpenTelegramUrl("carboniosdev");
            }
            End3DCard(c2);
        }

        ImGui::Dummy(ImVec2(0.0f, 14.0f));
        ImGui::EndChild();
    }
    ImGui::End();
    ImGui::PopStyleColor();
    ImGui::PopStyleVar(4);
}

void MenuUI::DrawESP(ImDrawList* bgList, const ModState& state) const {
    if (!bgList || !state.espEnabled || state.espSnapshot.entities.empty()) return;

    const float dispW = state.espSnapshot.displayWidth;
    const float dispH = state.espSnapshot.displayHeight;
    const ImVec2 originLine(dispW * 0.5f, dispH);

    for (const EspEntity& ent : state.espSnapshot.entities) {
        ImU32 color = IM_COL32(255, 78, 96, 255);
        if (ent.category == EspCategory::Player) {
            color = IM_COL32(72, 208, 255, 255);
        } else if (ent.category == EspCategory::Item) {
            color = IM_COL32(118, 255, 162, 235);
        }

        const float fx = ent.screenFeet.x;
        const float fy = ent.screenFeet.y;
        float boxH = 38.0f;
        float topY = fy - boxH;

        if (ent.hasHead) {
            const float diff = fy - ent.screenHead.y;
            if (diff > 10.0f && diff < dispH * 0.9f) {
                boxH = diff;
                topY = ent.screenHead.y;
            }
        }
        const float boxW = (ent.category == EspCategory::Item) ? std::max(18.0f, boxH * 0.9f) : std::max(22.0f, boxH * 0.52f);
        const float leftX = fx - boxW * 0.5f;
        const float rightX = fx + boxW * 0.5f;

        if (state.espSnaplines) {
            bgList->AddLine(originLine, ImVec2(fx, fy), IM_COL32(0, 0, 0, 120), 2.2f);
            bgList->AddLine(originLine, ImVec2(fx, fy), color, 1.1f);
        }

        if (state.espBoxes) {
            const float corner = std::min(boxW, boxH) * 0.28f;
            auto drawCorner = [&](ImVec2 a, ImVec2 b, ImVec2 c) {
                bgList->AddLine(a, b, IM_COL32(0, 0, 0, 170), 3.0f);
                bgList->AddLine(a, c, IM_COL32(0, 0, 0, 170), 3.0f);
                bgList->AddLine(a, b, color, 1.6f);
                bgList->AddLine(a, c, color, 1.6f);
            };
            drawCorner(ImVec2(leftX, topY), ImVec2(leftX + corner, topY), ImVec2(leftX, topY + corner));
            drawCorner(ImVec2(rightX, topY), ImVec2(rightX - corner, topY), ImVec2(rightX, topY + corner));
            drawCorner(ImVec2(leftX, fy), ImVec2(leftX + corner, fy), ImVec2(leftX, fy - corner));
            drawCorner(ImVec2(rightX, fy), ImVec2(rightX - corner, fy), ImVec2(rightX, fy - corner));
        }

        if (state.espNames || state.espDistance) {
            char tag[128];
            if (state.espNames && state.espDistance) {
                std::snprintf(tag, sizeof(tag), "%s [%.0fm]", ent.label.c_str(), ent.distance);
            } else if (state.espNames) {
                std::snprintf(tag, sizeof(tag), "%s", ent.label.c_str());
            } else {
                std::snprintf(tag, sizeof(tag), "%.0fm", ent.distance);
            }
            const ImVec2 sz = ImGui::CalcTextSize(tag);
            const ImVec2 txtPos(fx - sz.x * 0.5f, topY - sz.y - 4.0f);
            bgList->AddRectFilled(
                ImVec2(txtPos.x - 4.0f, txtPos.y - 1.5f),
                ImVec2(txtPos.x + sz.x + 4.0f, txtPos.y + sz.y + 1.5f),
                IM_COL32(8, 10, 16, 175), 4.0f);
            bgList->AddText(txtPos, color, tag);
        }
    }
}

} // namespace CursedTroll
