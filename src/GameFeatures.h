#pragma once

#include "Il2CppBridge.h"
#include "ModState.h"
#include <vector>

namespace CursedTroll {

class GameFeatures {
public:
    void Update(ModState& state, float dispW, float dispH, float uiDeltaTime);

private:
    Il2CppBridge bridge_;
    float cacheTimer_{10.0f};
    float slowApplyTimer_{10.0f};

    // Scene object caches (refreshed every ~0.5s on the main thread)
    std::vector<void*> fpcList_;
    std::vector<void*> epcList_;
    std::vector<void*> attackedList_;
    std::vector<void*> bearTrapList_;
    std::vector<void*> enemyGrannyAI_;
    std::vector<void*> enemyGrandpaAI_;
    std::vector<void*> enemyEyes_;
    std::vector<void*> enemyGrandpaEyes_;
    std::vector<void*> shotgunManagers_;
    std::vector<void*> crossbows_;
    std::vector<void*> camShakes_;
    std::vector<void*> itemOutlines_;
    std::vector<void*> pickupItems_;

    // Baseline restoration state so toggling off restores original values
    bool hasBaseFpc_{false};
    float baseWalkSpeed_{3.5f};
    float baseCrouchSpeed_{1.8f};
    float baseGravity_{1.0f};

    bool hasBaseEpc_{false};
    float baseEpcWalk_{3.5f};
    float baseEpcSprint_{6.0f};
    float baseEpcEasy_{4.5f};
    float baseEpcNormal_{5.5f};
    float baseEpcHard_{6.5f};
    float baseEpcExtreme_{7.5f};
    float baseEpcImpossible_{8.5f};
    float baseEpcPractise_{4.0f};

    bool wasSpeedEnabled_{false};
    bool wasNoclipEnabled_{false};
    bool wasGravityEnabled_{false};
    bool wasFovEnabled_{false};
    float baseFov_{60.0f};
    bool wasOutlineEnabled_{false};
    bool wasBlindEnabled_{false};
    bool wasNoFogEnabled_{false};

    void RefreshCaches();
    void* FindLocalController(bool& outIsEnemyPlayer) const;
    void ApplyMovement(ModState& state, void* mainCam);
    void ApplyDefenseAndCombat(const ModState& state);
    void ApplyVisuals(const ModState& state, void* mainCam);
    void ProcessItemSpawning(ModState& state, void* mainCam);
    void BuildEspSnapshot(ModState& state, void* mainCam, float dispW, float dispH);
};

} // namespace CursedTroll
