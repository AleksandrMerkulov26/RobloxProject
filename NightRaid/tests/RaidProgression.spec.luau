--!nolint BuiltinGlobalWrite
-- Deterministic tests for pure gameplay rules.
-- Run in CI with: lune run tests/RaidProgression.spec.luau

-- NightEvents defines a Color3 value for its rare loot at module load time.
-- This tiny stub keeps the pure event data testable outside Roblox.
if not Color3 then
    Color3 = {
        fromRGB = function(r, g, b)
            return { R = r, G = g, B = b }
        end,
    }
end

-- MapConfigs is data-only for these tests, but its module constructs Roblox
-- value types at load time. Provide minimal deterministic stand-ins.
if not Vector3 then
    local Vector3MT
    Vector3MT = {
        __sub = function(a, b)
            return Vector3.new(a.X - b.X, a.Y - b.Y, a.Z - b.Z)
        end,
        __add = function(a, b)
            return Vector3.new(a.X + b.X, a.Y + b.Y, a.Z + b.Z)
        end,
        __mul = function(a, s)
            if type(a) == "number" then
                return Vector3.new(s.X * a, s.Y * a, s.Z * a)
            end
            return Vector3.new(a.X * s, a.Y * s, a.Z * s)
        end,
        __index = function(self, k)
            if k == "Magnitude" then
                return math.sqrt(self.X * self.X + self.Y * self.Y + self.Z * self.Z)
            elseif k == "Unit" then
                local m = math.sqrt(self.X * self.X + self.Y * self.Y + self.Z * self.Z)
                if m == 0 then return Vector3.new(0, 0, 0) end
                return Vector3.new(self.X / m, self.Y / m, self.Z / m)
            elseif k == "Dot" then
                return function(v1, v2)
                    return v1.X * v2.X + v1.Y * v2.Y + v1.Z * v2.Z
                end
            end
            return nil
        end,
    }
    Vector3 = {
        new = function(x, y, z)
            return setmetatable({ X = x or 0, Y = y or 0, Z = z or 0 }, Vector3MT)
        end,
    }
    Vector3.zero = Vector3.new(0, 0, 0)
end

if not Enum then
    Enum = {
        Material = setmetatable({}, {
            __index = function(_, materialName)
                return materialName
            end,
        }),
    }
end

if not Random then
    Random = {
        new = function(_seed)
            return {
                NextInteger = function(_, minValue, _maxValue)
                    return minValue
                end,
            }
        end,
    }
end

if not game then
    game = {
        GetService = function(_, serviceName)
            if serviceName == "LocalizationService" then
                return { RobloxLocaleId = "en-us" }
            elseif serviceName == "RunService" then
                return { IsClient = function() return false end }
            elseif serviceName == "ReplicatedStorage" then
                return {
                    WaitForChild = function(_, childName)
                        if childName == "Shared" then
                            return {
                                WaitForChild = function(_, modName)
                                    if modName == "Locale" then
                                        return {
                                            Get = function(key) return key end,
                                            Format = function(key, ...) return key end,
                                        }
                                    end
                                    return {}
                                end
                            }
                        end
                        return {}
                    end
                }
            end
            return {}
        end
    }
end

-- Roblox accepts ModuleScript instances in require(), while Lune's require()
-- accepts module paths. Translate the mocked Locale ModuleScript to a tiny
-- deterministic implementation and delegate all string paths to native require.
local nativeRequire = require
require = function(module)
    if type(module) == "table" then
        return {
            Get = function(key) return key end,
            Format = function(key, ...) return key end,
        }
    end

    return nativeRequire(module)
end

local RaidProgression = require("../src/shared/RaidProgression")
local LootLogic = require("../src/shared/LootLogic")
local NightEvents = require("../src/shared/NightEvents")
local MapConfigs = require("../src/shared/MapConfigs")
local CosmeticsConfig = require("../src/shared/CosmeticsConfig")
local ContractService = require("../src/shared/ContractService")
local DataPersistenceLogic = require("../src/shared/DataPersistenceLogic")
local CoopLogic = require("../src/shared/CoopLogic")
local ReplayLogic = require("../src/shared/ReplayLogic")
local HideoutDecoConfig = require("../src/shared/HideoutDecoConfig")
local PromptValidation = require("../src/shared/PromptValidation")
local RaidCleanupPolicy = require("../src/shared/RaidCleanupPolicy")
local RealLocale = nativeRequire("../src/shared/Locale")

local total = 0
local failures = {}

local function expect(name, actual, expected)
    total += 1
    if actual ~= expected then
        table.insert(failures, string.format(
            "[FAIL] %s: expected %s, got %s",
            name,
            tostring(expected),
            tostring(actual)
        ))
        return
    end
    print(string.format("[PASS] %s", name))
end

local function expectNear(name, actual, expected, tolerance)
    total += 1
    if math.abs(actual - expected) > tolerance then
        table.insert(failures, string.format(
            "[FAIL] %s: expected approximately %s, got %s",
            name,
            tostring(expected),
            tostring(actual)
        ))
        return
    end
    print(string.format("[PASS] %s", name))
end

-- Raid progression and safe persisted-stat normalization.
local normalized = RaidProgression.NormalizeStats(12.9, 7)
expect("stats floor raid count", normalized.Raids, 12)
expect("stats clamp streak to five", normalized.Streak, 5)

normalized = RaidProgression.NormalizeStats(-10, -2)
expect("negative raid count clamps to zero", normalized.Raids, 0)
expect("negative streak clamps to zero", normalized.Streak, 0)

normalized = RaidProgression.NormalizeStats("bad", math.huge)
expect("invalid raid count uses safe default", normalized.Raids, 0)
expect("infinite streak uses safe default", normalized.Streak, 0)

-- Death-drop and respawn decisions used by the server.
expect("loot drops during loot phase", RaidProgression.ShouldDropLoot("LootPhase", false, 2), true)
expect("loot drops during extraction phase", RaidProgression.ShouldDropLoot("ExtractionPhase", false, 1), true)
expect("no loot drops in lobby", RaidProgression.ShouldDropLoot("LobbyPhase", false, 2), false)
expect("escaped player does not drop loot", RaidProgression.ShouldDropLoot("ExtractionPhase", true, 2), false)
expect("empty inventory does not create a drop", RaidProgression.ShouldDropLoot("LootPhase", false, 0), false)

expect("dead player respawns during loot phase", RaidProgression.ShouldRespawn(true, "LootPhase"), true)
expect("dead player respawns during extraction phase", RaidProgression.ShouldRespawn(true, "ExtractionPhase"), true)
expect("dead player respawns in lobby", RaidProgression.ShouldRespawn(true, "LobbyPhase"), true)
expect("living player is not respawned", RaidProgression.ShouldRespawn(false, "LootPhase"), false)
expect("death during loot phase eliminates player", RaidProgression.ShouldEliminate("LootPhase"), true)
expect("death during extraction eliminates player", RaidProgression.ShouldEliminate("ExtractionPhase"), true)
expect("death in lobby does not eliminate player", RaidProgression.ShouldEliminate("LobbyPhase"), false)

-- Late-joiner and lifecycle state rules used by InitPlayer / RoundController.
expect("late join during LootPhase marks player eliminated for current raid", RaidProgression.ShouldEliminateOnJoin("LootPhase"), true)
expect("late join during ExtractionPhase marks player eliminated for current raid", RaidProgression.ShouldEliminateOnJoin("ExtractionPhase"), true)
expect("join during LobbyPhase does not mark player eliminated", RaidProgression.ShouldEliminateOnJoin("LobbyPhase"), false)
expect("late joiner in LootPhase spawns in hideout", RaidProgression.ShouldSpawnInHideout("LootPhase", true), true)
expect("late joiner in ExtractionPhase spawns in hideout", RaidProgression.ShouldSpawnInHideout("ExtractionPhase", true), true)
expect("active player in LootPhase does not spawn in hideout", RaidProgression.ShouldSpawnInHideout("LootPhase", false), false)
expect("lobby player always spawns in hideout", RaidProgression.ShouldSpawnInHideout("LobbyPhase", false), true)

-- Participant eligibility & late-joiner during map build / DataStore load.
expect("loaded non-eliminated player is eligible for raid roster", RaidProgression.IsEligibleRaidParticipant(true, true, false), true)
expect("player still loading data at raid start is excluded from raid roster", RaidProgression.IsEligibleRaidParticipant(false, false, false), false)
expect("late joiner marked eliminated during map build is excluded from raid roster", RaidProgression.IsEligibleRaidParticipant(true, true, true), false)
expect("late joiner during map build stays in hideout", RaidProgression.ShouldSpawnInHideout("LootPhase", RaidProgression.ShouldEliminateOnJoin("LootPhase")), true)

-- Extraction participation invariants across Downed / Revived / Eliminated / Escaped.
expect("active player can extract during ExtractionPhase", RaidProgression.CanParticipateInExtraction("ExtractionPhase", false, false, false), true)
expect("downed player cannot extract", RaidProgression.CanParticipateInExtraction("ExtractionPhase", false, true, false), false)
expect("revived player can extract again", RaidProgression.CanParticipateInExtraction("ExtractionPhase", false, false, false), true)
expect("eliminated player cannot extract", RaidProgression.CanParticipateInExtraction("ExtractionPhase", true, false, false), false)
expect("already escaped player cannot extract twice", RaidProgression.CanParticipateInExtraction("ExtractionPhase", false, false, true), false)
expect("cannot extract during LootPhase", RaidProgression.CanParticipateInExtraction("LootPhase", false, false, false), false)

-- Raid outcomes and streak boundaries.
local raids, streak = RaidProgression.ApplyOutcome(10, 0, true)
expect("successful raid increments total", raids, 11)
expect("first success starts streak", streak, 1)

raids, streak = RaidProgression.ApplyOutcome(11, 4, true)
expect("successful raid increments total again", raids, 12)
expect("streak caps at five", streak, 5)

raids, streak = RaidProgression.ApplyOutcome(12, 4, false)
expect("failed raid does not increment total", raids, 12)
expect("failed raid resets streak", streak, 0)

raids, streak = RaidProgression.ApplyOutcome(12, 5, true)
expect("success after cap still increments total", raids, 13)
expect("success after cap keeps streak capped", streak, 5)

raids, streak = RaidProgression.ApplyOutcome(2000000000, 5, true)
expect("raid count does not overflow configured cap", raids, 2000000000)

-- Existing payout functions: first success has no prior-streak bonus.
expect("streak zero gives no bonus", LootLogic.GetStreakBonusPercent(0), 0)
expect("one prior success gives ten percent", LootLogic.GetStreakBonusPercent(1), 10)
expect("five prior successes cap at fifty percent", LootLogic.GetStreakBonusPercent(5), 50)
expect("streak above cap remains fifty percent", LootLogic.GetStreakBonusPercent(9), 50)
expect("payout applies prior streak bonus", LootLogic.ApplyStreakBonus(1000, 3), 1300)
expect("payout rounds down", LootLogic.ApplyStreakBonus(155, 1), 170)

-- Weighted night-event selection and event modifiers.
expect("edge roll 0.0 picks first event (Blackout)", NightEvents.Pick(0.0).Id, "Blackout")
expect("Blackout is selected at low roll", NightEvents.Pick(0.1).Id, "Blackout")
expect("Red Alert is selected at middle roll", NightEvents.Pick(0.3).Id, "RedAlert")
expect("Jackpot is selected at jackpot roll", NightEvents.Pick(0.4).Id, "Jackpot")
expect("Calm is selected at high roll", NightEvents.Pick(0.6).Id, "Calm")
expect("edge roll 0.999999 picks last event (ThickFog)", NightEvents.Pick(0.999999).Id, "ThickFog")
expect("negative roll is clamped to Blackout", NightEvents.Pick(-1.0).Id, "Blackout")
expect("roll exceeding 1.0 is clamped to ThickFog", NightEvents.Pick(2.5).Id, "ThickFog")
local jackpotEvent = NightEvents.Pick(0.4)
local jackpotItem = jackpotEvent.JackpotLoot
expect("Jackpot contains golden crown id", jackpotItem and jackpotItem.Id, "Crown")
expect("Blackout enables darkness", NightEvents.Pick(0.1).Darkness, true)
expect("Calm does not enable darkness", NightEvents.Pick(0.6).Darkness, false)

local awareness = {
    ViewDistance = 55,
    FovDotThreshold = 0.35,
    PatrolSpeed = 13.5,
    SearchSpeed = 16,
    InvestigateSpeed = 16,
}
local blackout = NightEvents.ApplyToAwareness(awareness, NightEvents.Pick(0.1))
expect("Blackout reduces guard view distance", blackout.ViewDistance, 38.5)
local redAlert = NightEvents.ApplyToAwareness(awareness, NightEvents.Pick(0.3))
expect("Red Alert increases guard view distance", redAlert.ViewDistance, 66)
expectNear("Red Alert increases patrol speed", redAlert.PatrolSpeed, 14.85, 0.000001)

local loot = { Name = "Test loot", Value = 100, Weight = 2, Fragile = false }
local scaledLoot = NightEvents.ScaleLootValue(loot, 1.5)
expect("event multiplier scales loot value", scaledLoot.Value, 150)
expect("event multiplier preserves loot weight", scaledLoot.Weight, 2)
expect("scaling does not mutate source loot", loot.Value, 100)

-- Inventory boundary checks used by the existing gameplay code.
expect("item fits exactly into inventory", LootLogic.CanAddItem(20, 5, 25), true)
expect("item exceeding inventory is rejected", LootLogic.CanAddItem(24, 2, 25), false)

-- Walk speed curve based on inventory weight ratio.
expect("empty inventory gives base walk speed", LootLogic.CalculateWalkSpeed(0, 20, 16, 8), 16)
expect("half-filled backpack gives half speed penalty", LootLogic.CalculateWalkSpeed(10, 20, 16, 8), 12)
expect("full backpack gives minimum walk speed", LootLogic.CalculateWalkSpeed(20, 20, 16, 8), 8)
expect("overfilled backpack does not drop below minimum speed", LootLogic.CalculateWalkSpeed(30, 20, 16, 8), 8)

-- Fall damage and fragile items breaking.
local testPack = {
    { Name = "Watch", Weight = 1.5, Value = 150, Fragile = false },
    { Name = "Vase", Weight = 4.0, Value = 550, Fragile = true },
    { Name = "Ingot", Weight = 8.0, Value = 450, Fragile = false },
}
local safeRem, safeBroken = LootLogic.ProcessFallDamage(testPack, 10, 14)
expect("safe fall does not break fragile loot", #safeBroken, 0)
expect("safe fall retains all items", #safeRem, 3)

local hardRem, hardBroken, newW, newV = LootLogic.ProcessFallDamage(testPack, 18, 14)
expect("fall above threshold breaks fragile item", #hardBroken, 1)
expect("non-fragile items are retained", #hardRem, 2)
expect("weight is recalculated after break", newW, 9.5)
expect("value is recalculated after break", newV, 600)

-- Upgrade costs and purchases.
expect("base upgrade cost at level 0", LootLogic.GetUpgradeCost("Pockets", 0), 500)
expect("upgrade cost at max level is nil", LootLogic.GetUpgradeCost("Pockets", 3), nil)

local canBuy, newCash, newLvl = LootLogic.CanPurchaseUpgrade(1000, "Pockets", 0)
expect("can purchase upgrade with sufficient funds", canBuy, true)
expect("cash deducted accurately", newCash, 500)
expect("level incremented by 1", newLvl, 1)

local failBuy, unchCash = LootLogic.CanPurchaseUpgrade(200, "Pockets", 0)
expect("cannot purchase upgrade with insufficient funds", failBuy, false)
expect("cash left untouched upon rejection", unchCash, 200)

expect("effective max weight includes upgrade bonus", LootLogic.GetEffectiveMaxWeight(25, 2), 35)
expect("effective flashlight range includes battery bonus", LootLogic.GetEffectiveFlashlightRange(75, 1), 90)

-- Phase 1: Data-driven maps checks
local maps = MapConfigs.GetMapList()
expect("three maps configured in data-driven system", #maps, 3)
expect("warehouse map exists", MapConfigs.Get("Warehouse").Id, "Warehouse")
expect("archive vault map exists", MapConfigs.Get("Archive").Id, "Archive")
expect("cargo docks map exists", MapConfigs.Get("Docks").Id, "Docks")
expect("archive map has keycard spawns", #MapConfigs.Get("Archive").KeycardSpawns > 0, true)
expect("cargo docks has vertical crane beams", #MapConfigs.Get("Docks").Beams > 0, true)

-- Cosmetics catalog checks
expect("cosmetics catalog contains items", #CosmeticsConfig.Items >= 4, true)
expect("balaclava mask exists", CosmeticsConfig.GetItem("Balaclava") ~= nil, true)
expect("oni cyber mask exists", CosmeticsConfig.GetItem("OniCyber") ~= nil, true)
expect("neon grapple skin exists", CosmeticsConfig.GetItem("NeonGrapple") ~= nil, true)
expect("cosmetic items include NameKey and DescKey", CosmeticsConfig.Items[1].NameKey ~= nil and CosmeticsConfig.Items[1].DescKey ~= nil, true)

-- Daily contracts checks
local dayNum = ContractService.GetDayNumber()
expect("day number is valid positive integer", dayNum > 0, true)
local contracts = ContractService.GetDailyContracts()
expect("daily contracts returns 3 entries", #contracts, 3)
expect("first contract has reward", contracts[1].RewardCash > 0, true)
expect("first contract has target", contracts[1].TargetAmount > 0, true)

-- Stealth detection, smoke blocking, noise, and taser range checks.
local guardPos = Vector3.new(0, 3, 0)
local guardForward = Vector3.new(0, 0, -1)
expect("guard detects player directly ahead", LootLogic.IsPlayerDetected(guardPos, guardForward, Vector3.new(0, 3, -25), 55, 0.35, 12), true)
expect("guard ignores player outside FOV cone", LootLogic.IsPlayerDetected(guardPos, guardForward, Vector3.new(25, 3, 0), 55, 0.35, 12), false)
expect("guard ignores player beyond view distance", LootLogic.IsPlayerDetected(guardPos, guardForward, Vector3.new(0, 3, -70), 55, 0.35, 12), false)
expect("guard rear sense detects close player behind", LootLogic.IsPlayerDetected(guardPos, guardForward, Vector3.new(0, 3, 8), 55, 0.35, 12), true)
expect("smoke cloud between guard and player blocks vision", LootLogic.IsVisionBlockedBySmoke({ Vector3.new(0, 3, -12) }, guardPos, Vector3.new(0, 3, -25), 14), true)
expect("distant smoke cloud does not block vision", LootLogic.IsVisionBlockedBySmoke({ Vector3.new(0, 3, -20) }, guardPos, Vector3.new(50, 3, 50), 14), false)
expect("noise within radius is audible", LootLogic.IsNoiseAudible(guardPos, Vector3.new(20, 3, 0), 40), true)
expect("noise outside radius is not audible", LootLogic.IsNoiseAudible(guardPos, Vector3.new(50, 3, 0), 40), false)
expect("taser hits within range", LootLogic.CanTaserHit(Vector3.zero, Vector3.new(0, 0, 25), 45), true)
expect("taser misses out of range", LootLogic.CanTaserHit(Vector3.zero, Vector3.new(0, 0, 60), 45), false)
expect("NaN raid stats normalize safely to zero", RaidProgression.NormalizeStats(0/0, 0/0).Raids, 0)

-- DataPersistenceLogic: session lock validation, deferred stats fallback, and save retries.
local validRecord = { _SessionLock = { Token = "tok-1", ExpiresAt = 200 } }
expect("valid session lock passes", DataPersistenceLogic.ValidateSessionLock(validRecord, "tok-1", 100), true)
expect("wrong session token fails", DataPersistenceLogic.ValidateSessionLock(validRecord, "tok-2", 100), false)
expect("expired session lock fails", DataPersistenceLogic.ValidateSessionLock(validRecord, "tok-1", 200), false)
expect("nil record fails session lock validation", DataPersistenceLogic.ValidateSessionLock(nil, "tok-1", 100), false)

local deferredStats = DataPersistenceLogic.ResolveStatsSnapshot(nil, { Cash = 950, Raids = 4, Streak = 2 })
expect("deferred save uses mirrored cash when leaderstats is destroyed", deferredStats and deferredStats.Cash, 950)
expect("deferred save uses mirrored raids when leaderstats is destroyed", deferredStats and deferredStats.Raids, 4)
expect("deferred save uses mirrored streak when leaderstats is destroyed", deferredStats and deferredStats.Streak, 2)
expect("missing both leaderstats and mirror returns nil", DataPersistenceLogic.ResolveStatsSnapshot(nil, nil), nil)

local transientCalls = 0
local waitCalls = {}
local retryOk, retryRes = DataPersistenceLogic.ExecuteSaveWithRetry(3, function(attempt)
    transientCalls += 1
    if attempt < 3 then
        return false, "DataStore timeout", true
    end
    return true, validRecord, false
end, function(sec)
    table.insert(waitCalls, sec)
end)
expect("transient DataStore error succeeds on 3rd attempt", retryOk, true)
expect("transient DataStore error made 3 attempts", transientCalls, 3)
expect("transient DataStore error waited twice with backoff", #waitCalls, 2)
expect("first backoff wait is 0.5s", waitCalls[1], 0.5)
expect("second backoff wait is 1.0s", waitCalls[2], 1.0)
expect("successful retry returns saved record", retryRes, validRecord)

local lostLockCalls = 0
local lostOk = DataPersistenceLogic.ExecuteSaveWithRetry(3, function()
    lostLockCalls += 1
    return false, nil, false
end, function()
    error("should not wait when session lock is lost")
end)
expect("lost session lock fails immediately", lostOk, false)
expect("lost session lock does not retry", lostLockCalls, 1)

local permCalls = 0
local permOk = DataPersistenceLogic.ExecuteSaveWithRetry(3, function()
    permCalls += 1
    return false, "502", true
end, function() end)
expect("exhausted retries return failure", permOk, false)
expect("exhausted retries ran max attempts", permCalls, 3)

-- CoopLogic: fixed 3s revive hold validation, concurrent holders, cancellation, and Support medic bonus.
local holdMap = {}
CoopLogic.BeginHold(holdMap, "RescuerA", 10.0)
CoopLogic.BeginHold(holdMap, "RescuerB", 10.5)
expect("early trigger at 1.5s is rejected", CoopLogic.CanCompleteHold(holdMap, "RescuerA", 11.5), false)
expect("rescuer B cannot complete early while rescuer A holds", CoopLogic.CanCompleteHold(holdMap, "RescuerB", 12.0), false)
expect("rescuer A completes after fixed 3.0s hold", CoopLogic.CanCompleteHold(holdMap, "RescuerA", 13.0), true)
CoopLogic.EndHold(holdMap, "RescuerA")
expect("cancelled or consumed hold cannot re-trigger", CoopLogic.CanCompleteHold(holdMap, "RescuerA", 15.0), false)
expect("rescuer B still completes independently at 3.0s", CoopLogic.CanCompleteHold(holdMap, "RescuerB", 13.5), true)
local released = {RescuerB = 13.49}
expect("release before trigger", CoopLogic.ConsumeReviveHold(holdMap, released, "RescuerB", 13.5), true)
expect("release consumed once", CoopLogic.ConsumeReviveHold(holdMap, released, "RescuerB", 13.51), false)
expect("short release never matures", CoopLogic.ConsumeReviveHold({A=0}, {A=2.8}, "A", 2.9), false)
expect("expired release", CoopLogic.ConsumeReviveHold({A=0}, {A=3}, "A", 3.2), false)
expect("trigger before release", CoopLogic.ConsumeReviveHold({A=0}, {}, "A", 3), true)
expect("support role restores 75 HP on revive", CoopLogic.GetReviveHealth("Support"), 75)
expect("default role restores 45 HP on revive", CoopLogic.GetReviveHealth("Default"), 45)

-- Per-player Locale dictionary, formatting, nested payload resolution, and fallback.
local allTranslations = RealLocale.GetTranslations()
local allKeysHaveBoth = true
for key, entry in pairs(allTranslations) do
    if type(entry.en) ~= "string" or entry.en == "" or type(entry.ru) ~= "string" or entry.ru == "" then
        allKeysHaveBoth = false
        print("[LOCALE MISSING]", key)
        break
    end
end
expect("every Locale key has non-empty EN and RU translations", allKeysHaveBoth, true)

local requiredNoticeKeys = {
    "DownedNotice", "RevivedNotice", "RevivedTeammateNotice", "SaveCosmeticFailed",
    "SavePurchaseFailed", "PurchasedUpgradeNotice", "RoundResetNotice", "BackpackFull",
    "LootPickedUpNotice", "ItemBrokenFall", "RaidEliminatedLootLost", "RaidEliminated",
    "ItemDropped", "TaserStunSuccess", "OutOfSmokeCharges", "VaultUnlockedWithKeycard",
    "AlarmSafe", "VaultReinforcementsNotice", "MapAnnounce", "AlarmLaser",
    "NewTrophyUnlocked", "ContractCompletedNotice", "ExtractionSaveDelayed",
    "StreakBonusNotification", "TeamBonusNotice",
    "StatusWaiting", "StatusInRaid", "StatusEscaped", "StatusEliminated",
}
local allNoticeKeysExist = true
for _, noticeKey in ipairs(requiredNoticeKeys) do
    if not allTranslations[noticeKey] then
        allNoticeKeysExist = false
        print("[NOTICE KEY MISSING]", noticeKey)
        break
    end
end
expect("all server notification keys exist in Locale", allNoticeKeysExist, true)

local mapPayload = { Key = "MapAnnounce", Args = { { Key = "Map_Warehouse_Name" } } }
expect("per-player EN resolves nested map notice", RealLocale.Resolve(mapPayload, "en"), "RAID LOCATION: Industrial Warehouse")
expect("per-player RU resolves nested map notice", RealLocale.Resolve(mapPayload, "ru"), "ЛОКАЦИЯ РЕЙДА: Промышленный склад")

local lootPayload = { Key = "LootPickedUpNotice", Args = { { Key = "Loot_Watch" }, 150 } }
expect("per-player EN resolves loot pickup notice", RealLocale.Resolve(lootPayload, "en"), "+Gold Watch ($150)")
expect("per-player RU resolves loot pickup notice", RealLocale.Resolve(lootPayload, "ru"), "+Золотые часы ($150)")

local revivePayload = { Key = "RevivedTeammateNotice", Args = { "Alex" } }
expect("per-player EN resolves player-name arg", RealLocale.Resolve(revivePayload, "en"), "You revived Alex!")
expect("per-player RU resolves player-name arg", RealLocale.Resolve(revivePayload, "ru"), "Вы помогли подняться: Alex!")

expect("missing key does not crash Locale.Get", RealLocale.Get("UnknownKey_Test", "ru"), "UnknownKey_Test")
expect("missing key does not crash Locale.Resolve", RealLocale.Resolve({ Key = "UnknownKey_Test", Args = { 1 } }, "en"), "UnknownKey_Test")
expect("nil payload resolves safely to empty string", RealLocale.Resolve(nil, "en"), "")

-- Live language switching & OnLanguageChanged listener behavior.
local observedLangs = {}
local unsub = RealLocale.OnLanguageChanged(function(newLang)
    table.insert(observedLangs, newLang)
end)
RealLocale.SetLanguage("en")
expect("setting identical language does not fire listener", #observedLangs, 0)
RealLocale.SetLanguage("ru")
expect("switching EN -> RU fires listener", #observedLangs, 1)
expect("listener receives ru", observedLangs[1], "ru")
expect("HelpTitle updates immediately to RU", RealLocale.Get("HelpTitle"), "NIGHTRAID — ИНСТРУКТАЖ")
RealLocale.SetLanguage("en")
expect("switching RU -> EN fires listener", #observedLangs, 2)
expect("listener receives en", observedLangs[2], "en")
expect("HelpTitle updates immediately to EN", RealLocale.Get("HelpTitle"), "NIGHTRAID — FIELD GUIDE")
unsub()
RealLocale.SetLanguage("ru")
expect("unsubscribed listener does not fire", #observedLangs, 2)
RealLocale.SetLanguage("en")

-- Map geometry & bounds checks (RoofY headroom & FloorSize bounds).
for _, mapCfg in ipairs(MapConfigs.GetMapList()) do
    local halfX = mapCfg.FloorSize.X / 2
    local halfZ = mapCfg.FloorSize.Z / 2
    local roofBottom = (mapCfg.RoofY or 34) - 1
    expect(mapCfg.Id .. " defines RoofY", type(mapCfg.RoofY) == "number", true)
    expect(mapCfg.Id .. " extraction within bounds", math.abs(mapCfg.ExtractionPos.X) <= halfX and math.abs(mapCfg.ExtractionPos.Z) <= halfZ, true)

    local allSpawnsValid = true
    local spawnLists = {
        mapCfg.KeycardSpawns,
        mapCfg.WeaponSpawns,
        mapCfg.AdditionalLootSpawns,
        mapCfg.Vault.LootPositions,
        mapCfg.GuardSpawns,
        mapCfg.GuardWaypoints,
    }
    for _, list in ipairs(spawnLists) do
        for _, pos in ipairs(list) do
            if pos.Y >= roofBottom or math.abs(pos.X) > halfX or math.abs(pos.Z) > halfZ then
                allSpawnsValid = false
                break
            end
        end
    end
    expect(mapCfg.Id .. " all spawns/waypoints below roof and inside floor bounds", allSpawnsValid, true)
end

-- Replay minimap bounds & coordinate projection tests across Warehouse (160), Archive (150), Docks (170).
local replayMaps = {
    { Id = "Warehouse", Size = 160 },
    { Id = "Archive", Size = 150 },
    { Id = "Docks", Size = 170 },
}
for _, m in ipairs(replayMaps) do
    local half = m.Size / 2
    local minX, minZ = ReplayLogic.WorldToCanvas(-half, -half, m.Size, m.Size, 300, 300)
    expect(m.Id .. " min X maps to 0", minX, 0)
    expect(m.Id .. " min Z maps to 0", minZ, 0)

    local maxX, maxZ = ReplayLogic.WorldToCanvas(half, half, m.Size, m.Size, 300, 300)
    expect(m.Id .. " max X maps to 300", maxX, 300)
    expect(m.Id .. " max Z maps to 300", maxZ, 300)

    local midX, midZ = ReplayLogic.WorldToCanvas(0, 0, m.Size, m.Size, 300, 300)
    expect(m.Id .. " center X maps to 150", midX, 150)
    expect(m.Id .. " center Z maps to 150", midZ, 150)
end

-- Independent player and guard coordinate projections across Warehouse (160), Archive (150), Docks (170).
local whPlayerX, whPlayerZ = ReplayLogic.WorldToCanvas(-40, 20, 160, 160, 300, 300)
local whGuardX, whGuardZ = ReplayLogic.WorldToCanvas(40, -60, 160, 160, 300, 300)
expect("Warehouse player (-40, 20) X projects to 75", whPlayerX, 75)
expect("Warehouse player (-40, 20) Z projects to 187.5", whPlayerZ, 187.5)
expect("Warehouse guard (40, -60) X projects to 225", whGuardX, 225)
expect("Warehouse guard (40, -60) Z projects to 37.5", whGuardZ, 37.5)

local arPlayerX, arPlayerZ = ReplayLogic.WorldToCanvas(-30, 45, 150, 150, 300, 300)
local arGuardX, arGuardZ = ReplayLogic.WorldToCanvas(15, -60, 150, 150, 300, 300)
expect("Archive player (-30, 45) X projects to 90", arPlayerX, 90)
expect("Archive player (-30, 45) Z projects to 240", arPlayerZ, 240)
expect("Archive guard (15, -60) X projects to 180", arGuardX, 180)
expect("Archive guard (15, -60) Z projects to 30", arGuardZ, 30)

local dkPlayerX, dkPlayerZ = ReplayLogic.WorldToCanvas(-42.5, 42.5, 170, 170, 300, 300)
local dkGuardX, dkGuardZ = ReplayLogic.WorldToCanvas(42.5, -42.5, 170, 170, 300, 300)
expect("Docks player (-42.5, 42.5) X projects to 75", dkPlayerX, 75)
expect("Docks player (-42.5, 42.5) Z projects to 225", dkPlayerZ, 225)
expect("Docks guard (42.5, -42.5) X projects to 225", dkGuardX, 225)
expect("Docks guard (42.5, -42.5) Z projects to 75", dkGuardZ, 75)

-- HideoutDecoConfig catalog, purchase validation, duplicate prevention, and rollback checks.
expect("hideout decor catalog has 4 items", #HideoutDecoConfig.Items, 4)
expect("NeonSign deco exists with cost 1000", HideoutDecoConfig.GetItem("NeonSign") and HideoutDecoConfig.GetItem("NeonSign").Cost, 1000)
expect("GoldTrophyStand deco exists", HideoutDecoConfig.GetItem("GoldTrophyStand") ~= nil, true)
expect("unknown deco returns nil", HideoutDecoConfig.GetItem("UnknownDeco"), nil)

local decoNamesLocalized = true
for _, deco in ipairs(HideoutDecoConfig.Items) do
    if not allTranslations[deco.NameKey] or not allTranslations[deco.DescKey] or deco.Cost <= 0 then
        decoNamesLocalized = false
        break
    end
end
expect("all hideout decos have positive cost and EN/RU localization", decoNamesLocalized, true)

local ownedDecos = {}
local canBuyDeco, remDecoCash = HideoutDecoConfig.CanPurchase(1500, ownedDecos, "NeonSign")
expect("can buy unowned NeonSign with sufficient cash", canBuyDeco, true)
expect("NeonSign purchase deducts exact cost 1000", remDecoCash, 500)

ownedDecos["NeonSign"] = true
local dupBuyDeco, dupDecoCash = HideoutDecoConfig.CanPurchase(5000, ownedDecos, "NeonSign")
expect("cannot re-purchase already owned deco", dupBuyDeco, false)
expect("re-purchase leaves cash untouched", dupDecoCash, 5000)

local poorBuyDeco, poorDecoCash = HideoutDecoConfig.CanPurchase(500, ownedDecos, "ArmoredDoor")
expect("cannot buy ArmoredDoor with insufficient funds", poorBuyDeco, false)
expect("insufficient funds leaves cash untouched", poorDecoCash, 500)

-- Simulated save failure rollback preserves previous cash and owned decos.
local simCash = 3000
local simOwned = { NeonSign = true }
local prevCashSnap = simCash
local prevOwnedSnap = { NeonSign = simOwned.NeonSign }
local okBuy, nextCash = HideoutDecoConfig.CanPurchase(simCash, simOwned, "ArmoredDoor")
expect("valid ArmoredDoor purchase pre-check passes", okBuy, true)
simCash = nextCash
simOwned["ArmoredDoor"] = true
local saveOk = DataPersistenceLogic.ExecuteSaveWithRetry(1, function()
    return false, "502", false
end, nil)
if not saveOk then
    simCash = prevCashSnap
    simOwned = prevOwnedSnap
end
expect("failed save rolls back cash to 3000", simCash, 3000)
expect("failed save rolls back ArmoredDoor ownership", simOwned["ArmoredDoor"], nil)
expect("failed save preserves prior NeonSign ownership", simOwned["NeonSign"], true)

-- Studio without DataStore vs Production DataStore error & Deco sync lifecycle.
local studioNoObj = DataPersistenceLogic.ResolveLoadDecision(true, false, false, false)
expect("Studio without DataStore object loads temporary profile", studioNoObj.Loaded, true)
expect("Studio without DataStore object enables session-only mode", studioNoObj.SessionOnly, true)
expect("Studio without DataStore object marks persistence unavailable", studioNoObj.PersistenceAvailable, false)

local studioApiDisabled = DataPersistenceLogic.ResolveLoadDecision(true, true, false, false)
expect("Studio with API disabled loads temporary profile", studioApiDisabled.Loaded, true)
expect("Studio with API disabled enables session-only mode", studioApiDisabled.SessionOnly, true)
expect("Studio with API disabled marks persistence unavailable", studioApiDisabled.PersistenceAvailable, false)

local studioLockHeld = DataPersistenceLogic.ResolveLoadDecision(true, true, true, false)
expect("Studio with active remote lock refuses load", studioLockHeld.Loaded, false)
expect("Studio with active remote lock does not fall back to temporary mode", studioLockHeld.SessionOnly, false)

local studioReadFailure = DataPersistenceLogic.ResolveReadFailureDecision(true)
expect("Studio GetAsync failure after lock release enables session-only mode", studioReadFailure.SessionOnly, true)
expect("Studio GetAsync failure keeps temporary profile loaded", studioReadFailure.Loaded, true)
expect("Studio GetAsync failure disables persistence for that player", studioReadFailure.PersistenceAvailable, false)

local productionReadFailure = DataPersistenceLogic.ResolveReadFailureDecision(false)
expect("Production GetAsync failure refuses temporary profile", productionReadFailure.Loaded, false)
expect("Production GetAsync failure never enables session-only mode", productionReadFailure.SessionOnly, false)

local prodError = DataPersistenceLogic.ResolveLoadDecision(false, true, false, false)
expect("Production DataStore error refuses load", prodError.Loaded, false)
expect("Production DataStore error never enables temporary mode", prodError.SessionOnly, false)

local prodNoObj = DataPersistenceLogic.ResolveLoadDecision(false, false, false, false)
expect("Production missing DataStore object refuses load", prodNoObj.Loaded, false)
expect("Production missing DataStore object never enables temporary mode", prodNoObj.SessionOnly, false)

-- Session-only deco purchase & initial client sync after UI creation.
local sessionCash = 2000
local sessionDecos = {}
if studioApiDisabled.Loaded and not studioApiDisabled.PersistenceAvailable then
    local canBuySession, newSessionCash = HideoutDecoConfig.CanPurchase(sessionCash, sessionDecos, "TacticalMap")
    expect("session-only Studio player can buy TacticalMap", canBuySession, true)
    sessionCash = newSessionCash
    sessionDecos["TacticalMap"] = true
end
expect("session-only purchase updates cash in memory", sessionCash, 500)
expect("session-only purchase retains TacticalMap in session", sessionDecos["TacticalMap"], true)

-- Simulated client missing initial push, then requesting sync via HideoutDecoUpdated:FireServer().
local otherPlayerDecos = { GoldTrophyStand = true }
local clientReceivedDecos = nil
local function simulateClientSyncRequest(requestingPlayerId)
    if requestingPlayerId == 1 then
        clientReceivedDecos = table.clone(sessionDecos)
    elseif requestingPlayerId == 2 then
        clientReceivedDecos = table.clone(otherPlayerDecos)
    end
end
simulateClientSyncRequest(1)
expect("client sync receives own TacticalMap deco", clientReceivedDecos and clientReceivedDecos["TacticalMap"], true)
expect("client sync does not receive other player's GoldTrophyStand", clientReceivedDecos and clientReceivedDecos["GoldTrophyStand"], nil)
local canRepurchaseAfterSync = HideoutDecoConfig.CanPurchase(5000, clientReceivedDecos or {}, "TacticalMap")
expect("synced owned deco cannot be purchased again", canRepurchaseAfterSync, false)

-- Two-player per-player persistence isolation in Studio:
-- Scenario 1: Player A loads persistent profile, then Player B hits DataStore error.
local storeReady = true
local decA = DataPersistenceLogic.ResolveLoadDecision(true, storeReady, true, true)
local playerAState = {
    Loaded = decA.Loaded,
    SessionOnly = decA.SessionOnly,
    Token = decA.SessionOnly and nil or "tok-A",
}
local decB = DataPersistenceLogic.ResolveLoadDecision(true, storeReady, false, false)
local playerBState = {
    Loaded = decB.Loaded,
    SessionOnly = decB.SessionOnly,
    Token = decB.SessionOnly and nil or "tok-B",
}

expect("Player A remains persistent after Player B DataStore failure", DataPersistenceLogic.IsPlayerPersistenceAvailable(storeReady, playerAState.SessionOnly, playerAState.Token ~= nil), true)
expect("Player A can still attempt persistent save", DataPersistenceLogic.CanAttemptPersistentSave(storeReady, playerAState.Loaded, playerAState.SessionOnly, playerAState.Token), true)
expect("Player B is isolated in session-only mode", DataPersistenceLogic.IsPlayerPersistenceAvailable(storeReady, playerBState.SessionOnly, playerBState.Token ~= nil), false)
expect("Player B does not attempt DataStore save", DataPersistenceLogic.CanAttemptPersistentSave(storeReady, playerBState.Loaded, playerBState.SessionOnly, playerBState.Token), false)

-- Player A saves via ExecuteSaveWithRetry and releases lock while Player B stays session-only.
local playerASaveAttempts = 0
local playerAReleasedLock = false
if DataPersistenceLogic.CanAttemptPersistentSave(storeReady, playerAState.Loaded, playerAState.SessionOnly, playerAState.Token) then
    local savedA = DataPersistenceLogic.ExecuteSaveWithRetry(3, function()
        playerASaveAttempts += 1
        return true, { _SessionLock = { Token = playerAState.Token, ExpiresAt = 999 } }, false
    end, nil)
    if savedA then
        playerAReleasedLock = true
        playerAState.Token = nil
    end
end
expect("Player A saved persistently after Player B error", playerASaveAttempts, 1)
expect("Player A released session lock on leave", playerAReleasedLock, true)

-- Scenario 2 (reverse): Player B fails first, then Player C joins and succeeds.
local decC = DataPersistenceLogic.ResolveLoadDecision(true, storeReady, true, true)
local playerCState = {
    Loaded = decC.Loaded,
    SessionOnly = decC.SessionOnly,
    Token = decC.SessionOnly and nil or "tok-C",
}
expect("Player B failure does not disable persistence for Player C", DataPersistenceLogic.IsPlayerPersistenceAvailable(storeReady, playerCState.SessionOnly, playerCState.Token ~= nil), true)
expect("Player C can save persistently", DataPersistenceLogic.CanAttemptPersistentSave(storeReady, playerCState.Loaded, playerCState.SessionOnly, playerCState.Token), true)

local oobNegX, oobNegZ = ReplayLogic.WorldToCanvas(-500, -500, 160, 160, 300, 300)
expect("out-of-bounds negative X clamps to 0", oobNegX, 0)
expect("out-of-bounds negative Z clamps to 0", oobNegZ, 0)

local oobPosX, oobPosZ = ReplayLogic.WorldToCanvas(500, 500, 160, 160, 300, 300)
expect("out-of-bounds positive X clamps to 300", oobPosX, 300)
expect("out-of-bounds positive Z clamps to 300", oobPosZ, 300)

-- Cooperative bonus and extraction reward breakdown tests (RT-02).
expect("1 eligible player gets 0% coop bonus", CoopLogic.CalculateCoopBonusPercent(1), 0)
expect("2 eligible players get 15% coop bonus", CoopLogic.CalculateCoopBonusPercent(2), 15)
expect("3 eligible players get 30% coop bonus", CoopLogic.CalculateCoopBonusPercent(3), 30)
expect("4 eligible players get 45% coop bonus", CoopLogic.CalculateCoopBonusPercent(4), 45)
expect("5+ eligible players cap at 45% coop bonus", CoopLogic.CalculateCoopBonusPercent(5), 45)

local soloReward = CoopLogic.CalculateExtractionReward(400, LootLogic.GetStreakBonusPercent(0), 1)
expect("solo base loot preserved", soloReward.BaseLootValue, 400)
expect("solo coop bonus is 0%", soloReward.CoopBonusPercent, 0)
expect("solo final payout equals base loot", soloReward.FinalPayout, 400)

local combinedReward = CoopLogic.CalculateExtractionReward(500, LootLogic.GetStreakBonusPercent(2), 2)
expect("combined streak bonus is 20%", combinedReward.StreakBonusPercent, 20)
expect("combined streak payout is 600", combinedReward.StreakPayout, 600)
expect("combined coop bonus is 15%", combinedReward.CoopBonusPercent, 15)
expect("combined final payout applies 15% on streak payout", combinedReward.FinalPayout, 690)

local floorSolo = CoopLogic.CalculateExtractionReward(155, LootLogic.GetStreakBonusPercent(1), 2)
expect("streak payout floors 155 * 1.10 to 170", floorSolo.StreakPayout, 170)
expect("coop payout floors 170 * 1.15 to 195", floorSolo.FinalPayout, 195)

local zeroReward = CoopLogic.CalculateExtractionReward(0, LootLogic.GetStreakBonusPercent(3), 2)
expect("zero loot yields 0 payout even with bonuses", zeroReward.FinalPayout, 0)

-- Two players with different individual loot values receive independent payouts (no shared-pool division).
local p1Reward = CoopLogic.CalculateExtractionReward(424, LootLogic.GetStreakBonusPercent(0), 2)
local p2Reward = CoopLogic.CalculateExtractionReward(271, LootLogic.GetStreakBonusPercent(0), 2)
expect("player 1 payout floors 424 * 1.15 to 487", p1Reward.FinalPayout, 487)
expect("player 2 payout floors 271 * 1.15 to 311", p2Reward.FinalPayout, 311)
expect("player 1 base loot remains independent of player 2", p1Reward.BaseLootValue, 424)
expect("player 2 base loot remains independent of player 1", p2Reward.BaseLootValue, 271)

-- Roster-based surviving participant counting (excludes lobby bystanders, disconnected, and eliminated).
local roster2PlusBystander = { P1 = true, P2 = true }
local connectedAll = { P1 = true, P2 = true, Bystander = true }
local eliminatedNone = {}
local survivingWithBystander = CoopLogic.CountSurvivingParticipants(
    roster2PlusBystander,
    function(p) return connectedAll[p] == true end,
    function(p) return eliminatedNone[p] == true end
)
expect("two raid participants plus lobby bystander count as 2 surviving", survivingWithBystander, 2)
expect("two raid participants plus bystander yield 15% not 30%", CoopLogic.CalculateCoopBonusPercent(survivingWithBystander), 15)

-- Sequential extraction state simulation: P1 extracts first (Escaped = true, still connected,
-- not eliminated) while a lobby bystander is connected; P2 extracts later and still gets 15%.
local simRoster = { P1 = true, P2 = true }
local simStates = {
    P1 = { Connected = true, Eliminated = false, Downed = false, Escaped = false, Loot = 400, Streak = 0 },
    P2 = { Connected = true, Eliminated = false, Downed = false, Escaped = false, Loot = 300, Streak = 1 },
    Bystander = { Connected = true, Eliminated = false, Downed = false, Escaped = false, Loot = 999, Streak = 0 },
}
local function simIsConnected(id)
    return simStates[id] ~= nil and simStates[id].Connected == true
end
local function simIsEliminated(id)
    return simStates[id] == nil or simStates[id].Eliminated == true
end
local function simExtract(id)
    local st = simStates[id]
    if not st or not RaidProgression.CanParticipateInExtraction("ExtractionPhase", st.Eliminated, st.Downed, st.Escaped) then
        return nil
    end
    st.Escaped = true
    local surviving = CoopLogic.CountSurvivingParticipants(simRoster, simIsConnected, simIsEliminated)
    return CoopLogic.CalculateExtractionReward(st.Loot, LootLogic.GetStreakBonusPercent(st.Streak), surviving)
end

local simP1Reward = simExtract("P1")
expect("P1 extracts first with 15% coop bonus", simP1Reward and simP1Reward.CoopBonusPercent, 15)
expect("P1 payout is 460", simP1Reward and simP1Reward.FinalPayout, 460)
expect("P1 cannot extract twice", simExtract("P1"), nil)
expect("P1 remains connected and non-eliminated after escaping", simStates.P1.Connected and not simStates.P1.Eliminated, true)

local simP2Reward = simExtract("P2")
expect("P2 extracts later and still counts escaped P1 (15%, not 30% with bystander)", simP2Reward and simP2Reward.CoopBonusPercent, 15)
expect("P2 payout applies 15% on 330 streak payout -> 379", simP2Reward and simP2Reward.FinalPayout, 379)

-- If P1 disconnects or is eliminated before P2 extracts, P1 is no longer counted.
simStates.P1.Connected = false
expect("disconnected P1 is excluded from surviving count", CoopLogic.CountSurvivingParticipants(simRoster, simIsConnected, simIsEliminated), 1)
simStates.P1.Connected = true
simStates.P1.Eliminated = true
expect("eliminated P1 is excluded from surviving count", CoopLogic.CountSurvivingParticipants(simRoster, simIsConnected, simIsEliminated), 1)

-- Eliminated or disconnected participant is excluded; dead player cannot extract.
local eliminatedP2 = { P2 = true }
local survivingAfterDeath = CoopLogic.CountSurvivingParticipants(
    roster2PlusBystander,
    function(p) return connectedAll[p] == true end,
    function(p) return eliminatedP2[p] == true end
)
expect("eliminated participant is excluded from surviving count", survivingAfterDeath, 1)
expect("solo surviving extractor gets 0% coop bonus", CoopLogic.CalculateCoopBonusPercent(survivingAfterDeath), 0)
expect("eliminated second player cannot extract for reward", RaidProgression.CanParticipateInExtraction("ExtractionPhase", true, false, false), false)

local disconnectedP2 = { P1 = true, Bystander = true }
local survivingAfterDisconnect = CoopLogic.CountSurvivingParticipants(
    roster2PlusBystander,
    function(p) return disconnectedP2[p] == true end,
    function(p) return eliminatedNone[p] == true end
)
expect("disconnected participant is excluded even if still in roster table", survivingAfterDisconnect, 1)

-- Rounding parity between CalculateExtractionReward.StreakPayout and LootLogic.ApplyStreakBonus.
local parityValues = { 0, 155, 271, 424, 999 }
local parityMatches = true
for _, baseVal in ipairs(parityValues) do
    for streakVal = 0, 5 do
        local expectedStreak = LootLogic.ApplyStreakBonus(baseVal, streakVal)
        local calc = CoopLogic.CalculateExtractionReward(baseVal, LootLogic.GetStreakBonusPercent(streakVal), 1)
        if calc.StreakPayout ~= expectedStreak or calc.FinalPayout ~= expectedStreak then
            parityMatches = false
            break
        end
    end
end
expect("CalculateExtractionReward matches LootLogic.ApplyStreakBonus rounding across all streaks", parityMatches, true)

-- Server-side ProximityPrompt pure validation rules (NR-002).
local function makeValidPromptCtx()
    return {
        IsConnected = true,
        HasCharacter = true,
        HasHumanoid = true,
        IsAlive = true,
        HasRootPart = true,
        Phase = "LootPhase",
        IsParticipant = true,
        IsEliminated = false,
        IsDowned = false,
        Distance = 6.5,
        MaxActivationDistance = 10,
        TargetAvailable = true,
        AlreadyClaimed = false,
    }
end

expect("valid raid prompt context passes", PromptValidation.CanTriggerRaidPrompt(makeValidPromptCtx()), true)

local extractionCtx = makeValidPromptCtx()
extractionCtx.Phase = "ExtractionPhase"
expect("valid prompt passes in ExtractionPhase", PromptValidation.CanTriggerRaidPrompt(extractionCtx), true)

local lobbyCtx = makeValidPromptCtx()
lobbyCtx.Phase = "LobbyPhase"
expect("prompt rejected in LobbyPhase", PromptValidation.CanTriggerRaidPrompt(lobbyCtx), false)

local nonParticipantCtx = makeValidPromptCtx()
nonParticipantCtx.IsParticipant = false
expect("non-participant rejected from raid prompt", PromptValidation.CanTriggerRaidPrompt(nonParticipantCtx), false)

local eliminatedCtx = makeValidPromptCtx()
eliminatedCtx.IsEliminated = true
expect("eliminated player rejected from raid prompt", PromptValidation.CanTriggerRaidPrompt(eliminatedCtx), false)

local downedCtx = makeValidPromptCtx()
downedCtx.IsDowned = true
expect("downed player rejected from raid prompt", PromptValidation.CanTriggerRaidPrompt(downedCtx), false)

local deadCtx = makeValidPromptCtx()
deadCtx.IsAlive = false
expect("dead humanoid rejected from raid prompt", PromptValidation.CanTriggerRaidPrompt(deadCtx), false)

local disconnectedCtx = makeValidPromptCtx()
disconnectedCtx.IsConnected = false
expect("disconnected player rejected from raid prompt", PromptValidation.CanTriggerRaidPrompt(disconnectedCtx), false)

local farCtx = makeValidPromptCtx()
farCtx.Distance = 14.1
expect("out-of-range prompt trigger rejected (14.1 > 10 + 4)", PromptValidation.CanTriggerRaidPrompt(farCtx), false)

local edgeRangeCtx = makeValidPromptCtx()
edgeRangeCtx.Distance = 14.0
expect("prompt trigger within tolerance accepted (14.0 <= 10 + 4)", PromptValidation.CanTriggerRaidPrompt(edgeRangeCtx), true)

local nanDistCtx = makeValidPromptCtx()
nanDistCtx.Distance = 0 / 0
expect("NaN distance rejected", PromptValidation.CanTriggerRaidPrompt(nanDistCtx), false)

local infDistCtx = makeValidPromptCtx()
infDistCtx.Distance = math.huge
expect("infinite distance rejected", PromptValidation.CanTriggerRaidPrompt(infDistCtx), false)

local claimedCtx = makeValidPromptCtx()
claimedCtx.AlreadyClaimed = true
expect("already-claimed object rejected", PromptValidation.CanTriggerRaidPrompt(claimedCtx), false)

local missingTargetCtx = makeValidPromptCtx()
missingTargetCtx.TargetAvailable = false
expect("destroyed/missing target rejected", PromptValidation.CanTriggerRaidPrompt(missingTargetCtx), false)

local noHumanoidCtx = makeValidPromptCtx()
noHumanoidCtx.HasHumanoid = false
expect("missing humanoid rejected from raid prompt", PromptValidation.CanTriggerRaidPrompt(noHumanoidCtx), false)

local noRootPartCtx = makeValidPromptCtx()
noRootPartCtx.HasRootPart = false
expect("missing root part rejected from raid prompt", PromptValidation.CanTriggerRaidPrompt(noRootPartCtx), false)

local zeroMaxDistCtx = makeValidPromptCtx()
zeroMaxDistCtx.MaxActivationDistance = 0
expect("zero MaxActivationDistance rejected", PromptValidation.CanTriggerRaidPrompt(zeroMaxDistCtx), false)

expect("negative MaxActivationDistance rejected", PromptValidation.IsWithinPromptRange(1, -5), false)
expect("NaN MaxActivationDistance rejected", PromptValidation.IsWithinPromptRange(1, 0 / 0), false)
expect("negative distance rejected", PromptValidation.IsWithinPromptRange(-1, 10), false)

-- RaidCleanupPolicy: raid-only tools, event triggers, world targets, and protected progression keys.
expect("Keycard is raid-only tool", RaidCleanupPolicy.IsRaidOnlyTool("Keycard"), true)
expect("Taser is raid-only tool", RaidCleanupPolicy.IsRaidOnlyTool("Taser"), true)
expect("nil is not raid-only tool", RaidCleanupPolicy.IsRaidOnlyTool(nil), false)
expect("empty string is not raid-only tool", RaidCleanupPolicy.IsRaidOnlyTool(""), false)
expect("CustomLobbyTool is not raid-only tool", RaidCleanupPolicy.IsRaidOnlyTool("CustomLobbyTool"), false)
expect("numeric tool name is not raid-only tool", RaidCleanupPolicy.IsRaidOnlyTool(123), false)

local raidTools = RaidCleanupPolicy.GetRaidOnlyToolNames()
expect("GetRaidOnlyToolNames returns 2 tools", #raidTools, 2)
table.insert(raidTools, "InjectedTool")
expect("GetRaidOnlyToolNames returns shallow copy", #RaidCleanupPolicy.GetRaidOnlyToolNames(), 2)

local mixedTools = { "Keycard", "Flashlight", "Taser", "GrappleHook" }
local filtered1 = RaidCleanupPolicy.FilterPreservedToolNames(mixedTools)
expect("FilterPreservedToolNames strips raid tools (count)", #filtered1, 2)
expect("FilterPreservedToolNames preserves Flashlight", filtered1[1], "Flashlight")
expect("FilterPreservedToolNames preserves GrappleHook", filtered1[2], "GrappleHook")

local filtered2 = RaidCleanupPolicy.FilterPreservedToolNames(filtered1)
expect("FilterPreservedToolNames is idempotent (count)", #filtered2, 2)
expect("FilterPreservedToolNames idempotent first item", filtered2[1], "Flashlight")
expect("FilterPreservedToolNames idempotent second item", filtered2[2], "GrappleHook")

local allTriggers = {
    "PlayerEliminated",
    "PlayerExtracted",
    "PlayerDisconnected",
    "RoundEnded",
    "RoundStarting",
}
for _, trigger in ipairs(allTriggers) do
    expect("ShouldCleanupPlayerOnEvent true for " .. trigger, RaidCleanupPolicy.ShouldCleanupPlayerOnEvent(trigger), true)
end
expect("ShouldCleanupPlayerOnEvent false for unknown event", RaidCleanupPolicy.ShouldCleanupPlayerOnEvent("UnknownEvent"), false)
expect("ShouldCleanupPlayerOnEvent false for nil", RaidCleanupPolicy.ShouldCleanupPlayerOnEvent(nil), false)
expect("ShouldCleanupPlayerOnEvent false for empty string", RaidCleanupPolicy.ShouldCleanupPlayerOnEvent(""), false)

expect("ShouldCleanupWorldOnEvent true for RoundEnded", RaidCleanupPolicy.ShouldCleanupWorldOnEvent("RoundEnded"), true)
expect("ShouldCleanupWorldOnEvent true for RoundStarting", RaidCleanupPolicy.ShouldCleanupWorldOnEvent("RoundStarting"), true)
expect("ShouldCleanupWorldOnEvent false for PlayerEliminated", RaidCleanupPolicy.ShouldCleanupWorldOnEvent("PlayerEliminated"), false)
expect("ShouldCleanupWorldOnEvent false for PlayerExtracted", RaidCleanupPolicy.ShouldCleanupWorldOnEvent("PlayerExtracted"), false)
expect("ShouldCleanupWorldOnEvent false for PlayerDisconnected", RaidCleanupPolicy.ShouldCleanupWorldOnEvent("PlayerDisconnected"), false)
expect("ShouldCleanupWorldOnEvent false for unknown", RaidCleanupPolicy.ShouldCleanupWorldOnEvent("LobbyIdle"), false)
expect("ShouldCleanupWorldOnEvent false for nil", RaidCleanupPolicy.ShouldCleanupWorldOnEvent(nil), false)

local worldTargets = RaidCleanupPolicy.GetRoundEndWorldTargets()
expect("GetRoundEndWorldTargets has 9 targets", #worldTargets, 9)
local expectedWorldTargets = {
    "HeistFacility",
    "GroundWeapons",
    "Hazards",
    "Objectives",
    "LootItems",
    "SecurityEntities",
    "ExtractionZone",
    "Smokes",
    "GuardNPC",
}
local worldTargetSet = {}
for _, target in ipairs(worldTargets) do
    worldTargetSet[target] = true
end
for _, expectedTarget in ipairs(expectedWorldTargets) do
    expect("GetRoundEndWorldTargets includes " .. expectedTarget, worldTargetSet[expectedTarget] == true, true)
end

local protectedKeys = {
    "DataService",
    "OwnedLoadouts",
    "Upgrades",
    "Cosmetics",
    "Trophies",
    "Contracts",
    "HideoutDecos",
    "leaderstats",
}
for _, key in ipairs(protectedKeys) do
    expect("IsProtectedProgressionKey true for " .. key, RaidCleanupPolicy.IsProtectedProgressionKey(key), true)
end
expect("IsProtectedProgressionKey false for nil", RaidCleanupPolicy.IsProtectedProgressionKey(nil), false)
expect("IsProtectedProgressionKey false for HeistFacility", RaidCleanupPolicy.IsProtectedProgressionKey("HeistFacility"), false)

for _, target in ipairs(worldTargets) do
    expect("world target not protected progression key: " .. target, RaidCleanupPolicy.IsProtectedProgressionKey(target), false)
end
for _, toolName in ipairs(RaidCleanupPolicy.GetRaidOnlyToolNames()) do
    expect("raid tool not protected progression key: " .. toolName, RaidCleanupPolicy.IsProtectedProgressionKey(toolName), false)
end

print(string.format("Gameplay unit tests: %d checks, %d failures.", total, #failures))
if #failures > 0 then
    error(table.concat(failures, "\n"))
end
