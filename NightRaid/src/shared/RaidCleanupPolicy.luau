--!strict
--[[
	RaidCleanupPolicy — Canonical raid lifecycle cleanup policy.

	Defines the authoritative boundaries between temporary raid-only state
	(tools, world containers, transient attributes) and persistent player
	progression (loadouts, upgrades, cosmetics, trophies, contracts,
	hideout decorations, leaderstats).

	Cleanup triggers:
	  - PlayerEliminated   -> Strip raid-only tools, reset crouch state
	  - PlayerExtracted    -> Strip raid-only tools, reset crouch state, restore WalkSpeed
	  - PlayerDisconnected -> Strip raid-only tools before character/player removal
	  - RoundEnded         -> Strip all players' raid tools, reset crouch/downed, clear world containers & epoch
	  - RoundStarting      -> Clear world containers strictly before building the next raid map

	Pure Luau module (no Roblox Instance/Vector3/CFrame dependencies) so it can
	be unit-tested directly under Lune.
]]

local RaidCleanupPolicy = {}

RaidCleanupPolicy.RAID_ONLY_TOOLS = { "Keycard", "Taser" }

RaidCleanupPolicy.PLAYER_CONTAINERS = { "Character", "Backpack", "StarterGear" }

RaidCleanupPolicy.WORLD_CONTAINERS = {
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

RaidCleanupPolicy.PRESERVED_PROGRESSION_KEYS = {
	"DataService",
	"OwnedLoadouts",
	"Upgrades",
	"Cosmetics",
	"Trophies",
	"Contracts",
	"HideoutDecos",
	"leaderstats",
}

RaidCleanupPolicy.CLEANUP_TRIGGERS = {
	"PlayerEliminated",
	"PlayerExtracted",
	"PlayerDisconnected",
	"RoundEnded",
	"RoundStarting",
}

local raidOnlyToolSet: { [string]: boolean } = {}
for _, name in ipairs(RaidCleanupPolicy.RAID_ONLY_TOOLS) do
	raidOnlyToolSet[name] = true
end

local playerCleanupTriggerSet: { [string]: boolean } = {}
for _, trigger in ipairs(RaidCleanupPolicy.CLEANUP_TRIGGERS) do
	playerCleanupTriggerSet[trigger] = true
end

local worldCleanupTriggerSet: { [string]: boolean } = {
	RoundEnded = true,
	RoundStarting = true,
}

local protectedProgressionKeySet: { [string]: boolean } = {}
for _, key in ipairs(RaidCleanupPolicy.PRESERVED_PROGRESSION_KEYS) do
	protectedProgressionKeySet[key] = true
end

function RaidCleanupPolicy.IsRaidOnlyTool(toolName: any): boolean
	if type(toolName) ~= "string" then
		return false
	end
	return raidOnlyToolSet[toolName] == true
end

function RaidCleanupPolicy.GetRaidOnlyToolNames(): { string }
	local copy: { string } = {}
	for _, name in ipairs(RaidCleanupPolicy.RAID_ONLY_TOOLS) do
		table.insert(copy, name)
	end
	return copy
end

function RaidCleanupPolicy.FilterPreservedToolNames(toolNames: { string }): { string }
	local preserved: { string } = {}
	if type(toolNames) ~= "table" then
		return preserved
	end
	for _, name in ipairs(toolNames) do
		if not RaidCleanupPolicy.IsRaidOnlyTool(name) then
			table.insert(preserved, name)
		end
	end
	return preserved
end

function RaidCleanupPolicy.ShouldCleanupPlayerOnEvent(event: any): boolean
	if type(event) ~= "string" then
		return false
	end
	return playerCleanupTriggerSet[event] == true
end

function RaidCleanupPolicy.ShouldCleanupWorldOnEvent(event: any): boolean
	if type(event) ~= "string" then
		return false
	end
	return worldCleanupTriggerSet[event] == true
end

function RaidCleanupPolicy.GetRoundEndWorldTargets(): { string }
	local copy: { string } = {}
	for _, target in ipairs(RaidCleanupPolicy.WORLD_CONTAINERS) do
		table.insert(copy, target)
	end
	return copy
end

function RaidCleanupPolicy.IsProtectedProgressionKey(key: any): boolean
	if type(key) ~= "string" then
		return false
	end
	return protectedProgressionKeySet[key] == true
end

return RaidCleanupPolicy
