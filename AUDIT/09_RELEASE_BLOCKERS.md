# 09 — Prioritized Release Blockers

All findings below are confirmed from direct source inspection. Items marked **P0** are automatic public-release blockers per `ANTIGRAVITY_RELEASE_ROADMAP.md`.

---

## P0 — Critical Release Blockers (Must Fix Before Any Public Release)

| ID | Category | Location | Summary |
|---|---|---|---|
| **DATA-01** | Data Integrity | `DataService.luau:530-535, 610-664` | Deferred `finalizePlayerRemoval` (when `WaitForPurchaseCompletion` or `SavePlayerData` yields after `PlayerRemoving`) runs after Roblox destroys `player.leaderstats`, causing `SavePlayerData` to return `false` (`cash` is `nil`), losing session progress and leaving the 180s session lock dangling. |
| **GAME-01** | Gameplay Loop | `init.server.luau:261-308` | Late-joining players during `LootPhase` or `ExtractionPhase` are spawned directly into the active raid at `(0, 3, -65)` with uninitialized `playerSmokeCharges` and missing phase timer sync. |
| **GAME-02** | Gameplay Loop | `init.server.luau:131-146`, `RoundController.luau:534-569` | `CoopService.ClearDowned` is not called at round end / `ResetPlayerForRound`. Players downed when `ExtractionPhase` expires return to `LobbyPhase` still ragdolled/immobile, and their 30s bleedout timer later kills them in the lobby. |
| **UI-01** | Client UX | `init.client.luau:1758-1769` | `inventoryUpdatedEvent.OnClientEvent` discards its `message` argument. Players never see vault/alarm alerts, taser stuns, downed/revive notices, contract completions, streak/team bonuses, or purchase rollback errors. |
| **TEST-00** | Verification | `.github/workflows/night-raid-ci.yml` | **Unverified Critical Runtime Behavior:** Zero Roblox Studio multiplayer/DataStore runtime verification has been executed; CI only runs static lint, Rojo builds, and pure-math Lune tests. |

---

## P1 — High Priority Blockers (Required for Production Quality)

| ID | Category | Location | Summary |
|---|---|---|---|
| **SEC-01** | Security / Perf | `LeaderboardService.luau:80-117`, `init.server.luau:425` | `GetLeaderboard` is uncached and unthrottled; spamming it exhausts `OrderedDataStore` and `GetNameFromUserIdAsync` quotas. |
| **SEC-02** | Security | `init.server.luau:585-588`, `CoopService.luau:177-216` | `RevivePlayer` remote allows instant revive from 9 studs away, bypassing the 3.0s `ProximityPrompt` hold duration. |
| **SEC-03** | Security | `LootService.luau:229-266` | `DropItem` remote lacks phase validation and rate limiting. |
| **DATA-02** | Data Integrity | `DataService.luau:573-608` | `SavePlayerData` has no retry/backoff on transient DataStore errors (unlike `LoadPlayerData`). |
| **DATA-03** | Data Integrity | `init.server.luau:690-711` | `BindToClose` only iterates `Players:GetPlayers()`, missing already-disconnected players whose deferred `finalizePlayerRemoval` is still in flight. |
| **GAME-04** | Gameplay Loop | `RoundController.luau:48, 507-527` | `extractingPlayers` is not cleared at `ExtractionPhase` end or on `PlayerRemoving`. |
| **GAME-05** | Gameplay | `init.server.luau:431, 450, 463` | `FireTaser` and `ThrowSmoke` are blocked during `ExtractionPhase`; `FireTaser` ignores `PatrolDog`. |
| **GAME-06** | Gameplay | `MapBuilder.luau:406` | Alarm lasers call `pHum:TakeDamage(10)` directly, bypassing `Downed` state. |
| **AI-01** | NPC AI | `GuardAI.luau:557` | Guard `Chase` uses straight-line `MoveTo` without `PathfindingService`, getting stuck on walls/shelves. |
| **AI-02** | NPC AI | `GuardAI.luau:591-594` | Guard `Search` calls `NavigateTo` only once when obstructed, stopping at waypoint 2. |
| **AI-03** | NPC AI | `GuardAI.luau:145, 289, 515` | Guard/Dog/Camera target downed players, causing immediate elimination 0.5s after downing. |
| **PERF-02** | Performance | `LearningGuardService.luau:8, 46` | `currentRaidPositions` grows unboundedly across all raids (never cleared or read). |
| **VIS-01** | Maps | `MapBuilder.luau:90`, `MapConfigs.luau:223, 350, 453` | Roof at `Y=34` leaves a 9-stud gap on `Archive` and sits below `Docks` 3rd-tier keycard (`Y=36.5`). |
| **VIS-02** | Hideout | `init.server.luau:268`, `HideoutBuilder.luau:185` | Trophy pedestals always render locked because `GetHideoutData` lacks `.Trophies`. |
| **UI-02** | Client UX | `init.client.luau:628-636` | No health bar, downed overlay, or bleedout countdown on HUD. |
| **UI-03** | Localization | `CosmeticsConfig.luau`, `init.client.luau`, `HideoutBuilder.luau`, server notices | Hardcoded Russian strings shown to English players. |
| **UI-04** | Client UX | `init.client.luau:563`, `Locale.luau:104` | Keybind `C` conflict (Crouch vs `"Contracts [C]"`). |
| **UI-05** | Client UX | `init.client.luau` | Missing tutorial/onboarding and settings/audio UI. |
| **ARCH-01** | Architecture | `init.client.luau` | 1,972-line monolithic client script. |
| **ARCH-02** | Architecture | `Remotes.luau:56-57`, `init.server.luau:590` | `BuyHideoutDeco` / `HideoutDecos` unused on client & 3D hideout. |
| **ARCH-03** | Build Config | `default.project.json` (root) | Root `default.project.json` points to non-existent `src/` at root instead of `NightRaid/src/`. |
| **TEST-01** | Testing | `TestRunner.server.luau:217-224` | Outdated `NightEvents.Pick` assertions fail against current `NightEvents.luau`. |
