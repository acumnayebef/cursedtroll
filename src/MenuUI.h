#pragma once

#include "ModState.h"

struct ImDrawList;

namespace CursedTroll {

class MenuUI {
public:
    void Render(ModState& state, float dispW, float dispH, float dt, float elapsed);
    void DrawESP(ImDrawList* bgList, const ModState& state) const;
};

} // namespace CursedTroll
