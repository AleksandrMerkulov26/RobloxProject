--!strict
local Players = game:GetService("Players")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local CoopLogic = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("CoopLogic"))
local LootLogic = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("LootLogic"))
local NightEvents = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("NightEvents"))
local RaidProgression = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("RaidProgression"))

local Remotes = require(script.Parent:WaitForChild("Remotes"))
local DataService = require(script.Parent:WaitForChild("DataService"))
local LootService = require(script.Parent:WaitForChild("LootService"))
local LoadoutService = require(script.Parent:WaitForChild("LoadoutService"))
local GuardAI = require(script.Parent:WaitForChild("GuardAI"))
local MapBuilder = require(script.Parent:WaitForChild("MapBuilder"))
local HideoutBuilder = require(script.Parent:WaitForChild("HideoutBuilder"))
local MapConfigs = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("MapConfigs"))
local AnalyticsService = require(script.Parent:WaitForChild("AnalyticsService"))
local CoopService = require(script.Parent:WaitForChild("CoopService"))
local ReplayService = require(script.Parent:WaitForChild("ReplayService"))
local LearningGuardService = require(script.Parent:WaitForChild("LearningGuardService"))
local ContractService = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("ContractService"))
local LeaderboardService = require(script.Parent:WaitForChild("LeaderboardService"))
local RaidCleanup = require(script.Parent:WaitForChild("RaidCleanup"))
local GrappleService = require(script.Parent:WaitForChild("GrappleService"))

local RoundController = {}
type MapConfig = MapConfigs.MapConfig

local currentMapConfig: MapConfig = MapConfigs.Get("Warehouse")
local roundVaultUnlocked: boolean = false
local raidEpoch: number = 0

-- Lighting defaults
local BASE_AMBIENT = Color3.fromRGB(30, 32, 38)
local BASE_OUTDOOR_AMBIENT = Color3.fromRGB(30, 32, 38)
local BASE_FOG_END = 160

Lighting.ClockTime = 0
Lighting.Brightness = 0
Lighting.Ambient = BASE_AMBIENT
Lighting.OutdoorAmbient = BASE_OUTDOOR_AMBIENT
Lighting.FogColor = Color3.fromRGB(10, 10, 15)
Lighting.FogEnd = BASE_FOG_END
Lighting.FogStart = 30
Lighting.GlobalShadows = false

local activeNightEvent = NightEvents.None
local RaidReady = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("RaidReady"))
local lobby = RaidReady.new()
local lobbyId = 0
local acceptingReady = false
local lastReadyRequest: { [Player]: number } = {}
local extractingPlayers: { [Player]: number } = {}
local raidParticipants: { [Player]: boolean } = {}
local activeLootPositions: { Vector3 } = {}

-- Dependencies
local isPlayerEliminatedFn: ((player: Player) -> boolean)?
local resetPlayerForRoundFn: ((player: Player) -> ())?
local getHideoutSpawnFn: ((player: Player) -> CFrame)?
local applyPlayerDamageFn: ((humanoid: Humanoid, damage: number) -> ())?

function RoundController.SetDependencies(deps: {
    IsPlayerEliminated: (player: Player) -> boolean,
    ResetPlayerForRound: (player: Player) -> (),
    GetHideoutSpawn: (player: Player) -> CFrame,
    ApplyPlayerDamage: ((humanoid: Humanoid, damage: number) -> ())?,
})
    isPlayerEliminatedFn = deps.IsPlayerEliminated
    resetPlayerForRoundFn = deps.ResetPlayerForRound
    getHideoutSpawnFn = deps.GetHideoutSpawn
    applyPlayerDamageFn = deps.ApplyPlayerDamage
end

function RoundController.GetActiveNightEvent()
    return activeNightEvent
end

function RoundController.IsRaidParticipant(player: Player): boolean
    return raidParticipants[player] == true
end

function RoundController.InitFacility()
    -- Initial setup, map will be dynamically built per raid
end

function RoundController.OnPlayerRemoving(player: Player)
    RaidReady.remove(lobby, player)
    lastReadyRequest[player] = nil
    extractingPlayers[player] = nil
    raidParticipants[player] = nil
end

local function SetFacilityLampsEmergency()
    local facility = workspace:FindFirstChild("HeistFacility")
    if not facility then return end
    for _, descendant in facility:GetDescendants() do
        if descendant:IsA("PointLight") then
            descendant.Color = Color3.fromRGB(255, 30, 30)
            descendant.Brightness = 2.5
        end
    end
end

local function SetFacilityLampsEnabled(enabled: boolean)
    local facility = workspace:FindFirstChild("HeistFacility")
    if not facility then return end
    for _, descendant in facility:GetDescendants() do
        if descendant:IsA("PointLight") then
            descendant.Enabled = enabled
        end
    end
end

-- A configured point may be covered by another container in a stack.
-- Keep the loot count and random offset. Move blocked drops above the
-- intersecting part, avoiding other drops in the same column.
local function clearLootPosition(position: Vector3, params: OverlapParams): Vector3
    local candidate = position
    for _ = 1, 8 do
        local blockers = workspace:GetPartBoundsInBox(CFrame.new(candidate), Vector3.new(1.5, 1.5, 1.5), params)
        if #blockers == 0 then return candidate end
        local top = candidate.Y
        for _, part in blockers do
            top = math.max(top, part.Position.Y + part.Size.Y / 2)
        end
        candidate = Vector3.new(position.X, top + 0.85, position.Z)
    end
    return candidate
end

local function BuildRaidMap(mapConfig: MapConfig)
    raidEpoch += 1
    local expectedEpoch = raidEpoch
    currentMapConfig = mapConfig
    -- Establish fill before player placement, independent of client mesh decode.
    if mapConfig.Id == "Warehouse" then
        Lighting.Ambient = Color3.fromRGB(40, 44, 54)
        Lighting.OutdoorAmbient = Color3.fromRGB(37, 41, 52)
        Lighting.FogStart = 44
        Lighting.FogEnd = 215
    end
    roundVaultUnlocked = false
    activeLootPositions = MapBuilder.BuildMap(mapConfig, function(doorPosition: Vector3, player: Player, withKeycard: boolean)
        roundVaultUnlocked = true
        if withKeycard then
            GuardAI.RegisterNoise(doorPosition, 30)
            CoopService.AddAlert(10)
            local inv = LootService.GetInventory(player)
            if inv then
                Remotes.InventoryUpdated:FireClient(player, inv, { Key = "VaultUnlockedWithKeycard" })
            end
        else
            GuardAI.RegisterNoise(doorPosition, 120)
            CoopService.AddAlert(50)
            SetFacilityLampsEmergency()
            local inv = LootService.GetInventory(player)
            if inv then
                Remotes.InventoryUpdated:FireClient(player, inv, { Key = "AlarmSafe" })
            end
            task.delay(30, function()
                if raidEpoch ~= expectedEpoch then
                    return
                end
                local curPhase = Remotes.CurrentPhase.Value
                if curPhase == "LootPhase" or curPhase == "ExtractionPhase" then
                    GuardAI.SpawnPatrolDog(doorPosition + Vector3.new(0, 0, 20))
                    for p in raidParticipants do
                        local pInv = LootService.GetInventory(p)
                        if pInv then
                            Remotes.InventoryUpdated:FireClient(p, pInv, { Key = "VaultReinforcementsNotice" })
                        end
                    end
                end
            end)
        end
    end)
end

local function ApplyNightEvent(event: any)
    activeNightEvent = event
    Remotes.CurrentNightEvent.Value = event.Name

    if event.Darkness or event.HeavyFog then
        Lighting.FogStart = 30
        Lighting.Ambient = BASE_AMBIENT
        Lighting.OutdoorAmbient = BASE_OUTDOOR_AMBIENT
    end
    if event.Darkness then
        Lighting.Ambient = Color3.fromRGB(8, 9, 12)
        Lighting.OutdoorAmbient = Color3.fromRGB(8, 9, 12)
        Lighting.FogEnd = 110
        SetFacilityLampsEnabled(false)
    elseif event.HeavyFog then
        Lighting.FogStart = 10
        Lighting.FogEnd = 65
        Lighting.FogColor = Color3.fromRGB(25, 25, 30)
        if currentMapConfig.Id=="Warehouse" then
            Lighting.Ambient=Color3.fromRGB(53,59,68)
            Lighting.OutdoorAmbient=Color3.fromRGB(47,54,63)
            Lighting.FogColor=Color3.fromRGB(48,56,68)
        end
    end

    for player in raidParticipants do
        Remotes.NightEvent:FireClient(player, event.Id, event.Name, event.Description)
    end
end

local function ClearNightEvent()
    activeNightEvent = NightEvents.None
    Remotes.CurrentNightEvent.Value = ""
    Lighting.Ambient = BASE_AMBIENT
    Lighting.OutdoorAmbient = BASE_OUTDOOR_AMBIENT
    Lighting.FogStart = 30
    Lighting.FogColor = Color3.fromRGB(10, 10, 15)
    Lighting.FogEnd = BASE_FOG_END
    SetFacilityLampsEnabled(true)
end

local function CreateExtractionZone(): Part
    local oldZone = workspace:FindFirstChild("ExtractionZone")
    if oldZone then oldZone:Destroy() end

    local pos = currentMapConfig.ExtractionPos
    local zone = Instance.new("Part")
    zone.Name = "ExtractionZone"
    zone.Size = Vector3.new(22, 8, 22)
    zone.Position = pos
    zone.Anchored = true
    zone.CanCollide = false
    zone.CanQuery = false
    zone.CanTouch = true
    zone.Material = Enum.Material.ForceField
    zone.Color = Color3.fromRGB(0, 255, 140)
    zone.Transparency = 0.5
    zone.CastShadow = false
    zone.Parent = workspace

    local pad = Instance.new("Part")
    pad.Name = "ExtractionPad"
    pad.Size = Vector3.new(22, 0.4, 22)
    pad.Position = Vector3.new(pos.X, 0.2, pos.Z)
    pad.Anchored = true
    pad.CanCollide = true
    pad.Material = Enum.Material.DiamondPlate
    pad.Color = Color3.fromRGB(40, 45, 55)
    pad.CastShadow = false
    pad.Parent = zone

    return zone
end

local function eligibleForLobby(player: Player): boolean
    if player.Parent ~= Players or not getHideoutSpawnFn or not isPlayerEliminatedFn then return false end
    if not RaidProgression.IsEligibleRaidParticipant(
        DataService.IsDataLoaded(player), LootService.GetInventory(player) ~= nil, isPlayerEliminatedFn(player)
    ) or CoopService.IsDowned(player) then return false end
    local character = player.Character
    local root = character and character:FindFirstChild("HumanoidRootPart")
    local humanoid = character and character:FindFirstChildOfClass("Humanoid")
    if not root or not root:IsA("BasePart") or not humanoid or humanoid.Health <= 0 then return false end
    return (root.Position - getHideoutSpawnFn(player).Position).Magnitude <= 45
end

Remotes.StartRaid.OnServerEvent:Connect(function(player: Player, desired: any, epoch: any)
    if not acceptingReady or epoch ~= lobbyId or Remotes.CurrentPhase.Value ~= "LobbyPhase" then return end
    if player.Parent ~= Players or typeof(desired) ~= "boolean" then return end
    local now = os.clock()
    -- Never rate-limit an opt-out. Repeated requests set a value rather than toggling it.
    if desired and now - (lastReadyRequest[player] or -math.huge) < 0.25 then return end
    if desired then lastReadyRequest[player] = now end
    if RaidReady.set(lobby, player, desired, desired and eligibleForLobby(player), now) then
        player:SetAttribute("RaidReady", desired)
    end
end)

local function waitForRoster(): number
    local phase = Remotes.CurrentPhase
    lobbyId += 1
    phase:SetAttribute("LobbyId", lobbyId)
    acceptingReady = true
    while true do
        local eligible: { [Player]: boolean } = {}
        local players = Players:GetPlayers()
        for _, player in players do
            eligible[player] = eligibleForLobby(player)
        end
        local roster, count, total, seconds = RaidReady.step(lobby, eligible, os.clock())
        phase:SetAttribute("ReadyCount", count)
        phase:SetAttribute("EligibleCount", total)
        phase:SetAttribute("ReadySeconds", seconds)
        for _, player in players do
            player:SetAttribute("ReadyEligible", not roster and eligible[player] == true)
            player:SetAttribute("RaidReady", not roster and lobby.ready[player] == true)
        end
        if roster then
            acceptingReady = false
            raidParticipants = roster
            lobby = RaidReady.new()
            for player in raidParticipants do player:SetAttribute("RaidParticipant", true) end
            return count
        end
        task.wait(0.1)
    end
end

local function hasActivePlayers(): boolean
    for player in raidParticipants do
        local inv = LootService.GetInventory(player)
        if player.Parent == Players and inv and not inv.Escaped
            and not (isPlayerEliminatedFn and isPlayerEliminatedFn(player)) then
            return true
        end
    end
    return false
end

function RoundController.StartGameLoop()
    task.spawn(function()
        while true do
            -- 1. ЛОББИ ФАЗА
            Remotes.CurrentPhase.Value = "LobbyPhase"
            table.clear(lastReadyRequest)

            for _, player in Players:GetPlayers() do
                player:SetAttribute("RaidParticipant", false)
                if resetPlayerForRoundFn then
                    resetPlayerForRoundFn(player)
                end
                if player.Character and getHideoutSpawnFn then
                    local spawnCFrame = getHideoutSpawnFn(player)
                    player.Character:PivotTo(spawnCFrame * CFrame.new(math.random(-6, 6), 0, math.random(-6, 6)))
                end
            end

            Remotes.StateChanged:FireAllClients("LobbyPhase", 0)

            local participantCount = waitForRoster()
            Remotes.CurrentPhase.Value = "LootPhase"
            CoopService.ResetAlert()
            extractingPlayers = {}

            local selectedMap = MapConfigs.PickRandom()
            RaidCleanup.CleanupWorld()
            BuildRaidMap(selectedMap)

            for player, _ in raidParticipants do
                if player.Parent == Players then
                    if player.Character then
                        if selectedMap.Id == "Warehouse" then
                            local start = Vector3.new(math.random(-6, 6), 3, -135)
                            player.Character:SetAttribute("WarehouseEntry",true)
                            player.Character:PivotTo(CFrame.lookAt(start, Vector3.new(0, 3, -95)))
                        else
                            player.Character:PivotTo(CFrame.new(Vector3.new(math.random(-15, 15), 3, -math.floor(selectedMap.FloorSize.Z / 2) + 15)))
                        end
                    end
                    Remotes.InventoryUpdated:FireClient(player, {}, {
                        Key = "MapAnnounce",
                        Args = { { Key = selectedMap.NameKey } },
                    })
                else
                    raidParticipants[player] = nil
                end
            end

            local nightEvent = NightEvents.Pick(math.random())
            local lootParams = OverlapParams.new()
            lootParams.FilterType = Enum.RaycastFilterType.Include
            lootParams.FilterDescendantsInstances = {workspace.HeistFacility, workspace.LootItems}
            lootParams.RespectCanCollide = true
            for _, pos in activeLootPositions do
                local baseItem = Config.LootTable[math.random(1, #Config.LootTable)]
                local item = NightEvents.ScaleLootValue(baseItem, nightEvent.LootValueMultiplier)
                -- Warehouse shelf loads and vault slots have narrow, individually
                -- reserved landing surfaces. Leave their edge clearance intact.
                local spread = if selectedMap.Id == "Warehouse" then 1 else 3
                local offset = Vector3.new(math.random(-spread, spread), 0, math.random(-spread, spread))
                LootService.SpawnLootItem(item, clearLootPosition(pos + offset, lootParams))
            end

            if nightEvent.JackpotLoot then
                local vaultLootPos = selectedMap.Vault.LootPositions[1] or Vector3.new(0, 1.5, 0)
                LootService.SpawnLootItem(nightEvent.JackpotLoot :: any, clearLootPosition(vaultLootPos, lootParams))
            end

            MapBuilder.SpawnKeycard(selectedMap.KeycardSpawns)
            MapBuilder.SpawnGroundWeapons(selectedMap.WeaponSpawns)

            if not nightEvent.LasersDisabled then
                MapBuilder.SpawnLasers(selectedMap.Lasers, function(player: Player, laserPos: Vector3)
                    GuardAI.RegisterNoise(laserPos, 90)
                    CoopService.AddAlert(15)
                    local inv = LootService.GetInventory(player)
                    if inv then
                        Remotes.InventoryUpdated:FireClient(player, inv, { Key = "AlarmLaser" })
                    end
                end, applyPlayerDamageFn)
            end

            GuardAI.ClearAllEntities()
            ReplayService.SetMapFloorSize(selectedMap.FloorSize)
            ReplayService.StartRecording()

            LearningGuardService.SetMapFloorSize(selectedMap.FloorSize)
            local guardSpawn = selectedMap.GuardSpawns[1] or Vector3.new(-15, 3, -15)
            local adaptedWaypoints = LearningGuardService.GetAdaptiveWaypoints(selectedMap.GuardWaypoints or {})
            local guardModel = GuardAI.SpawnGuard(guardSpawn, adaptedWaypoints)
            if selectedMap.Id == "Warehouse" then
                -- Keep the adaptive lead in the replay. The other patrols stay on local loops.
                local routes = require(script.Parent:WaitForChild("WarehousePatrols"))(selectedMap.GuardWaypoints)
                for _, points in routes do
                    GuardAI.SpawnGuard(points[#points], points)
                end
            end
            GuardAI.SpawnPatrolDog(guardSpawn + Vector3.new(10, 0, 10))

            if selectedMap.Cameras then
                for _, cam in ipairs(selectedMap.Cameras) do
                    GuardAI.SpawnCamera(cam.Pos, cam.Dir)
                end
            else
                GuardAI.SpawnCamera(Vector3.new(0, 20, 0), Vector3.new(0, -0.3, 1))
            end

            Remotes.StateChanged:FireAllClients("LootPhase", Config.LootDuration)
            ApplyNightEvent(nightEvent)
            AnalyticsService.OnRaidStarted(participantCount, nightEvent.Id)

            -- Запись повтора и обучающейся тепловой карты во время фазы лута
            local lootPhaseEnd = os.clock() + Config.LootDuration
            local lastHeatTrack = os.clock()
            while os.clock() < lootPhaseEnd do
                task.wait(0.25)
                ReplayService.RecordSnapshot(guardModel)
                if os.clock() - lastHeatTrack >= 3.0 then
                    lastHeatTrack = os.clock()
                    LearningGuardService.TrackPlayerPositions()
                end

                -- Досрочное завершение рейда, если все игроки элиминированы
                if not hasActivePlayers() then break end
            end

            local zone: Part? = nil
            if hasActivePlayers() then
                Remotes.CurrentPhase.Value = "ExtractionPhase"
                zone = CreateExtractionZone()
                Remotes.StateChanged:FireAllClients("ExtractionPhase", Config.ExtractionDuration)

                local phaseEnd = os.clock() + Config.ExtractionDuration
                while os.clock() < phaseEnd do
                    task.wait(0.25)
                    ReplayService.RecordSnapshot(guardModel)

                    local overlap = OverlapParams.new()
                    overlap.FilterType = Enum.RaycastFilterType.Include
                    local chars = {}
                    for player in raidParticipants do
                        if player.Character then table.insert(chars, player.Character) end
                    end
                    overlap.FilterDescendantsInstances = chars

                    local touchingParts = workspace:GetPartsInPart(zone, overlap)
                    local inZone: { [Player]: boolean } = {}
                    for _, part in touchingParts do
                        local character = part:FindFirstAncestorOfClass("Model")
                        local pl = character and Players:GetPlayerFromCharacter(character)
                        local humanoid = character and character:FindFirstChildOfClass("Humanoid")
                        if pl and raidParticipants[pl] and character == pl.Character and humanoid and humanoid.Health > 0
                            and not (isPlayerEliminatedFn and isPlayerEliminatedFn(pl))
                            and not CoopService.IsDowned(pl) then
                            inZone[pl] = true
                        end
                    end

                    for player, _ in inZone do
                        local inv = LootService.GetInventory(player)
                        if inv and not inv.Escaped then
                            if not extractingPlayers[player] then
                                extractingPlayers[player] = os.clock()
                            end
                            local rem = math.max(0, 5 - (os.clock() - extractingPlayers[player]))
                            Remotes.ExtractionProgress:FireClient(player, rem, false)

                            if rem <= 0 then
                                inv.Escaped = true
                                GrappleService.endRaidPull(player, Remotes.GrappleEffect)
                                extractingPlayers[player] = nil
                                Remotes.ExtractionProgress:FireClient(player, 0, true)

                                local leaderstats = player:FindFirstChild("leaderstats")
                                local cash = leaderstats and leaderstats:FindFirstChild("Cash") :: IntValue?
                                local raidsStat = leaderstats and leaderstats:FindFirstChild("Raids") :: IntValue?
                                local streakStat = leaderstats and leaderstats:FindFirstChild("Streak") :: IntValue?
                                local prevStreak = streakStat and streakStat.Value or 0

                                local alivePlayersCount = CoopLogic.CountSurvivingParticipants(
                                    raidParticipants,
                                    function(p: Player): boolean
                                        return p.Parent == Players
                                    end,
                                    function(p: Player): boolean
                                        return isPlayerEliminatedFn ~= nil and isPlayerEliminatedFn(p)
                                    end
                                )

                                local bonusPercent = LootLogic.GetStreakBonusPercent(prevStreak)
                                local breakdown = CoopLogic.CalculateExtractionReward(inv.TotalValue, bonusPercent, alivePlayersCount)
                                local coopBonusPercent = breakdown.CoopBonusPercent
                                local payout = breakdown.FinalPayout
                                if cash then cash.Value += payout end

                                local updatedRaids, updatedStreak = RaidProgression.ApplyOutcome(
                                    raidsStat and raidsStat.Value or 0,
                                    prevStreak,
                                    true
                                )
                                if raidsStat then raidsStat.Value = updatedRaids end
                                if streakStat then streakStat.Value = updatedStreak end

                                for _, itm in ipairs(inv.Items) do
                                    if itm.Id and (itm.Id == "Crown" or itm.Id == "GoldBar" or itm.Id == "DiamondNecklace" or itm.Id == "PrototypeLaser") then
                                        local unlockedNew = DataService.UnlockTrophy(player, itm.Id)
                                        if unlockedNew then
                                            HideoutBuilder.UpdateTrophy(player.UserId, itm.Id)
                                            local trophyArg = if itm.NameKey then { Key = itm.NameKey } else itm.Name
                                            Remotes.TrophiesUpdated:FireClient(player, DataService.GetTrophies(player))
                                            Remotes.InventoryUpdated:FireClient(player, inv, {
                                                Key = "NewTrophyUnlocked",
                                                Args = { trophyArg },
                                            })
                                        end
                                    end
                                end

                                -- Проверка и выполнение ежедневных контрактов
                                local contractsData = DataService.GetContracts(player)
                                for _, contract in ipairs(ContractService.GetDailyContracts()) do
                                    if not contractsData.Completed[contract.Id] then
                                        local conditionMet = false
                                        if contract.Id == "LootValue1500" then
                                            conditionMet = inv.TotalValue >= contract.TargetAmount
                                        elseif contract.Id == "UnlockVault" then
                                            conditionMet = roundVaultUnlocked
                                        elseif contract.Id == "EscapeStreak2" then
                                            conditionMet = updatedStreak >= contract.TargetAmount
                                        elseif contract.Id == "ExtractFragile" then
                                            for _, item in ipairs(inv.Items) do
                                                if item.Fragile == true then
                                                    conditionMet = true
                                                    break
                                                end
                                            end
                                        end

                                        if conditionMet then
                                            local completed, reward = DataService.CheckAndCompleteContract(player, contract.Id, contract.TargetAmount)
                                            if completed then
                                                local titleArg = if contract.TitleKey then { Key = contract.TitleKey } else contract.Title
                                                Remotes.ContractsUpdated:FireClient(player, DataService.GetContracts(player))
                                                Remotes.InventoryUpdated:FireClient(player, inv, {
                                                    Key = "ContractCompletedNotice",
                                                    Args = { titleArg, reward },
                                                })
                                            end
                                        end
                                    end
                                end

                                -- Запись в еженедельный лидерборд
                                LeaderboardService.RecordPlayerCash(player.UserId, cash and cash.Value or 0)

                                -- Save the extraction outcome before showing the success summary.
                                -- If DataStore is temporarily unavailable, keep the in-memory reward
                                -- and retry a few times; autosave and PlayerRemoving remain fallbacks.
                                if DataService.IsPersistenceAvailable(player) then
                                    local saved = DataService.SavePlayerData(player)
                                    if not saved then
                                        warn(string.format(
                                            "[RoundController] Extraction reward save failed for %s; retrying.",
                                            player.Name
                                        ))
                                        Remotes.InventoryUpdated:FireClient(
                                            player,
                                            inv,
                                            { Key = "ExtractionSaveDelayed" }
                                        )

                                        task.spawn(function()
                                            for attempt = 1, 3 do
                                                task.wait(attempt * 2)
                                                if player.Parent ~= Players or not DataService.IsDataLoaded(player) then
                                                    return
                                                end
                                                if DataService.SavePlayerData(player) then
                                                    return
                                                end
                                            end
                                            warn(string.format(
                                                "[RoundController] Extraction reward for %s remains in memory; later autosave/final save may persist it.",
                                                player.Name
                                            ))
                                        end)
                                    end
                                end

                                if bonusPercent > 0 then
                                    Remotes.InventoryUpdated:FireClient(player, inv, {
                                        Key = "StreakBonusNotification",
                                        Args = { prevStreak, bonusPercent },
                                    })
                                end
                                if coopBonusPercent > 0 then
                                    Remotes.InventoryUpdated:FireClient(player, inv, {
                                        Key = "TeamBonusNotice",
                                        Args = { coopBonusPercent },
                                    })
                                end

                                local totalCash = (cash and cash.Value) or 0
                                local summaryBreakdown = {
                                    BaseLootValue = breakdown.BaseLootValue,
                                    StreakBonusPercent = breakdown.StreakBonusPercent,
                                    StreakPayout = breakdown.StreakPayout,
                                    CoopBonusPercent = breakdown.CoopBonusPercent,
                                    FinalPayout = breakdown.FinalPayout,
                                    TotalCash = totalCash,
                                }
                                Remotes.ShowRaidSummary:FireClient(player, true, payout, #inv.Items, totalCash, summaryBreakdown)
                                local currentLoadout = LoadoutService.GetActiveLoadout(player)
                                AnalyticsService.OnPlayerEscaped(player, payout, #inv.Items, currentLoadout.Id)
                                RaidCleanup.CleanupPlayerForExtraction(player, currentLoadout.WalkSpeed)
                                if player.Character and getHideoutSpawnFn then
                                    player.Character:PivotTo(getHideoutSpawnFn(player))
                                end
                            end
                        end
                    end

                    for player, _ in extractingPlayers do
                        if not inZone[player] then
                            extractingPlayers[player] = nil
                            Remotes.ExtractionProgress:FireClient(player, -1, false)
                        end
                    end

                    if not hasActivePlayers() then break end
                end
            end

            -- Завершение раунда: очистка временного состояния эвакуации и нокаута, сброс серии
            raidEpoch += 1
            extractingPlayers = {}
            activeLootPositions = {}
            roundVaultUnlocked = false
            for _, player in Players:GetPlayers() do
                if not raidParticipants[player] then continue end
                player:SetAttribute("RaidParticipant", false)
                GrappleService.endRaidPull(player, Remotes.GrappleEffect)
                CoopService.ClearDowned(player)
                RaidCleanup.StripPlayerRaidTools(player)
                player:SetAttribute("IsCrouched", false)
            end

            local escapedCount = 0
            local eliminatedCount = 0

            for _, player in Players:GetPlayers() do
                if not raidParticipants[player] then
                    continue
                end
                local inv = LootService.GetInventory(player)
                if inv and inv.Escaped then
                    escapedCount += 1
                elseif inv and not inv.Escaped then
                    eliminatedCount += 1
                    local leaderstats = player:FindFirstChild("leaderstats")
                    local cash = leaderstats and leaderstats:FindFirstChild("Cash") :: IntValue?
                    local streakStat = leaderstats and leaderstats:FindFirstChild("Streak") :: IntValue?
                    if streakStat then
                        local _, updatedStreak = RaidProgression.ApplyOutcome(
                            leaderstats and leaderstats:FindFirstChild("Raids") and (leaderstats:FindFirstChild("Raids") :: IntValue).Value or 0,
                            streakStat.Value,
                            false
                        )
                        streakStat.Value = updatedStreak
                        DataService.SavePlayerData(player)
                    end
                    Remotes.ShowRaidSummary:FireClient(player, false, 0, 0, (cash and cash.Value) or 0)
                    local curLoadout = LoadoutService.GetActiveLoadout(player)
                    local alreadyEliminated = isPlayerEliminatedFn and isPlayerEliminatedFn(player)
                    if not alreadyEliminated then
                        AnalyticsService.OnPlayerEliminated(player, "Timeout", curLoadout.Id)
                    end
                end
            end

            raidParticipants = {}

            AnalyticsService.OnRaidEnded(escapedCount, eliminatedCount, escapedCount + eliminatedCount)

            ReplayService.StopRecording()
            LearningGuardService.OnRaidFinished()

            RaidCleanup.CleanupWorld(ClearNightEvent)
            zone = nil
        end
    end)
end

return RoundController
