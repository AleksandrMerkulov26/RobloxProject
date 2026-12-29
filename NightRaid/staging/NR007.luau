-- Loaded only by staging.project.json. Set the private test universe ID locally.
local allowedUniverse = 0
local run = game:GetService("RunService")
assert(run:IsStudio() and allowedUniverse > 0 and game.GameId == allowedUniverse,
    "NR007 blocked: Studio and the allowlisted private test universe are required")

local dss = game:GetService("DataStoreService")
local players = game:GetService("Players")
local function sample(label: string)
    print("[NR007]", label, os.time(), "players", #players:GetPlayers(),
        "read", dss:GetRequestBudgetForRequestType(Enum.DataStoreRequestType.StandardRead),
        "write", dss:GetRequestBudgetForRequestType(Enum.DataStoreRequestType.StandardWrite),
        "update", dss:GetRequestBudgetForRequestType(Enum.DataStoreRequestType.UpdateAsync))
end

local store = dss:GetDataStore("NR007_Staging_v1")
sample("start")
task.spawn(function()
    while true do
        task.wait(15)
        sample("interval")
    end
end)
game:BindToClose(function()
    sample("closing")
end)

-- Optional one-shot fault injection in the test place, never in the game build.
local adapter = {}
function adapter:GetAsync(key, options)
    sample("verify")
    return store:GetAsync(key, options)
end

function adapter:UpdateAsync(key, transform)
    local remaining = script:GetAttribute("FailNext")
    if type(remaining) == "number" and remaining > 0 then
        script:SetAttribute("FailNext", remaining - 1)
        error("NR007 simulated failure before request")
    end
    sample("before")
    local started = os.clock()
    local ok, result = pcall(function()
        return store:UpdateAsync(key, transform)
    end)
    sample(if ok then "returned" else "error")
    print("[NR007] elapsed", os.clock() - started, "accepted", ok and result ~= nil)
    if not ok then
        error(result)
    end
    return result
end
return adapter
