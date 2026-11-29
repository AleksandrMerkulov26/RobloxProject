# 06 — Performance & Scalability Audit

Inspected all server loops, client `RenderStepped`/`Heartbeat` connections, workspace instance creation, DataStore request patterns, and unbounded tables.

---

## 1. Server Loops & CPU / Pathfinding Load

| System | Location | Frequency | Complexity / Risk |
|---|---|---|---|
| `RoundController` Loot loop | `RoundController.luau:300-322` | Every `0.25s` | Records replay snapshot + every 3s iterates `Players:GetPlayers()`. Low cost. |
| `RoundController` Extraction loop | `RoundController.luau:343-527` | Every `0.25s` | Calls `workspace:GetPartsInPart(zone, overlap)` filtered to player characters. Low cost. |
| `GuardAI` `SecurityCamera` | `GuardAI.luau:128-178` | Every `0.1s` per camera | Updates `headPart.CFrame`, loops players, raycasts. Terminates cleanly when `headPart.Parent == nil`. |
| `GuardAI` `GuardNPC` | `GuardAI.luau:469-636` | Every `0.15s` | Loops players, checks smoke distance, caches `PathfindingService` paths for `2.0s`. Reasonable for 1 guard. |
| `GuardAI` `PatrolDog` | `GuardAI.luau:264-327` | Every `0.2s` | **P2 (PERF-01):** Calls `PathfindingService:CreatePath():ComputeAsync()` on *every* `0.2s` tick when obstructed (no path cache). With 2+ dogs (e.g., vault alarm reinforcement), this can spike server CPU. |
| `CoopService` Alert Decay | `CoopService.luau:51-59` | Every `1.5s` | Fires `AlertLevelChanged:FireAllClients` when decaying. Low cost. |
| `DataService` Autosave | `DataService.luau:667-677` | Every `180s` | Staggers saves by `0.25s` per player. Good DataStore budget hygiene. |
| `AnalyticsService` Flush | `AnalyticsService.luau:113-118` | Every `60s` | Batches `IncrementAsync` calls. Good. |

---

## 2. Memory Growth & Cleanup Audit

### PERF-02 (P1): Unbounded `LearningGuardService.currentRaidPositions` Table
- **Location:** `NightRaid/src/server/LearningGuardService.luau:8, 46`
- **What is wrong:** `table.insert(currentRaidPositions, hrp.Position)` appends every player's position every 3 seconds during every raid and is **never cleared** (`ResetSession()` is never called). Over hours of server uptime, this leaks memory indefinitely.

### PERF-03 (P1): `DataService` / `init.server.luau` Cleanup Gaps
- `init.server.luau:675-682` cleans up `playerHideouts`, `playerHideoutSlots`, `hideoutSlotOwners`, `eliminatedPlayers`, `remoteActionTimes`, `playerSmokeCharges`, `LootService`, `LoadoutService`.
- **Gap 1:** `RoundController.extractingPlayers` (`RoundController.luau:48`) is not cleaned on `PlayerRemoving`.
- **Gap 2:** Client `otherPlayerGrapples` (`init.client.luau:353`) is not cleaned on `PlayerRemoving`, leaking `NetworkRopePart` instances in `workspace`.
- **Gap 3:** `DataService.LoadPlayerData` (`DataService.luau:387-389`): if `acquireSessionLock` fails, `InitPlayer` kicks the player, and `Players.PlayerRemoving` fires! In `PlayerRemoving`, `DataService.RemovePlayer` calls `finalizePlayerRemoval` -> `SavePlayerData` (skips because `playerDataLoaded[player]` is `false`), then clears all tables — safe, though `sessionTokens` is nil.

---

## 3. DataStore & Network Budget Risks
- **P1 (`LeaderboardService.GetTopPlayers`):** Uncached `OrderedDataStore:GetSortedAsync` + up to 10 `GetNameFromUserIdAsync` calls per `GetLeaderboard` invoke (`LeaderboardService.luau:86-105`). Easily abused to hit DataStore/HTTP throttling limits.
- **Map Part Counts:** `MapBuilder.BuildMap` creates ~80–150 anchored `Part`s per raid (`CastShadow = false` on most parts, which is good), and `HideoutBuilder.Build` creates ~60 parts per player. Part counts are low, though `HideoutBuilder` creates ~10 `PointLight`s per player hideout (with 12+ players, 120+ `PointLight`s exist simultaneously in `workspace`).

---

## 4. Client Performance
- `RunService.RenderStepped` (`init.client.luau:193`) only updates `lightAnchor.CFrame` when `isFlashlightOn` is true — negligible cost.
- `Heartbeat` (`init.client.luau:329`) only runs while `isGrappling` is true and disconnects cleanly in `StopGrapple`.
- **Minor UI GC:** `RefreshInventoryList`, `RefreshLoadoutsUI`, `RefreshMarketUI`, `RefreshWardrobeUI`, `RefreshCommandRoom` destroy and recreate all child `Frame`s on every open/update. Fine for small lists (<20 items), but should avoid rebuilding if list hasn't changed.
