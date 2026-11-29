# 03 — Data Persistence & Economy Audit

Inspected `DataService.luau`, `init.server.luau`, `RoundController.luau`, `LoadoutService.luau`, `UpgradeService.luau`, `CosmeticsService.luau`, `LeaderboardService.luau`, and `AnalyticsService.luau`.

---

## 1. Strengths in Current Implementation
- **Session Locking (`DataService.luau:50-168`):** Uses `UpdateAsync` with a GUID token and 180s lease (`SESSION_LEASE_SECONDS = 180`), renewed every 60s (`SESSION_RENEW_INTERVAL = 60`). If ownership is lost during renewal, the player is kicked (`DataService.luau:129-131`).
- **Failed Save Protection on Leave (`DataService.luau:624-631`):** If final save fails during `PlayerRemoving`, the session lock is intentionally NOT released so the lease prevents stale-data overwrite on immediate rejoin.
- **Purchase Serialization & Rollback (`DataService.luau:171-194`, `UpgradeService.luau:38-50`, `CosmeticsService.luau:127-134`, `init.server.luau:632-643`):** Uses `TryAcquirePurchaseLock` and rolls back in-memory `Cash` and unlocked items if `SavePlayerData(player, true)` returns `false`.
- **Legacy Migration (`DataService.luau:60-62, 471-473`):** Safely migrates legacy numeric cash-only records into profile tables.
- **DataStore Separation (`DataService.luau:19`):** Uses `PlayerProgress_Test_v1` in Studio and `PlayerProgress_v3` in production.

---

## 2. Confirmed Data & Economy Defects

### DATA-01 (P0): Async `finalizePlayerRemoval` Can Fail Save After `player` Is Destroyed (`leaderstats` Missing)
- **Location:** `NightRaid/src/server/DataService.luau:610-664` and `530-535`
- **What is wrong:** When a player leaves (`Players.PlayerRemoving`), `DataService.RemovePlayer` calls `WaitForPurchaseCompletion` (which yields with `task.wait(0.05)`) or spawns `task.spawn` if a save/purchase is in progress (`DataService.luau:615, 654`). Once `PlayerRemoving` yields or returns, the Roblox engine destroys the `Player` instance and its `leaderstats` folder. When `DataService.SavePlayerData(player)` subsequently runs at `DataService.luau:530-535`:
  ```lua
  local leaderstats = player:FindFirstChild("leaderstats")
  local cash = leaderstats and leaderstats:FindFirstChild("Cash") :: IntValue?
  if not cash then
      playerSaveInProgress[player] = nil
      return false
  end
  ```
  `leaderstats` is `nil`, so `SavePlayerData` **returns `false`**, the player's latest cash/raids/streak are **not saved**, and the session lock is left dangling for 180 seconds!
- **Why it matters:** Any player who disconnects while a purchase or autosave is in-flight risks losing their session's progress and being locked out for up to 3 minutes.
- **Recommended correction:** Mirror `Cash`, `Raids`, and `Streak` in server-side Lua tables inside `DataService` (keeping `leaderstats` as a read-only replica for Roblox UI) so `SavePlayerData` never depends on `player:FindFirstChild("leaderstats")` surviving `PlayerRemoving`.
- **Acceptance criteria:** Deferred `finalizePlayerRemoval` after `PlayerRemoving` yields still reads valid `Cash`/`Raids`/`Streak` and completes `UpdateAsync` cleanly.

### DATA-02 (P1): `DataService.SavePlayerData` Has No Retry/Backoff on Transient DataStore Failures
- **Location:** `NightRaid/src/server/DataService.luau:573-608`
- **What is wrong:** `LoadPlayerData` retries up to 3 times (`DataService.luau:394`), but `SavePlayerData` performs only a single `UpdateAsync` attempt. A transient DataStore throttle or 5xx error during `PlayerRemoving` or `BindToClose` immediately fails the save.
- **Recommended correction:** Add bounded retry (e.g., 2–3 attempts with short exponential/jittered backoff) for non-ownership errors, while still respecting `BindToClose` deadlines.

### DATA-03 (P1): `BindToClose` Does Not Wait for Deferred `finalizePlayerRemoval` Tasks
- **Location:** `NightRaid/src/server/init.server.luau:690-711`
- **What is wrong:** `BindToClose` spawns `SavePlayerData` for `Players:GetPlayers()`, but if a player had just disconnected right before shutdown and their `finalizePlayerRemoval` is still running in a background `task.spawn`, `Players:GetPlayers()` no longer includes them, so `BindToClose` can exit before their final save finishes.
- **Recommended correction:** Track active removal/save coroutines in `DataService` and expose `DataService.WaitForAllPendingSaves(deadline)` for `BindToClose`.

### DATA-04 (P1): `UpdateAsync` Return-`nil` Behavior vs Error Handling on `acquireSessionLock` / `SavePlayerData`
- **Location:** `NightRaid/src/server/DataService.luau:104-116, 574-590`
- **What is wrong:** In `SavePlayerData` (`line 575`), if `oldValue` is `nil` (e.g., key was somehow wiped externally), returning `nil` aborts `UpdateAsync`, which is safe. However, in `DataService.luau:585-586`:
  ```lua
  if type(oldValue.Version) == "number" then
      dataToSave.Hideout.Version = math.max(dataToSave.Hideout.Version, oldValue.Version)
  end
  ```
  `oldValue.Version` is checked at top-level, whereas `DataService` writes `Hideout = { Version = 1, Level = ... }` (nested under `Hideout`), so `oldValue.Version` is never written! Minor schema inconsistency.

### DATA-05 (P1): Extraction Reward + Contract Reward Not Persisted Atomically & Duplicate Risk on Memory-Only Fallback
- **Location:** `NightRaid/src/server/RoundController.luau:398-483`
- **What is wrong:** `cash.Value += payout` and `CheckAndCompleteContract` mutate in-memory state first, then `SavePlayerData` runs. If `SavePlayerData` fails, `RoundController` spawns a 3-attempt retry loop (`RoundController.luau:467-481`), during which the player could also enter another round or buy items. If the server crashes before autosave/retry succeeds, the extraction reward is lost. (Conversely, if `SavePlayerData` succeeds on a retry after a purchase failed, state is consistent because `DataService` saves the full profile snapshot).
- **Architectural note:** Without a durable idempotency ledger in DataStore, exactly-once reward guarantees across server crashes cannot be claimed. This must be documented as a known architectural boundary.

### DATA-06 (P2): `AnalyticsService` Counter Flush Can Drop Increments if `BindToClose` Times Out
- **Location:** `NightRaid/src/server/AnalyticsService.luau:37-110`
- **What is wrong:** `AnalyticsStore:IncrementAsync` runs per-stat in parallel; if DataStore is throttled during shutdown (8s timeout), remaining increments stay in `pendingCounters` and are lost when the process exits. (Acceptable for non-critical analytics, but worth noting).
