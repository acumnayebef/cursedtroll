#import "GameFeatures.h"
#import "Offsets.h"
#import <cmath>

namespace CursedTroll {

namespace {

bool IsKeyItemId(std::uint8_t id) {
    return Offsets::GetPickUpCategory(id) == Offsets::ItemCategory::Keys;
}

} // namespace

void GameFeatures::Update(ModState& state, float dispW, float dispH, float uiDeltaTime) {
    if (state.statusToastTimer > 0.0f) {
        state.statusToastTimer = std::max(0.0f, state.statusToastTimer - uiDeltaTime);
        if (state.statusToastTimer <= 0.0f) {
            state.statusToast.clear();
        }
    }

    if (!bridge_.IsReady()) {
        if (!bridge_.Initialize()) {
            state.buildVerified = false;
            state.runtimeSummary = bridge_.StatusMessage();
            return;
        }
    }

    state.buildVerified = bridge_.IsBuildVerified();
    state.runtimeSummary = bridge_.StatusMessage();

    if (!state.buildVerified) {
        // Gate active memory writes if the binary/bundle build does not match
        state.espSnapshot.entities.clear();
        return;
    }

    cacheTimer_ += uiDeltaTime;
    slowApplyTimer_ += uiDeltaTime;

    const bool needSceneCache =
        state.speedEnabled || wasSpeedEnabled_ ||
        state.noclipEnabled || wasNoclipEnabled_ ||
        state.gravityEnabled || wasGravityEnabled_ ||
        state.godModeEnabled ||
        state.antiBearTrapEnabled ||
        state.espEnabled ||
        state.itemOutlineEnabled || wasOutlineEnabled_ ||
        state.infShotgunAmmo ||
        state.infCrossbowAmmo ||
        state.blindEnemyAI || wasBlindEnabled_ ||
        state.noCamShakeEnabled ||
        state.pendingSpawnItemId >= 0 ||
        state.pendingBringAllKeys;

    if (needSceneCache && cacheTimer_ >= 0.55f) {
        cacheTimer_ = 0.0f;
        RefreshCaches();
    }

    void* mainCam = bridge_.GetMainCamera();

    ApplyMovement(state, mainCam);
    ApplyDefenseAndCombat(state);
    ApplyVisuals(state, mainCam);
    ProcessItemSpawning(state, mainCam);
    BuildEspSnapshot(state, mainCam, dispW, dispH);
}

void GameFeatures::RefreshCaches() {
    fpcList_ = bridge_.FindObjectsOfType("Assembly-CSharp.dll", "", "FirstPersonController", false);
    epcList_ = bridge_.FindObjectsOfType("Assembly-CSharp.dll", "", "EnemyPlayerController", false);
    attackedList_ = bridge_.FindObjectsOfType("Assembly-CSharp.dll", "", "HandleEnemyAttacked", false);
    bearTrapList_ = bridge_.FindObjectsOfType("Assembly-CSharp.dll", "", "BearTrapMultiplayer", false);
    enemyGrannyAI_ = bridge_.FindObjectsOfType("Assembly-CSharp.dll", "", "EnemyAIGrannyMulti", false);
    enemyGrandpaAI_ = bridge_.FindObjectsOfType("Assembly-CSharp.dll", "", "EnemyAIGrandpaMulti", false);
    enemyEyes_ = bridge_.FindObjectsOfType("Assembly-CSharp.dll", "", "EnemyEye", false);
    enemyGrandpaEyes_ = bridge_.FindObjectsOfType("Assembly-CSharp.dll", "", "EnemyEyeGrandpa", false);
    shotgunManagers_ = bridge_.FindObjectsOfType("Assembly-CSharp.dll", "", "ShotgunManager", false);
    crossbows_ = bridge_.FindObjectsOfType("Assembly-CSharp.dll", "", "HandleCrossBow", false);
    camShakes_ = bridge_.FindObjectsOfType("Assembly-CSharp.dll", "", "ShakePlayerCam", false);
    itemOutlines_ = bridge_.FindObjectsOfType("Assembly-CSharp.dll", "", "ItemToggleOutline", false);
    pickupItems_ = bridge_.FindObjectsOfType("Assembly-CSharp.dll", "", "PickupItem", true);
}

void* GameFeatures::FindLocalController(bool& outIsEnemyPlayer) const {
    for (void* fpc : fpcList_) {
        void* pv = nullptr;
        if (Il2CppBridge::ReadPtrField(fpc, Offsets::Fields::FPC::pv, pv)) {
            if (bridge_.IsPhotonViewMine(pv)) {
                outIsEnemyPlayer = false;
                return fpc;
            }
        }
    }
    for (void* epc : epcList_) {
        void* pv = nullptr;
        if (Il2CppBridge::ReadPtrField(epc, Offsets::Fields::EPC::pv, pv)) {
            if (bridge_.IsPhotonViewMine(pv)) {
                outIsEnemyPlayer = true;
                return epc;
            }
        }
    }
    outIsEnemyPlayer = false;
    return nullptr;
}

void GameFeatures::ApplyMovement(ModState& state, void* mainCam) {
    bool isEnemy = false;
    void* ctrl = FindLocalController(isEnemy);
    if (!ctrl) return;

    // 1. Speedhack
    if (!isEnemy) {
        if (!hasBaseFpc_) {
            Il2CppBridge::ReadField(ctrl, Offsets::Fields::FPC::walkSpeed, baseWalkSpeed_);
            Il2CppBridge::ReadField(ctrl, Offsets::Fields::FPC::crouchSpeed, baseCrouchSpeed_);
            Il2CppBridge::ReadField(ctrl, Offsets::Fields::FPC::gravityMultiplier, baseGravity_);
            if (baseWalkSpeed_ > 0.1f && baseWalkSpeed_ < 20.0f) {
                hasBaseFpc_ = true;
            }
        }
        if (hasBaseFpc_) {
            if (state.speedEnabled) {
                const float walk = baseWalkSpeed_ * state.speedMultiplier;
                const float crouch = baseCrouchSpeed_ * state.speedMultiplier;
                Il2CppBridge::WriteField(ctrl, Offsets::Fields::FPC::walkSpeed, walk);
                Il2CppBridge::WriteField(ctrl, Offsets::Fields::FPC::crouchSpeed, crouch);
                wasSpeedEnabled_ = true;
            } else if (wasSpeedEnabled_) {
                Il2CppBridge::WriteField(ctrl, Offsets::Fields::FPC::walkSpeed, baseWalkSpeed_);
                Il2CppBridge::WriteField(ctrl, Offsets::Fields::FPC::crouchSpeed, baseCrouchSpeed_);
                wasSpeedEnabled_ = false;
            }
        }
    } else {
        if (!hasBaseEpc_) {
            Il2CppBridge::ReadField(ctrl, Offsets::Fields::EPC::walkSpeed, baseEpcWalk_);
            Il2CppBridge::ReadField(ctrl, Offsets::Fields::EPC::sprintSpeed, baseEpcSprint_);
            Il2CppBridge::ReadField(ctrl, Offsets::Fields::EPC::easySprintSpeed, baseEpcEasy_);
            Il2CppBridge::ReadField(ctrl, Offsets::Fields::EPC::normalSprintSpeed, baseEpcNormal_);
            Il2CppBridge::ReadField(ctrl, Offsets::Fields::EPC::hardSprintSpeed, baseEpcHard_);
            Il2CppBridge::ReadField(ctrl, Offsets::Fields::EPC::extremeSprintSpeed, baseEpcExtreme_);
            Il2CppBridge::ReadField(ctrl, Offsets::Fields::EPC::impossibleSprintSpeed, baseEpcImpossible_);
            Il2CppBridge::ReadField(ctrl, Offsets::Fields::EPC::practiseSprintSpeed, baseEpcPractise_);
            if (baseEpcWalk_ > 0.1f && baseEpcWalk_ < 25.0f) {
                hasBaseEpc_ = true;
            }
        }
        if (hasBaseEpc_) {
            if (state.speedEnabled) {
                const float m = state.speedMultiplier;
                Il2CppBridge::WriteField(ctrl, Offsets::Fields::EPC::walkSpeed, baseEpcWalk_ * m);
                Il2CppBridge::WriteField(ctrl, Offsets::Fields::EPC::sprintSpeed, baseEpcSprint_ * m);
                Il2CppBridge::WriteField(ctrl, Offsets::Fields::EPC::easySprintSpeed, baseEpcEasy_ * m);
                Il2CppBridge::WriteField(ctrl, Offsets::Fields::EPC::normalSprintSpeed, baseEpcNormal_ * m);
                Il2CppBridge::WriteField(ctrl, Offsets::Fields::EPC::hardSprintSpeed, baseEpcHard_ * m);
                Il2CppBridge::WriteField(ctrl, Offsets::Fields::EPC::extremeSprintSpeed, baseEpcExtreme_ * m);
                Il2CppBridge::WriteField(ctrl, Offsets::Fields::EPC::impossibleSprintSpeed, baseEpcImpossible_ * m);
                Il2CppBridge::WriteField(ctrl, Offsets::Fields::EPC::practiseSprintSpeed, baseEpcPractise_ * m);
                wasSpeedEnabled_ = true;
            } else if (wasSpeedEnabled_) {
                Il2CppBridge::WriteField(ctrl, Offsets::Fields::EPC::walkSpeed, baseEpcWalk_);
                Il2CppBridge::WriteField(ctrl, Offsets::Fields::EPC::sprintSpeed, baseEpcSprint_);
                Il2CppBridge::WriteField(ctrl, Offsets::Fields::EPC::easySprintSpeed, baseEpcEasy_);
                Il2CppBridge::WriteField(ctrl, Offsets::Fields::EPC::normalSprintSpeed, baseEpcNormal_);
                Il2CppBridge::WriteField(ctrl, Offsets::Fields::EPC::hardSprintSpeed, baseEpcHard_);
                Il2CppBridge::WriteField(ctrl, Offsets::Fields::EPC::extremeSprintSpeed, baseEpcExtreme_);
                Il2CppBridge::WriteField(ctrl, Offsets::Fields::EPC::impossibleSprintSpeed, baseEpcImpossible_);
                Il2CppBridge::WriteField(ctrl, Offsets::Fields::EPC::practiseSprintSpeed, baseEpcPractise_);
                wasSpeedEnabled_ = false;
            }
        }
    }

    // 2. Gravity control (survivor controller)
    if (!isEnemy && hasBaseFpc_) {
        if (state.noclipEnabled) {
            Il2CppBridge::WriteField(ctrl, Offsets::Fields::FPC::gravityMultiplier, 0.0f);
        } else if (state.gravityEnabled) {
            Il2CppBridge::WriteField(ctrl, Offsets::Fields::FPC::gravityMultiplier, state.gravityValue);
            wasGravityEnabled_ = true;
        } else if (wasGravityEnabled_) {
            Il2CppBridge::WriteField(ctrl, Offsets::Fields::FPC::gravityMultiplier, baseGravity_);
            wasGravityEnabled_ = false;
        }
    }

    // 3. Noclip (pass through walls via disabled CharacterController collider + camera-aligned flight)
    void* charCtrl = nullptr;
    const std::uintptr_t ccOff = isEnemy ? Offsets::Fields::EPC::controller : Offsets::Fields::FPC::controller;
    const std::uintptr_t igOff = isEnemy ? Offsets::Fields::EPC::inputsGatherer : Offsets::Fields::FPC::inputsGatherer;

    if (Il2CppBridge::ReadPtrField(ctrl, ccOff, charCtrl)) {
        if (state.noclipEnabled) {
            if (bridge_.GetColliderEnabled(charCtrl)) {
                bridge_.SetColliderEnabled(charCtrl, false);
            }
            wasNoclipEnabled_ = true;

            void* tr = bridge_.GetTransform(ctrl);
            void* ig = nullptr;
            void* stick = nullptr;
            Math::Vec2 joy{};
            if (Il2CppBridge::ReadPtrField(ctrl, igOff, ig) &&
                Il2CppBridge::ReadPtrField(ig, Offsets::Fields::Inputs::joyStickComponent, stick)) {
                Il2CppBridge::ReadField(stick, Offsets::Fields::Inputs::bfo_zjy, joy);
            }

            if (tr && (std::fabs(joy.x) > 0.05f || std::fabs(joy.y) > 0.05f)) {
                void* dirTr = mainCam ? bridge_.GetTransform(mainCam) : tr;
                const Math::Vec3 fwd = bridge_.GetForward(dirTr);
                const Math::Vec3 rgt = bridge_.GetRight(dirTr);
                const float dt = bridge_.GetDeltaTime();
                Math::Vec3 pos = bridge_.GetPosition(tr);
                pos = pos + (fwd * joy.y + rgt * joy.x) * (state.noclipSpeed * dt);
                bridge_.SetPosition(tr, pos);
            }
        } else if (wasNoclipEnabled_) {
            bridge_.SetColliderEnabled(charCtrl, true);
            if (!isEnemy && hasBaseFpc_ && !state.gravityEnabled) {
                Il2CppBridge::WriteField(ctrl, Offsets::Fields::FPC::gravityMultiplier, baseGravity_);
            }
            wasNoclipEnabled_ = false;
        }
    }
}

void GameFeatures::ApplyDefenseAndCombat(const ModState& state) {
    // 1. God Mode: prevent HandleEnemyAttacked local capture / attack state flags
    if (state.godModeEnabled) {
        for (void* atk : attackedList_) {
            void* pv = nullptr;
            if (Il2CppBridge::ReadPtrField(atk, Offsets::Fields::EnemyAttacked::pv, pv) &&
                bridge_.IsPhotonViewMine(pv)) {
                const bool f = false;
                Il2CppBridge::WriteField(atk, Offsets::Fields::EnemyAttacked::xew, f);
                Il2CppBridge::WriteField(atk, Offsets::Fields::EnemyAttacked::xfa, f);
            }
        }
    }

    // 2. Anti-BearTrap: force traps closed (isOpen = false) and disable collider locally
    if (state.antiBearTrapEnabled) {
        for (void* trap : bearTrapList_) {
            const bool closed = false;
            Il2CppBridge::WriteField(trap, Offsets::Fields::BearTrap::isOpen, closed);
        }
    }

    // 3. Infinite Shotgun & Crossbow ammo
    if (state.infShotgunAmmo) {
        for (void* sm : shotgunManagers_) {
            const bool loaded = true;
            Il2CppBridge::WriteField(sm, Offsets::Fields::Shotgun::shotgunLoaded, loaded);
        }
    }
    if (state.infCrossbowAmmo) {
        for (void* cb : crossbows_) {
            const bool hasSyringe = true;
            const bool notShooting = false;
            Il2CppBridge::WriteField(cb, Offsets::Fields::Crossbow::haveSyringe, hasSyringe);
            Il2CppBridge::WriteField(cb, Offsets::Fields::Crossbow::shooting, notShooting);
        }
    }

    // 4. Blind Granny & Grandpa AI (zero sight range)
    if (state.blindEnemyAI) {
        const float zero = 0.0f;
        for (void* eye : enemyEyes_) {
            Il2CppBridge::WriteField(eye, Offsets::Fields::Eye::granny_seeRange, zero);
        }
        for (void* geye : enemyGrandpaEyes_) {
            Il2CppBridge::WriteField(geye, Offsets::Fields::Eye::grandpa_seeRange, zero);
        }
        wasBlindEnabled_ = true;
    } else if (wasBlindEnabled_) {
        const float restoreRange = 25.0f;
        for (void* eye : enemyEyes_) {
            Il2CppBridge::WriteField(eye, Offsets::Fields::Eye::granny_seeRange, restoreRange);
        }
        for (void* geye : enemyGrandpaEyes_) {
            Il2CppBridge::WriteField(geye, Offsets::Fields::Eye::grandpa_seeRange, restoreRange);
        }
        wasBlindEnabled_ = false;
    }
}

void GameFeatures::ApplyVisuals(const ModState& state, void* mainCam) {
    // 1. Custom FOV
    if (mainCam) {
        if (state.fovEnabled) {
            if (!wasFovEnabled_) {
                baseFov_ = bridge_.GetCameraFov(mainCam);
                if (baseFov_ < 40.0f || baseFov_ > 110.0f) baseFov_ = 60.0f;
            }
            bridge_.SetCameraFov(mainCam, state.customFov);
            wasFovEnabled_ = true;
        } else if (wasFovEnabled_) {
            bridge_.SetCameraFov(mainCam, baseFov_);
            wasFovEnabled_ = false;
        }
    }

    // 2. No Fog
    if (state.noFogEnabled) {
        bridge_.SetFogEnabled(false);
        bridge_.SetFogDensity(0.0f);
        wasNoFogEnabled_ = true;
    } else if (wasNoFogEnabled_) {
        bridge_.SetFogEnabled(true);
        wasNoFogEnabled_ = false;
    }

    // 3. No Camera Shake
    if (state.noCamShakeEnabled) {
        const float zero = 0.0f;
        for (void* shake : camShakes_) {
            Il2CppBridge::WriteField(shake, Offsets::Fields::CamShake::duration, zero);
            Il2CppBridge::WriteField(shake, Offsets::Fields::CamShake::magnitude, zero);
        }
    }

    // 4. Built-in Game Item Outline (ItemToggleOutline::iwc)
    if (state.itemOutlineEnabled && slowApplyTimer_ >= 0.45f) {
        slowApplyTimer_ = 0.0f;
        for (void* outline : itemOutlines_) {
            bridge_.SetItemOutline(outline, true);
        }
        wasOutlineEnabled_ = true;
    } else if (!state.itemOutlineEnabled && wasOutlineEnabled_) {
        for (void* outline : itemOutlines_) {
            bridge_.SetItemOutline(outline, false);
        }
        wasOutlineEnabled_ = false;
    }
}

void GameFeatures::ProcessItemSpawning(ModState& state, void* mainCam) {
    if (state.pendingSpawnItemId < 0 && !state.pendingBringAllKeys) {
        return;
    }

    bool isEnemy = false;
    void* localCtrl = FindLocalController(isEnemy);
    void* anchorTr = localCtrl ? bridge_.GetTransform(localCtrl) : (mainCam ? bridge_.GetTransform(mainCam) : nullptr);
    if (!anchorTr) {
        state.pendingSpawnItemId = -1;
        state.pendingBringAllKeys = false;
        state.statusToast = "Enter a match first";
        state.statusToastTimer = 2.5f;
        return;
    }

    RefreshCaches();

    const Math::Vec3 basePos = bridge_.GetPosition(anchorTr);
    Math::Vec3 fwd = mainCam ? bridge_.GetForward(bridge_.GetTransform(mainCam)) : bridge_.GetForward(anchorTr);
    const Math::Vec3 right = mainCam ? bridge_.GetRight(bridge_.GetTransform(mainCam)) : bridge_.GetRight(anchorTr);
    fwd.y = 0.0f;
    const float fwdLen = std::sqrt(fwd.x * fwd.x + fwd.z * fwd.z);
    if (fwdLen > 0.001f) {
        fwd.x /= fwdLen;
        fwd.z /= fwdLen;
    } else {
        fwd = {0.0f, 0.0f, 1.0f};
    }

    int movedCount = 0;

    if (state.pendingBringAllKeys) {
        for (void* item : pickupItems_) {
            std::uint8_t itemId = 0;
            if (!Il2CppBridge::ReadField(item, Offsets::Fields::Pickup::handObject, itemId)) continue;
            if (!IsKeyItemId(itemId)) continue;

            void* go = bridge_.GetGameObject(item);
            if (go && !bridge_.GetGameObjectActive(go)) {
                bridge_.SetGameObjectActive(go, true);
            }
            void* pv = nullptr;
            if (Il2CppBridge::ReadPtrField(item, Offsets::Fields::Pickup::pv, pv)) {
                bridge_.RequestPhotonOwnership(pv);
            }
            if (void* tr = bridge_.GetTransform(item)) {
                const float lat = (static_cast<float>(movedCount % 5) - 2.0f) * 0.45f;
                const Math::Vec3 targetPos = basePos + fwd * 1.6f + right * lat + Math::Vec3{0.0f, 0.35f, 0.0f};
                bridge_.SetPosition(tr, targetPos);
                ++movedCount;
            }
        }
        state.statusToast = movedCount > 0
            ? ("Brought " + std::to_string(movedCount) + " key(s) near you")
            : "No keys found in scene";
        state.statusToastTimer = 3.0f;
        state.pendingBringAllKeys = false;
        return;
    }

    const int targetId = state.pendingSpawnItemId;
    state.pendingSpawnItemId = -1;

    for (void* item : pickupItems_) {
        std::uint8_t itemId = 0;
        if (!Il2CppBridge::ReadField(item, Offsets::Fields::Pickup::handObject, itemId)) continue;
        if (static_cast<int>(itemId) != targetId) continue;

        void* go = bridge_.GetGameObject(item);
        if (go && !bridge_.GetGameObjectActive(go)) {
            bridge_.SetGameObjectActive(go, true);
        }
        void* pv = nullptr;
        if (Il2CppBridge::ReadPtrField(item, Offsets::Fields::Pickup::pv, pv)) {
            bridge_.RequestPhotonOwnership(pv);
        }
        if (void* tr = bridge_.GetTransform(item)) {
            const Math::Vec3 targetPos = basePos + fwd * 1.5f + right * (movedCount * 0.35f) + Math::Vec3{0.0f, 0.3f, 0.0f};
            bridge_.SetPosition(tr, targetPos);
            ++movedCount;
        }
    }

    const char* itemName = Offsets::GetPickUpObjectName(static_cast<std::uint8_t>(targetId));
    state.statusToast = movedCount > 0
        ? (std::string("Spawned/brought ") + itemName + " (x" + std::to_string(movedCount) + ")")
        : (std::string(itemName) + " not present in this map/round");
    state.statusToastTimer = 3.0f;
}

void GameFeatures::BuildEspSnapshot(ModState& state, void* mainCam, float dispW, float dispH) {
    state.espSnapshot.displayWidth = dispW;
    state.espSnapshot.displayHeight = dispH;
    state.espSnapshot.entities.clear();

    if (!state.espEnabled || !mainCam) return;

    const int pxW = bridge_.GetCameraPixelWidth(mainCam);
    const int pxH = bridge_.GetCameraPixelHeight(mainCam);
    if (pxW <= 0 || pxH <= 0) return;

    void* camTr = bridge_.GetTransform(mainCam);
    const Math::Vec3 camPos = camTr ? bridge_.GetPosition(camTr) : Math::Vec3{};

    auto pushBoxEntity = [&](void* comp, EspCategory cat, const std::string& label, float heightMeters, float maxDist) {
        void* tr = bridge_.GetTransform(comp);
        if (!tr) return;
        const Math::Vec3 worldFeet = bridge_.GetPosition(tr);
        if (!worldFeet.IsFinite()) return;

        const float dist = Math::Distance3D(camPos, worldFeet);
        if (maxDist > 0.0f && dist > maxDist) return;
        if (dist < 0.8f) return;

        const Math::Vec3 wtsFeet = bridge_.WorldToScreenPoint(mainCam, worldFeet);
        float fx = 0.0f, fy = 0.0f;
        if (!Math::WorldToScreenToImGui(wtsFeet, pxW, pxH, dispW, dispH, fx, fy)) return;

        EspEntity ent;
        ent.category = cat;
        ent.label = label;
        ent.distance = dist;
        ent.screenFeet = {fx, fy};

        if (heightMeters > 0.0f) {
            const Math::Vec3 worldHead = worldFeet + Math::Vec3{0.0f, heightMeters, 0.0f};
            const Math::Vec3 wtsHead = bridge_.WorldToScreenPoint(mainCam, worldHead);
            float hx = 0.0f, hy = 0.0f;
            if (Math::WorldToScreenToImGui(wtsHead, pxW, pxH, dispW, dispH, hx, hy)) {
                ent.screenHead = {hx, hy};
                ent.hasHead = true;
            }
        }
        state.espSnapshot.entities.push_back(std::move(ent));
    };

    if (state.espEnemies) {
        for (void* granny : enemyGrannyAI_) {
            pushBoxEntity(granny, EspCategory::EnemyBot, "Granny", 1.75f, 0.0f);
        }
        for (void* grandpa : enemyGrandpaAI_) {
            pushBoxEntity(grandpa, EspCategory::EnemyBot, "Grandpa", 1.85f, 0.0f);
        }
    }

    if (state.espPlayers) {
        for (void* fpc : fpcList_) {
            void* pv = nullptr;
            if (Il2CppBridge::ReadPtrField(fpc, Offsets::Fields::FPC::pv, pv) &&
                bridge_.IsPhotonViewMine(pv)) {
                continue;
            }
            std::string nick = "Survivor";
            if (pv) {
                void* owner = bridge_.GetPhotonViewOwner(pv);
                const std::string pName = bridge_.GetPhotonPlayerNickName(owner);
                if (!pName.empty()) nick = pName;
            }
            pushBoxEntity(fpc, EspCategory::Player, nick, 1.75f, 0.0f);
        }
        for (void* epc : epcList_) {
            void* pv = nullptr;
            if (Il2CppBridge::ReadPtrField(epc, Offsets::Fields::EPC::pv, pv) &&
                bridge_.IsPhotonViewMine(pv)) {
                continue;
            }
            std::string nick = "Enemy Player";
            if (pv) {
                void* owner = bridge_.GetPhotonViewOwner(pv);
                const std::string pName = bridge_.GetPhotonPlayerNickName(owner);
                if (!pName.empty()) nick = pName + " [Enemy]";
            }
            pushBoxEntity(epc, EspCategory::EnemyBot, nick, 1.85f, 0.0f);
        }
    }

    if (state.espItems) {
        for (void* item : pickupItems_) {
            void* go = bridge_.GetGameObject(item);
            if (go && !bridge_.GetGameObjectActive(go)) continue;
            std::uint8_t itemId = 0;
            if (!Il2CppBridge::ReadField(item, Offsets::Fields::Pickup::handObject, itemId)) continue;
            if (itemId == 0) continue;
            pushBoxEntity(item, EspCategory::Item, Offsets::GetPickUpObjectName(itemId), 0.35f, state.espItemMaxDist);
        }
    }
}

} // namespace CursedTroll
