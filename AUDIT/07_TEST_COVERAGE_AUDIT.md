# 07 — Test Coverage & CI Audit

Inspected `.github/workflows/night-raid-ci.yml`, `NightRaid/tests/RaidProgression.spec.luau`, `NightRaid/src/tests/TestRunner.server.luau`, `NightRaid/src/tests/RaidProgressionTests.server.luau`, and `NightRaid/test.project.json`.

---

## 1. Current CI Pipeline (`.github/workflows/night-raid-ci.yml`)
CI runs 4 checks on `ubuntu-latest`:
1. `selene src --allow-warnings` (static lint)
2. `rojo build default.project.json --output /tmp/NightRaid.rbxlx` (production build check)
3. `rojo build test.project.json --output /tmp/NightRaidTests.rbxlx` (test place build check)
4. `lune run tests/RaidProgression.spec.luau` (headless unit tests)

**Critical Truth:** CI **does NOT execute** any Roblox engine runtime code (`DataService`, `RoundController`, `GuardAI`, `CoopService`, `LootService`, `MapBuilder`, `HideoutBuilder`, or `init.client.luau`). Passing CI only proves static syntax/lint validity, Rojo project mapping, and pure shared-module math.

---

## 2. Test Suite Inventory & Defects

| Test File | Execution Environment | What It Covers | Issues |
|---|---|---|---|
| `NightRaid/tests/RaidProgression.spec.luau` | Headless Lune (in CI) | `RaidProgression`, `NightEvents`, `LootLogic`, `MapConfigs`, `CosmeticsConfig`, `ContractService` | Pure functions & data tables only. Zero coverage of server services, remotes, DataStore mocks, or state transitions. |
| `NightRaid/src/tests/RaidProgressionTests.server.luau` | Roblox Studio (`test.project.json`) | Subset of `RaidProgression` | Redundant with `RaidProgression.spec.luau`; not run in CI. |
| `NightRaid/src/tests/TestRunner.server.luau` | Roblox Studio (`test.project.json`) | `LootLogic`, `NightEvents`, `MapConfigs`, `CosmeticsConfig`, `ContractService` | **Confirmed Defect (TEST-01):** Lines 217–224 assert `NightEvents.Pick(0.999999).Id == "Calm"` and `NightEvents.Pick(1.5).Id == "Calm"`, which **FAILS** against current `NightEvents.luau` (where `PowerSurge` and `ThickFog` were added after `Calm`). |

---

## 3. Missing Test Coverage (High Priority)
1. **Server Remote Validation Tests (0% coverage):** No automated tests for `DropItem`, `FireTaser`, `ThrowSmoke`, `GrappleEffect`, `RadioPing`, `RevivePlayer`, `BuyUpgrade`, `BuyCosmetic`, `EquipCosmetic`, `SelectLoadout`, `BuyHideoutDeco`.
2. **Data Persistence & Economy Transaction Tests with Controlled Mocks (0% coverage):** No tests for `DataService` session lock acquisition/renewal/expiry/release, `SavePlayerData` failure & purchase rollback, or `RemovePlayer` deferred cleanup.
3. **Player Lifecycle & Round State Machine Tests (0% coverage):** No tests for solo/multiplayer extraction, double-extraction prevention, downed -> bleedout -> elimination, downed -> revive, late-joiner handling, or disconnect-with-loot.
4. **Pure Logic Gaps in `LootLogic` / `CoopService`:** `LootLogic.IsPlayerDetected`, `LootLogic.IsVisionBlockedBySmoke`, `LootLogic.IsNoiseAudible`, `LootLogic.CanTaserHit`, and `CoopService.CalculateCoopBonusPercent` are NOT tested in `RaidProgression.spec.luau` (only in the outdated Studio `TestRunner.server.luau`).
5. **Runtime Verification:** Zero automated or documented manual Studio verification results exist for actual Roblox runtime behavior.
