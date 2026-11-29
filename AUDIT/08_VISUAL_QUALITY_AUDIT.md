# 08 — Visual Quality & Maps Audit

Inspected `NightRaid/src/server/MapBuilder.luau`, `NightRaid/src/server/HideoutBuilder.luau`, `NightRaid/src/shared/MapConfigs.luau`, `NightRaid/src/server/LootService.luau`, `NightRaid/src/server/GuardAI.luau`, and `NightRaid/src/server/CosmeticsService.luau`.

---

## 1. Visual Presentation Assessment
- **100% Primitive `Part` Geometry:** Every map (`Warehouse`, `Archive`, `Docks`), hideout, guard, patrol dog, security camera, loot item (`1.4x1.4x1.4` neon cube), keycard, taser, and cosmetic mask (`1.3x1.3x1.1` block) is constructed exclusively from `Instance.new("Part")` primitives (`Block` and `Cylinder`). There are **zero** `MeshPart`s, 3D models, textures, or custom animations.
- **Lighting:** `RoundController.luau:37-44` disables `GlobalShadows = false`, sets `Brightness = 0`, and relies on `PointLight` / `SpotLight` with `Shadows = false`. While performant, it looks flat compared to modern Roblox `Future` / `ShadowMap` tactical stealth lighting.

---

## 2. Confirmed Map & Geometry Defects

### VIS-01 (P1): Hardcoded Roof Height (`Y = 34`) Mismatches `Archive` (24) and `Docks` (36) Wall Heights & Clips Keycard Spawn
- **Location:** `NightRaid/src/server/MapBuilder.luau:90`, `NightRaid/src/shared/MapConfigs.luau:223, 350, 453`
- **What is wrong:** `MapBuilder.BuildMap` always places the `Roof` at `Y = 34` (`Size.Y = 2`, spanning `Y = 33..35`):
  - On `Archive`, perimeter walls (`WallNorth`, etc., `MapConfigs.luau:223`) have height `24` (spanning `Y = 0..24`), leaving a **9-stud open gap** between the top of the walls and the roof.
  - On `Docks`, perimeter walls (`DockWallN`, `MapConfigs.luau:350`) have height `36` (`Y = 0..36`), so the roof at `Y = 34` **intersects the walls** and sits **below** the 3rd-tier container `KeycardSpawns` entry at `Vector3.new(-40, 36.5, -30)` (`MapConfigs.luau:453`)!
- **Why it matters:** Players on `Docks` may be unable to reach or see the keycard if it spawns above the roof, and `Archive` has floating ceiling geometry.
- **Recommended correction:** Derive roof height from each `MapConfig` (e.g., `RoofY` property) and verify all `KeycardSpawns`, `WeaponSpawns`, and `AdditionalLootSpawns` via spatial bounds checks.

### VIS-02 (P1): Trophy Pedestals in Hideout Always Render Locked
- **Location:** `NightRaid/src/server/init.server.luau:268-269`, `NightRaid/src/server/HideoutBuilder.luau:185-231`
- **What is wrong:** `init.server.luau:268` passes `DataService.GetHideoutData(player)` (`{ Version = 1, Level = 1 }`) to `HideoutBuilder.Build`, which expects `savedData.Trophies`. Because `.Trophies` is `nil`, all 4 trophy pedestals always render as locked (`[🔒 ...]`), and unlocking a trophy mid-session never updates the 3D pedestal.

### VIS-03 (P2): `HideoutDecos` Have No 3D Representation
- **Location:** `NightRaid/src/server/init.server.luau:604-609`, `NightRaid/src/server/HideoutBuilder.luau`
- **What is wrong:** `NeonSign`, `ArmoredDoor`, `TacticalMap`, and `GoldTrophyStand` exist in `DECO_PRICES` (`init.server.luau:604`), but `HideoutBuilder.luau` does not conditionally build or toggle any of them (in fact, `NeonSign` is already built unconditionally at `HideoutBuilder.luau:164`).

### VIS-04 (P2): `LootService` Spawns Unanchored Loot Cubes That Can Roll/Fall Off Shelves
- **Location:** `NightRaid/src/server/LootService.luau:108`, `NightRaid/src/server/RoundController.luau:254`
- **What is wrong:** `itemPart.Anchored = false` combined with random `±3` stud XZ offsets (`RoundController.luau:254`) on narrow shelves/containers can cause loot parts to roll or fall off surfaces on spawn.

---

## 3. Asset Acquisition & Upgrade Plan (Phase 5 Readiness)
To reach the roadmap's visual bar without paid dependencies:
1. Replace primitive loot cubes, tasers, keycards, containers, safes, and guard/dog models with free, Creator Store-vetted or custom-modeled `MeshPart`s / R15/R6 rigs.
2. Enable `ShadowMap` or `Future` lighting selectively for key fixtures/flashlights, and add SurfaceAppearance / PBR materials.
3. Add a geometry validation test in Lune/Studio verifying all spawn points sit on valid surfaces below `RoofY`.
