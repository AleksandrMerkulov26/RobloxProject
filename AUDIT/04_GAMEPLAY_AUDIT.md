# 04 — Gameplay, Loop & AI Audit

Inspected `RoundController.luau`, `init.server.luau`, `CoopService.luau`, `LootService.luau`, `GuardAI.luau`, `LearningGuardService.luau`, `MapBuilder.luau`, and `MapConfigs.luau`.

---

## 1. Core Gameplay Loop & State Transitions

### GAME-01 (P0): Late-Joining Player Spawns Directly Into Active Raid Without Round Initialization
- **Location:** `NightRaid/src/server/init.server.luau:261-308` (`InitPlayer`, `CharacterAdded`)
- **What is wrong:** When a player joins mid-raid (`LootPhase` or `ExtractionPhase`):
  1. `InitPlayer` sets `eliminatedPlayers[player] = false` (`line 290`) and `inv.Escaped = false` (`LootService.InitPlayer`, `line 293`).
  2. `CharacterAdded` checks `if Remotes.CurrentPhase.Value == "LobbyPhase" or eliminatedPlayers[player]` (`line 304`). Since neither is true, it teleports the new player into the active raid at `CFrame.new(0, 3, -65)` (`line 307`)!
  3. `playerSmokeCharges[player]` is **never initialized** (`playerSmokeCharges` is only set in `ResetPlayerForRound` at `line 139`), so they have 0 smoke charges even with upgrades.
  4. On `ExtractionPhase`, if they did not receive `StateChanged`, their timer HUD is blank (`"..."`).
- **Why it matters:** Players joining mid-raid are dropped into danger (potentially right next to the guard or inside walls depending on the map) with uninitialized gadgets, and can even extract for free if they join during `ExtractionPhase`.
- **Recommended correction:** Mark players who join during `LootPhase` or `ExtractionPhase` as `eliminatedPlayers[player] = true` (spectator/hideout waiting state) until the next `LobbyPhase`.
- **Acceptance criteria:** Late-joining players spawn in their hideout and can spectate via the Command Center until the next raid starts.

### GAME-02 (P0): Player Downed State Not Cleared at Round End (`LobbyPhase` Transition)
- **Location:** `NightRaid/src/server/init.server.luau:131-146` (`ResetPlayerForRound`), `NightRaid/src/server/RoundController.luau:534-569`
- **What is wrong:** If a player is in the `Downed` state (ragdolled, `WalkSpeed = 0`, `AutoRotate = false`, `RevivePrompt` attached, bleedout coroutine running) when `ExtractionPhase` timer expires:
  - `RoundController` does NOT call `CoopService.ClearDowned(player)`.
  - `ResetPlayerForRound` in `LobbyPhase` does NOT call `CoopService.ClearDowned(player)`, nor does it respawn living characters (`if not humanoid or humanoid.Health <= 0`, `init.server.luau:143`).
  - The player is pivoted to their hideout (`RoundController.luau:223`) **still ragdolled and immobile**, and up to 30 seconds later their bleedout coroutine (`CoopService.luau:160-174`) fires `onPlayerFullyDiedFn(player)` in the lobby!
- **Recommended correction:** Call `CoopService.ClearDowned(player)` and `RestorePlayerSpeed(player)` in `ResetPlayerForRound` (and at round end in `RoundController`), and ensure `RoundController` clears `extractingPlayers` at the end of `ExtractionPhase`.
- **Acceptance criteria:** Any player downed when a raid ends is cleanly un-ragdolled, restored to full health/speed, and has no lingering bleedout timer in `LobbyPhase`.

### GAME-03 (P1): Respawned Players During Active Raid Spawn at Fixed `CFrame.new(0, 3, -65)` Regardless of Map
- **Location:** `NightRaid/src/server/init.server.luau:304-308`
- **What is wrong:** `CharacterAdded` uses `if Remotes.CurrentPhase.Value == "LobbyPhase" or eliminatedPlayers[player] then ... else char:PivotTo(CFrame.new(0, 3, -65))`. If a player's character died/reloaded while not yet marked eliminated, `(0, 3, -65)` is hardcoded rather than using `selectedMap.FloorSize`.

### GAME-04 (P1): `extractingPlayers` Table Not Cleared on `PlayerRemoving` or `ExtractionPhase` End
- **Location:** `NightRaid/src/server/RoundController.luau:48, 507-527`
- **What is wrong:** If `ExtractionPhase` ends via `break` (`line 525`) or timer expiry while a player is mid-extraction, `extractingPlayers[player]` is not wiped before the next round's `ExtractionPhase` (though `inv.Escaped` resets, a player who disconnected leaves a stale `Player` key in `extractingPlayers` until the next `ExtractionPhase` tick).
- **Recommended correction:** Clear `extractingPlayers = {}` at the end of `ExtractionPhase` and clear `extractingPlayers[player] = nil` on `PlayerRemoving`.

### GAME-05 (P1): `Taser` Only Targets `"GuardNPC"`, Ignores `PatrolDog`, and Fails in `ExtractionPhase`
- **Location:** `NightRaid/src/server/init.server.luau:431, 450-452`
- **What is wrong:** `FireTaser` checks `Remotes.CurrentPhase.Value ~= "LootPhase"` and `workspace:FindFirstChild("GuardNPC")`. It cannot be used during `ExtractionPhase` and cannot stun `PatrolDog` (which is inside `workspace.SecurityEntities`).

### GAME-06 (P1): Lasers Deal Raw `TakeDamage(10)` Bypassing `Downed` State
- **Location:** `NightRaid/src/server/MapBuilder.luau:406`
- **What is wrong:** `pHum:TakeDamage(10)` directly damages the humanoid instead of routing through `applyPlayerDamageFn`. If a player has `<= 10` HP and hits a laser, they die instantly instead of entering the `Downed` state.

---

## 2. GuardAI & LearningGuardService Audit

### AI-01 (P1): Guard `Chase` Uses Straight-Line `MoveTo` (No Pathfinding Around Obstacles)
- **Location:** `NightRaid/src/server/GuardAI.luau:557`
- **What is wrong:** During `Chase`, the guard calls `humanoid:MoveTo(targetRoot.Position)` directly instead of `NavigateTo(targetRoot.Position)`. In maps with shelves, containers, and vault walls, the guard runs straight into walls when chasing a player around a corner.

### AI-02 (P1): Guard `Search` State Stops After First Pathfinding Waypoint
- **Location:** `NightRaid/src/server/GuardAI.luau:591-594`
- **What is wrong:** `if not searchMoveIssued then searchMoveIssued = true; NavigateTo(lastKnownPlayerPosition) end`. Because `NavigateTo` only advances `currentPathWaypointIndex` when called repeatedly (`line 456-461`), calling `NavigateTo` only once when obstructed causes the guard to walk to waypoint 2 and stop!

### AI-03 (P1): Guard, Dog, and Camera Target Already-Downed Players
- **Location:** `NightRaid/src/server/GuardAI.luau:145, 289, 515`
- **What is wrong:** Target selection checks `hum.Health > 0 and not isPlayerEliminatedFn(player)`, but does NOT check `player:GetAttribute("IsDowned") == true`. Combined with `init.server.luau:241-246` (which immediately eliminates a downed player on the next hit), a guard or dog that downs a player will hit them again 0.5–0.6s later and **instantly eliminate them**, making cooperative revives nearly impossible unless another player tasers/distracts the guard within 0.5s.
- **Note:** Requires design confirmation, but as implemented, the 30s bleedout & revive mechanic is heavily undermined.

### AI-04 (P2): `PatrolDog` Recomputes `PathfindingService` Every 0.2s Without Caching
- **Location:** `NightRaid/src/server/GuardAI.luau:243-258`
- **What is wrong:** Unlike `GuardNPC` (which caches paths for 2.0s), `DogNavigateTo` calls `PathfindingService:CreatePath():ComputeAsync()` on every 0.2s tick whenever obstructed.

### AI-05 (P2): `LearningGuardService` Unbounded `currentRaidPositions` Table & Minimal Gameplay Impact
- **Location:** `NightRaid/src/server/LearningGuardService.luau:8, 46`
- **What is wrong:** `currentRaidPositions` is appended to every 3 seconds (`table.insert(currentRaidPositions, hrp.Position)`), is never read anywhere, and `ResetSession()` is never called — causing unbounded memory growth over long server uptimes. Additionally, the "learning" is a simple 4x4 grid visit counter (`zoneHeatMap`) that inserts at most 1 waypoint (`hotspotCenter`) into `GuardWaypoints`. It is **not** machine learning (as roadmap rule notes), and `hotspotCenter` is a static cell center that may fall inside a wall or container.
