#import "Il2CppBridge.h"
#import "Offsets.h"
#import <Foundation/Foundation.h>
#import <dlfcn.h>
#import <mach-o/dyld.h>
#import <mach-o/loader.h>
#import <cctype>

namespace CursedTroll {

namespace {

bool EndsWithCaseInsensitive(const char* str, const char* suffix) {
    if (!str || !suffix) return false;
    const std::size_t lenStr = std::strlen(str);
    const std::size_t lenSuf = std::strlen(suffix);
    if (lenSuf > lenStr) return false;
    const char* p = str + (lenStr - lenSuf);
    for (std::size_t i = 0; i < lenSuf; ++i) {
        if (std::tolower(static_cast<unsigned char>(p[i])) !=
            std::tolower(static_cast<unsigned char>(suffix[i]))) {
            return false;
        }
    }
    return true;
}

} // namespace

bool Il2CppBridge::IsValidPtr(const void* ptr) {
    const auto addr = reinterpret_cast<std::uintptr_t>(ptr);
    return addr >= 0x100000000ULL && addr <= 0x0000000FFFFFFFFFULL && (addr & 0x3ULL) == 0;
}

bool Il2CppBridge::ReadPtrField(const void* obj, std::uintptr_t offset, void*& out) {
    out = nullptr;
    void* raw = nullptr;
    if (!ReadField(obj, offset, raw)) return false;
    if (!IsValidPtr(raw)) return false;
    out = raw;
    return true;
}

std::string Il2CppBridge::ReadManagedString(const void* strObj) {
    if (!IsValidPtr(strObj)) return {};
    // IL2CPP System.String (64-bit): 0x10 = int32 length, 0x14 = char16_t chars[]
    std::int32_t len = 0;
    if (!ReadField(strObj, 0x10, len)) return {};
    if (len <= 0 || len > 512) return {};

    const auto* utf16 = reinterpret_cast<const unichar*>(
        reinterpret_cast<std::uintptr_t>(strObj) + 0x14);
    NSString* ns = [[NSString alloc] initWithCharacters:utf16 length:static_cast<NSUInteger>(len)];
    if (!ns) return {};
    const char* utf8 = [ns UTF8String];
    return utf8 ? std::string(utf8) : std::string{};
}

bool Il2CppBridge::Initialize() {
    if (ready_) return true;

    const std::uint32_t imgCount = _dyld_image_count();
    std::uintptr_t foundSlide = 0;
    const mach_header_64* foundHdr = nullptr;
    const char* foundPath = nullptr;

    for (std::uint32_t i = 0; i < imgCount; ++i) {
        const char* name = _dyld_get_image_name(i);
        if (!name) continue;
        if (std::strstr(name, "UnityFramework.framework/UnityFramework") != nullptr) {
            foundHdr = reinterpret_cast<const mach_header_64*>(_dyld_get_image_header(i));
            foundSlide = static_cast<std::uintptr_t>(_dyld_get_image_vmaddr_slide(i));
            foundPath = name;
            break;
        }
    }

    if (!foundHdr) {
        statusMessage_ = "UnityFramework not loaded";
        return false;
    }

    // UnityFramework Mach-O header address equals slide + __TEXT vmaddr (0x0 on arm64 dylibs)
    unityBase_ = reinterpret_cast<std::uintptr_t>(foundHdr);
    (void)foundSlide;

    void* handle = dlopen(foundPath, RTLD_LAZY | RTLD_NOLOAD);
    if (!handle) {
        handle = RTLD_DEFAULT;
    }

    il2cpp_domain_get_ = reinterpret_cast<FnDomainGet>(dlsym(handle, "il2cpp_domain_get"));
    il2cpp_domain_get_assemblies_ = reinterpret_cast<FnDomainGetAssemblies>(dlsym(handle, "il2cpp_domain_get_assemblies"));
    il2cpp_assembly_get_image_ = reinterpret_cast<FnAssemblyGetImage>(dlsym(handle, "il2cpp_assembly_get_image"));
    il2cpp_image_get_name_ = reinterpret_cast<FnImageGetName>(dlsym(handle, "il2cpp_image_get_name"));
    il2cpp_class_from_name_ = reinterpret_cast<FnClassFromName>(dlsym(handle, "il2cpp_class_from_name"));
    il2cpp_class_get_type_ = reinterpret_cast<FnClassGetType>(dlsym(handle, "il2cpp_class_get_type"));
    il2cpp_type_get_object_ = reinterpret_cast<FnTypeGetObject>(dlsym(handle, "il2cpp_type_get_object"));

    if (!il2cpp_domain_get_ || !il2cpp_domain_get_assemblies_ || !il2cpp_assembly_get_image_ ||
        !il2cpp_class_from_name_ || !il2cpp_class_get_type_ || !il2cpp_type_get_object_) {
        statusMessage_ = "Missing il2cpp_* exports";
        return false;
    }

    if (!il2cpp_domain_get_()) {
        statusMessage_ = "Waiting for IL2CPP domain...";
        return false;
    }

    // Verify bundle ID & version against Info.plist
    NSBundle* mainBundle = [NSBundle mainBundle];
    NSString* bundleId = [mainBundle bundleIdentifier];
    NSString* shortVer = [mainBundle objectForInfoDictionaryKey:@"CFBundleShortVersionString"];
    NSString* buildNum = [mainBundle objectForInfoDictionaryKey:@"CFBundleVersion"];

    const bool idMatch = bundleId && std::strcmp([bundleId UTF8String], Offsets::kExpectedBundleId) == 0;
    const bool verMatch = shortVer && std::strcmp([shortVer UTF8String], Offsets::kExpectedVersion) == 0;
    const bool bldMatch = buildNum && std::strcmp([buildNum UTF8String], Offsets::kExpectedBuild) == 0;
    buildVerified_ = (idMatch && verMatch && bldMatch);

    if (buildVerified_) {
        statusMessage_ = "Verified v1.8.1 (53)";
    } else {
        const char* actualVer = shortVer ? [shortVer UTF8String] : "?";
        const char* actualBld = buildNum ? [buildNum UTF8String] : "?";
        statusMessage_ = std::string("Build mismatch: ") + actualVer + " (" + actualBld + ")";
    }

    ready_ = true;
    return true;
}

void* Il2CppBridge::FindImageByName(const char* assemblyName) const {
    if (!ready_ || !assemblyName) return nullptr;
    void* domain = il2cpp_domain_get_();
    if (!domain) return nullptr;

    std::size_t count = 0;
    void** assemblies = il2cpp_domain_get_assemblies_(domain, &count);
    if (!assemblies || count == 0 || count > 1024) return nullptr;

    for (std::size_t i = 0; i < count; ++i) {
        void* img = il2cpp_assembly_get_image_(assemblies[i]);
        if (!img) continue;
        if (il2cpp_image_get_name_) {
            const char* imgName = il2cpp_image_get_name_(img);
            if (imgName && EndsWithCaseInsensitive(imgName, assemblyName)) {
                return img;
            }
        }
    }
    return nullptr;
}

void* Il2CppBridge::GetTypeObject(const char* assemblyName, const char* namespaze, const char* className) {
    if (!ready_) return nullptr;
    void* img = FindImageByName(assemblyName);
    if (!img) return nullptr;
    void* klass = il2cpp_class_from_name_(img, namespaze ? namespaze : "", className);
    if (!klass) return nullptr;
    void* il2cppType = il2cpp_class_get_type_(klass);
    if (!il2cppType) return nullptr;
    return il2cpp_type_get_object_(il2cppType);
}

std::vector<void*> Il2CppBridge::FindObjectsOfType(const char* assemblyName, const char* namespaze, const char* className, bool includeInactive) {
    std::vector<void*> result;
    if (!ready_) return result;

    void* typeObj = GetTypeObject(assemblyName, namespaze, className);
    if (!IsValidPtr(typeObj)) return result;

    using FnFindObjects = void* (*)(void* typeObj, bool includeInactive);
    auto fn = ResolveRVA<FnFindObjects>(Offsets::Unity::Object_FindObjectsOfType_Bool);
    void* arr = fn(typeObj, includeInactive);
    if (!IsValidPtr(arr)) return result;

    // 64-bit Il2CppArray: 0x18 = max_length (uintptr_t), 0x20 = elements[]
    std::uint64_t len = 0;
    if (!ReadField(arr, 0x18, len)) return result;
    if (len == 0 || len > 4096) return result;

    result.reserve(static_cast<std::size_t>(len));
    const auto baseElems = reinterpret_cast<std::uintptr_t>(arr) + 0x20;
    for (std::uint64_t i = 0; i < len; ++i) {
        void* elem = nullptr;
        std::memcpy(&elem, reinterpret_cast<const void*>(baseElems + i * sizeof(void*)), sizeof(void*));
        if (IsValidPtr(elem)) {
            result.push_back(elem);
        }
    }
    return result;
}

std::string Il2CppBridge::GetObjectName(void* unityObj) const {
    if (!ready_ || !IsValidPtr(unityObj)) return {};
    using Fn = void* (*)(void*);
    void* str = ResolveRVA<Fn>(Offsets::Unity::Object_get_name)(unityObj);
    return ReadManagedString(str);
}

void* Il2CppBridge::GetTransform(void* component) const {
    if (!ready_ || !IsValidPtr(component)) return nullptr;
    using Fn = void* (*)(void*);
    void* tr = ResolveRVA<Fn>(Offsets::Unity::Component_get_transform)(component);
    return IsValidPtr(tr) ? tr : nullptr;
}

void* Il2CppBridge::GetGameObject(void* component) const {
    if (!ready_ || !IsValidPtr(component)) return nullptr;
    using Fn = void* (*)(void*);
    void* go = ResolveRVA<Fn>(Offsets::Unity::Component_get_gameObject)(component);
    return IsValidPtr(go) ? go : nullptr;
}

void* Il2CppBridge::GetGameObjectTransform(void* gameObject) const {
    if (!ready_ || !IsValidPtr(gameObject)) return nullptr;
    using Fn = void* (*)(void*);
    void* tr = ResolveRVA<Fn>(Offsets::Unity::GameObject_get_transform)(gameObject);
    return IsValidPtr(tr) ? tr : nullptr;
}

bool Il2CppBridge::GetGameObjectActive(void* gameObject) const {
    if (!ready_ || !IsValidPtr(gameObject)) return false;
    using Fn = bool (*)(void*);
    return ResolveRVA<Fn>(Offsets::Unity::GameObject_get_activeInHierarchy)(gameObject);
}

void Il2CppBridge::SetGameObjectActive(void* gameObject, bool active) const {
    if (!ready_ || !IsValidPtr(gameObject)) return;
    using Fn = void (*)(void*, bool);
    ResolveRVA<Fn>(Offsets::Unity::GameObject_SetActive)(gameObject, active);
}

bool Il2CppBridge::GetBehaviourEnabled(void* behaviour) const {
    if (!ready_ || !IsValidPtr(behaviour)) return false;
    using Fn = bool (*)(void*);
    return ResolveRVA<Fn>(Offsets::Unity::Behaviour_get_enabled)(behaviour);
}

void Il2CppBridge::SetBehaviourEnabled(void* behaviour, bool enabled) const {
    if (!ready_ || !IsValidPtr(behaviour)) return;
    using Fn = void (*)(void*, bool);
    ResolveRVA<Fn>(Offsets::Unity::Behaviour_set_enabled)(behaviour, enabled);
}

bool Il2CppBridge::GetColliderEnabled(void* collider) const {
    if (!ready_ || !IsValidPtr(collider)) return false;
    using Fn = bool (*)(void*);
    return ResolveRVA<Fn>(Offsets::Unity::Collider_get_enabled)(collider);
}

void Il2CppBridge::SetColliderEnabled(void* collider, bool enabled) const {
    if (!ready_ || !IsValidPtr(collider)) return;
    using Fn = void (*)(void*, bool);
    ResolveRVA<Fn>(Offsets::Unity::Collider_set_enabled)(collider, enabled);
}

Math::Vec3 Il2CppBridge::GetPosition(void* transform) const {
    if (!ready_ || !IsValidPtr(transform)) return {};
    using Fn = Math::Vec3 (*)(void*);
    return ResolveRVA<Fn>(Offsets::Unity::Transform_get_position)(transform);
}

void Il2CppBridge::SetPosition(void* transform, const Math::Vec3& pos) const {
    if (!ready_ || !IsValidPtr(transform) || !pos.IsFinite()) return;
    using Fn = void (*)(void*, Math::Vec3);
    ResolveRVA<Fn>(Offsets::Unity::Transform_set_position)(transform, pos);
}

Math::Vec3 Il2CppBridge::GetForward(void* transform) const {
    if (!ready_ || !IsValidPtr(transform)) return {0.0f, 0.0f, 1.0f};
    using Fn = Math::Vec3 (*)(void*);
    return ResolveRVA<Fn>(Offsets::Unity::Transform_get_forward)(transform);
}

Math::Vec3 Il2CppBridge::GetRight(void* transform) const {
    if (!ready_ || !IsValidPtr(transform)) return {1.0f, 0.0f, 0.0f};
    using Fn = Math::Vec3 (*)(void*);
    return ResolveRVA<Fn>(Offsets::Unity::Transform_get_right)(transform);
}

Math::Vec3 Il2CppBridge::GetUp(void* transform) const {
    if (!ready_ || !IsValidPtr(transform)) return {0.0f, 1.0f, 0.0f};
    using Fn = Math::Vec3 (*)(void*);
    return ResolveRVA<Fn>(Offsets::Unity::Transform_get_up)(transform);
}

void* Il2CppBridge::GetMainCamera() const {
    if (!ready_) return nullptr;
    using Fn = void* (*)();
    void* cam = ResolveRVA<Fn>(Offsets::Unity::Camera_get_main)();
    return IsValidPtr(cam) ? cam : nullptr;
}

float Il2CppBridge::GetCameraFov(void* camera) const {
    if (!ready_ || !IsValidPtr(camera)) return 60.0f;
    using Fn = float (*)(void*);
    return ResolveRVA<Fn>(Offsets::Unity::Camera_get_fieldOfView)(camera);
}

void Il2CppBridge::SetCameraFov(void* camera, float fov) const {
    if (!ready_ || !IsValidPtr(camera)) return;
    using Fn = void (*)(void*, float);
    ResolveRVA<Fn>(Offsets::Unity::Camera_set_fieldOfView)(camera, fov);
}

int Il2CppBridge::GetCameraPixelWidth(void* camera) const {
    if (!ready_ || !IsValidPtr(camera)) return 0;
    using Fn = int (*)(void*);
    return ResolveRVA<Fn>(Offsets::Unity::Camera_get_pixelWidth)(camera);
}

int Il2CppBridge::GetCameraPixelHeight(void* camera) const {
    if (!ready_ || !IsValidPtr(camera)) return 0;
    using Fn = int (*)(void*);
    return ResolveRVA<Fn>(Offsets::Unity::Camera_get_pixelHeight)(camera);
}

Math::Vec3 Il2CppBridge::WorldToScreenPoint(void* camera, const Math::Vec3& worldPos) const {
    if (!ready_ || !IsValidPtr(camera) || !worldPos.IsFinite()) return {0.0f, 0.0f, -1.0f};
    using Fn = Math::Vec3 (*)(void*, Math::Vec3);
    return ResolveRVA<Fn>(Offsets::Unity::Camera_WorldToScreenPoint)(camera, worldPos);
}

void Il2CppBridge::SetFogEnabled(bool enabled) const {
    if (!ready_) return;
    using Fn = void (*)(bool);
    ResolveRVA<Fn>(Offsets::Unity::RenderSettings_set_fog)(enabled);
}

void Il2CppBridge::SetFogDensity(float density) const {
    if (!ready_) return;
    using Fn = void (*)(float);
    ResolveRVA<Fn>(Offsets::Unity::RenderSettings_set_fogDensity)(density);
}

float Il2CppBridge::GetDeltaTime() const {
    if (!ready_) return 0.016f;
    using Fn = float (*)();
    const float dt = ResolveRVA<Fn>(Offsets::Unity::Time_get_deltaTime)();
    return (std::isfinite(dt) && dt > 0.0f && dt < 0.25f) ? dt : 0.016f;
}

bool Il2CppBridge::IsPhotonViewMine(void* photonView) const {
    if (!ready_ || !IsValidPtr(photonView)) return false;
    using Fn = bool (*)(void*);
    return ResolveRVA<Fn>(Offsets::Photon::PhotonView_get_IsMine)(photonView);
}

void* Il2CppBridge::GetPhotonViewOwner(void* photonView) const {
    if (!ready_ || !IsValidPtr(photonView)) return nullptr;
    using Fn = void* (*)(void*);
    void* owner = ResolveRVA<Fn>(Offsets::Photon::PhotonView_get_Owner)(photonView);
    return IsValidPtr(owner) ? owner : nullptr;
}

void Il2CppBridge::RequestPhotonOwnership(void* photonView) const {
    if (!ready_ || !IsValidPtr(photonView)) return;
    using Fn = void (*)(void*);
    ResolveRVA<Fn>(Offsets::Photon::PhotonView_RequestOwnership)(photonView);
}

std::string Il2CppBridge::GetPhotonPlayerNickName(void* player) const {
    if (!ready_ || !IsValidPtr(player)) return {};
    using Fn = void* (*)(void*);
    void* str = ResolveRVA<Fn>(Offsets::Photon::Player_get_NickName)(player);
    return ReadManagedString(str);
}

void Il2CppBridge::SetItemOutline(void* itemToggleOutline, bool enabled) const {
    if (!ready_ || !IsValidPtr(itemToggleOutline)) return;
    using Fn = void (*)(void*, bool);
    ResolveRVA<Fn>(Offsets::Game::ItemToggleOutline_iwc)(itemToggleOutline, enabled);
}

} // namespace CursedTroll
