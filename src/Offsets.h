#pragma once

#include <cstdint>
#include <cstddef>

namespace CursedTroll {
namespace Offsets {

// Target build metadata verified from Info.plist & UnityFramework Mach-O
inline constexpr const char* kExpectedBundleId = "com.UnityUserco.EscapeHauntedHouseOnline";
inline constexpr const char* kExpectedVersion = "1.8.1";
inline constexpr const char* kExpectedBuild = "53";
inline constexpr std::uint64_t kExpectedUnityFrameworkSize = 140750608ULL;

// UnityEngine RVAs (from dump.cs for build 1.8.1 / 53)
namespace Unity {
    inline constexpr std::uintptr_t Object_get_name = 0x5E70ED8;
    inline constexpr std::uintptr_t Object_FindObjectsOfType_Bool = 0x5E72828;

    inline constexpr std::uintptr_t Component_get_transform = 0x5E65668;
    inline constexpr std::uintptr_t Component_get_gameObject = 0x5E65774;

    inline constexpr std::uintptr_t Behaviour_get_enabled = 0x5E64BB8;
    inline constexpr std::uintptr_t Behaviour_set_enabled = 0x5E64CA4;

    inline constexpr std::uintptr_t GameObject_get_transform = 0x5E6A054;
    inline constexpr std::uintptr_t GameObject_SetActive = 0x5E6A364;
    inline constexpr std::uintptr_t GameObject_get_activeInHierarchy = 0x5E6A568;

    inline constexpr std::uintptr_t Transform_get_position = 0x5E7CCB0;
    inline constexpr std::uintptr_t Transform_set_position = 0x5E7CDE4;
    inline constexpr std::uintptr_t Transform_get_right = 0x5E7D3F0;
    inline constexpr std::uintptr_t Transform_get_up = 0x5E7D478;
    inline constexpr std::uintptr_t Transform_get_forward = 0x5E7D500;

    inline constexpr std::uintptr_t Camera_get_main = 0x5E15E00;
    inline constexpr std::uintptr_t Camera_get_fieldOfView = 0x5E11C34;
    inline constexpr std::uintptr_t Camera_set_fieldOfView = 0x5E11D20;
    inline constexpr std::uintptr_t Camera_get_pixelWidth = 0x5E13F68;
    inline constexpr std::uintptr_t Camera_get_pixelHeight = 0x5E14054;
    inline constexpr std::uintptr_t Camera_WorldToScreenPoint = 0x5E15450;

    inline constexpr std::uintptr_t Collider_get_enabled = 0x5F1BE18;
    inline constexpr std::uintptr_t Collider_set_enabled = 0x5F1BF04;

    inline constexpr std::uintptr_t RenderSettings_set_fog = 0x5E2D7B8;
    inline constexpr std::uintptr_t RenderSettings_set_fogDensity = 0x5E2DB5C;

    inline constexpr std::uintptr_t Time_get_deltaTime = 0x5E78920;
} // namespace Unity

// Photon RVAs
namespace Photon {
    inline constexpr std::uintptr_t PhotonView_get_IsMine = 0x53EFD88;
    inline constexpr std::uintptr_t PhotonView_get_Owner = 0x53EFDD0;
    inline constexpr std::uintptr_t PhotonView_RequestOwnership = 0x53F0468;
    inline constexpr std::uintptr_t Player_get_NickName = 0x53B70A4;
} // namespace Photon

// Game Method RVAs
namespace Game {
    inline constexpr std::uintptr_t ItemToggleOutline_iwc = 0x31FFCC4; // public void iwc(bool a)
} // namespace Game

// Verified Field Offsets (ARM64 C# heap layout)
namespace Fields {
    // FirstPersonController (Assembly-CSharp)
    namespace FPC {
        inline constexpr std::uintptr_t pv = 0x20;
        inline constexpr std::uintptr_t controller = 0x28;
        inline constexpr std::uintptr_t inputsGatherer = 0x30;
        inline constexpr std::uintptr_t walkSpeed = 0x6C;
        inline constexpr std::uintptr_t crouchSpeed = 0x70;
        inline constexpr std::uintptr_t gravityMultiplier = 0x88;
    }

    // EnemyPlayerController (Assembly-CSharp)
    namespace EPC {
        inline constexpr std::uintptr_t pv = 0x20;
        inline constexpr std::uintptr_t controller = 0x28;
        inline constexpr std::uintptr_t inputsGatherer = 0x30;
        inline constexpr std::uintptr_t walkSpeed = 0x104;
        inline constexpr std::uintptr_t sprintSpeed = 0x108;
        inline constexpr std::uintptr_t easySprintSpeed = 0x110;
        inline constexpr std::uintptr_t normalSprintSpeed = 0x114;
        inline constexpr std::uintptr_t hardSprintSpeed = 0x118;
        inline constexpr std::uintptr_t extremeSprintSpeed = 0x11C;
        inline constexpr std::uintptr_t impossibleSprintSpeed = 0x120;
        inline constexpr std::uintptr_t practiseSprintSpeed = 0x124;
    }

    // InputsGatherer & Joystick (bfo)
    namespace Inputs {
        inline constexpr std::uintptr_t joyStickComponent = 0x28;
        inline constexpr std::uintptr_t bfo_zjy = 0x6C; // Vector2
    }

    // HandleEnemyAttacked
    namespace EnemyAttacked {
        inline constexpr std::uintptr_t pv = 0x20;
        inline constexpr std::uintptr_t xew = 0x60; // bool
        inline constexpr std::uintptr_t xfa = 0x74; // bool
    }

    // BearTrapMultiplayer
    namespace BearTrap {
        inline constexpr std::uintptr_t isOpen = 0x90; // bool
    }

    // EnemyEye & EnemyEyeGrandpa
    namespace Eye {
        inline constexpr std::uintptr_t granny_seeRange = 0x70; // float
        inline constexpr std::uintptr_t grandpa_seeRange = 0x64; // float
    }

    // ShotgunManager
    namespace Shotgun {
        inline constexpr std::uintptr_t shotgunLoaded = 0x73; // bool
    }

    // HandleCrossBow
    namespace Crossbow {
        inline constexpr std::uintptr_t haveSyringe = 0x88; // bool
        inline constexpr std::uintptr_t shooting = 0x89;    // bool
    }

    // ShakePlayerCam
    namespace CamShake {
        inline constexpr std::uintptr_t duration = 0x28;  // float
        inline constexpr std::uintptr_t magnitude = 0x2C; // float
    }

    // PickupItem
    namespace Pickup {
        inline constexpr std::uintptr_t pv = 0x20;
        inline constexpr std::uintptr_t handObject = 0x30; // byte (PickUpObject)
    }
} // namespace Fields

enum class PickUpObject : std::uint8_t {
    None = 0,
    CuttingPliers = 1,
    Vase = 2,
    Hammer = 3,
    Vase2 = 4,
    SafeKey = 5,
    HouseKey = 6,
    HangLockKey = 7,
    CodePlatta = 8,
    CrossBow = 9,
    WeaponKey = 10,
    Screwdriver = 11,
    PlankWalk = 12,
    DoorBattery = 13,
    PaintingPiece1 = 14,
    PaintingPiece2 = 15,
    PaintingPiece3 = 16,
    PaintingPiece4 = 17,
    PlayHouseKey = 18,
    Melon = 19,
    Teddy = 20,
    CogWheel1 = 21,
    CogWheel2 = 22,
    TextMessage = 23,
    WrinchHandle = 24,
    Shotgun = 25,
    ShotgunP1 = 26,
    ShotgunP2 = 27,
    ShotgunP3 = 28,
    CarKey = 29,
    CarEngine = 30,
    CarBattery = 31,
    Gasoline = 32,
    Wrench = 33,
    SparkPlug = 34,
    Meat = 35,
    SpecialKey = 36,
    Book = 37,
    PepperSpray = 38,
    RemoteControl = 39,
    BirdSeed = 40,
    FreezeTrap = 41,
    SpiderKey = 42,
    ChainCutter = 43,
    RustyPadLockKey = 44,
    WheelCrank = 45,
    WoodenStick = 46,
    Syringe = 47,
    Ammo = 48,
    Bandage = 49,
    GrandpaShotgun = 50
};

inline constexpr std::size_t kPickUpObjectCount = 51;

inline const char* GetPickUpObjectName(std::uint8_t id) {
    static constexpr const char* kNames[kPickUpObjectCount] = {
        "None",
        "Cutting Pliers",
        "Vase",
        "Hammer",
        "Vase 2",
        "Safe Key",
        "House Key",
        "Padlock Key",
        "Code Plate",
        "Crossbow",
        "Weapon Key",
        "Screwdriver",
        "Wooden Plank",
        "Door Battery",
        "Painting Piece 1",
        "Painting Piece 2",
        "Painting Piece 3",
        "Painting Piece 4",
        "Playhouse Key",
        "Melon",
        "Teddy",
        "Cogwheel 1",
        "Cogwheel 2",
        "Note / Message",
        "Winch Handle",
        "Shotgun",
        "Shotgun Part 1",
        "Shotgun Part 2",
        "Shotgun Part 3",
        "Car Key",
        "Car Engine",
        "Car Battery",
        "Gasoline",
        "Wrench",
        "Spark Plug",
        "Meat",
        "Special Key",
        "Book",
        "Pepper Spray",
        "Remote Control",
        "Bird Seed",
        "Freeze Trap",
        "Spider Key",
        "Chain Cutter",
        "Rusty Padlock Key",
        "Wheel Crank",
        "Wooden Stick",
        "Syringe",
        "Shotgun Ammo",
        "Bandage",
        "Grandpa Shotgun"
    };
    return (id < kPickUpObjectCount) ? kNames[id] : "Unknown Item";
}

enum class ItemCategory : std::uint8_t {
    Keys = 0,
    Weapons,
    Tools,
    CarAndEscape,
    Other
};

inline ItemCategory GetPickUpCategory(std::uint8_t id) {
    switch (static_cast<PickUpObject>(id)) {
        case PickUpObject::SafeKey:
        case PickUpObject::HouseKey:
        case PickUpObject::HangLockKey:
        case PickUpObject::WeaponKey:
        case PickUpObject::PlayHouseKey:
        case PickUpObject::CarKey:
        case PickUpObject::SpecialKey:
        case PickUpObject::SpiderKey:
        case PickUpObject::RustyPadLockKey:
            return ItemCategory::Keys;
        case PickUpObject::CrossBow:
        case PickUpObject::Shotgun:
        case PickUpObject::ShotgunP1:
        case PickUpObject::ShotgunP2:
        case PickUpObject::ShotgunP3:
        case PickUpObject::PepperSpray:
        case PickUpObject::FreezeTrap:
        case PickUpObject::Syringe:
        case PickUpObject::Ammo:
        case PickUpObject::GrandpaShotgun:
            return ItemCategory::Weapons;
        case PickUpObject::CuttingPliers:
        case PickUpObject::Hammer:
        case PickUpObject::Screwdriver:
        case PickUpObject::PlankWalk:
        case PickUpObject::Wrench:
        case PickUpObject::ChainCutter:
        case PickUpObject::WheelCrank:
        case PickUpObject::WrinchHandle:
        case PickUpObject::RemoteControl:
            return ItemCategory::Tools;
        case PickUpObject::CodePlatta:
        case PickUpObject::DoorBattery:
        case PickUpObject::CogWheel1:
        case PickUpObject::CogWheel2:
        case PickUpObject::CarEngine:
        case PickUpObject::CarBattery:
        case PickUpObject::Gasoline:
        case PickUpObject::SparkPlug:
            return ItemCategory::CarAndEscape;
        default:
            return ItemCategory::Other;
    }
}

} // namespace Offsets
} // namespace CursedTroll
