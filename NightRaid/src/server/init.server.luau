--!strict
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

Players.CharacterAutoLoads = false

local LootLogic = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("LootLogic"))
local RaidProgression = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("RaidProgression"))
local ContractService = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("ContractService"))
local HideoutDecoConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("HideoutDecoConfig"))
local PromptValidation = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("PromptValidation"))

local Remotes = require(script:WaitForChild("Remotes"))
local DataService = require(script:WaitForChild("DataService"))
local LootService = require(script:WaitForChild("LootService"))
local MapBuilder = require(script:WaitForChild("MapBuilder"))
local LoadoutService = require(script:WaitForChild("LoadoutService"))
local UpgradeService = require(script:WaitForChild("UpgradeService"))
local GuardAI = require(script:WaitForChild("GuardAI"))
local RoundController = require(script:WaitForChild("RoundController"))
local HideoutBuilder = require(script:WaitForChild("HideoutBuilder"))
local AnalyticsService = require(script:WaitForChild("AnalyticsService"))
local CoopService = require(script:WaitForChild("CoopService"))
local ReplayService = require(script:WaitForChild("ReplayService"))
local CosmeticsService = require(script:WaitForChild("CosmeticsService"))
local LeaderboardService = require(script:WaitForChild("LeaderboardService"))
local RaidCleanup = require(script:WaitForChild("RaidCleanup"))

-- Инициализация систем
UpgradeService.Init()
CosmeticsService.Init()
RoundController.InitFacility()

-- Убежища и элиминации
local playerHideouts: { [Player]: { Model: Model, SpawnCFrame: CFrame, Data: any } } = {}
local playerHideoutSlots: { [Player]: number } = {}
local hideoutSlotOwners: { [number]: Player? } = {}
local eliminatedPlayers: { [Player]: boolean } = {}
-- Character instances are short-lived; weak keys avoid retaining every respawn forever.
local handledDeathCharacters: { [Model]: boolean } = setmetatable({}, { __mode = "k" })
local remoteActionTimes: { [Player]: { [string]: number } } = {}
local playerSmokeCharges: { [Player]: number } = {}

local existingSmokes = workspace:FindFirstChild("Smokes")
local smokesContainer: Folder
if existingSmokes and existingSmokes:IsA("Folder") then
    smokesContainer = existingSmokes
else
    local folder = Instance.new("Folder")
    folder.Name = "Smokes"
    folder.Parent = workspace
    smokesContainer = folder
end

local function loadCharacterForPlayer(player: Player)
    if player.Parent == Players then
        local success, err = pcall(function()
            player:LoadCharacterAsync()
        end)
        if not success then
            pcall(function()
                (player :: any):LoadCharacter()
            end)
            if err then
                warn(string.format("[Raid] Предупреждение спавна для %s: %s", player.Name, tostring(err)))
            end
        end
    end
end

local function isFiniteVector3(v: any): boolean
    return typeof(v) == "Vector3"
        and v.X == v.X and math.abs(v.X) < 100000
        and v.Y == v.Y and math.abs(v.Y) < 100000
        and v.Z == v.Z and math.abs(v.Z) < 100000
end

local function canPerformAction(player: Player, actionName: string, cooldown: number): boolean
    local now = os.clock()
    local actions = remoteActionTimes[player]
    if not actions then
        actions = {}
        remoteActionTimes[player] = actions
    end

    local lastAction = actions[actionName]
    if lastAction and now - lastAction < cooldown then
        return false
    end

    actions[actionName] = now
    return true
end

local function isPlayerEliminated(player: Player): boolean
    return eliminatedPlayers[player] == true
end

local function isPlayerEscaped(player: Player): boolean
    local inv = LootService.GetInventory(player)
    return inv ~= nil and inv.Escaped == true
end

local function canTriggerHideoutPrompt(owner: Player, triggeringPlayer: Player, prompt: ProximityPrompt): boolean
    if triggeringPlayer ~= owner then
        return false
    end
    if owner.Parent ~= Players then
        return false
    end
    local char = owner.Character
    local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    if not hrp or not hum or hum.Health <= 0 then
        return false
    end
    local promptParent = prompt.Parent
    if not promptParent or not promptParent:IsA("BasePart") then
        return false
    end
    local distance = (hrp.Position - promptParent.Position).Magnitude
    return PromptValidation.IsWithinPromptRange(distance, prompt.MaxActivationDistance)
end

local function getEffectiveMaxWeight(player: Player): number
    local loadout = LoadoutService.GetActiveLoadout(player)
    local upg = DataService.GetUpgrades(player)
    return LootLogic.GetEffectiveMaxWeight(loadout.MaxWeight, upg.Pockets)
end

local function getHideoutSpawn(player: Player): CFrame
    local hideout = playerHideouts[player]
    return hideout and hideout.SpawnCFrame or CFrame.new(0, 123, 0)
end

-- Внедрение зависимостей в сервисы
LootService.SetDependencies({
    GetEffectiveMaxWeight = getEffectiveMaxWeight,
    GetActiveLoadout = function(player: Player) return LoadoutService.GetActiveLoadout(player) end,
    IsPlayerEliminated = isPlayerEliminated,
    IsPlayerDowned = function(player: Player) return CoopService.IsDowned(player) end,
    IsRaidParticipant = RoundController.IsRaidParticipant,
})

MapBuilder.SetDependencies({
    IsRaidParticipant = RoundController.IsRaidParticipant,
    IsPlayerEliminated = isPlayerEliminated,
    IsPlayerDowned = function(player: Player) return CoopService.IsDowned(player) end,
    IsPlayerEscaped = isPlayerEscaped,
})

local applyPlayerDamageFn: ((humanoid: Humanoid, damage: number) -> ())?

GuardAI.SetDependencies({
    IsPlayerEliminated = isPlayerEliminated,
    GetActiveNightEvent = function() return RoundController.GetActiveNightEvent() end,
    ApplyPlayerDamage = function(humanoid: Humanoid, damage: number)
        if applyPlayerDamageFn then
            applyPlayerDamageFn(humanoid, damage)
        else
            humanoid:TakeDamage(damage)
        end
    end,
})

RoundController.SetDependencies({
    IsPlayerEliminated = isPlayerEliminated,
    ResetPlayerForRound = function(player: Player)
        CoopService.ClearDowned(player)
        RaidCleanup.StripPlayerRaidTools(player)
        player:SetAttribute("IsCrouched", false)
        eliminatedPlayers[player] = false
        player:SetAttribute("Eliminated", false)
        LootService.ResetForRound(player)
        local curLoadout = LoadoutService.GetActiveLoadout(player)
        LoadoutService.ApplyLoadout(player, curLoadout)

        local upg = DataService.GetUpgrades(player)
        playerSmokeCharges[player] = 1 + (upg.SmokeStarter or 0)

        local character = player.Character
        local humanoid = character and character:FindFirstChildOfClass("Humanoid")
        if not humanoid or humanoid.Health <= 0 then
            loadCharacterForPlayer(player)
        else
            humanoid.Health = humanoid.MaxHealth
            humanoid.AutoRotate = true
        end
    end,
    GetHideoutSpawn = getHideoutSpawn,
    ApplyPlayerDamage = function(humanoid: Humanoid, damage: number)
        if applyPlayerDamageFn then
            applyPlayerDamageFn(humanoid, damage)
        else
            humanoid:TakeDamage(damage)
        end
    end,
})

local function AllocateHideoutSlot(player: Player): number
    for slot = 1, math.max(Players.MaxPlayers, 1) do
        if not hideoutSlotOwners[slot] then
            hideoutSlotOwners[slot] = player
            playerHideoutSlots[player] = slot
            return slot
        end
    end
    local slot = Players.MaxPlayers + 1
    while hideoutSlotOwners[slot] do slot += 1 end
    hideoutSlotOwners[slot] = player
    playerHideoutSlots[player] = slot
    return slot
end

local function handlePlayerElimination(player: Player, hrpPosition: Vector3)
    local character = player.Character
    if character and handledDeathCharacters[character] then return end
    if character then
        -- Mark before changing Health: the resulting Died event must not schedule
        -- a second respawn for the same character.
        handledDeathCharacters[character] = true
        local humanoid = character:FindFirstChildOfClass("Humanoid")
        if humanoid and humanoid.Health > 0 then
            humanoid.Health = 0
        end
    end

    local phase = Remotes.CurrentPhase.Value
    local raidIsActive = RaidProgression.ShouldEliminate(phase)
    if raidIsActive then
        eliminatedPlayers[player] = true
        player:SetAttribute("Eliminated", true)
        local curLoadout = LoadoutService.GetActiveLoadout(player)
        AnalyticsService.OnPlayerEliminated(player, "GuardOrHazard", curLoadout.Id)
    end

    RaidCleanup.CleanupPlayerForElimination(player)

    local inv = LootService.GetInventory(player)
    local shouldDrop = inv and RaidProgression.ShouldDropLoot(phase, inv.Escaped, #inv.Items) or false
    LootService.HandlePlayerDeath(player, hrpPosition, shouldDrop)

    task.delay(2, function()
        if player.Parent == Players then
            loadCharacterForPlayer(player)
        end
    end)
end

CoopService.SetDependencies({
    IsPlayerEliminated = isPlayerEliminated,
    OnPlayerFullyDied = function(player: Player)
        local char = player.Character
        local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
        local pos = hrp and hrp.Position or Vector3.zero
        handlePlayerElimination(player, pos)
    end,
    GetPlayerRole = function(player: Player)
        local loadout = LoadoutService.GetActiveLoadout(player)
        return loadout.Role or "Default"
    end,
    RestorePlayerSpeed = function(player: Player)
        local inv = LootService.GetInventory(player)
        local curLoadout = LoadoutService.GetActiveLoadout(player)
        local effMaxWeight = getEffectiveMaxWeight(player)
        local char = player.Character
        local hum = char and char:FindFirstChildOfClass("Humanoid")
        if hum then
            hum.WalkSpeed = LootLogic.CalculateWalkSpeed(
                inv and inv.TotalWeight or 0,
                effMaxWeight,
                curLoadout.WalkSpeed,
                8
            )
        end
    end,
    IsRaidParticipant = RoundController.IsRaidParticipant,
    IsPlayerEscaped = isPlayerEscaped,
})

-- Единственная точка обработки урона от NPC по игрокам.
-- Смертельный удар сначала переводит персонажа в состояние Downed,
-- не позволяя Humanoid перейти в необратимое состояние Dead.
applyPlayerDamageFn = function(humanoid: Humanoid, damage: number)
    if damage <= 0 or humanoid.Health <= 0 then return end
    local character = humanoid.Parent
    if not character or not character:IsA("Model") then return end
    local player = Players:GetPlayerFromCharacter(character)
    if not player or player.Parent ~= Players or isPlayerEliminated(player) then return end

    local inventory = LootService.GetInventory(player)
    local phase = Remotes.CurrentPhase.Value
    local inRaid = RaidProgression.ShouldEliminate(phase) and not (inventory and inventory.Escaped)

    if inRaid and CoopService.IsDowned(player) then
        local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
        local position = root and root.Position or Vector3.zero
        CoopService.ClearDowned(player)
        handlePlayerElimination(player, position)
        return
    end

    if inRaid and humanoid.Health - damage <= 0 then
        CoopService.DownPlayer(player)
        if not CoopService.IsDowned(player) then
            -- Fail safely if the character cannot enter the downed state.
            humanoid:TakeDamage(damage)
        end
        return
    end

    humanoid:TakeDamage(damage)
end

local function InitPlayer(player: Player)
    if not DataService.LoadPlayerData(player) then
        player:Kick("Your data could not be loaded safely. Please rejoin in a moment.")
        return
    end

    local slot = AllocateHideoutSlot(player)
    local hideoutData = DataService.GetHideoutData(player)
    local buildPayload = {
        Version = hideoutData.Version,
        Level = hideoutData.Level,
        Trophies = DataService.GetTrophies(player),
        Decos = DataService.GetHideoutDecos(player),
    }
    local hideoutModel, spawnCFrame, dealerPrompt, stationPrompts = HideoutBuilder.Build(player.UserId, slot, buildPayload)

    playerHideouts[player] = {
        Model = hideoutModel,
        SpawnCFrame = spawnCFrame,
        Data = hideoutData,
    }

    dealerPrompt.Triggered:Connect(function(triggeringPlayer: Player)
        if not canTriggerHideoutPrompt(player, triggeringPlayer, dealerPrompt) then return end
        local upg = DataService.GetUpgrades(player)
        Remotes.UpgradesUpdated:FireClient(player, upg, true)
    end)

    for stationName, stationPrompt in stationPrompts :: { [string]: ProximityPrompt } do
        stationPrompt.Triggered:Connect(function(triggeringPlayer: Player)
            if not canTriggerHideoutPrompt(player, triggeringPlayer, stationPrompt) then return end
            Remotes.OpenHideoutStation:FireClient(player, stationName)
        end)
    end

    local joinedDuringRaid = RaidProgression.ShouldEliminateOnJoin(Remotes.CurrentPhase.Value)
    eliminatedPlayers[player] = joinedDuringRaid
    player:SetAttribute("Eliminated", joinedDuringRaid)

    local upg = DataService.GetUpgrades(player)
    playerSmokeCharges[player] = if joinedDuringRaid then 0 else (1 + (upg.SmokeStarter or 0))

    LootService.InitPlayer(player)
    LoadoutService.InitPlayer(player)

    Remotes.CosmeticsUpdated:FireClient(player, DataService.GetCosmetics(player))
    Remotes.TrophiesUpdated:FireClient(player, DataService.GetTrophies(player))
    Remotes.ContractsUpdated:FireClient(player, DataService.GetContracts(player))
    Remotes.HideoutDecoUpdated:FireClient(player, DataService.GetHideoutDecos(player))

    player.CharacterAdded:Connect(function(char: Model)
        task.wait(0.2)
        CosmeticsService.ApplyCosmetics(player)
        if RaidProgression.ShouldSpawnInHideout(Remotes.CurrentPhase.Value, eliminatedPlayers[player] == true) then
            char:PivotTo(getHideoutSpawn(player))
        else
            char:PivotTo(CFrame.new(0, 3, -65))
        end

        local hum = char:WaitForChild("Humanoid") :: Humanoid
        local hrp = char:WaitForChild("HumanoidRootPart") :: BasePart
        hum.BreakJointsOnDeath = false
        local activeLoadout = LoadoutService.GetActiveLoadout(player)
        hum.WalkSpeed = activeLoadout.WalkSpeed

        hum.Died:Connect(function()
            -- A server-side elimination already owns this character's respawn.
            if handledDeathCharacters[char] then return end

            if CoopService.IsDowned(player) then
                CoopService.ClearDowned(player)
            end

            local phase = Remotes.CurrentPhase.Value
            local raidIsActive = RaidProgression.ShouldEliminate(phase)
            local inv = LootService.GetInventory(player)
            local isEscaped = inv and inv.Escaped

            -- Если смерть произошла вне рейда (в лобби, после побега или при повторном падении на базе)
            if not raidIsActive or isEscaped or eliminatedPlayers[player] then
                task.delay(2, function()
                    if player.Parent == Players then
                        loadCharacterForPlayer(player)
                    end
                end)
                return
            end

            -- Смерть в рейде (сброс персонажа через меню или падение в бездну)
            handlePlayerElimination(player, hrp.Position)
        end)

        local fallY = 0
        local inFreefall = false

        hum.StateChanged:Connect(function(_, new)
            if new == Enum.HumanoidStateType.Freefall then
                fallY = hrp.Position.Y
                inFreefall = true
            elseif new == Enum.HumanoidStateType.Landed and inFreefall then
                inFreefall = false
                local dropped = fallY - hrp.Position.Y
                LootService.HandleFallDamage(player, dropped)
            end
        end)
    end)

    task.spawn(loadCharacterForPlayer, player)
end

-- Наблюдение за рейдом из убежища
Remotes.GetRaidStatus.OnServerInvoke = function(requestingPlayer: Player)
    local hideout = playerHideouts[requestingPlayer]
    local character = requestingPlayer.Character
    local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
    local commandZone = hideout and hideout.Model and hideout.Model:FindFirstChild("Command")
    local commandConsole = commandZone and commandZone:FindFirstChild("MainStation") :: BasePart?

    if not hideout or not hideout.Model or not hideout.Model.Parent
        or not root or not commandConsole
        or (root.Position - commandConsole.Position).Magnitude > 18 then
        return {}
    end

    local result = {}
    local phase = Remotes.CurrentPhase.Value
    for _, targetPlayer in Players:GetPlayers() do
        if targetPlayer ~= requestingPlayer then
            local inventory = LootService.GetInventory(targetPlayer)
            local targetChar = targetPlayer.Character
            local humanoid = targetChar and targetChar:FindFirstChildOfClass("Humanoid")
            local isAlive = humanoid ~= nil and humanoid.Health > 0
            local escaped = inventory ~= nil and inventory.Escaped == true
            local statusKey = "StatusWaiting"
            local canSpectate = false

            if escaped then
                statusKey = "StatusEscaped"
            elseif phase == "LootPhase" or phase == "ExtractionPhase" then
                if isAlive then
                    statusKey = "StatusInRaid"
                    canSpectate = true
                else
                    statusKey = "StatusEliminated"
                end
            end

            table.insert(result, {
                UserId = targetPlayer.UserId,
                DisplayName = targetPlayer.DisplayName,
                Status = statusKey,
                StatusKey = statusKey,
                CanSpectate = canSpectate,
            })
        end
    end

    table.sort(result, function(a, b) return a.DisplayName < b.DisplayName end)
    return result
end

Remotes.GetRaidReplay.OnServerInvoke = function(player: Player)
    return ReplayService.GetReplayDataForPlayer(player.UserId)
end

Remotes.GetDailyContracts.OnServerInvoke = function(player: Player)
    local contracts = ContractService.GetDailyContracts()
    local playerData = DataService.GetContracts(player)
    return {
        Contracts = contracts,
        Completed = playerData.Completed,
        Progress = playerData.Progress,
    }
end

Remotes.GetLeaderboard.OnServerInvoke = function(player: Player)
    if not canPerformAction(player, "GetLeaderboard", 2.0) then
        return LeaderboardService.GetCachedTopPlayers()
    end
    return LeaderboardService.GetTopPlayers()
end

-- Действия игрока: Тайзер, Дым, Шум
Remotes.FireTaser.OnServerEvent:Connect(function(player: Player, targetPos: any)
    local phase = Remotes.CurrentPhase.Value
    if (phase ~= "LootPhase" and phase ~= "ExtractionPhase") or eliminatedPlayers[player] or CoopService.IsDowned(player) then return end
    if not isFiniteVector3(targetPos) then return end
    if not canPerformAction(player, "FireTaser", 1.0) then return end

    local char = player.Character
    if not char then return end
    local hrp = char:FindFirstChild("HumanoidRootPart") :: BasePart?
    local humanoid = char:FindFirstChildOfClass("Humanoid")
    local tool = char:FindFirstChild("Taser")
    if not hrp or not humanoid or humanoid.Health <= 0 or not tool then return end

    local direction = targetPos - hrp.Position
    if direction.Magnitude < 1 or direction.Magnitude > 50 then return end

    local rayParams = RaycastParams.new()
    rayParams.FilterType = Enum.RaycastFilterType.Exclude
    rayParams.FilterDescendantsInstances = { char :: Instance }
    local hit = workspace:Raycast(hrp.Position, direction, rayParams)

    local stunnedTarget = false
    if hit and hit.Instance then
        local guard = workspace:FindFirstChild("GuardNPC")
        if guard and guard.PrimaryPart and hit.Instance:IsDescendantOf(guard) then
            stunnedTarget = true
        else
            local securityFolder = workspace:FindFirstChild("SecurityEntities")
            if securityFolder then
                for _, entity in securityFolder:GetChildren() do
                    if entity.Name == "PatrolDog" and hit.Instance:IsDescendantOf(entity) then
                        stunnedTarget = true
                        break
                    end
                end
            end
        end
    end

    if stunnedTarget then
        GuardAI.Stun(5.0)
        local inv = LootService.GetInventory(player)
        if inv then
            Remotes.InventoryUpdated:FireClient(player, inv, { Key = "TaserStunSuccess" })
        end
    end

    tool:Destroy()
end)

Remotes.ThrowSmoke.OnServerEvent:Connect(function(player: Player)
    local phase = Remotes.CurrentPhase.Value
    if player.Parent ~= Players or (phase ~= "LootPhase" and phase ~= "ExtractionPhase") then return end
    if eliminatedPlayers[player] or CoopService.IsDowned(player) then return end

    -- Validate the character before consuming a charge or starting cooldown.
    local char = player.Character
    local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
    local humanoid = char and char:FindFirstChildOfClass("Humanoid")
    if not hrp or not humanoid or humanoid.Health <= 0 then return end

    local charges = playerSmokeCharges[player] or 0
    if charges <= 0 then
        local inv = LootService.GetInventory(player)
        if inv then
            Remotes.InventoryUpdated:FireClient(player, inv, { Key = "OutOfSmokeCharges" })
        end
        return
    end

    if not canPerformAction(player, "ThrowSmoke", 10.0) then return end

    local spawnPos = hrp.Position + hrp.CFrame.LookVector * 10
    local smokeCloud = Instance.new("Part")
    smokeCloud.Name = "SmokeCloud"
    smokeCloud.Shape = Enum.PartType.Ball
    smokeCloud.Size = Vector3.new(24, 18, 24)
    smokeCloud.Position = spawnPos
    smokeCloud.Anchored = true
    smokeCloud.CanCollide = false
    smokeCloud.Material = Enum.Material.ForceField
    smokeCloud.Color = Color3.fromRGB(180, 180, 180)
    smokeCloud.Transparency = 0.35
    smokeCloud.CastShadow = false
    smokeCloud.Parent = smokesContainer
    playerSmokeCharges[player] = charges - 1

    task.delay(7.0, function()
        if smokeCloud and smokeCloud.Parent then smokeCloud:Destroy() end
    end)
end)

Remotes.MakeNoise.OnServerEvent:Connect(function(player: Player)
    local phase = Remotes.CurrentPhase.Value
    if (phase ~= "LootPhase" and phase ~= "ExtractionPhase") or eliminatedPlayers[player] or CoopService.IsDowned(player) then return end
    if not canPerformAction(player, "MakeNoise", 0.75) then return end

    local char = player.Character
    local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
    local humanoid = char and char:FindFirstChildOfClass("Humanoid")
    if not hrp or not humanoid or humanoid.Health <= 0 then return end

    GuardAI.RegisterNoise(hrp.Position, 40)
end)

Remotes.ToggleCrouch.OnServerEvent:Connect(function(player: Player, isCrouched: any)
    if typeof(isCrouched) ~= "boolean" then return end
    local phase = Remotes.CurrentPhase.Value
    if phase ~= "LootPhase" and phase ~= "ExtractionPhase" then return end
    if player.Parent ~= Players or eliminatedPlayers[player] or CoopService.IsDowned(player) then return end

    local char = player.Character
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    if not hum or hum.Health <= 0 then return end
    if not canPerformAction(player, "ToggleCrouch", 0.15) then return end

    player:SetAttribute("IsCrouched", isCrouched)
    local inv = LootService.GetInventory(player)
    local curLoadout = LoadoutService.GetActiveLoadout(player)
    local effMaxWeight = getEffectiveMaxWeight(player)
    local baseSpeed = LootLogic.CalculateWalkSpeed(
        inv and inv.TotalWeight or 0,
        effMaxWeight,
        curLoadout.WalkSpeed,
        8
    )
    hum.WalkSpeed = if isCrouched then math.max(6, math.floor(baseSpeed * 0.55)) else baseSpeed
end)

Remotes.RadioPing.OnServerEvent:Connect(function(player: Player, pingPos: any, pingType: any)
    local phase = Remotes.CurrentPhase.Value
    if phase ~= "LootPhase" and phase ~= "ExtractionPhase" then return end
    if player.Parent ~= Players or eliminatedPlayers[player] or CoopService.IsDowned(player) then return end
    if not isFiniteVector3(pingPos) or pingType ~= "Danger" then return end

    local char = player.Character
    local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
    local humanoid = char and char:FindFirstChildOfClass("Humanoid")
    if not hrp or not humanoid or humanoid.Health <= 0 then return end
    if (hrp.Position - pingPos).Magnitude > 250 then return end
    if not canPerformAction(player, "RadioPing", 1.5) then return end

    Remotes.RadioPing:FireAllClients(player, pingPos, pingType)
end)

Remotes.GrappleEffect.OnServerEvent:Connect(function(player: Player, targetPos: any, isActive: any)
    if typeof(isActive) ~= "boolean" then return end
    if player.Parent ~= Players then return end

    local phase = Remotes.CurrentPhase.Value
    if phase ~= "LootPhase" and phase ~= "ExtractionPhase" then return end
    if eliminatedPlayers[player] or CoopService.IsDowned(player) then return end

    local char = player.Character
    local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
    local humanoid = char and char:FindFirstChildOfClass("Humanoid")
    if not hrp or not humanoid or humanoid.Health <= 0 then return end

    -- The grapple is cosmetic replication; rate-limit both start and stop
    -- messages so a client cannot flood every other player's client.
    if not canPerformAction(player, "GrappleEffect", 0.15) then return end

    if isActive then
        if not isFiniteVector3(targetPos) then return end

        local curLoadout = LoadoutService.GetActiveLoadout(player)
        local maxDist = (curLoadout.GrappleDistance or 150) + 15
        if (hrp.Position - targetPos).Magnitude > maxDist then return end

        Remotes.GrappleEffect:FireAllClients(player, targetPos, true)
    else
        Remotes.GrappleEffect:FireAllClients(player, Vector3.zero, false)
    end
end)

-- Revive is handled server-side via CoopService ProximityPrompt hold validation;
-- reject direct client RevivePlayer remote triggers to prevent hold-duration bypass.
Remotes.RevivePlayer.OnServerEvent:Connect(function(player: Player, _targetPlayer: any)
    warn(string.format("[Security] Rejected direct RevivePlayer remote call from %s", player.Name))
end)

Remotes.HideoutDecoUpdated.OnServerEvent:Connect(function(player: Player)
    if player.Parent ~= Players or not DataService.IsDataLoaded(player) then return end
    if not canPerformAction(player, "SyncHideoutDeco", 1.0) then return end
    Remotes.HideoutDecoUpdated:FireClient(player, DataService.GetHideoutDecos(player))
end)

Remotes.BuyHideoutDeco.OnServerEvent:Connect(function(player: Player, decoId: any)
    if typeof(decoId) ~= "string" or #decoId > 32 then return end
    if player.Parent ~= Players or Remotes.CurrentPhase.Value ~= "LobbyPhase" then return end
    if eliminatedPlayers[player] or CoopService.IsDowned(player) then return end
    if not canPerformAction(player, "BuyHideoutDeco", 0.5) then return end

    local hideout = playerHideouts[player]
    local char = player.Character
    local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
    local humanoid = char and char:FindFirstChildOfClass("Humanoid")
    local counter = hideout and hideout.Model:FindFirstChild("DealerCounter", true)
    if not hrp or not humanoid or humanoid.Health <= 0 or not counter or not counter:IsA("BasePart") then return end
    if (hrp.Position - counter.Position).Magnitude > 15 then return end

    local decoItem = HideoutDecoConfig.GetItem(decoId)
    local price = decoItem and decoItem.Cost
    if not price then return end
    if not DataService.TryAcquirePurchaseLock(player) then return end

    local leaderstats = player:FindFirstChild("leaderstats")
    local cash = leaderstats and leaderstats:FindFirstChild("Cash") :: IntValue?
    if not cash or cash.Value < price then
        DataService.ReleasePurchaseLock(player)
        return
    end

    local currentDecos = DataService.GetHideoutDecos(player)
    local canBuy, newCash = HideoutDecoConfig.CanPurchase(cash.Value, currentDecos, decoId)
    if not canBuy then
        DataService.ReleasePurchaseLock(player)
        return
    end

    local previousCash = cash.Value
    local previousDecos = table.clone(currentDecos)
    local unlocked = DataService.UnlockHideoutDeco(player, decoId)
    if unlocked then
        cash.Value = newCash
        if DataService.IsPersistenceAvailable(player) and not DataService.SavePlayerData(player, true) then
            cash.Value = previousCash
            DataService.SetHideoutDecos(player, previousDecos)
            Remotes.HideoutDecoUpdated:FireClient(player, previousDecos)
            Remotes.InventoryUpdated:FireClient(
                player,
                {},
                { Key = "SavePurchaseFailed" }
            )
            DataService.ReleasePurchaseLock(player)
            return
        end

        local updatedDecos = DataService.GetHideoutDecos(player)
        HideoutBuilder.UpdateDecos(player.UserId, updatedDecos)
        Remotes.HideoutDecoUpdated:FireClient(player, updatedDecos)
    end

    DataService.ReleasePurchaseLock(player)
end)

-- Подключение игроков
Players.PlayerAdded:Connect(InitPlayer)
Players.PlayerRemoving:Connect(function(player: Player)
    -- Если игрок вышел во время рейда с лутом, дропаем его на месте выхода для напарников
    local phase = Remotes.CurrentPhase.Value
    local inv = LootService.GetInventory(player)
    if inv and not isPlayerEliminated(player) and RaidProgression.ShouldDropLoot(phase, inv.Escaped, #inv.Items) then
        local char = player.Character
        local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
        local pos = hrp and hrp.Position or Vector3.new(0, 3, 0)
        LootService.HandlePlayerDeath(player, pos, true)
    end

    RoundController.OnPlayerRemoving(player)
    CoopService.ClearDowned(player)
    RaidCleanup.StripPlayerRaidTools(player)
    DataService.RemovePlayer(player)

    local hideout = playerHideouts[player]
    if hideout and hideout.Model then hideout.Model:Destroy() end

    local slot = playerHideoutSlots[player]
    if slot then hideoutSlotOwners[slot] = nil end

    playerHideouts[player] = nil
    playerHideoutSlots[player] = nil
    eliminatedPlayers[player] = nil
    remoteActionTimes[player] = nil
    playerSmokeCharges[player] = nil

    LootService.RemovePlayer(player)
    LoadoutService.RemovePlayer(player)
end)

for _, p in Players:GetPlayers() do
    InitPlayer(p)
end

-- Корректное завершение работы сервера
game:BindToClose(function()
    AnalyticsService.Flush()
    local deadline = os.clock() + 25
    local playersToSave = Players:GetPlayers()
    local pending = #playersToSave

    for _, player in playersToSave do
        task.spawn(function()
            if DataService.WaitForPurchaseCompletion(player) then
                DataService.SavePlayerData(player)
            else
                warn(string.format("[Server] Skipping shutdown save for %s because a purchase is still active.", player.Name))
            end
            pending -= 1
        end)
    end

    while pending > 0 and os.clock() < deadline do
        task.wait(0.1)
    end
    DataService.WaitForAllPendingRemovals(deadline)
end)

-- Запуск игрового цикла
RoundController.StartGameLoop()

print("[СЕРВЕР]: Инициализация завершена. Модульная архитектура активна.")
