-- Run from NightRaid/ with lune run tests/RaidCleanup.spec.luau.
-- Load the actual server module with only its Studio dependency lookup stubbed.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local Instance = require("@lune/roblox").Instance
local policy = require("../src/shared/RaidCleanupPolicy")
local lookup = {}
function lookup:WaitForChild(name)
    if name == "Shared" then return self end
    return name
end
local cleanup = luau.load(fs.readFile("src/server/RaidCleanup.luau"), {
    environment = {
        game = { GetService = function() return lookup end },
        script = { Parent = lookup },
        require = function(name)
            if name == "RaidCleanupPolicy" then return policy end
            return {}
        end,
    },
})()

local failures = 0
for mask = 0, 7 do
    local player = { FindFirstChild = function(self, name) return self[name] end }
    local containers = {}
    for i, name in ipairs({"Character", "Backpack", "StarterGear"}) do
        if bit32.btest(mask, 2 ^ (i - 1)) then
            local folder = Instance.new("Folder")
            player[name] = folder
            containers[name] = folder
            for _, toolName in ipairs({"Taser", "Keycard", "Permanent"}) do
                local tool = Instance.new("Tool")
                tool.Name, tool.Parent = toolName, folder
            end
            local other = Instance.new("Folder")
            other.Name, other.Parent = "Taser", folder
        end
    end
    for pass = 1, 2 do
        cleanup.StripPlayerRaidTools(player)
        for name, folder in pairs(containers) do
            local other = folder:FindFirstChild("Taser")
            if #folder:GetChildren() ~= 2 or not folder:FindFirstChild("Permanent")
                or not other or not other:IsA("Folder") then
                print("FAIL", mask, name, pass)
                failures += 1
            end
        end
    end
end
assert(failures == 0, "Container cleanup failures: " .. failures)
print("PASS: 8 container combinations, each cleaned twice")
