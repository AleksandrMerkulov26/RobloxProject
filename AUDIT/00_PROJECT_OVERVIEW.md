> [!NOTE]
> **HISTORICAL PHASE 0 SNAPSHOT (29.11.2026):** Документ отражает срез Phase 0 до PR #47–#54. Актуальной дорожной картой является [`../ANTIGRAVITY_RELEASE_Roadmap v2.0.md`](../ANTIGRAVITY_RELEASE_Roadmap%20v2.0.md), а актуальные чек-листы находятся в [`RELEASE_CANDIDATE_CHECKLIST.md`](./RELEASE_CANDIDATE_CHECKLIST.md) и [`STUDIO_RUNTIME_TEST_GUIDE.md`](./STUDIO_RUNTIME_TEST_GUIDE.md).

# 00 — Project Overview: NightRaid

**Audit Date:** 2026-11-29  
**Scope:** Full static audit of `NightRaid` (`src/`, `tests/`, Rojo configs, CI workflow, and store listing).  
**Important Caveat:** No production code was modified during Phase 0. Local `selene` and `lune` binaries were not available in the sandbox PATH, and no Roblox Studio runtime execution was performed. All findings below are based on direct inspection of the source files and CI configuration.

---

## 1. Repository & Build Structure

| Item | Path | Purpose |
|---|---|---|
| Production Rojo Project | `NightRaid/default.project.json` | Maps `src/shared` -> `ReplicatedStorage.Shared`, `src/server` -> `ServerScriptService.Server`, `src/client` -> `StarterPlayerScripts.Client`. |
| Root Rojo Project (Legacy/Workspace) | `default.project.json` | Maps `src/shared`, `src/server`, `src/client` (relative to root, where those folders do NOT exist) plus Workspace/Lighting/SoundService defaults. **Potential confusion/mismatch** vs `NightRaid/default.project.json`. |
| Test Rojo Project | `NightRaid/test.project.json` | Maps `src/shared` -> `ReplicatedStorage.Shared` and `src/tests` -> `ServerScriptService.TestRunner`. Excludes `src/server` and `src/client`. |
| CI Workflow | `.github/workflows/night-raid-ci.yml` | Runs on PR/push to `main` touching `NightRaid/**` or `.github/workflows/**`: `selene src --allow-warnings`, `rojo build default.project.json`, `rojo build test.project.json`, and `lune run tests/RaidProgression.spec.luau`. |
| Linter Config | `NightRaid/selene.toml` | `std = "roblox"`. |
| Committed Binary/XML Place | `NightRaid/NightRaidTests.rbxlx` | Static test place artifact committed to repo. |

---

## 2. Complete File Inventory

### Server (`NightRaid/src/server/`)
1. `init.server.luau` (716 lines) — Bootstrap, dependency injection, player lifecycle (`InitPlayer`, `PlayerRemoving`, `BindToClose`), damage/elimination/downed routing, and several `RemoteEvent`/`RemoteFunction` handlers (`GetRaidStatus`, `GetRaidReplay`, `GetDailyContracts`, `GetLeaderboard`, `FireTaser`, `ThrowSmoke`, `MakeNoise`, `ToggleCrouch`, `RadioPing`, `GrappleEffect`, `RevivePlayer`, `BuyHideoutDeco`).
2. `Remotes.luau` (69 lines) — Central registry creating `ReplicatedStorage.Network` with 2 `StringValue`s, 29 `RemoteEvent`s, and 5 `RemoteFunction`s.
3. `RoundController.luau` (573 lines) — Main `LobbyPhase` -> `LootPhase` -> `ExtractionPhase` state loop, map building, night events, extraction zone overlap polling, contract completion, trophy unlocks, and round-end cleanup.
4. `DataService.luau` (679 lines) — DataStore persistence (`PlayerProgress_v3` / `PlayerProgress_Test_v1`), session locking (`_SessionLock` with 180s lease, 60s renewal), purchase locks, autosave (180s), and `RemovePlayer` cleanup.
5. `LootService.luau` (268 lines) — World loot spawning (`ProximityPrompt`), per-player inventory, weight/speed updates, fall damage on fragile items, death loot drops, and `DropItem` remote.
6. `LoadoutService.luau` (105 lines) — Loadout selection/purchase (`SelectLoadout`, `GetOwnedLoadouts`) and application.
7. `UpgradeService.luau` (69 lines) — Black Market upgrades (`BuyUpgrade`).
8. `CosmeticsService.luau` (187 lines) — Mask & grapple skin purchases/equipping (`BuyCosmetic`, `EquipCosmetic`) and 3D mask welding.
9. `CoopService.luau` (240 lines) — Downed state, ragdoll, 30s bleedout timer, revive (`RevivePlayer` / `ProximityPrompt`), shared alert level decay, and co-op payout bonus.
10. `GuardAI.luau` (642 lines) — `SecurityCamera`, `PatrolDog`, and `GuardNPC` AI loops, pathfinding, vision cones, smoke blinding, stun, and noise investigation.
11. `LearningGuardService.luau` (95 lines) — 4x4 grid heatmap tracking player positions to insert 1 hotspot waypoint into guard patrol routes.
12. `MapBuilder.luau` (473 lines) — Procedural `Part`-based map construction (`HeistFacility`), vault door, keycard, lasers, and ground tasers.
13. `HideoutBuilder.luau` (247 lines) — Procedural `Part`-based personal underground hideout (`Hideouts`), stations, trophy pedestals, and dealer counter.
14. `ReplayService.luau` (86 lines) — Circular buffer (max 240 frames) recording guard and player X/Z positions for post-raid replay.
15. `AnalyticsService.luau` (205 lines) — `AnalyticsService:LogCustomEvent` wrapper + `GameAnalytics_v1` DataStore counter batching (60s flush + `BindToClose` flush).
16. `LeaderboardService.luau` (135 lines) — Weekly `OrderedDataStore` (`WeeklyCash_v2_<weekKey>`) with in-memory Studio fallback.

### Client (`NightRaid/src/client/`)
1. `init.client.luau` (1972 lines) — Monolithic client script handling SFX preloading, crosshair, flashlight (`F`), grapple physics (`Q`), smoke (`G`), crouch (`C`/`LCtrl`), radio ping (`V`/`MMB`), taser (`LMB`), heartbeat suspense, `ContextActionService` mobile/gamepad bindings, HUD, Backpack modal (`B`), Loadouts modal (`L`), Black Market modal, Wardrobe modal, Command Room modal (Contracts / Leaderboard / Squad Spectate), Raid Summary modal, Tactical Replay modal, Timer HUD, and Night Event banner.

### Shared (`NightRaid/src/shared/`)
1. `Config.luau` (86 lines) — Round timings, base speeds/weights, 4 loadouts (`Default`, `Scout`, `Mule`, `Support`), 10 loot items.
2. `LootLogic.luau` (197 lines) — Pure calculations for inventory capacity, walk speed curve, fall damage, stealth detection, smoke line-of-sight blocking, upgrades, and streak bonuses.
3. `RaidProgression.luau` (51 lines) — Pure stat normalization, death/drop/respawn predicates, and raid outcome transitions.
4. `NightEvents.luau` (155 lines) — 6 weighted night events (`Blackout`, `RedAlert`, `Jackpot`, `Calm`, `PowerSurge`, `ThickFog`) and modifier helpers.
5. `ContractService.luau` (69 lines) — Deterministic daily rotation (3 of 4 contracts seeded by `os.time() / 86400`).
6. `CosmeticsConfig.luau` (81 lines) — 4 masks and 2 grapple skins (Russian-only strings).
7. `Locale.luau` (224 lines) — EN/RU localization dictionary with `LocalizationService.RobloxLocaleId` auto-detection.
8. `MapConfigs.luau` (485 lines) — Data-driven definitions for 3 maps (`Warehouse`, `Archive`, `Docks`).

### Tests (`NightRaid/tests/` & `NightRaid/src/tests/`)
1. `NightRaid/tests/RaidProgression.spec.luau` (286 lines) — Lune unit test suite (pure shared logic).
2. `NightRaid/src/tests/TestRunner.server.luau` (287 lines) — Studio-only test script (contains outdated `NightEvents.Pick` assertions).
3. `NightRaid/src/tests/RaidProgressionTests.server.luau` (29 lines) — Studio-only smoke test for `RaidProgression`.

---

## 3. Core Gameplay Loop Summary

1. **Lobby (`LobbyPhase`)**: Players spawn in personal underground hideouts (`HideoutBuilder.Build`). They can open stations (`Armory` -> Loadouts, `Workshop` -> Black Market Upgrades, `Command` -> Contracts/Leaderboard/Squad Spectate, `Wardrobe` -> Cosmetics) or talk to the Dealer (`UpgradesUpdated`). Any player inside their hideout can press `START RAID` (`Remotes.StartRaid`).
2. **Infiltration (`LootPhase`, 90s)**: A random map (`Warehouse`, `Archive`, `Docks`) and `NightEvent` are chosen. Players are teleported into the facility, loot spawns, keycard/tasers/lasers spawn, and Guard + PatrolDog + Cameras activate.
3. **Extraction (`ExtractionPhase`, 30s)**: If at least one player is neither eliminated nor escaped, an `ExtractionZone` spawns. Standing in it for 5s extracts the player, calculates payout (base value × streak bonus × co-op survival bonus), updates `Raids`/`Streak`, checks trophies & daily contracts, records leaderboard cash, saves DataStore, and teleports the player back to their hideout.
4. **Round End**: Non-extracted players have their `Streak` reset to 0 and see `RaidSummary` (failed). Replay stops, heatmap summary logs, entities and night events are cleared, and the loop returns to `LobbyPhase`.
