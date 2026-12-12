#pragma once

#include "MathUtils.h"
#include <cstdint>
#include <cstring>
#include <string>
#include <vector>

namespace CursedTroll {

class Il2CppBridge {
public:
    bool Initialize();
    bool IsReady() const { return ready_; }
    bool IsBuildVerified() const { return buildVerified_; }
    const std::string& StatusMessage() const { return statusMessage_; }
    std::uintptr_t UnityBase() const { return unityBase_; }

    // Safe memory accessors for managed C# objects
    static bool IsValidPtr(const void* ptr);

    template <typename T>
    static bool ReadField(const void* obj, std::uintptr_t offset, T& out) {
        if (!IsValidPtr(obj)) return false;
        const auto addr = reinterpret_cast<std::uintptr_t>(obj) + offset;
        std::memcpy(&out, reinterpret_cast<const void*>(addr), sizeof(T));
        return true;
    }

    template <typename T>
    static bool WriteField(void* obj, std::uintptr_t offset, const T& val) {
        if (!IsValidPtr(obj)) return false;
        const auto addr = reinterpret_cast<std::uintptr_t>(obj) + offset;
        std::memcpy(reinterpret_cast<void*>(addr), &val, sizeof(T));
        return true;
    }

    static bool ReadPtrField(const void* obj, std::uintptr_t offset, void*& out);
    static std::string ReadManagedString(const void* strObj);

    // IL2CPP class & scene lookup
    void* GetTypeObject(const char* assemblyName, const char* namespaze, const char* className);
    std::vector<void*> FindObjectsOfType(const char* assemblyName, const char* namespaze, const char* className, bool includeInactive = true);

    // UnityEngine wrappers
    std::string GetObjectName(void* unityObj) const;
    void* GetTransform(void* component) const;
    void* GetGameObject(void* component) const;
    void* GetGameObjectTransform(void* gameObject) const;
    bool GetGameObjectActive(void* gameObject) const;
    void SetGameObjectActive(void* gameObject, bool active) const;

    bool GetBehaviourEnabled(void* behaviour) const;
    void SetBehaviourEnabled(void* behaviour, bool enabled) const;
    bool GetColliderEnabled(void* collider) const;
    void SetColliderEnabled(void* collider, bool enabled) const;

    Math::Vec3 GetPosition(void* transform) const;
    void SetPosition(void* transform, const Math::Vec3& pos) const;
    Math::Vec3 GetForward(void* transform) const;
    Math::Vec3 GetRight(void* transform) const;
    Math::Vec3 GetUp(void* transform) const;

    void* GetMainCamera() const;
    float GetCameraFov(void* camera) const;
    void SetCameraFov(void* camera, float fov) const;
    int GetCameraPixelWidth(void* camera) const;
    int GetCameraPixelHeight(void* camera) const;
    Math::Vec3 WorldToScreenPoint(void* camera, const Math::Vec3& worldPos) const;

    void SetFogEnabled(bool enabled) const;
    void SetFogDensity(float density) const;
    float GetDeltaTime() const;

    // Photon wrappers
    bool IsPhotonViewMine(void* photonView) const;
    void* GetPhotonViewOwner(void* photonView) const;
    void RequestPhotonOwnership(void* photonView) const;
    std::string GetPhotonPlayerNickName(void* player) const;

    // Game-specific wrappers
    void SetItemOutline(void* itemToggleOutline, bool enabled) const;

private:
    bool ready_{false};
    bool buildVerified_{false};
    std::uintptr_t unityBase_{0};
    std::string statusMessage_{"Not initialized"};

    // il2cpp exports
    using FnDomainGet = void* (*)();
    using FnDomainGetAssemblies = void** (*)(void* domain, std::size_t* size);
    using FnAssemblyGetImage = void* (*)(void* assembly);
    using FnImageGetName = const char* (*)(void* image);
    using FnClassFromName = void* (*)(void* image, const char* namespaze, const char* name);
    using FnClassGetType = void* (*)(void* klass);
    using FnTypeGetObject = void* (*)(void* il2cppType);

    FnDomainGet il2cpp_domain_get_{nullptr};
    FnDomainGetAssemblies il2cpp_domain_get_assemblies_{nullptr};
    FnAssemblyGetImage il2cpp_assembly_get_image_{nullptr};
    FnImageGetName il2cpp_image_get_name_{nullptr};
    FnClassFromName il2cpp_class_from_name_{nullptr};
    FnClassGetType il2cpp_class_get_type_{nullptr};
    FnTypeGetObject il2cpp_type_get_object_{nullptr};

    void* FindImageByName(const char* assemblyName) const;

    template <typename Fn>
    Fn ResolveRVA(std::uintptr_t rva) const {
        return reinterpret_cast<Fn>(unityBase_ + rva);
    }
};

} // namespace CursedTroll
