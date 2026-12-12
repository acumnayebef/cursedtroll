# CursedTroll — iOS Mod Menu (v1.8.1 / Build 53)

Mod menu `.dylib` for **Cursed house Multiplayer(GMM)** (`com.UnityUserco.EscapeHauntedHouseOnline`, v1.8.1 build 53) compatible with both **TrollStore** and standard **Jailed Sideload**.

## Features
- **Player**: Speed Multiplier (Survivor & Enemy Player), Noclip (walk through walls + camera-aligned flight), Custom Gravity, God Mode, Anti Bear Trap.
- **2D ESP**: Corner 2D boxes, snaplines, names, and distance badges for Granny, Grandpa, Players, and Items + built-in `ItemToggleOutline` glow.
- **Item Spawner / Bring**: Search & spawn/bring any of the 50 `PickUpObject` items near you + one-tap **Bring All Keys**.
- **Combat & AI**: Infinite Shotgun Ammo, Infinite Crossbow / No Cooldown, Blind Granny & Grandpa AI (`seeRange = 0`).
- **Visuals**: Custom Camera FOV (60–120°), Remove Fog, No Camera Shake.
- **Menu**: Minimalist 3D dark glass UI with smooth cubic-out open/close animation, rotating 3D wireframe header cube, draggable toggle pill, and **Creators** tab (`@xantapers` & `@carboniosdev`).

## Building `CursedTroll.dylib` (GitHub Actions)
Push to `main` or run the **Build CursedTroll iOS Dylib** workflow manually in GitHub Actions (`macos-latest`). Download `CursedTroll.dylib` from the workflow artifacts.

## Injecting into IPA on Windows
```powershell
pip install lief
python scripts/inject_ipa.py `
  --input-dir "path\to\decrypted_ipa_folder" `
  --dylib "path\to\CursedTroll.dylib" `
  --output "CursedTroll_v1.8.1.ipa"
```
Then install via TrollStore or sideload/sign as usual.
