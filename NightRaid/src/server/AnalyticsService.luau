--!strict
local AnalyticsService = game:GetService("AnalyticsService")
local DataStoreService = game:GetService("DataStoreService")
local RunService = game:GetService("RunService")
local Players = game:GetService("Players")

local ServerAnalytics = {}

local isStudio = RunService:IsStudio()
local AnalyticsStore = nil

if not isStudio then
    pcall(function()
        AnalyticsStore = DataStoreService:GetDataStore("GameAnalytics_v1")
    end)
end

local currentRaidStartTime: number = 0
local currentRaidNightEventId: string = "None"
local raidPlayerCountAtStart: number = 0

local function safeLogCustom(player: Player?, eventName: string, value: number?, customFields: { [string]: any }?)
    if not isStudio and player and player.Parent == Players then
        pcall(function()
            AnalyticsService:LogCustomEvent(player, eventName, value or 1, customFields or {})
        end)
    end
end

local pendingCounters: { [string]: number } = {}

local function incrementCounter(statName: string, amount: number?)
    local amt = amount or 1
    pendingCounters[statName] = (pendingCounters[statName] or 0) + amt
end

local counterFlushInProgress = false

local function flushCounters(waitForCompletion: boolean?)
    if isStudio then
        pendingCounters = {}
        return
    end

    if not AnalyticsStore then
        warn("[Analytics] DataStore unavailable; keeping counters queued for a later flush.")
        return
    end

    -- Do not start a second batch while the previous batch is still writing.
    if counterFlushInProgress then
        if waitForCompletion then
            local deadline = os.clock() + 8
            while counterFlushInProgress and os.clock() < deadline do
                task.wait(0.05)
            end
        end
        return
    end

    local snapshot = pendingCounters
    pendingCounters = {}
    if next(snapshot) == nil then return end

    counterFlushInProgress = true
    local remaining = 0
    for _, amt in pairs(snapshot) do
        if amt > 0 then
            remaining += 1
        end
    end

    if remaining == 0 then
        counterFlushInProgress = false
        return
    end

    for statName, amt in pairs(snapshot) do
        if amt > 0 then
            task.spawn(function()
                local success, err = pcall(function()
                    AnalyticsStore:IncrementAsync(statName, amt)
                end)

                if not success then
                    -- Restore failed increments instead of silently losing analytics.
                    pendingCounters[statName] = (pendingCounters[statName] or 0) + amt
                    warn(string.format(
                        "[Analytics] Failed to flush counter %s; %s. Counter requeued.",
                        statName,
                        tostring(err)
                    ))
                end

                remaining -= 1
                if remaining == 0 then
                    counterFlushInProgress = false
                end
            end)
        end
    end

    if waitForCompletion then
        local deadline = os.clock() + 8
        while counterFlushInProgress and os.clock() < deadline do
            task.wait(0.05)
        end
        if counterFlushInProgress then
            warn("[Analytics] Timed out waiting for counter flush during shutdown.")
        end
    end
end

-- Периодический сброс счётчиков каждые 60 секунд для исключения троттлинга DataStore
task.spawn(function()
    while true do
        task.wait(60)
        flushCounters()
    end
end)

function ServerAnalytics.Flush()
    flushCounters(true)
end

function ServerAnalytics.OnRaidStarted(playerCount: number, nightEventId: string)
    currentRaidStartTime = os.clock()
    currentRaidNightEventId = nightEventId
    raidPlayerCountAtStart = playerCount

    print(string.format(
        "[Analytics] RAID_START: Players=%d | NightEvent=%s",
        playerCount,
        nightEventId
    ))

    incrementCounter("TotalRaidsStarted")
    incrementCounter("NightEvent_" .. nightEventId)

    for _, player in ipairs(Players:GetPlayers()) do
        if player:GetAttribute("RaidParticipant") ~= true then continue end
        safeLogCustom(player, "Raid_Started", 1, {
            NightEvent = nightEventId,
            PlayerCount = playerCount,
        })
    end
end

function ServerAnalytics.OnPlayerEscaped(player: Player, lootValue: number, itemsCount: number, loadoutId: string)
    local duration = math.floor(os.clock() - currentRaidStartTime)
    print(string.format(
        "[Analytics] PLAYER_ESCAPED: %s | Time=%ds | Loot=$%d | Items=%d | Loadout=%s | Event=%s",
        player.Name,
        duration,
        lootValue,
        itemsCount,
        loadoutId,
        currentRaidNightEventId
    ))

    incrementCounter("TotalEscapes")
    incrementCounter("LoadoutUsed_" .. loadoutId)

    safeLogCustom(player, "Raid_Escaped", lootValue, {
        Duration = duration,
        ItemsCount = itemsCount,
        Loadout = loadoutId,
        NightEvent = currentRaidNightEventId,
    })
end

function ServerAnalytics.OnPlayerEliminated(player: Player, cause: string, loadoutId: string)
    local duration = math.floor(os.clock() - currentRaidStartTime)
    print(string.format(
        "[Analytics] PLAYER_ELIMINATED: %s | Cause=%s | Time=%ds | Loadout=%s | Event=%s",
        player.Name,
        cause,
        duration,
        loadoutId,
        currentRaidNightEventId
    ))

    incrementCounter("TotalEliminations")
    incrementCounter("Cause_" .. cause)
    incrementCounter("LoadoutUsed_" .. loadoutId)

    safeLogCustom(player, "Raid_Eliminated", 1, {
        Cause = cause,
        Duration = duration,
        Loadout = loadoutId,
        NightEvent = currentRaidNightEventId,
    })
end

function ServerAnalytics.OnRaidEnded(escapedCount: number, eliminatedCount: number, remainingPlayerCount: number)
    local totalDuration = math.floor(os.clock() - currentRaidStartTime)
    print(string.format(
        "[Analytics] RAID_END: Duration=%ds | Escaped=%d | Eliminated=%d | RemainingPlayers=%d",
        totalDuration,
        escapedCount,
        eliminatedCount,
        remainingPlayerCount
    ))

    incrementCounter("TotalRaidsCompleted")
end

return ServerAnalytics
