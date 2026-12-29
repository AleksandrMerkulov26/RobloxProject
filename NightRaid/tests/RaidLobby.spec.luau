-- Exercise the real RoundController up to the map handoff without starting Roblox.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")
local function noop() end
local function attributes()
    return {SetAttribute = function(self, key, value) self[key] = value end}
end
local function run(scenario)
    local now, request, loop = 0, nil, nil
    local phase = attributes()
    local players = {GetPlayers = function(self) return self.list end}
    local function makePlayer()
        local p = attributes()
        p.Parent = players
        p.loaded = true
        p.Character = {
            PivotTo = noop,
            FindFirstChildOfClass = function() return {Health = 100} end,
            FindFirstChild = function()
                return {IsA = function() return true end, Position = roblox.Vector3.new(p.x or 0, 0, 0)}
            end,
        }
        return p
    end
    local a, b = makePlayer(), makePlayer()
    players.list = {a, b}
    local modules = {
        RaidReady = require("../src/shared/RaidReady"),
        RaidProgression = require("../src/shared/RaidProgression"),
        MapConfigs = {Get = noop, PickRandom = function() coroutine.yield("launch") end},
        Remotes = {
            CurrentPhase = phase,
            StateChanged = {FireAllClients = noop},
            StartRaid = {OnServerEvent = {Connect = function(_, fn) request = fn end}},
        },
        DataService = {IsDataLoaded = function(p) return p.loaded end},
        LootService = {GetInventory = function() return {} end},
        CoopService = {IsDowned = function() return false end, ResetAlert = noop},
    }
    local lookup = {}
    function lookup:WaitForChild(name)
        if name == "Shared" then return self end
        return name
    end
    local services = {Players = players, Lighting = {}, ReplicatedStorage = lookup}
    local controller = luau.load(fs.readFile("src/server/RoundController.luau"), {
        environment = {
            game = {GetService = function(_, name) return services[name] end},
            script = {Parent = lookup},
            require = function(name) return modules[name] or {} end,
            Color3 = roblox.Color3, CFrame = roblox.CFrame,
            os = {clock = function() return now end},
            task = {spawn = function(fn) loop = coroutine.create(fn) end,
                wait = function() coroutine.yield("waiting") end},
        },
    })()
    controller.SetDependencies({
        IsPlayerEliminated = function() return false end,
        ResetPlayerForRound = noop,
        GetHideoutSpawn = function() return roblox.CFrame.new() end,
    })
    local function step(time, expected)
        now = time
        local ok, result = coroutine.resume(loop)
        assert(ok and result == expected, tostring(result))
    end
    controller.StartGameLoop()
    step(0, "waiting")
    scenario(a, b, players, controller, phase, request, step)
end

run(function(a, b, _, controller, phase, request, step)
    request(a, true, phase.LobbyId - 1)
    request(b, "true", phase.LobbyId)
    step(1, "waiting")
    assert(phase.ReadyCount == 0)
    request(a, true, phase.LobbyId)
    step(2, "waiting")
    assert(a.RaidReady and not b.RaidReady and phase.ReadySeconds == 9)
    request(a, false, phase.LobbyId)
    step(12, "waiting")
    assert(phase.ReadySeconds == 0)
    request(b, true, phase.LobbyId)
    step(22, "launch")
    assert(phase.Value == "LootPhase" and controller.IsRaidParticipant(b))
    request(a, true, phase.LobbyId)
    assert(not controller.IsRaidParticipant(a) and not a.RaidParticipant)
    controller.OnPlayerRemoving(b)
    assert(not controller.IsRaidParticipant(b))
end)

run(function(a, b, players, controller, phase, request, step)
    a.x = 46
    b.loaded = false
    request(a, true, phase.LobbyId)
    request(b, true, phase.LobbyId)
    step(1, "waiting")
    assert(phase.EligibleCount == 0)
    a.x, b.loaded = 0, true
    request(a, true, phase.LobbyId)
    step(2, "waiting")
    controller.OnPlayerRemoving(a)
    players.list = {b}
    step(12, "waiting")
    assert(phase.ReadyCount == 0)
    request(b, true, phase.LobbyId)
    step(12.1, "launch")
    assert(controller.IsRaidParticipant(b) and not controller.IsRaidParticipant(a))
end)
print("RaidLobby: 2 server scenarios passed")
