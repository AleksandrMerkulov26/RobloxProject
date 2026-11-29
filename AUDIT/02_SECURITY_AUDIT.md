# 02 — Security & Server Authority Audit

Every `RemoteEvent` (29 total) and `RemoteFunction` (5 total) in `Remotes.luau` was inspected across `init.server.luau`, `RoundController.luau`, `LootService.luau`, `LoadoutService.luau`, `UpgradeService.luau`, `CosmeticsService.luau`, and `CoopService.luau`.

---

## 1. Remote Handler Audit Matrix

| Remote | Type | Handler Location | Phase Check | Alive/Downed/Elim Check | Type/Bounds Check | Rate Limit | Status / Gaps |
|---|---|---|---|---|---|---|---|
| `StartRaid` | Event | `RoundController.luau:192` | Yes (`LobbyPhase`) | Alive check only | N/A | `raidStartRequested` flag | **Gap:** No `player.Parent == Players` or `IsDataLoaded` check; any player in hideout can force-start solo/coop raid without ready-check. |
| `DropItem` | Event | `LootService.luau:229` | **NO** | Yes (Escaped, Elim, Downed, Alive) | Yes (`itemIndex` int 1..N) | **NO** | **P1 (SEC-02):** No phase check (`LootPhase`/`ExtractionPhase` only) and no rate limit; spamming `DropItem` spawns unbounded `Part`s/`ProximityPrompt`s. |
| `SelectLoadout` | Event | `LoadoutService.luau:50` | Yes (`LobbyPhase`) | **NO** (no alive check) | Yes (`string`, `<=32`, config lookup) | Purchase lock | **Note:** In `TEST_MODE` (`IsStudio()`), unlocks loadouts for free (`LoadoutService.luau:67`). |
| `BuyUpgrade` | Event | `UpgradeService.luau:13` | Yes (`LobbyPhase`) | **NO** | `type == "string"` (no length cap, checked against `UpgradesConfig`) | Purchase lock | Good rollback on save failure. |
| `BuyCosmetic` | Event | `CosmeticsService.luau:86` | Yes (`LobbyPhase`) | **NO** | Yes (`string`, `<=64`, config lookup) | Purchase lock | Good rollback on save failure. |
| `EquipCosmetic` | Event | `CosmeticsService.luau:141` | Yes (`LobbyPhase`) | **NO** | Yes (`string`, `<=64`, owned check) | Purchase lock | Good rollback on save failure. |
| `BuyHideoutDeco` | Event | `init.server.luau:590` | Yes (`LobbyPhase`) | Yes | Yes (`string`, `<=32`, `DECO_PRICES` + distance `<=15`) | Yes (`0.5s`) + Purchase lock | Good validation, though feature is unused on client. |
| `FireTaser` | Event | `init.server.luau:430` | Yes (`LootPhase` only) | Yes | Yes (`isFiniteVector3`, mag `1..50`) | Yes (`1.0s`) | **Gap:** Cannot fire taser during `ExtractionPhase` (`init.server.luau:431`), even though Guard/Dog are still active! Also `workspace:FindFirstChild("GuardNPC")` ignores `PatrolDog`. |
| `ThrowSmoke` | Event | `init.server.luau:462` | Yes (`LootPhase` only) | Yes | N/A | Yes (`10.0s`) | **Gap:** Cannot throw smoke during `ExtractionPhase` (`init.server.luau:463`). |
| `MakeNoise` | Event | `init.server.luau:503` | Yes (`LootPhase` only) | Yes | N/A | Yes (`0.75s`) | Client-triggered noise (only helps AI detect player). |
| `ToggleCrouch` | Event | `init.server.luau:515` | Yes (`Loot`/`Extraction`) | Yes | Yes (`boolean`) | Yes (`0.15s`) | Properly recalculates server `WalkSpeed`. |
| `RadioPing` | Event | `init.server.luau:539` | Yes (`Loot`/`Extraction`) | Yes | Yes (`isFiniteVector3`, `pingType == "Danger"`, dist `<=250`) | Yes (`1.5s`) | Broadcasts to all clients safely. |
| `GrappleEffect` | Event | `init.server.luau:555` | Yes (`Loot`/`Extraction`) | Yes | Yes (`boolean`, `isFiniteVector3`, dist `<= maxDist`) | Yes (`0.15s`) | **P1 (SEC-03):** Grapple physics (`AlignPosition` + velocity) are 100% client-side; server only relays cosmetics. |
| `RevivePlayer` | Event | `init.server.luau:585` | Yes (in `CoopService.RevivePlayer`) | Yes (in `CoopService`) | Yes (`Instance:IsA("Player")`, dist `<=9`) | No explicit rate limit (cleared on 1st call) | **Confirmed Defect:** `CoopService.RevivePlayer` checks `dist <= 9` and revives **instantly** without requiring the 3.0s `ProximityPrompt` hold! |
| `GetRaidStatus` | Function | `init.server.luau:362` | Any | Checks hideout proximity `<=18` | N/A | **NO** | **P2:** Spamming `InvokeServer` iterates all players. |
| `GetRaidReplay` | Function | `init.server.luau:411` | Any | **NO** | N/A | **NO** | **P2:** No rate limit; clones/builds table on every call. |
| `GetDailyContracts` | Function | `init.server.luau:415` | Any | **NO** | N/A | **NO** | **P2:** No `IsDataLoaded` check or rate limit. |
| `GetLeaderboard` | Function | `init.server.luau:425` | Any | **NO** | N/A | **NO** | **P0/P1 (SEC-01):** Uncached & unthrottled `OrderedDataStore:GetSortedAsync` + up to 10 `Players:GetNameFromUserIdAsync` calls per invoke! |
| `GetOwnedLoadouts` | Function | `LoadoutService.luau:46` | Any | **NO** | N/A | **NO** | Low risk (reads in-memory table), but lacks `IsDataLoaded` check. |

---

## 2. Confirmed Security Defects

### SEC-01 (P1): Unthrottled, Uncached `GetLeaderboard` RemoteFunction Exhausts DataStore & Name API Quotas
- **Location:** `NightRaid/src/server/init.server.luau:425-427`, `NightRaid/src/server/LeaderboardService.luau:80-117`
- **What is wrong:** `Remotes.GetLeaderboard.OnServerInvoke` directly calls `LeaderboardService.GetTopPlayers()`, which performs a live `OrderedDataStore:GetSortedAsync(false, 10)` and up to 10 `Players:GetNameFromUserIdAsync(uid)` calls on every single invocation, with zero caching and zero per-player rate limiting.
- **Why it matters:** A malicious client can call `GetLeaderboard:InvokeServer()` in a tight loop, exhausting the server's DataStore read budget and `GetNameFromUserIdAsync` quota, causing `DataService` loads/saves and other players' leaderboard views to fail.
- **How to verify:** Inspect `LeaderboardService.GetTopPlayers()` — no timestamp cache or cooldown exists.
- **Recommended correction:** Cache leaderboard results for 30–60 seconds (with single-flight refresh) and add a per-player rate limit (e.g., 2s) in `init.server.luau`.
- **Acceptance criteria:** Repeated `GetLeaderboard` calls within cache TTL return cached results without hitting `OrderedDataStore` or `Players:GetNameFromUserIdAsync`.

### SEC-02 (P1): `RevivePlayer` Remote Bypasses 3-Second Hold Duration
- **Location:** `NightRaid/src/server/init.server.luau:585-588`, `NightRaid/src/server/CoopService.luau:177-216`
- **What is wrong:** `Remotes.RevivePlayer.OnServerEvent` calls `CoopService.RevivePlayer(targetPlayer, player)` directly. While `ProximityPrompt` enforces `HoldDuration = 3.0` (1.5s for Support) on the client, the `RevivePlayer` remote has no hold-duration or `PromptButtonHoldBegan` tracking on the server.
- **Why it matters:** An exploiter can fire `RevivePlayer` to instantly revive teammates from up to 9 studs away without waiting 3 seconds (or 1.5s for Support), bypassing risk during guard chases.
- **Recommended correction:** Either remove `Remotes.RevivePlayer` completely (since `CoopService.DownPlayer` already uses a server-side `ProximityPrompt.Triggered` connection at `CoopService.luau:151-157`), or track `PromptButtonHoldBegan` timestamps on the server before allowing `RevivePlayer`.
- **Acceptance criteria:** Teammates can only be revived after completing the server-validated hold duration.

### SEC-03 (P1): Unrate-limited `DropItem` Remote Can Spam Workspace Parts
- **Location:** `NightRaid/src/server/LootService.luau:229-266`
- **What is wrong:** `DropItem.OnServerEvent` has no phase check and no rate limit (though limited by `#inv.Items`). A client with items can rapidly drop/pick up or spam invalid indices.
- **Recommended correction:** Require `LootPhase` or `ExtractionPhase` and add a short per-player cooldown (e.g., 0.25s).

### SEC-04 (P2): Client-Authoritative Grapple & Movement Physics
- **Location:** `NightRaid/src/client/init.client.luau:264-350`
- **What is wrong:** `FireGrapple` creates `AlignPosition` and sets `AssemblyLinearVelocity` purely on the client. `GrappleEffect` on the server (`init.server.luau:555-583`) only validates and replicates the visual beam.
- **Why it matters:** Exploiters can already fly/teleport in Roblox if server-side anti-cheat isn't present, and `GrappleEffect` does not verify line-of-sight or that the player actually has a grapple cooldown.
- **Recommended correction:** Add server-side grapple cooldown enforcement and basic speed/teleport sanity checks in `RoundController` / `init.server.luau` (note: Roblox character physics is inherently client-owned unless server-simulated, so focus on sanity bounds and cooldowns).

### SEC-05 (P2): `FireTaser` & `ThrowSmoke` Blocked During `ExtractionPhase`
- **Location:** `NightRaid/src/server/init.server.luau:431, 463`
- **What is wrong:** Both handlers check `Remotes.CurrentPhase.Value ~= "LootPhase"`, rejecting all gadget use during `ExtractionPhase` (30s) even though `GuardNPC` and `PatrolDog` continue patrolling, chasing, and downing players during `ExtractionPhase`.
- **Recommended correction:** Allow `FireTaser` and `ThrowSmoke` in both `LootPhase` and `ExtractionPhase`.
