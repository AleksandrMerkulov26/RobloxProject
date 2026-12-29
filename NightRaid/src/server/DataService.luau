--!strict
local DataStoreService = game:GetService("DataStoreService")
local RunService = game:GetService("RunService")
local _Players = game:GetService("Players")
local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local RaidProgression = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("RaidProgression"))
local ContractService = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("ContractService"))
local DataPersistenceLogic = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("DataPersistenceLogic"))

local DataService = {}

local TEST_MODE = RunService:IsStudio()
local PlayerDataStore = nil
local dataStoreAvailable = false

local staging = script.Parent.Name == "StagingServer" or script.Parent:FindFirstChild("NR007") ~= nil
if staging then
    -- Fail closed before any normal store lookup, including outside Studio.
    PlayerDataStore = require(script.Parent.NR007)
    dataStoreAvailable = true
    print("[DataService] NR007 staging adapter ready")
else
    local dsSuccess = pcall(function()
        local dataStoreName = TEST_MODE and "PlayerProgress_Test_v1" or "PlayerProgress_v3"
        PlayerDataStore = DataStoreService:GetDataStore(dataStoreName)
    end)
    if dsSuccess and PlayerDataStore then
        dataStoreAvailable = true
        print("[DataService]: DataStore connected (" .. (TEST_MODE and "Test" or "Production") .. ").")
    end
end

local playerDataLoaded: { [Player]: boolean } = {}
local playerSessionOnlyMode: { [Player]: boolean } = {}
local playerSaveInProgress: { [Player]: boolean? } = {}
local playerPurchaseInProgress: { [Player]: boolean? } = {}
local playerRemovalInProgress: { [Player]: boolean } = {}
local sessionTokens: { [Player]: string } = {}
local SESSION_LEASE_SECONDS = 180
local SESSION_RENEW_INTERVAL = 60
local SAVE_LOCK_WAIT_TIMEOUT_SECONDS = 10
local PURCHASE_WAIT_TIMEOUT_SECONDS = 20
local playerOwnedLoadouts: { [Player]: { [string]: boolean } } = {}
local playerUpgrades: { [Player]: { Pockets: number, SmokeStarter: number, Battery: number } } = {}
local playerHideoutData: { [Player]: { Version: number, Level: number } } = {}
local playerTrophies: { [Player]: { [string]: boolean } } = {}
local playerCosmetics: { [Player]: { Owned: { [string]: boolean }, EquippedMask: string?, EquippedGrapple: string? } } = {}
local playerHideoutDecos: { [Player]: { [string]: boolean } } = {}
local playerStats: { [Player]: { Cash: number, Raids: number, Streak: number } } = {}
export type PlayerContractsData = {
    Day: number,
    Completed: { [string]: boolean },
    Progress: { [string]: number },
}

local playerContracts: { [Player]: PlayerContractsData } = {}

local closing = false
local finalSaveFailed = false

-- Missing fields are supported for older profiles. Do not normalize bad types into defaults.
local function validProfile(record: any): boolean
    for _, key in {"Cash", "Raids", "Streak"} do
        local value = record[key]
        if value ~= nil and (type(value) ~= "number" or not (math.abs(value) < math.huge)) then return false end
    end
    for _, key in {"OwnedLoadouts", "Upgrades", "Hideout", "Trophies", "Cosmetics", "HideoutDecos", "Contracts", "_SessionLock"} do
        if record[key] ~= nil and type(record[key]) ~= "table" then return false end
    end
    for _, field in {
        {"Upgrades", "Pockets", "number"}, {"Upgrades", "SmokeStarter", "number"},
        {"Upgrades", "Battery", "number"}, {"Hideout", "Level", "number"},
        {"Hideout", "Version", "number"}, {"Cosmetics", "Owned", "table"},
        {"Cosmetics", "EquippedMask", "string"}, {"Cosmetics", "EquippedGrapple", "string"},
        {"Contracts", "Progress", "table"}, {"Contracts", "Completed", "table"},
        {"Contracts", "Day", "number"},
    } do
        local group = record[field[1]]
        local value = if group then group[field[2]] else nil
        if value ~= nil and type(value) ~= field[3] then return false end
        if type(value) == "number" and not (math.abs(value) < math.huge) then return false end
    end
    local lock = record._SessionLock
    return lock == nil or (type(lock.Token) == "string" and type(lock.ExpiresAt) == "number")
end

local function acquireSessionLock(player: Player, key: string): (boolean, boolean, any)
    if not dataStoreAvailable or not PlayerDataStore then return false, false, nil end

    local token = HttpService:GenerateGUID(false)
    local success, updatedRecord = pcall(function()
        return PlayerDataStore:UpdateAsync(key, function(oldValue)
            local now = os.time()
            local record
            if type(oldValue) == "table" then
                record = oldValue
            elseif type(oldValue) == "number" then
                -- Preserve legacy cash-only records while migrating to the profile table.
                record = { Cash = oldValue }
            elseif oldValue == nil then
                record = {}
            else
                return nil
            end

            if not validProfile(record) then return nil end
            local currentLock = record._SessionLock
            if type(currentLock) == "table"
                and type(currentLock.ExpiresAt) == "number"
                and currentLock.ExpiresAt > now
                and currentLock.Token ~= token then
                return nil
            end

            record._SessionLock = {
                Token = token,
                ExpiresAt = now + SESSION_LEASE_SECONDS,
            }
            return record
        end)
    end)

    if not success then
        warn(string.format("[DataService] Could not acquire session lock for %s: %s", player.Name, tostring(updatedRecord)))
        return false, false, nil
    end

    if not DataPersistenceLogic.ValidateSessionLock(updatedRecord, token, os.time()) then
        warn(string.format("[DataService] Profile for %s is invalid or active in another server.", player.Name))
        return true, false, nil
    end

    sessionTokens[player] = token
    return true, true, updatedRecord
end

local function loseOwnership(player: Player, token: string)
    if sessionTokens[player] ~= token then return end
    sessionTokens[player] = nil
    playerDataLoaded[player] = false
    if player.Parent == _Players and not playerRemovalInProgress[player] then
        player:Kick("Your data session expired. Please rejoin to protect your progress.")
    end
end

local function renewSessionLock(player: Player, token: string)
    local key = "Player_" .. player.UserId
    local success, updatedRecord = pcall(function()
        return PlayerDataStore:UpdateAsync(key, function(oldValue)
            local now = os.time()
            if type(oldValue) ~= "table" then return nil end
            local lock = oldValue._SessionLock
            if type(lock) ~= "table" or lock.Token ~= token then return nil end
            if type(lock.ExpiresAt) ~= "number" or lock.ExpiresAt <= now then return nil end

            oldValue._SessionLock = {
                Token = token,
                ExpiresAt = now + SESSION_LEASE_SECONDS,
            }
            return oldValue
        end)
    end)

    if not success then
        warn(string.format("[DataService] Session lock renewal failed for %s: %s", player.Name, tostring(updatedRecord)))
        return
    end

    if not DataPersistenceLogic.ValidateSessionLock(updatedRecord, token, os.time()) then
        loseOwnership(player, token)
    end
end

local function startSessionRenewal(player: Player)
    local token = sessionTokens[player]
    if not token then return end

    task.spawn(function()
        while sessionTokens[player] == token and player.Parent == _Players do
            task.wait(SESSION_RENEW_INTERVAL)
            if sessionTokens[player] ~= token or player.Parent ~= _Players then break end
            renewSessionLock(player, token)
        end
    end)
end

local function releaseSessionLock(player: Player): boolean
    local token = sessionTokens[player]
    if not token then return true end

    if not dataStoreAvailable or not PlayerDataStore then
        sessionTokens[player] = nil
        return false
    end

    local key = "Player_" .. player.UserId
    local success, updatedRecord = pcall(function()
        return PlayerDataStore:UpdateAsync(key, function(oldValue)
            if type(oldValue) ~= "table" then return oldValue end
            local lock = oldValue._SessionLock
            if type(lock) == "table" and lock.Token == token then
                oldValue._SessionLock = nil
            end
            return oldValue
        end)
    end)

    if not success then
        sessionTokens[player] = nil
        warn(string.format("[DataService] Could not release session lock for %s: %s", player.Name, tostring(updatedRecord)))
        return false
    end

    local updatedLock = if type(updatedRecord) == "table" then updatedRecord._SessionLock else nil
    if type(updatedLock) == "table" and updatedLock.Token == token then
        sessionTokens[player] = nil
        warn(string.format("[DataService] Session lock is still held for %s after release attempt.", player.Name))
        return false
    end

    sessionTokens[player] = nil
    return true
end

-- Serialize purchases that mutate the same player cash/profile.
function DataService.TryAcquirePurchaseLock(player: Player): boolean
    if closing or not playerDataLoaded[player] or playerRemovalInProgress[player] or playerPurchaseInProgress[player] then
        return false
    end
    playerPurchaseInProgress[player] = true
    return true
end

function DataService.ReleasePurchaseLock(player: Player)
    playerPurchaseInProgress[player] = nil
end

-- Wait for an in-flight profile purchase before final save/removal/shutdown.
function DataService.WaitForPurchaseCompletion(player: Player, timeoutSeconds: number?): boolean
    local deadline = os.clock() + (timeoutSeconds or PURCHASE_WAIT_TIMEOUT_SECONDS)
    while playerPurchaseInProgress[player] do
        if os.clock() >= deadline then
            warn(string.format("[DataService] Timed out waiting for a purchase to finish for %s.", player.Name))
            return false
        end
        task.wait(0.05)
    end
    return true
end

-- Studio may intentionally run without persistent DataStore access per player.
function DataService.IsPersistenceAvailable(player: Player?): boolean
    if player then
        return DataPersistenceLogic.IsPlayerPersistenceAvailable(
            dataStoreAvailable and PlayerDataStore ~= nil,
            playerSessionOnlyMode[player] == true,
            sessionTokens[player] ~= nil
        )
    end
    return dataStoreAvailable and PlayerDataStore ~= nil
end

function DataService.IsDataLoaded(player: Player): boolean
    return playerDataLoaded[player] == true
end

function DataService.GetTrophies(player: Player): { [string]: boolean }
    return playerTrophies[player] or {}
end

function DataService.UnlockTrophy(player: Player, trophyId: string): boolean
    local trophies = playerTrophies[player]
    if not trophies then
        trophies = {}
        playerTrophies[player] = trophies
    end
    if not trophies[trophyId] then
        trophies[trophyId] = true
        return true
    end
    return false
end

function DataService.GetCosmetics(player: Player): { Owned: { [string]: boolean }, EquippedMask: string?, EquippedGrapple: string? }
    return playerCosmetics[player] or { Owned = {}, EquippedMask = nil, EquippedGrapple = nil }
end

function DataService.SetCosmetics(player: Player, data: { Owned: { [string]: boolean }, EquippedMask: string?, EquippedGrapple: string? })
    playerCosmetics[player] = data
end

function DataService.GetContracts(player: Player): PlayerContractsData
    local currentDay = ContractService.GetDayNumber()
    local data = playerContracts[player]
    if not data or data.Day ~= currentDay then
        local freshData: PlayerContractsData = {
            Day = currentDay,
            Completed = {},
            Progress = {},
        }
        playerContracts[player] = freshData
        return freshData
    end
    return data
end

function DataService.CheckAndCompleteContract(player: Player, contractId: string, currentAmount: number): (boolean, number)
    if not playerDataLoaded[player] or type(contractId) ~= "string" or #contractId > 64 then
        return false, 0
    end
    if type(currentAmount) ~= "number"
        or currentAmount ~= currentAmount
        or currentAmount == math.huge
        or currentAmount == -math.huge
        or currentAmount < 0 then
        return false, 0
    end

    local data = DataService.GetContracts(player)
    if data.Completed[contractId] then
        return false, 0
    end

    local targetContract = nil
    for _, c in ipairs(ContractService.GetDailyContracts()) do
        if c.Id == contractId then
            targetContract = c
            break
        end
    end
    if not targetContract then return false, 0 end

    data.Progress[contractId] = math.max(data.Progress[contractId] or 0, math.floor(currentAmount))
    if data.Progress[contractId] >= targetContract.TargetAmount then
        local leaderstats = player:FindFirstChild("leaderstats")
        local cash = leaderstats and leaderstats:FindFirstChild("Cash") :: IntValue?
        -- Keep progress at the target, but do not mark the contract complete
        -- until its reward can actually be credited.
        if not cash then return false, 0 end

        data.Completed[contractId] = true
        cash.Value += targetContract.RewardCash
        return true, targetContract.RewardCash
    end
    return false, 0
end

function DataService.GetHideoutDecos(player: Player): { [string]: boolean }
    return playerHideoutDecos[player] or {}
end

function DataService.UnlockHideoutDeco(player: Player, decoId: string): boolean
    local decos = playerHideoutDecos[player]
    if not decos then
        decos = {}
        playerHideoutDecos[player] = decos
    end
    if not decos[decoId] then
        decos[decoId] = true
        return true
    end
    return false
end

function DataService.SetHideoutDecos(player: Player, decos: { [string]: boolean })
    playerHideoutDecos[player] = decos
end

function DataService.GetUpgrades(player: Player)
    return playerUpgrades[player] or { Pockets = 0, SmokeStarter = 0, Battery = 0 }
end

function DataService.SetUpgrades(player: Player, upgrades: { Pockets: number, SmokeStarter: number, Battery: number })
    playerUpgrades[player] = upgrades
end

function DataService.GetOwnedLoadouts(player: Player): { [string]: boolean }
    return playerOwnedLoadouts[player] or { Default = true }
end

function DataService.SetOwnedLoadouts(player: Player, owned: { [string]: boolean })
    playerOwnedLoadouts[player] = owned
end

function DataService.GetHideoutData(player: Player): { Version: number, Level: number }
    return playerHideoutData[player] or { Version = 1, Level = 1 }
end

function DataService.SetHideoutData(player: Player, data: { Version: number, Level: number })
    playerHideoutData[player] = data
end

function DataService.LoadPlayerData(player: Player): boolean
    if closing then return false end
    local rawLeaderstats = player:FindFirstChild("leaderstats")
    local leaderstatsFolder: Instance
    if rawLeaderstats then
        leaderstatsFolder = rawLeaderstats
    else
        local newFolder = Instance.new("Folder")
        newFolder.Name = "leaderstats"
        newFolder.Parent = player
        leaderstatsFolder = newFolder
    end

    local existingCash = leaderstatsFolder:FindFirstChild("Cash")
    local cash: IntValue
    if existingCash and existingCash:IsA("IntValue") then
        cash = existingCash
    else
        cash = Instance.new("IntValue")
        cash.Name = "Cash"
        cash.Value = 0
        cash.Parent = leaderstatsFolder
    end

    local existingRaids = leaderstatsFolder:FindFirstChild("Raids")
    local raids: IntValue
    if existingRaids and existingRaids:IsA("IntValue") then
        raids = existingRaids
    else
        raids = Instance.new("IntValue")
        raids.Name = "Raids"
        raids.Value = 0
        raids.Parent = leaderstatsFolder
    end

    local existingStreak = leaderstatsFolder:FindFirstChild("Streak")
    local streak: IntValue
    if existingStreak and existingStreak:IsA("IntValue") then
        streak = existingStreak
    else
        streak = Instance.new("IntValue")
        streak.Name = "Streak"
        streak.Value = 0
        streak.Parent = leaderstatsFolder
    end

    playerUpgrades[player] = { Pockets = 0, SmokeStarter = 0, Battery = 0 }
    playerOwnedLoadouts[player] = { Default = true }
    playerHideoutData[player] = { Version = 1, Level = 1 }
    playerTrophies[player] = {}
    playerCosmetics[player] = { Owned = { DefaultGrapple = true }, EquippedMask = nil, EquippedGrapple = "DefaultGrapple" }
    playerHideoutDecos[player] = {}
    playerContracts[player] = { Day = ContractService.GetDayNumber(), Completed = {}, Progress = {} }
    playerStats[player] = { Cash = cash.Value, Raids = raids.Value, Streak = streak.Value }
    playerDataLoaded[player] = false
    playerSessionOnlyMode[player] = false

    -- Keep server-authoritative stats mirrored even if leaderstats is destroyed after PlayerRemoving yields.
    cash:GetPropertyChangedSignal("Value"):Connect(function()
        if playerStats[player] then
            playerStats[player].Cash = cash.Value
        end
    end)
    raids:GetPropertyChangedSignal("Value"):Connect(function()
        if playerStats[player] then
            playerStats[player].Raids = raids.Value
        end
    end)
    streak:GetPropertyChangedSignal("Value"):Connect(function()
        if playerStats[player] then
            playerStats[player].Streak = streak.Value
        end
    end)

    local hasDataStoreObj = dataStoreAvailable and PlayerDataStore ~= nil
    if hasDataStoreObj then
        local key = "Player_" .. player.UserId
        local lockCallOk, lockAcquired, savedData = acquireSessionLock(player, key)
        local decision = DataPersistenceLogic.ResolveLoadDecision(TEST_MODE and not staging, true, lockCallOk, lockAcquired)

        if decision.SessionOnly then
            playerSessionOnlyMode[player] = true
            playerDataLoaded[player] = true
            warn("[DataService] Studio DataStore API unavailable; running session-only in-memory profile for " .. player.Name)
            return true
        elseif not decision.Loaded then
            return false
        end

        -- Use exactly the record returned by the atomic lock acquisition.
        if closing or player.Parent ~= _Players or not playerStats[player] then
            releaseSessionLock(player)
            return false
        end
        do
            if type(savedData.Cash) == "number" and savedData.Cash == savedData.Cash then
                cash.Value = math.clamp(math.floor(savedData.Cash), 0, 2000000000)
            end

            local normalized = RaidProgression.NormalizeStats(savedData.Raids, savedData.Streak)
            raids.Value = normalized.Raids
            streak.Value = normalized.Streak

            if type(savedData.OwnedLoadouts) == "table" then
                local owned = { Default = true }
                for _, loadout in ipairs(Config.Loadouts) do
                    if loadout.Cost > 0 and savedData.OwnedLoadouts[loadout.Id] == true then
                        owned[loadout.Id] = true
                    end
                end
                playerOwnedLoadouts[player] = owned
            end

            if type(savedData.Upgrades) == "table" then
                local upg = savedData.Upgrades
                playerUpgrades[player] = {
                    Pockets = type(upg.Pockets) == "number" and math.clamp(math.floor(upg.Pockets), 0, 3) or 0,
                    SmokeStarter = type(upg.SmokeStarter) == "number" and math.clamp(math.floor(upg.SmokeStarter), 0, 2) or 0,
                    Battery = type(upg.Battery) == "number" and math.clamp(math.floor(upg.Battery), 0, 3) or 0,
                }
            end

            if type(savedData.Hideout) == "table" then
                playerHideoutData[player] = {
                    Version = 1,
                    Level = type(savedData.Hideout.Level) == "number" and math.clamp(math.floor(savedData.Hideout.Level), 1, 10) or 1,
                }
            end

            if type(savedData.Trophies) == "table" then
                playerTrophies[player] = savedData.Trophies
            end

            if type(savedData.Cosmetics) == "table" then
                playerCosmetics[player] = {
                    Owned = type(savedData.Cosmetics.Owned) == "table" and savedData.Cosmetics.Owned or { DefaultGrapple = true },
                    EquippedMask = savedData.Cosmetics.EquippedMask,
                    EquippedGrapple = savedData.Cosmetics.EquippedGrapple or "DefaultGrapple",
                }
            end

            if type(savedData.HideoutDecos) == "table" then
                playerHideoutDecos[player] = savedData.HideoutDecos
            end

            local currentDay = ContractService.GetDayNumber()
            if type(savedData.Contracts) == "table" and savedData.Contracts.Day == currentDay then
                playerContracts[player] = {
                    Day = currentDay,
                    Completed = type(savedData.Contracts.Completed) == "table" and savedData.Contracts.Completed or {},
                    Progress = type(savedData.Contracts.Progress) == "table" and savedData.Contracts.Progress or {},
                }
            else
                playerContracts[player] = {
                    Day = currentDay,
                    Completed = {},
                    Progress = {},
                }
            end
        end
        playerStats[player] = { Cash = cash.Value, Raids = raids.Value, Streak = streak.Value }
        playerDataLoaded[player] = true
    else
        local decision = DataPersistenceLogic.ResolveLoadDecision(TEST_MODE, false, false, false)
        if decision.SessionOnly then
            -- Studio can continue with session-only data if DataStore access is unavailable.
            playerSessionOnlyMode[player] = true
            playerDataLoaded[player] = true
            warn("[DataService] Studio session is running without DataStore persistence (session-only memory).")
        else
            warn("[DataService] DataStore unavailable; refusing to initialize a player with temporary data.")
            return false
        end
    end

    if playerDataLoaded[player] == true then
        startSessionRenewal(player)
    end

    return playerDataLoaded[player] == true
end

local function sameValue(a: any, b: any): boolean
    if a == b then return true end
    if type(a) ~= "table" or type(b) ~= "table" then return false end
    for key, value in a do
        if not sameValue(value, b[key]) then return false end
    end
    for key in b do
        if a[key] == nil then return false end
    end
    return true
end

function DataService.SavePlayerData(player: Player, isPurchaseSave: boolean?): boolean
    if playerSessionOnlyMode[player] then
        return false
    end
    if not dataStoreAvailable or not PlayerDataStore then return false end

    -- A concurrent save may be waiting on DataStore. Never wait forever:
    -- callers such as purchases and PlayerRemoving must receive a bounded result.
    local waitDeadline = os.clock() + SAVE_LOCK_WAIT_TIMEOUT_SECONDS
    while playerSaveInProgress[player] do
        if os.clock() >= waitDeadline then
            warn(string.format(
                "[DataService] Timed out waiting for an existing save for %s.",
                player.Name
            ))
            return false
        end
        task.wait(0.05)
    end

    if playerPurchaseInProgress[player] and not isPurchaseSave then
        -- Do not snapshot a profile while a purchase may still be rolled back.
        return false
    end

    local sessionToken = sessionTokens[player]
    if not DataPersistenceLogic.CanAttemptPersistentSave(
        dataStoreAvailable and PlayerDataStore ~= nil,
        playerDataLoaded[player] == true,
        playerSessionOnlyMode[player] == true,
        sessionToken
    ) then
        warn(string.format("[DataService] Skipping save for %s: persistent session unavailable or not loaded.", player.Name))
        return false
    end

    playerSaveInProgress[player] = true

    local statsSnapshot = playerStats[player]
    local leaderstats = player:FindFirstChild("leaderstats")
    local cash = leaderstats and leaderstats:FindFirstChild("Cash") :: IntValue?
    local raidsStat = leaderstats and leaderstats:FindFirstChild("Raids") :: IntValue?
    local streakStat = leaderstats and leaderstats:FindFirstChild("Streak") :: IntValue?

    local leaderstatsSnapshot = if cash then {
        Cash = cash.Value,
        Raids = raidsStat and raidsStat.Value or 0,
        Streak = streakStat and streakStat.Value or 0,
    } else nil

    local resolvedStats = DataPersistenceLogic.ResolveStatsSnapshot(leaderstatsSnapshot, statsSnapshot)
    if not resolvedStats then
        playerSaveInProgress[player] = nil
        return false
    end

    local cashValue = resolvedStats.Cash
    local raidsValue = resolvedStats.Raids
    local streakValue = resolvedStats.Streak

    local upg = playerUpgrades[player] or { Pockets = 0, SmokeStarter = 0, Battery = 0 }

    local owned = { Default = true }
    for _, loadout in ipairs(Config.Loadouts) do
        if loadout.Cost > 0 and playerOwnedLoadouts[player] and playerOwnedLoadouts[player][loadout.Id] == true then
            owned[loadout.Id] = true
        end
    end

    local normalized = RaidProgression.NormalizeStats(raidsValue, streakValue)

    -- Contract rewards can arrive while UpdateAsync yields. Snapshot their
    -- completion flags at the same instant as Cash, including across retries.
    local contracts = playerContracts[player]
    local dataToSave: { [string]: any } = {
        Cash = math.max(0, math.floor(cashValue)),
        Raids = normalized.Raids,
        Streak = normalized.Streak,
        OwnedLoadouts = owned,
        Hideout = {
            Version = 1,
            Level = math.clamp(math.floor((playerHideoutData[player] and playerHideoutData[player].Level) or 1), 1, 10),
        },
        Upgrades = {
            Pockets = math.clamp(math.floor(upg.Pockets or 0), 0, 3),
            SmokeStarter = math.clamp(math.floor(upg.SmokeStarter or 0), 0, 2),
            Battery = math.clamp(math.floor(upg.Battery or 0), 0, 3),
        },
        Trophies = playerTrophies[player] or {},
        Cosmetics = playerCosmetics[player] or { Owned = { DefaultGrapple = true }, EquippedMask = nil, EquippedGrapple = "DefaultGrapple" },
        HideoutDecos = playerHideoutDecos[player] or {},
        Contracts = if contracts then {
            Day = contracts.Day,
            Completed = table.clone(contracts.Completed),
            Progress = table.clone(contracts.Progress),
        } else { Day = ContractService.GetDayNumber(), Completed = {}, Progress = {} },
    }

    local submitted: any = nil
    local ownershipLost = false
    local success, savedRecord = DataPersistenceLogic.ExecuteSaveWithRetry(3, function(_attempt: number)
        local callOk, recordOrErr = pcall(function()
            return PlayerDataStore:UpdateAsync("Player_" .. player.UserId, function(oldValue)
                if not DataPersistenceLogic.ValidateSessionLock(oldValue, sessionToken, os.time()) then
                    return nil
                end

                -- Keep extension fields when writing a profile from another version.
                local merged = table.clone(oldValue)
                for key, value in dataToSave do
                    merged[key] = value
                end
                -- These two sections have no removable keys. Other sections (e.g.
                -- equipped cosmetics) must still allow explicit removal.
                for _, section in {"Upgrades", "Hideout"} do
                    if type(oldValue[section]) == "table" then
                        local fields = table.clone(oldValue[section])
                        for key, value in dataToSave[section] do
                            fields[key] = value
                        end
                        merged[section] = fields
                    end
                end
                local hideout = oldValue.Hideout
                if type(hideout) == "table" and type(hideout.Version) == "number" then
                    merged.Hideout.Version = math.max(merged.Hideout.Version, hideout.Version)
                end
                if type(oldValue.Version) == "number" then
                    merged.Hideout.Version = math.max(merged.Hideout.Version, oldValue.Version)
                end
                if isPurchaseSave then
                    submitted = merged
                end
                return merged
            end)
        end)

        if not callOk then
            warn(string.format("[DataService] Transient save error for %s: %s", player.Name, tostring(recordOrErr)))
            return false, recordOrErr, true
        end

        if not DataPersistenceLogic.ValidateSessionLock(recordOrErr, sessionToken, os.time()) then
            ownershipLost = true
            return false, recordOrErr, false
        end

        return true, recordOrErr, false
    end, task.wait)

    -- A failed response can follow a committed purchase. Keep the save lock
    -- until the uncached record confirms the result or the session is fenced.
    if not success and submitted and not ownershipLost then
        local readOk, current = pcall(function()
            local options = Instance.new("DataStoreGetOptions")
            options.UseCache = false
            return PlayerDataStore:GetAsync("Player_" .. player.UserId, options)
        end)
        if not readOk or not DataPersistenceLogic.ValidateSessionLock(current, sessionToken, os.time()) then
            ownershipLost = true
            warn("[DataService] Purchase outcome uncertain; closing session to prevent overwrite.")
        else
            success = true
            for _, field in {"Cash", "Upgrades", "OwnedLoadouts", "Cosmetics", "HideoutDecos"} do
                if not sameValue(submitted[field], current[field]) then
                    success = false
                    break
                end
            end
        end
    end

    playerSaveInProgress[player] = nil

    if not success then
        if ownershipLost and sessionToken then
            loseOwnership(player, sessionToken)
        end
        if type(savedRecord) == "string" then
            warn(string.format("[DataService] Failed to save data for %s after retries: %s", player.Name, savedRecord))
        else
            warn(string.format("[DataService] Save rejected for %s: profile session ownership was lost.", player.Name))
        end
        return false
    end

    return true
end

local function finalizePlayerRemoval(player: Player)
    if playerSessionOnlyMode[player] then
        playerDataLoaded[player] = nil
        playerSessionOnlyMode[player] = nil
        playerOwnedLoadouts[player] = nil
        playerUpgrades[player] = nil
        playerHideoutData[player] = nil
        playerTrophies[player] = nil
        playerCosmetics[player] = nil
        playerHideoutDecos[player] = nil
        playerContracts[player] = nil
        playerStats[player] = nil
        playerSaveInProgress[player] = nil
        playerPurchaseInProgress[player] = nil
        playerRemovalInProgress[player] = nil
        return
    end

    local saved = DataService.SavePlayerData(player)
    if not saved and playerSaveInProgress[player] then
        -- SavePlayerData can time out while another DataStore request is still running.
        -- Keep the profile state intact until that request finishes, then retry final save.
        task.spawn(function()
            while playerSaveInProgress[player] do
                task.wait(0.1)
            end
            finalizePlayerRemoval(player)
        end)
        return
    end

    if saved then
        if not releaseSessionLock(player) and closing then
            finalSaveFailed = true
        end
    else
        if closing then
            finalSaveFailed = true
        end
        -- Do not release a profile after a failed save. Let the lease expire so a
        -- reconnect cannot load stale data immediately after a transient failure.
        sessionTokens[player] = nil
        warn(string.format("[DataService] Keeping the session lease for %s until expiry because the final save failed.", player.Name))
    end

    playerDataLoaded[player] = nil
    playerSessionOnlyMode[player] = nil
    playerOwnedLoadouts[player] = nil
    playerUpgrades[player] = nil
    playerHideoutData[player] = nil
    playerTrophies[player] = nil
    playerCosmetics[player] = nil
    playerHideoutDecos[player] = nil
    playerContracts[player] = nil
    playerStats[player] = nil
    playerSaveInProgress[player] = nil
    playerPurchaseInProgress[player] = nil
    playerRemovalInProgress[player] = nil
end

function DataService.WaitForAllPendingRemovals(deadline: number)
    while next(playerRemovalInProgress) ~= nil and os.clock() < deadline do
        task.wait(0.1)
    end
end

function DataService.RemovePlayer(player: Player)
    if playerRemovalInProgress[player] or playerDataLoaded[player] == nil then return end
    playerRemovalInProgress[player] = true

    -- PlayerRemoving must not clear profile tables while a purchase handler is saving or rolling back.
    if not DataService.WaitForPurchaseCompletion(player) then
        -- The purchase may still be waiting on DataStore. Defer final save and cleanup
        -- until it releases the lock, rather than leaking the profile indefinitely.
        task.spawn(function()
            while playerPurchaseInProgress[player] do
                task.wait(0.1)
            end
            finalizePlayerRemoval(player)
        end)
        return
    end

    finalizePlayerRemoval(player)
end

-- Share one finalizer with PlayerRemoving, including delayed purchase rollback.
function DataService.CloseProfiles(players: {Player}, deadline: number): boolean
    closing = true
    for _, player in players do
        if playerDataLoaded[player] then
            task.spawn(function()
                DataService.RemovePlayer(player)
            end)
        end
    end
    DataService.WaitForAllPendingRemovals(deadline)
    return not finalSaveFailed and next(playerRemovalInProgress) == nil
end

-- Periodic autosave
task.spawn(function()
    while true do
        task.wait(180)
        for player, isLoaded in pairs(playerDataLoaded) do
            if isLoaded and player.Parent == _Players then
                DataService.SavePlayerData(player)
                task.wait(0.25)
            end
        end
    end
end)

return DataService
