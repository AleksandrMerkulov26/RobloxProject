# 01 — Architecture Audit

## 1. Architectural Strengths
- **Clean dependency injection for core services:** `init.server.luau` wires `LootService.SetDependencies`, `GuardAI.SetDependencies`, `RoundController.SetDependencies`, and `CoopService.SetDependencies` explicitly, avoiding circular `require()` cycles among server modules.
- **Centralized Remote Registry:** `Remotes.luau` creates and types all `RemoteEvent`, `RemoteFunction`, and `StringValue` instances under `ReplicatedStorage.Network`.
- **Separation of pure testable logic:** `RaidProgression.luau`, `LootLogic.luau`, `NightEvents.luau`, and `ContractService.luau` are cleanly separated from `Workspace`/DataStore side effects, enabling headless Lune tests.

---

## 2. Confirmed Architectural Defects & Gaps

### ARCH-01 (P1): Monolithic Client Script (`1,972` lines in one file)
- **Location:** `NightRaid/src/client/init.client.luau` (lines 1–1972)
- **What is wrong:** All client logic — SFX, input handling, grapple physics, flashlight, HUD, 7 modals, timers, and network listeners — lives in a single 1,972-line `LocalScript` with shared mutable locals.
- **Why it matters:** High coupling makes UI/input bugs hard to isolate, prevents unit testing, and complicates mobile/gamepad adaptation.
- **Recommended correction:** Split into modular `ModuleScript`s (e.g., `InputController`, `GrappleController`, `HUDController`, `Modals/*`, `AudioController`) required by `init.client.luau`.

### ARCH-02 (P1): Unused / Dead Remotes & Disconnected Features
- **Location:**
  - `NightRaid/src/server/Remotes.luau:56-57` (`BuyHideoutDeco`, `HideoutDecoUpdated`)
  - `NightRaid/src/server/init.server.luau:590-649` (`BuyHideoutDeco.OnServerEvent`)
  - `NightRaid/src/client/init.client.luau:57-58` (`_hideoutDecoUpdatedEvent`, `_buyHideoutDecoEvent`)
- **What is wrong:** Server implements `BuyHideoutDeco` and persists `HideoutDecos`, and `HideoutBuilder.luau:185` reads `savedData.Trophies`, yet:
  1. `init.server.luau:268-269` passes `DataService.GetHideoutData(player)` (`{ Version = 1, Level = 1 }`) to `HideoutBuilder.Build`, which does **not** contain `.Trophies` or `.HideoutDecos`! Thus trophy pedestals always spawn locked (`init.server.luau:268`, `HideoutBuilder.luau:185`), and hideout decorations are never built in 3D or exposed in any client UI.
- **Recommended correction:** Pass trophies/decos to `HideoutBuilder.Build`, update pedestals dynamically on `UnlockTrophy`, and either implement Hideout Deco UI + 3D props or remove the dead remote/UI surface before release.

### ARCH-03 (P1): Root `default.project.json` vs `NightRaid/default.project.json` Drift
- **Location:** `g:\RobloxProject\default.project.json` vs `g:\RobloxProject\NightRaid\default.project.json`
- **What is wrong:** Root `default.project.json` points to `src/shared`, `src/server`, `src/client` (which do not exist at repo root; they are under `NightRaid/src/`). Running `rojo build` from repo root fails or builds an invalid tree.
- **Recommended correction:** Remove or align root `default.project.json` with `NightRaid/default.project.json` (and document the canonical build root).

### ARCH-04 (P2): Studio `TEST_MODE` Inconsistency Across Economy Services
- **Location:**
  - `NightRaid/src/server/LoadoutService.luau:11,67` (skips cash deduction and `SavePlayerData` when `RunService:IsStudio()`)
  - `NightRaid/src/server/UpgradeService.luau:39`, `CosmeticsService.luau:127,174`, `init.server.luau:632` (always calls `DataService.SavePlayerData(player, true)` and rolls back if it returns `false`)
- **What is wrong:** In Studio when DataStore is unavailable (`DataService.IsPersistenceAvailable() == false`), `LoadoutService` grants loadouts for free, whereas `UpgradeService`, `CosmeticsService`, and `BuyHideoutDeco` always fail and roll back every purchase.
- **Recommended correction:** Gate persistence checks on `DataService.IsPersistenceAvailable()` (and `TEST_MODE` only if intended for free-unlocks, or preferably charge virtual cash consistently in Studio).

### ARCH-05 (P2): `Service` / `Handler` Split in `init.server.luau`
- **Location:** `NightRaid/src/server/init.server.luau:362-649`
- **What is wrong:** `init.server.luau` acts both as composition root and as the direct handler for 11 remotes (`GetRaidStatus`, `GetRaidReplay`, `GetDailyContracts`, `GetLeaderboard`, `FireTaser`, `ThrowSmoke`, `MakeNoise`, `ToggleCrouch`, `RadioPing`, `GrappleEffect`, `RevivePlayer`, `BuyHideoutDeco`).
- **Recommended correction:** Keep `init.server.luau` focused on bootstrap/wiring and move gadget/hideout remote handlers into dedicated modules.

---

## 3. Service Dependency Map

```
init.server.luau (Composition Root + Remote Handlers)
 ├── DataService (DataStore, Locks, Contracts, Cosmetics, Upgrades, Trophies)
 ├── LootService ──> LootLogic, Locale, Remotes
 ├── LoadoutService ──> DataService, Config, LootLogic, Remotes
 ├── UpgradeService ──> DataService, LoadoutService, LootLogic, Locale, Remotes
 ├── CosmeticsService ──> DataService, CosmeticsConfig, Remotes
 ├── CoopService ──> Locale, Remotes
 ├── GuardAI ──> LootLogic, NightEvents
 ├── RoundController ──> MapBuilder, MapConfigs, GuardAI, LearningGuardService,
 │                       ReplayService, CoopService, LootService, LoadoutService,
 │                       DataService, LeaderboardService, AnalyticsService,
 │                       ContractService, NightEvents, RaidProgression, Locale, Remotes
 ├── HideoutBuilder ──> Locale
 ├── AnalyticsService ──> DataStoreService ("GameAnalytics_v1"), Roblox AnalyticsService
 └── LeaderboardService ──> OrderedDataStore ("WeeklyCash_v2_<week>")
```
