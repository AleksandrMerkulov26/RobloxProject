--!strict
local DataStoreService = game:GetService("DataStoreService")
local RunService = game:GetService("RunService")
local Players = game:GetService("Players")

local LeaderboardService = {}

local isStudio = RunService:IsStudio()
local CashLeaderboardStore: OrderedDataStore? = nil
local activeWeekKey = ""
local inMemoryWeekKey = ""
local inMemoryScores: { [number]: { Name: string, Cash: number } } = {}

-- A fixed seven-day UTC bucket. All servers calculate the same key,
-- and the key changes automatically when a new week bucket begins.
local function getWeekKey(): string
    return tostring(math.floor(os.time() / 604800))
end

local function getCurrentLeaderboardStore(): OrderedDataStore?
    local weekKey = getWeekKey()
    if activeWeekKey == weekKey then
        return CashLeaderboardStore
    end

    activeWeekKey = weekKey
    CashLeaderboardStore = nil

    local success, store = pcall(function()
        return DataStoreService:GetOrderedDataStore("WeeklyCash_v2_" .. weekKey)
    end)

    if success then
        CashLeaderboardStore = store
    else
        warn("[Leaderboard] Could not open weekly leaderboard store: " .. tostring(store))
    end

    return CashLeaderboardStore
end

local function resetInMemoryScoresForCurrentWeek()
    local weekKey = getWeekKey()
    if inMemoryWeekKey ~= weekKey then
        inMemoryWeekKey = weekKey
        inMemoryScores = {}
    end
end

function LeaderboardService.RecordPlayerCash(userId: number, totalCash: number)
    resetInMemoryScoresForCurrentWeek()

    local player = Players:GetPlayerByUserId(userId)
    local name = player and player.DisplayName or ("Player_" .. tostring(userId))
    local score = math.floor(totalCash)
    inMemoryScores[userId] = { Name = name, Cash = score }

    if isStudio then return end

    local store = getCurrentLeaderboardStore()
    if not store then
        warn("[Leaderboard] Weekly store unavailable; keeping this score in server memory only.")
        return
    end

    task.spawn(function()
        local success, err = pcall(function()
            store:SetAsync(tostring(userId), score)
        end)
        if not success then
            warn(string.format(
                "[Leaderboard] Failed to record cash for user %d: %s",
                userId,
                tostring(err)
            ))
        end
    end)
end

function LeaderboardService.GetTopPlayers(): { { UserId: number, UserName: string, Value: number } }
    resetInMemoryScoresForCurrentWeek()
    local results: { { UserId: number, UserName: string, Value: number } } = {}

    local store = if not isStudio then getCurrentLeaderboardStore() else nil
    if store then
        local success, pages = pcall(function()
            return store:GetSortedAsync(false, 10)
        end)

        if success and pages then
            local entries = pages:GetCurrentPage()
            for _, entry in ipairs(entries) do
                local uid = tonumber(entry.key) or 0
                local name = "Agent " .. tostring(uid)
                local player = Players:GetPlayerByUserId(uid)
                if player then
                    name = player.DisplayName
                else
                    local nameSuccess, resolvedName = pcall(function()
                        return Players:GetNameFromUserIdAsync(uid)
                    end)
                    if nameSuccess then
                        name = resolvedName
                    end
                end

                table.insert(results, {
                    UserId = uid,
                    UserName = name,
                    Value = entry.value,
                })
            end
            return results
        else
            warn("[Leaderboard] Failed to read weekly leaderboard: " .. tostring(pages))
        end
    end

    -- In-memory / Studio fallback
    for uid, entry in pairs(inMemoryScores) do
        table.insert(results, {
            UserId = uid,
            UserName = entry.Name,
            Value = entry.Cash,
        })
    end
    table.sort(results, function(a, b) return a.Value > b.Value end)
    while #results > 10 do
        table.remove(results, #results)
    end

    return results
end

return LeaderboardService
