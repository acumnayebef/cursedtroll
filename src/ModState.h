#pragma once

#include "MathUtils.h"
#include <cstdint>
#include <string>
#include <vector>

namespace CursedTroll {

enum class EspCategory : std::uint8_t {
    EnemyBot = 0,
    Player = 1,
    Item = 2
};

struct EspEntity {
    EspCategory category{EspCategory::Item};
    std::string label;
    float distance{0.0f};
    Math::Vec2 screenFeet{};
    Math::Vec2 screenHead{};
    bool hasHead{false};
};

struct EspFrameSnapshot {
    float displayWidth{0.0f};
    float displayHeight{0.0f};
    std::vector<EspEntity> entities;
};

struct ModState {
    // Menu & animation state
    bool menuVisible{false};
    float menuAnimProgress{0.0f}; // 0.0 = closed, 1.0 = open
    int activeTab{0};

    // Build / runtime diagnostics
    bool buildVerified{false};
    std::string runtimeSummary{"Waiting for UnityFramework..."};

    // Movement
    bool speedEnabled{false};
    float speedMultiplier{1.8f};
    bool noclipEnabled{false};
    float noclipSpeed{8.0f};
    bool gravityEnabled{false};
    float gravityValue{0.25f};

    // Defense
    bool godModeEnabled{false};
    bool antiBearTrapEnabled{false};

    // ESP & Outlines
    bool espEnabled{false};
    bool espEnemies{true};
    bool espPlayers{true};
    bool espItems{true};
    bool espBoxes{true};
    bool espSnaplines{true};
    bool espDistance{true};
    bool espNames{true};
    float espItemMaxDist{45.0f};
    bool itemOutlineEnabled{false};

    // Combat & AI
    bool infShotgunAmmo{false};
    bool infCrossbowAmmo{false};
    bool blindEnemyAI{false};

    // Visuals
    bool fovEnabled{false};
    float customFov{90.0f};
    bool noFogEnabled{false};
    bool noCamShakeEnabled{false};

    // Item Spawner / Bring
    int pendingSpawnItemId{-1}; // -1 = none, 0..50 = PickUpObject
    bool pendingBringAllKeys{false};
    char itemSearchBuf[64]{};

    // UI status feedback
    std::string statusToast;
    float statusToastTimer{0.0f};

    // Per-frame ESP snapshot generated on main thread
    EspFrameSnapshot espSnapshot;
};

} // namespace CursedTroll
