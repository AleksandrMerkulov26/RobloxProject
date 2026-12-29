--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local RaidCleanupPolicy = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("RaidCleanupPolicy"))

local MapBuilder = require(script.Parent:WaitForChild("MapBuilder"))
local LootService = require(script.Parent:WaitForChild("LootService"))
local GuardAI = require(script.Parent:WaitForChild("GuardAI"))
local CoopService = require(script.Parent:WaitForChild("CoopService"))

local RaidCleanup = {}

--[[
	Removes all raid-only tools (defined by RaidCleanupPolicy) from a player's
	Character, Backpack, and StarterGear. Safe and idempotent if any container
	is nil or already empty.
]]
function RaidCleanup.StripPlayerRaidTools(player: Player)
	local containers: { Instance? } = {
		player.Character,
		player:FindFirstChild("Backpack"),
		player:FindFirstChild("StarterGear"),
	}

	-- Missing Character or Backpack must not hide later containers.
	for _, container in pairs(containers) do
		if container then
			for _, child in ipairs(container:GetChildren()) do
				if child:IsA("Tool") and RaidCleanupPolicy.IsRaidOnlyTool(child.Name) then
					child:Destroy()
				end
			end
		end
	end
end

--[[
	Cleans up transient raid state on a player who successfully extracted
	before returning them to the hideout.
]]
function RaidCleanup.CleanupPlayerForExtraction(player: Player, restoreWalkSpeed: number?)
	RaidCleanup.StripPlayerRaidTools(player)
	player:SetAttribute("IsCrouched", false)

	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if humanoid and humanoid.Health > 0 and typeof(restoreWalkSpeed) == "number" then
		humanoid.WalkSpeed = restoreWalkSpeed
	end
end

--[[
	Cleans up transient raid state on a player who was eliminated.
]]
function RaidCleanup.CleanupPlayerForElimination(player: Player)
	RaidCleanup.StripPlayerRaidTools(player)
	player:SetAttribute("IsCrouched", false)
end

--[[
	Idempotently clears all world-level raid containers and transient round state.
	Accepts an optional extraCleanup callback (e.g. ClearNightEvent).
]]
function RaidCleanup.CleanupWorld(extraCleanup: (() -> ())?)
	MapBuilder.ClearAll()
	LootService.ClearWorldLoot()
	GuardAI.ClearAllEntities()
	CoopService.ResetAlert()

	local extractionZone = workspace:FindFirstChild("ExtractionZone")
	if extractionZone then
		extractionZone:Destroy()
	end

	local smokes = workspace:FindFirstChild("Smokes")
	if smokes then
		smokes:ClearAllChildren()
	end

	if extraCleanup then
		extraCleanup()
	end
end

return RaidCleanup
