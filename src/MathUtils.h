#pragma once

#include <cmath>
#include <algorithm>

namespace CursedTroll {
namespace Math {

struct Vec2 {
    float x{0.0f};
    float y{0.0f};
};

struct Vec3 {
    float x{0.0f};
    float y{0.0f};
    float z{0.0f};

    Vec3 operator+(const Vec3& rhs) const { return {x + rhs.x, y + rhs.y, z + rhs.z}; }
    Vec3 operator-(const Vec3& rhs) const { return {x - rhs.x, y - rhs.y, z - rhs.z}; }
    Vec3 operator*(float s) const { return {x * s, y * s, z * s}; }

    bool IsFinite() const {
        return std::isfinite(x) && std::isfinite(y) && std::isfinite(z);
    }
};

inline float Clamp(float v, float lo, float hi) {
    return std::max(lo, std::min(v, hi));
}

inline float Lerp(float a, float b, float t) {
    return a + (b - a) * Clamp(t, 0.0f, 1.0f);
}

inline float EaseOutCubic(float t) {
    t = Clamp(t, 0.0f, 1.0f);
    const float inv = 1.0f - t;
    return 1.0f - inv * inv * inv;
}

inline float EaseInOutCubic(float t) {
    t = Clamp(t, 0.0f, 1.0f);
    return (t < 0.5f)
        ? (4.0f * t * t * t)
        : (1.0f - std::pow(-2.0f * t + 2.0f, 3.0f) * 0.5f);
}

inline float Distance3D(const Vec3& a, const Vec3& b) {
    if (!a.IsFinite() || !b.IsFinite()) return 0.0f;
    const float dx = a.x - b.x;
    const float dy = a.y - b.y;
    const float dz = a.z - b.z;
    return std::sqrt(dx * dx + dy * dy + dz * dz);
}

// Converts Unity Camera::WorldToScreenPoint output (bottom-left origin, camera pixel coordinates)
// into ImGui screen coordinates (top-left origin, UIKit point coordinates).
inline bool WorldToScreenToImGui(
    const Vec3& wts,
    int pixelW,
    int pixelH,
    float dispW,
    float dispH,
    float& outX,
    float& outY) {
    if (!wts.IsFinite() || wts.z <= 0.05f) {
        return false;
    }
    if (pixelW <= 0 || pixelH <= 0 || dispW <= 0.0f || dispH <= 0.0f) {
        return false;
    }

    const float scaleX = dispW / static_cast<float>(pixelW);
    const float scaleY = dispH / static_cast<float>(pixelH);

    outX = wts.x * scaleX;
    outY = (static_cast<float>(pixelH) - wts.y) * scaleY;

    return std::isfinite(outX) && std::isfinite(outY);
}

} // namespace Math
} // namespace CursedTroll
