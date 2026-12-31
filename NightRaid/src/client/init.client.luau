--!strict
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local ContextActionService = game:GetService("ContextActionService")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local GuiService = game:GetService("GuiService")
local TEST_MODE = RunService:IsStudio()

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local LootLogic = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("LootLogic"))
local Locale = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Locale"))
local CosmeticsConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("CosmeticsConfig"))
local ReplayLogic = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("ReplayLogic"))
local HideoutDecoConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("HideoutDecoConfig"))

local player = Players.LocalPlayer

-- ==========================================
-- БЕЗОПАСНОЕ ПОДКЛЮЧЕНИЕ К NETWORK
-- ==========================================
local networkFolder = ReplicatedStorage:WaitForChild("Network", 10)
if not networkFolder then
    warn("[Client Error]: Network folder not found!")
    return
end

local currentPhaseValue = networkFolder:WaitForChild("CurrentPhase") :: StringValue
-- The phase and the server's spawn transform can arrive on different frames.
-- Reorient the normal camera once, preserving zoom and subsequent player input.
currentPhaseValue.Changed:Connect(function(phase)
    if phase ~= "LootPhase" then return end
    local deadline = os.clock() + 2
    repeat
        RunService.PreRender:Wait()
        if currentPhaseValue.Value ~= "LootPhase" then return end
        local char = player.Character
        local root = char and char:FindFirstChild("HumanoidRootPart")
        local map = workspace:FindFirstChild("HeistFacility")
        if map and map:HasTag("WarehouseSlice") and root and root:IsA("BasePart")
            and player:GetAttribute("RaidParticipant") and math.abs(root.Position.Z + 135) < 6
            and math.abs(root.Position.X) < 12 then
            local camera = workspace.CurrentCamera
            if not camera or camera.CameraType ~= Enum.CameraType.Custom then return end
            local focus = root.Position + Vector3.new(0, 1.5, 0)
            local direction = (Vector3.new(0, 1, -120) - focus).Unit
            local zoom = math.min((camera.CFrame.Position - camera.Focus.Position).Magnitude, 11)
            camera.CFrame = CFrame.lookAlong(focus - direction * zoom, direction)
            return
        end
    until os.clock() > deadline
end)
local stateChangedEvent = networkFolder:WaitForChild("StateChanged") :: RemoteEvent
local inventoryUpdatedEvent = networkFolder:WaitForChild("InventoryUpdated") :: RemoteEvent
local extractionProgressEvent = networkFolder:WaitForChild("ExtractionProgress") :: RemoteEvent
local dropItemEvent = networkFolder:WaitForChild("DropItem") :: RemoteEvent
local selectLoadoutEvent = networkFolder:WaitForChild("SelectLoadout") :: RemoteEvent
local loadoutsUpdatedEvent = networkFolder:WaitForChild("LoadoutsUpdated") :: RemoteEvent
local getOwnedLoadoutsFunction = networkFolder:WaitForChild("GetOwnedLoadouts") :: RemoteFunction
local loadoutAppliedEvent = networkFolder:WaitForChild("LoadoutApplied") :: RemoteEvent
local raidSummaryEvent = networkFolder:WaitForChild("ShowRaidSummary") :: RemoteEvent
local throwSmokeEvent = networkFolder:WaitForChild("ThrowSmoke") :: RemoteEvent
local fireTaserEvent = networkFolder:WaitForChild("FireTaser") :: RemoteEvent
local buyUpgradeEvent = networkFolder:WaitForChild("BuyUpgrade") :: RemoteEvent
local upgradesUpdatedEvent = networkFolder:WaitForChild("UpgradesUpdated") :: RemoteEvent
local openHideoutStationEvent = networkFolder:WaitForChild("OpenHideoutStation") :: RemoteEvent
local nightEventEvent = networkFolder:WaitForChild("NightEvent") :: RemoteEvent
local currentNightEventValue = networkFolder:WaitForChild("CurrentNightEvent") :: StringValue
local getRaidStatusFunction = networkFolder:WaitForChild("GetRaidStatus") :: RemoteFunction
local getRaidReplayFunction = networkFolder:WaitForChild("GetRaidReplay") :: RemoteFunction
local startRaidEvent = networkFolder:WaitForChild("StartRaid") :: RemoteEvent
local alertLevelChangedEvent = networkFolder:WaitForChild("AlertLevelChanged") :: RemoteEvent
local playerDownedStateEvent = networkFolder:WaitForChild("PlayerDownedState") :: RemoteEvent
local toggleCrouchEvent = networkFolder:WaitForChild("ToggleCrouch") :: RemoteEvent
local buyCosmeticEvent = networkFolder:WaitForChild("BuyCosmetic") :: RemoteEvent
local equipCosmeticEvent = networkFolder:WaitForChild("EquipCosmetic") :: RemoteEvent
local cosmeticsUpdatedEvent = networkFolder:WaitForChild("CosmeticsUpdated") :: RemoteEvent
local trophiesUpdatedEvent = networkFolder:WaitForChild("TrophiesUpdated") :: RemoteEvent
local radioPingEvent = networkFolder:WaitForChild("RadioPing") :: RemoteEvent
local grappleEffectEvent = networkFolder:WaitForChild("GrappleEffect") :: RemoteEvent
local contractsUpdatedEvent = networkFolder:WaitForChild("ContractsUpdated") :: RemoteEvent
local hideoutDecoUpdatedEvent = networkFolder:WaitForChild("HideoutDecoUpdated") :: RemoteEvent
local buyHideoutDecoEvent = networkFolder:WaitForChild("BuyHideoutDeco") :: RemoteEvent
local getDailyContractsFunction = networkFolder:WaitForChild("GetDailyContracts") :: RemoteFunction
local getLeaderboardFunction = networkFolder:WaitForChild("GetLeaderboard") :: RemoteFunction

local currentInventoryData = { TotalValue = 0, TotalWeight = 0, Items = {} }
local currentLoadout = Config.Loadouts[1]
local ownedLoadouts: { [string]: boolean } = { Default = true }
local currentUpgrades = { Pockets = 0, SmokeStarter = 0, Battery = 0 }

-- ==========================================
-- ЗВУКИ (SFX С ПРЕДЗАГРУЗКОЙ И ПРИВЯЗКОЙ К КАМЕРЕ)
-- ==========================================
local ContentProvider = game:GetService("ContentProvider")
local soundCacheFolder = Instance.new("Folder")
soundCacheFolder.Name = "SoundCache"
soundCacheFolder.Parent = workspace.CurrentCamera

local soundTemplates: { [string]: Sound } = {}
local SFX_CONFIG: { [string]: { Id: string, Speed: number, Volume: number } } = {
    Grapple = { Id = "rbxassetid://9120972321", Speed = 1.3, Volume = 1.2 },
    Alarm = { Id = "rbxassetid://9119661709", Speed = 0.9, Volume = 1.5 },
    Pickup = { Id = "rbxassetid://9116394545", Speed = 1.2, Volume = 1.4 },
    Smoke = { Id = "rbxassetid://15675021174", Speed = 1.1, Volume = 1.1 },
    Heartbeat = { Id = "rbxassetid://1841124374", Speed = 0.8, Volume = 1.3 },
    RadioChirp = { Id = "rbxassetid://6667292683", Speed = 1.4, Volume = 1.3 },
    CrouchStep = { Id = "rbxassetid://9114785786", Speed = 1.5, Volume = 0.75 },
    TaserZap = { Id = "rbxassetid://9116275998", Speed = 1.2, Volume = 1.4 },
}

for soundType, cfg in SFX_CONFIG do
    local s = Instance.new("Sound")
    s.Name = soundType
    s.SoundId = cfg.Id
    s.PlaybackSpeed = cfg.Speed
    s.Volume = cfg.Volume
    s.Parent = soundCacheFolder
    soundTemplates[soundType] = s
end

task.spawn(function()
    local toPreload = {}
    for _, s in soundTemplates do
        table.insert(toPreload, s)
    end
    pcall(function()
        ContentProvider:PreloadAsync(toPreload)
    end)
end)

local sfxVolumeMultiplier = 1.0

local function PlayLocalSFX(soundType: string)
    if sfxVolumeMultiplier <= 0 then return end
    local template = soundTemplates[soundType]
    if not template then return end

    local sound = template:Clone()
    sound.Volume = template.Volume * sfxVolumeMultiplier
    sound.Parent = workspace.CurrentCamera or SoundService
    pcall(function()
        sound:Play()
    end)
    sound.Ended:Connect(function()
        sound:Destroy()
    end)
    task.delay(4, function()
        if sound.Parent then
            sound:Destroy()
        end
    end)
end

-- ==========================================
-- ПРИЦЕЛ (CROSSHAIR)
-- ==========================================
local function CreateCrosshair()
    local playerGui = player:WaitForChild("PlayerGui")
    local screenGui = Instance.new("ScreenGui")
    screenGui.Name = "CrosshairGui"
    screenGui.ResetOnSpawn = false
    screenGui.Parent = playerGui

    local dot = Instance.new("Frame")
    dot.Name = "CrosshairDot"
    dot.Size = UDim2.new(0, 6, 0, 6)
    dot.AnchorPoint = Vector2.new(0.5, 0.5)
    dot.Position = UDim2.new(0.5, 0, 0.5, 0)
    dot.BackgroundColor3 = Color3.fromRGB(0, 255, 180)
    dot.BorderSizePixel = 0
    dot.Parent = screenGui

    local corner = Instance.new("UICorner")
    corner.CornerRadius = UDim.new(1, 0)
    corner.Parent = dot
end

task.spawn(CreateCrosshair)

-- ==========================================
-- СТАБИЛИЗИРОВАННЫЙ ФОНАРЬ (F)
-- ==========================================
local isFlashlightOn = false

local existingLightAnchor = workspace:FindFirstChild("ClientFlashlightRig")
if existingLightAnchor then
    existingLightAnchor:Destroy()
end

local lightAnchor: Part = Instance.new("Part")
lightAnchor.Name = "ClientFlashlightRig"
lightAnchor.Transparency = 1
lightAnchor.CanCollide = false
lightAnchor.CanQuery = false
lightAnchor.CanTouch = false
lightAnchor.CastShadow = false
lightAnchor.Anchored = true
lightAnchor.Size = Vector3.new(0.2, 0.2, 0.2)
lightAnchor.Parent = workspace

local spotBeam = Instance.new("SpotLight")
spotBeam.Name = "Beam"
spotBeam.Range = LootLogic.GetEffectiveFlashlightRange(75, currentUpgrades.Battery)
spotBeam.Angle = 70
spotBeam.Brightness = 3.5
spotBeam.Color = Color3.fromRGB(255, 250, 235)
spotBeam.Face = Enum.NormalId.Front
spotBeam.Shadows = false
spotBeam.Enabled = false
spotBeam.Parent = lightAnchor

local fillPoint = Instance.new("PointLight")
fillPoint.Name = "Fill"
fillPoint.Range = 25
fillPoint.Brightness = 1.0
fillPoint.Color = Color3.fromRGB(255, 250, 235)
fillPoint.Shadows = false
fillPoint.Enabled = false
fillPoint.Parent = lightAnchor

RunService.RenderStepped:Connect(function()
    if not isFlashlightOn or not lightAnchor then return end

    local char = player.Character
    local head = char and char:FindFirstChild("Head") :: BasePart?
    if head then
        local camCFrame = workspace.CurrentCamera.CFrame
        lightAnchor.CFrame = CFrame.lookAt(head.Position, head.Position + camCFrame.LookVector)
    end
end)

local function ToggleFlashlight()
    isFlashlightOn = not isFlashlightOn
    spotBeam.Enabled = isFlashlightOn
    fillPoint.Enabled = isFlashlightOn
end

-- ==========================================
-- КРЮК-КОШКА (КЛАВИША Q)
-- ==========================================
-- Q must cancel even while the server's start confirmation is in flight.
local grappleRequested = false
local grappleCancelling = false
local function FireGrapple()
    if player:GetAttribute("RaidParticipant") ~= true then return end
    if player:GetAttribute("IsDowned") == true or player:GetAttribute("Eliminated") == true then return end
    local char = player.Character
    local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    if not char or char:FindFirstChildOfClass("Tool") or not hrp or not hum or hum.Health <= 0 or grappleRequested then return end

    local cam = workspace.CurrentCamera
    local vSize = cam.ViewportSize
    local centerRay = cam:ViewportPointToRay(vSize.X / 2, vSize.Y / 2)

    local rayParams = RaycastParams.new()
    rayParams.FilterDescendantsInstances = { char, lightAnchor }
    rayParams.FilterType = Enum.RaycastFilterType.Exclude
    rayParams.RespectCanCollide = true

    local maxDist = currentLoadout.GrappleDistance or Config.GrappleDistance
    local hit = workspace:Raycast(centerRay.Origin, centerRay.Direction * maxDist, rayParams)
    if not hit or not hit.Instance then return end

    grappleRequested = true
    grappleEffectEvent:FireServer(hit.Position, true)
end

-- Draw the same server-confirmed tether for the local player and teammates.
local GrappleView = require(script:WaitForChild("GrappleView"))
GrappleView.bind()

grappleEffectEvent.OnClientEvent:Connect(function(sourcePlayer: Player, targetPos: Vector3, isActive: boolean,
    sourceCharacter: Model?, origin: Vector3?, facility: Instance?)
    if not sourcePlayer or sourcePlayer.Parent ~= Players then return end
    if sourcePlayer == player then
        if isActive and grappleCancelling then return end
        grappleRequested = isActive
        if not isActive then
            grappleCancelling = false
        end
    end
    GrappleView.clear(sourcePlayer)
    if isActive then
        if not sourceCharacter or sourceCharacter ~= sourcePlayer.Character or not origin or not facility then return end
        local sChar = sourcePlayer.Character
        local sRoot = sChar and sChar:FindFirstChild("HumanoidRootPart") :: BasePart?
        if not sRoot then return end
        if not GrappleView.start(sourcePlayer, sRoot, targetPos, origin, facility) then return end

        local sfxTemplate = soundTemplates["Grapple"]
        if sfxTemplate then
            local sound = sfxTemplate:Clone()
            sound.Parent = sRoot
            sound:Play()
            sound.Ended:Connect(function() sound:Destroy() end)
            task.delay(3, function() if sound.Parent then sound:Destroy() end end)
        end
    end
end)

-- ==========================================
-- ДЫМ (G)
-- ==========================================
local smokeCooldown = false
local function ThrowSmoke()
    if smokeCooldown then return end
    local phase = currentPhaseValue.Value
    if phase ~= "LootPhase" and phase ~= "ExtractionPhase" then return end
    if player:GetAttribute("RaidParticipant") ~= true then return end
    if player:GetAttribute("IsDowned") == true or player:GetAttribute("Eliminated") == true then return end
    local char = player.Character
    local hrp = char and char:FindFirstChild("HumanoidRootPart")
    if not hrp then return end

    smokeCooldown = true
    PlayLocalSFX("Smoke")
    throwSmokeEvent:FireServer()

    task.delay(10, function() smokeCooldown = false end)
end

-- ==========================================
-- СКРЫТНОСТЬ И ПРИСЕДАНИЕ (C / Ctrl)
-- ==========================================
local isCrouched = false
local function ToggleCrouch()
    local phase = currentPhaseValue.Value
    if phase ~= "LootPhase" and phase ~= "ExtractionPhase" then return end
    if player:GetAttribute("RaidParticipant") ~= true then return end
    if player:GetAttribute("IsDowned") == true or player:GetAttribute("Eliminated") == true then return end
    isCrouched = not isCrouched
    local char = player.Character
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    if hum then
        hum.CameraOffset = if isCrouched then Vector3.new(0, -1.2, 0) else Vector3.zero
    end
    toggleCrouchEvent:FireServer(isCrouched)
    PlayLocalSFX("CrouchStep")
end

-- ==========================================
-- ТАКТИЧЕСКИЙ РАДИО-ПИНГ (V)
-- ==========================================
local function TriggerRadioPing()
    local phase = currentPhaseValue.Value
    if phase ~= "LootPhase" and phase ~= "ExtractionPhase" then return end
    if player:GetAttribute("RaidParticipant") ~= true then return end
    if player:GetAttribute("IsDowned") == true or player:GetAttribute("Eliminated") == true then return end
    local cam = workspace.CurrentCamera
    local ray = cam:ViewportPointToRay(cam.ViewportSize.X / 2, cam.ViewportSize.Y / 2)
    local rayParams = RaycastParams.new()
    rayParams.FilterDescendantsInstances = { player.Character :: Instance }
    rayParams.FilterType = Enum.RaycastFilterType.Exclude
    local hit = workspace:Raycast(ray.Origin, ray.Direction * 150, rayParams)
    local pingPos = hit and hit.Position or (ray.Origin + ray.Direction * 60)
    radioPingEvent:FireServer(pingPos, "Danger")
end

radioPingEvent.OnClientEvent:Connect(function(senderPlayer: Player, pingPos: Vector3, _pingType: string)
    PlayLocalSFX("RadioChirp")
    local marker = Instance.new("Part")
    marker.Name = "RadioPingMarker"
    marker.Size = Vector3.new(1.2, 1.2, 1.2)
    marker.Position = pingPos
    marker.Transparency = 1
    marker.Anchored = true
    marker.CanCollide = false
    marker.Parent = workspace

    local bb = Instance.new("BillboardGui")
    bb.Size = UDim2.new(0, 160, 0, 36)
    bb.StudsOffset = Vector3.new(0, 2.5, 0)
    bb.AlwaysOnTop = true
    bb.Parent = marker

    local lbl = Instance.new("TextLabel")
    lbl.Size = UDim2.new(1, 0, 1, 0)
    lbl.Text = "📍 " .. Locale.Format("RadioPingDanger", senderPlayer.DisplayName)
    lbl.TextColor3 = Color3.fromRGB(255, 60, 60)
    lbl.Font = Enum.Font.GothamBlack
    lbl.TextSize = 12
    lbl.BackgroundColor3 = Color3.fromRGB(20, 24, 30)
    lbl.BackgroundTransparency = 0.2
    lbl.Parent = bb
    local crn = Instance.new("UICorner")
    crn.CornerRadius = UDim.new(0, 6)
    crn.Parent = lbl

    task.delay(5.0, function()
        if marker then marker:Destroy() end
    end)
end)

-- ==========================================
-- АТМОСФЕРНЫЙ ПУЛЬС СЕРДЦЕБИЕНИЯ (САСПЕНС)
-- ==========================================
task.spawn(function()
    while true do
        task.wait(0.6)
        local char = player.Character
        local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
        local guard = workspace:FindFirstChild("GuardNPC")
        local guardHrp = guard and guard:FindFirstChild("HumanoidRootPart") :: BasePart?
        if hrp and guardHrp and player:GetAttribute("RaidParticipant") and currentPhaseValue.Value == "LootPhase" then
            local dist = (hrp.Position - guardHrp.Position).Magnitude
            if dist <= 45 then
                PlayLocalSFX("Heartbeat")
                task.wait(math.clamp(dist / 45, 0.35, 1.0))
            end
        end
    end
end)

-- ==========================================
-- ОБРАБОТКА ВВОДА (PC, GAMEPAD & MOBILE VIA ContextActionService)
-- ==========================================
local function handleGrappleAction(_actionName: string, inputState: Enum.UserInputState, _inputObject: InputObject)
    if inputState == Enum.UserInputState.Begin then
        if not grappleRequested then
            FireGrapple()
        elseif not grappleCancelling then
            grappleCancelling = true
            GrappleView.clear(player)
            grappleEffectEvent:FireServer(Vector3.zero, false)
        end
        return Enum.ContextActionResult.Sink
    end
    return Enum.ContextActionResult.Pass
end

local function handleFlashlightAction(_actionName: string, inputState: Enum.UserInputState, _inputObject: InputObject)
    if inputState == Enum.UserInputState.Begin then
        ToggleFlashlight()
        return Enum.ContextActionResult.Sink
    end
    return Enum.ContextActionResult.Pass
end

local function handleSmokeAction(_actionName: string, inputState: Enum.UserInputState, _inputObject: InputObject)
    if inputState == Enum.UserInputState.Begin then
        ThrowSmoke()
        return Enum.ContextActionResult.Sink
    end
    return Enum.ContextActionResult.Pass
end

local activeModalCloseHook: (() -> boolean)? = nil

local function handleCrouchAction(_actionName: string, inputState: Enum.UserInputState, _inputObject: InputObject)
    if inputState == Enum.UserInputState.Begin then
        if activeModalCloseHook and activeModalCloseHook() then
            return Enum.ContextActionResult.Sink
        end
        ToggleCrouch()
        return Enum.ContextActionResult.Sink
    end
    return Enum.ContextActionResult.Pass
end

local function handleRadioPingAction(_actionName: string, inputState: Enum.UserInputState, _inputObject: InputObject)
    if inputState == Enum.UserInputState.Begin then
        TriggerRadioPing()
        return Enum.ContextActionResult.Sink
    end
    return Enum.ContextActionResult.Pass
end

ContextActionService:BindAction("GrappleAction", handleGrappleAction, true, Enum.KeyCode.Q, Enum.KeyCode.ButtonL1)
ContextActionService:SetTitle("GrappleAction", "🪝")
ContextActionService:SetPosition("GrappleAction", UDim2.new(1, -85, 1, -165))

ContextActionService:BindAction("FlashlightAction", handleFlashlightAction, true, Enum.KeyCode.F, Enum.KeyCode.DPadUp)
ContextActionService:SetTitle("FlashlightAction", "🔦")
ContextActionService:SetPosition("FlashlightAction", UDim2.new(1, -85, 1, -235))

ContextActionService:BindAction("SmokeAction", handleSmokeAction, true, Enum.KeyCode.G, Enum.KeyCode.DPadDown)
ContextActionService:SetTitle("SmokeAction", "💨")
ContextActionService:SetPosition("SmokeAction", UDim2.new(1, -155, 1, -165))

ContextActionService:BindAction("CrouchAction", handleCrouchAction, true, Enum.KeyCode.C, Enum.KeyCode.LeftControl, Enum.KeyCode.ButtonB)
ContextActionService:SetTitle("CrouchAction", "🚶")
ContextActionService:SetPosition("CrouchAction", UDim2.new(1, -155, 1, -235))

ContextActionService:BindAction("RadioPingAction", handleRadioPingAction, false, Enum.KeyCode.V, Enum.KeyCode.ButtonR3)

local function tryFireTaser()
    local char = player.Character
    if char and char:FindFirstChild("Taser") then
        local cam = workspace.CurrentCamera
        local ray = cam:ViewportPointToRay(cam.ViewportSize.X / 2, cam.ViewportSize.Y / 2)
        fireTaserEvent:FireServer(ray.Origin + ray.Direction * 35)
        PlayLocalSFX("TaserZap")
    end
end

local function handleTaserAction(_actionName: string, inputState: Enum.UserInputState, _inputObject: InputObject)
    if inputState == Enum.UserInputState.Begin then
        local char = player.Character
        if char and char:FindFirstChild("Taser") then
            tryFireTaser()
            return Enum.ContextActionResult.Sink
        end
    end
    return Enum.ContextActionResult.Pass
end

local taserActionBound = false

local function unbindTaserAction()
    if taserActionBound then
        taserActionBound = false
        ContextActionService:UnbindAction("FireTaserAction")
    end
end

local function bindTaserAction()
    if taserActionBound then return end
    taserActionBound = true
    ContextActionService:BindAction("FireTaserAction", handleTaserAction, true, Enum.KeyCode.ButtonR2)
    ContextActionService:SetTitle("FireTaserAction", "⚡")
    ContextActionService:SetPosition("FireTaserAction", UDim2.new(1, -225, 1, -235))
end

local function watchCharacterForTaser(char: Model)
    if char:FindFirstChild("Taser") then
        bindTaserAction()
    else
        unbindTaserAction()
    end

    char.ChildAdded:Connect(function(child)
        if child.Name == "Taser" then
            bindTaserAction()
        end
    end)

    char.ChildRemoved:Connect(function(child)
        if child.Name == "Taser" and not char:FindFirstChild("Taser") then
            unbindTaserAction()
        end
    end)
end

if player.Character then
    watchCharacterForTaser(player.Character)
end
player.CharacterAdded:Connect(watchCharacterForTaser)
player.CharacterRemoving:Connect(unbindTaserAction)

UserInputService.InputBegan:Connect(function(input, gameProcessed)
    if gameProcessed then return end

    if input.UserInputType == Enum.UserInputType.MouseButton3 then
        TriggerRadioPing()
    elseif input.UserInputType == Enum.UserInputType.MouseButton1 then
        tryFireTaser()
    end
end)

-- ==========================================
-- ИНТЕРФЕЙС HUD, РЮКЗАК И РЫНОК
-- ==========================================
-- Prompt text is local to each player's language, including newly spawned loot.
local function localizePrompt(object: Instance)
    if not object:IsA("ProximityPrompt") then return end
    local action = object:GetAttribute("ActionKey")
    local key = object:GetAttribute("ObjectKey")
    if action then
        object.ActionText = Locale.Get(action)
    end
    if key then
        local name = Locale.Get(key)
        local value = object:GetAttribute("LootValue")
        object.ObjectText = if value then string.format("%s ($%d | %.1f kg)", name, value, object:GetAttribute("LootWeight")) else name
    end
end

local function refreshPrompts()
    for _, object in workspace:GetDescendants() do
        localizePrompt(object)
    end
end

workspace.DescendantAdded:Connect(localizePrompt)
Locale.OnLanguageChanged(refreshPrompts)
refreshPrompts()

local function CreateMainUI()
    local playerGui = player:WaitForChild("PlayerGui")
    local hud = Instance.new("ScreenGui")
    hud.Parent = playerGui
    hud.Name = "ExtractionHUD"
    hud.ResetOnSpawn = false

    -- Карточка статуса
    local card = Instance.new("Frame")
    card.Parent = hud
    card.Size = UDim2.new(0, 250, 0, 198)
    card.AnchorPoint = Vector2.new(1, 0)
    card.Position = UDim2.new(1, -15, 0, 20)
    card.BackgroundColor3 = Color3.fromRGB(20, 24, 30)
    card.BackgroundTransparency = 0.2
    Instance.new("UICorner", card).CornerRadius = UDim.new(0, 8)

    local healthBarBg = Instance.new("Frame")
    healthBarBg.Parent = card
    healthBarBg.Size = UDim2.new(1, -20, 0, 14)
    healthBarBg.Position = UDim2.new(0, 10, 0, 144)
    healthBarBg.BackgroundColor3 = Color3.fromRGB(35, 40, 48)
    healthBarBg.BorderSizePixel = 0
    Instance.new("UICorner", healthBarBg).CornerRadius = UDim.new(0, 4)

    local healthBarFill = Instance.new("Frame")
    healthBarFill.Parent = healthBarBg
    healthBarFill.Size = UDim2.new(1, 0, 1, 0)
    healthBarFill.BackgroundColor3 = Color3.fromRGB(60, 210, 120)
    healthBarFill.BorderSizePixel = 0
    Instance.new("UICorner", healthBarFill).CornerRadius = UDim.new(0, 4)

    local healthText = Instance.new("TextLabel")
    healthText.Parent = healthBarBg
    healthText.Size = UDim2.new(1, 0, 1, 0)
    healthText.BackgroundTransparency = 1
    healthText.Text = Locale.Format("HealthLabel", 100, 100)
    healthText.TextColor3 = Color3.new(1, 1, 1)
    healthText.Font = Enum.Font.GothamBold
    healthText.TextSize = 10
    healthText.ZIndex = 3

    local currentHp = 100
    local currentMaxHp = 100
    local currentAlertLevel = 0
    local currentExtractionMode = "inactive"
    local currentExtractionRemaining = 0
    local currentDownedRemaining = 30
    local lastSummaryData: { Escaped: boolean, LootValue: number, ItemCount: number, TotalCash: number, Breakdown: any? }? = nil

    local function bindHealthBar(char: Model)
        local hum = char:WaitForChild("Humanoid", 5) :: Humanoid?
        if not hum then return end
        local function updateHealth()
            local maxHp = math.max(1, hum.MaxHealth)
            local hp = math.clamp(hum.Health, 0, maxHp)
            currentHp = math.ceil(hp)
            currentMaxHp = math.ceil(maxHp)
            local ratio = hp / maxHp
            healthBarFill.Size = UDim2.new(ratio, 0, 1, 0)
            healthText.Text = Locale.Format("HealthLabel", currentHp, currentMaxHp)
            if ratio <= 0.3 then
                healthBarFill.BackgroundColor3 = Color3.fromRGB(235, 65, 65)
            elseif ratio <= 0.6 then
                healthBarFill.BackgroundColor3 = Color3.fromRGB(240, 180, 50)
            else
                healthBarFill.BackgroundColor3 = Color3.fromRGB(60, 210, 120)
            end
        end
        updateHealth()
        hum.HealthChanged:Connect(updateHealth)
    end

    if player.Character then
        task.spawn(bindHealthBar, player.Character)
    end
    player.CharacterAdded:Connect(bindHealthBar)

    -- Баннер нокаута (Downed HUD + Bleedout countdown)
    local downedBanner = Instance.new("Frame")
    downedBanner.Name = "DownedBanner"
    downedBanner.Parent = hud
    downedBanner.Size = UDim2.new(0, 360, 0, 68)
    downedBanner.AnchorPoint = Vector2.new(0.5, 0)
    downedBanner.Position = UDim2.new(0.5, 0, 0, 120)
    downedBanner.BackgroundColor3 = Color3.fromRGB(90, 20, 20)
    downedBanner.BackgroundTransparency = 0.1
    downedBanner.Visible = false
    downedBanner.ZIndex = 65
    Instance.new("UICorner", downedBanner).CornerRadius = UDim.new(0, 10)

    local downedTitle = Instance.new("TextLabel")
    downedTitle.Parent = downedBanner
    downedTitle.Size = UDim2.new(1, -20, 0, 28)
    downedTitle.Position = UDim2.new(0, 10, 0, 8)
    downedTitle.BackgroundTransparency = 1
    downedTitle.Text = Locale.Get("DownedBannerTitle")
    downedTitle.TextColor3 = Color3.fromRGB(255, 220, 220)
    downedTitle.Font = Enum.Font.GothamBlack
    downedTitle.TextSize = 15
    downedTitle.ZIndex = 66

    local downedTimerLabel = Instance.new("TextLabel")
    downedTimerLabel.Parent = downedBanner
    downedTimerLabel.Size = UDim2.new(1, -20, 0, 22)
    downedTimerLabel.Position = UDim2.new(0, 10, 0, 38)
    downedTimerLabel.BackgroundTransparency = 1
    downedTimerLabel.Text = Locale.Format("DownedBannerTimer", 30)
    downedTimerLabel.TextColor3 = Color3.fromRGB(255, 190, 100)
    downedTimerLabel.Font = Enum.Font.GothamBold
    downedTimerLabel.TextSize = 13
    downedTimerLabel.ZIndex = 66

    local downedGeneration = 0

    -- Лента уведомлений (Toast notifications)
    local toastContainer = Instance.new("Frame")
    toastContainer.Name = "ToastContainer"
    toastContainer.Parent = hud
    toastContainer.Size = UDim2.new(0, 340, 0, 180)
    toastContainer.Position = UDim2.new(0, 20, 0, 20)
    toastContainer.BackgroundTransparency = 1
    toastContainer.ZIndex = 60

    local toastLayout = Instance.new("UIListLayout")
    toastLayout.Padding = UDim.new(0, 6)
    toastLayout.VerticalAlignment = Enum.VerticalAlignment.Top
    toastLayout.Parent = toastContainer

    local function ShowToast(msg: string)
        if type(msg) ~= "string" or msg == "" then return end
        local children = {}
        for _, child in toastContainer:GetChildren() do
            if child:IsA("Frame") then
                table.insert(children, child)
            end
        end
        if #children >= 4 then
            children[1]:Destroy()
        end

        local toast = Instance.new("Frame")
        toast.Size = UDim2.new(1, 0, 0, 34)
        toast.BackgroundColor3 = Color3.fromRGB(20, 26, 34)
        toast.BackgroundTransparency = 0.12
        toast.ZIndex = 61
        toast.Parent = toastContainer
        Instance.new("UICorner", toast).CornerRadius = UDim.new(0, 6)

        local toastLabel = Instance.new("TextLabel")
        toastLabel.Size = UDim2.new(1, -16, 1, 0)
        toastLabel.Position = UDim2.new(0, 8, 0, 0)
        toastLabel.BackgroundTransparency = 1
        toastLabel.Text = msg
        toastLabel.TextColor3 = Color3.fromRGB(235, 245, 255)
        toastLabel.Font = Enum.Font.GothamBold
        toastLabel.TextSize = 12
        toastLabel.TextWrapped = true
        toastLabel.TextXAlignment = Enum.TextXAlignment.Left
        toastLabel.ZIndex = 62
        toastLabel.Parent = toast

        task.delay(4.0, function()
            if toast.Parent then
                toast:Destroy()
            end
        end)
    end

    local alertLabel = Instance.new("TextLabel")
    alertLabel.Parent = card
    alertLabel.Size = UDim2.new(1, -20, 0, 18)
    alertLabel.Position = UDim2.new(0, 10, 0, 122)
    alertLabel.Text = Locale.Format("AlertLevelText", 0)
    alertLabel.TextColor3 = Color3.fromRGB(100, 255, 150)
    alertLabel.TextSize = 11
    alertLabel.Font = Enum.Font.GothamBold
    alertLabel.TextXAlignment = Enum.TextXAlignment.Left
    alertLabel.BackgroundTransparency = 1

    alertLevelChangedEvent.OnClientEvent:Connect(function(level: number)
        if level > 0 and not player:GetAttribute("RaidParticipant") then return end
        currentAlertLevel = level
        alertLabel.Text = Locale.Format("AlertLevelText", level)
        if level >= 75 then
            alertLabel.TextColor3 = Color3.fromRGB(255, 50, 50)
        elseif level >= 40 then
            alertLabel.TextColor3 = Color3.fromRGB(255, 170, 40)
        elseif level > 0 then
            alertLabel.TextColor3 = Color3.fromRGB(255, 230, 80)
        else
            alertLabel.TextColor3 = Color3.fromRGB(100, 255, 150)
        end
    end)

    playerDownedStateEvent.OnClientEvent:Connect(function(targetPlayer: Player, isDowned: boolean)
        if targetPlayer == player then
            downedGeneration += 1
            local myGen = downedGeneration
            if isDowned then
                PlayLocalSFX("Alarm")
                downedBanner.Visible = true
                local bleedEnd = os.clock() + 30
                task.spawn(function()
                    while downedGeneration == myGen and downedBanner.Visible do
                        local left = math.max(0, math.ceil(bleedEnd - os.clock()))
                        currentDownedRemaining = left
                        downedTimerLabel.Text = Locale.Format("DownedBannerTimer", left)
                        if left <= 0 then break end
                        task.wait(0.5)
                    end
                end)
            else
                PlayLocalSFX("Pickup")
                downedBanner.Visible = false
            end
        end
    end)

    trophiesUpdatedEvent.OnClientEvent:Connect(function(_trophies: { [string]: boolean })
        PlayLocalSFX("Pickup")
    end)

    local lootLabel = Instance.new("TextLabel")
    lootLabel.Parent = card
    lootLabel.Size = UDim2.new(1, -20, 0, 20)
    lootLabel.Position = UDim2.new(0, 10, 0, 6)
    lootLabel.Text = Locale.Format("LootLabel", 0)
    lootLabel.TextColor3 = Color3.fromRGB(0, 255, 180)
    lootLabel.TextSize = 17
    lootLabel.Font = Enum.Font.GothamBold
    lootLabel.TextXAlignment = Enum.TextXAlignment.Left
    lootLabel.BackgroundTransparency = 1

    local cashLabel = Instance.new("TextLabel")
    cashLabel.Parent = card
    cashLabel.Size = UDim2.new(1, -20, 0, 20)
    cashLabel.Position = UDim2.new(0, 10, 0, 30)
    cashLabel.Text = Locale.Format("BalanceLabel", 0)
    cashLabel.TextColor3 = Color3.fromRGB(255, 220, 100)
    cashLabel.TextSize = 14
    cashLabel.Font = Enum.Font.GothamBold
    cashLabel.TextXAlignment = Enum.TextXAlignment.Left
    cashLabel.BackgroundTransparency = 1

    local leaderstats = player:WaitForChild("leaderstats", 10)
    local cashValue = leaderstats and leaderstats:WaitForChild("Cash", 5) :: IntValue?
    if cashValue then
        cashLabel.Text = Locale.Format("BalanceLabel", cashValue.Value)
        cashValue:GetPropertyChangedSignal("Value"):Connect(function()
            cashLabel.Text = Locale.Format("BalanceLabel", cashValue.Value)
        end)
    end

    local extractionLabel = Instance.new("TextLabel")
    extractionLabel.Parent = card
    extractionLabel.Size = UDim2.new(1, -20, 0, 20)
    extractionLabel.Position = UDim2.new(0, 10, 0, 78)
    extractionLabel.Text = Locale.Get("ExtractionInactive")
    extractionLabel.TextColor3 = Color3.fromRGB(160, 170, 185)
    extractionLabel.TextSize = 12
    extractionLabel.BackgroundTransparency = 1

    local summaryModal = Instance.new("Frame")
    summaryModal.Parent = hud
    summaryModal.Size = UDim2.new(0, 400, 0, 268)
    summaryModal.AnchorPoint = Vector2.new(0.5, 0.5)
    summaryModal.Position = UDim2.new(0.5, 0, 0.5, 0)
    summaryModal.BackgroundColor3 = Color3.fromRGB(18, 22, 28)
    summaryModal.Visible = false
    summaryModal.ZIndex = 70
    currentPhaseValue.Changed:Connect(function(phase)
        if phase=="LootPhase" then
            summaryModal.Visible=false
        end
    end)
    Instance.new("UICorner", summaryModal).CornerRadius = UDim.new(0, 12)

    local summaryTitle = Instance.new("TextLabel")
    summaryTitle.Parent = summaryModal
    summaryTitle.Size = UDim2.new(1, -30, 0, 42)
    summaryTitle.Position = UDim2.new(0, 15, 0, 12)
    summaryTitle.BackgroundTransparency = 1
    summaryTitle.Font = Enum.Font.GothamBlack
    summaryTitle.TextSize = 20
    summaryTitle.TextColor3 = Color3.fromRGB(0, 255, 180)
    summaryTitle.ZIndex = 71

    local summaryDetails = Instance.new("TextLabel")
    summaryDetails.Parent = summaryModal
    summaryDetails.Size = UDim2.new(1, -40, 0, 146)
    summaryDetails.Position = UDim2.new(0, 20, 0, 58)
    summaryDetails.BackgroundTransparency = 1
    summaryDetails.Font = Enum.Font.GothamMedium
    summaryDetails.TextSize = 15
    summaryDetails.TextColor3 = Color3.fromRGB(230, 235, 240)
    summaryDetails.TextXAlignment = Enum.TextXAlignment.Left
    summaryDetails.TextYAlignment = Enum.TextYAlignment.Top
    summaryDetails.TextWrapped = true
    summaryDetails.ZIndex = 71

    local summaryClose = Instance.new("TextButton")
    summaryClose.Parent = summaryModal
    summaryClose.Size = UDim2.new(0.48, -10, 0, 36)
    summaryClose.Position = UDim2.new(0, 15, 1, -48)
    summaryClose.Text = Locale.Get("SummaryContinue")
    summaryClose.BackgroundColor3 = Color3.fromRGB(35, 115, 95)
    summaryClose.TextColor3 = Color3.fromRGB(255, 255, 255)
    summaryClose.Font = Enum.Font.GothamBold
    summaryClose.ZIndex = 71
    Instance.new("UICorner", summaryClose).CornerRadius = UDim.new(0, 6)
    summaryClose.MouseButton1Click:Connect(function()
        summaryModal.Visible = false
    end)

    local replayButton = Instance.new("TextButton")
    replayButton.Parent = summaryModal
    replayButton.Size = UDim2.new(0.48, -10, 0, 36)
    replayButton.Position = UDim2.new(0.52, 5, 1, -48)
    replayButton.Text = Locale.Get("ViewReplayButton")
    replayButton.BackgroundColor3 = Color3.fromRGB(45, 95, 145)
    replayButton.TextColor3 = Color3.fromRGB(255, 255, 255)
    replayButton.Font = Enum.Font.GothamBold
    replayButton.TextSize = 12
    replayButton.ZIndex = 71
    Instance.new("UICorner", replayButton).CornerRadius = UDim.new(0, 6)

    -- Окно тактического реплея
    local replayModal = Instance.new("Frame")
    replayModal.Parent = hud
    replayModal.Size = UDim2.new(0, 340, 0, 380)
    replayModal.AnchorPoint = Vector2.new(0.5, 0.5)
    replayModal.Position = UDim2.new(0.5, 0, 0.5, 0)
    replayModal.BackgroundColor3 = Color3.fromRGB(15, 20, 26)
    replayModal.Visible = false
    replayModal.ZIndex = 80
    Instance.new("UICorner", replayModal).CornerRadius = UDim.new(0, 12)

    local repTitle = Instance.new("TextLabel")
    repTitle.Parent = replayModal
    repTitle.Size = UDim2.new(1, -50, 0, 36)
    repTitle.Position = UDim2.new(0, 15, 0, 8)
    repTitle.Text = Locale.Get("ReplayTitle")
    repTitle.TextColor3 = Color3.fromRGB(0, 255, 180)
    repTitle.Font = Enum.Font.GothamBold
    repTitle.TextSize = 14
    repTitle.TextXAlignment = Enum.TextXAlignment.Left
    repTitle.BackgroundTransparency = 1
    repTitle.ZIndex = 81

    local isPlayingReplay = false

    local repClose = Instance.new("TextButton")
    repClose.Parent = replayModal
    repClose.Size = UDim2.new(0, 30, 0, 30)
    repClose.Position = UDim2.new(1, -38, 0, 10)
    repClose.Text = "X"
    repClose.TextColor3 = Color3.new(1, 1, 1)
    repClose.BackgroundColor3 = Color3.fromRGB(130, 40, 40)
    repClose.Font = Enum.Font.GothamBold
    repClose.ZIndex = 82
    Instance.new("UICorner", repClose).CornerRadius = UDim.new(0, 6)
    repClose.MouseButton1Click:Connect(function()
        replayModal.Visible = false
        isPlayingReplay = false
    end)

    local mapCanvas = Instance.new("Frame")
    mapCanvas.Parent = replayModal
    mapCanvas.Size = UDim2.new(0, 300, 0, 300)
    mapCanvas.Position = UDim2.new(0.5, -150, 0, 48)
    mapCanvas.BackgroundColor3 = Color3.fromRGB(24, 30, 38)
    mapCanvas.ZIndex = 81
    Instance.new("UICorner", mapCanvas).CornerRadius = UDim.new(0, 8)

    local playerDot = Instance.new("Frame")
    playerDot.Size = UDim2.new(0, 10, 0, 10)
    playerDot.AnchorPoint = Vector2.new(0.5, 0.5)
    playerDot.BackgroundColor3 = Color3.fromRGB(0, 255, 150)
    playerDot.ZIndex = 83
    Instance.new("UICorner", playerDot).CornerRadius = UDim.new(1, 0)
    playerDot.Parent = mapCanvas

    local guardDot = Instance.new("Frame")
    guardDot.Size = UDim2.new(0, 12, 0, 12)
    guardDot.AnchorPoint = Vector2.new(0.5, 0.5)
    guardDot.BackgroundColor3 = Color3.fromRGB(255, 50, 50)
    guardDot.ZIndex = 83
    Instance.new("UICorner", guardDot).CornerRadius = UDim.new(1, 0)
    guardDot.Parent = mapCanvas

    local repLegend = Instance.new("TextLabel")
    repLegend.Parent = replayModal
    repLegend.Size = UDim2.new(1, -20, 0, 20)
    repLegend.Position = UDim2.new(0, 10, 1, -24)
    repLegend.Text = Locale.Get("ReplayLegend")
    repLegend.TextColor3 = Color3.fromRGB(160, 175, 190)
    repLegend.Font = Enum.Font.Gotham
    repLegend.TextSize = 11
    repLegend.BackgroundTransparency = 1
    repLegend.ZIndex = 81

    replayButton.MouseButton1Click:Connect(function()
        local success, frames = pcall(function()
            return getRaidReplayFunction:InvokeServer()
        end)
        if not success or type(frames) ~= "table" or #frames == 0 then return end

        replayModal.Visible = true
        isPlayingReplay = true

        task.spawn(function()
            for _, f in ipairs(frames) do
                if not replayModal.Visible or not isPlayingReplay then break end
                local px, pz = ReplayLogic.WorldToCanvas(f.PX, f.PZ, f.FloorX, f.FloorZ, 300, 300)
                playerDot.Position = UDim2.new(0, px, 0, pz)
                playerDot.BackgroundColor3 = f.Downed and Color3.fromRGB(255, 180, 50) or Color3.fromRGB(0, 255, 150)

                local gx, gz = ReplayLogic.WorldToCanvas(f.GX, f.GZ, f.FloorX, f.FloorZ, 300, 300)
                guardDot.Position = UDim2.new(0, gx, 0, gz)

                task.wait(0.1)
            end
            isPlayingReplay = false
        end)
    end)

    local weightLabel = Instance.new("TextLabel")
    weightLabel.Parent = card
    weightLabel.Size = UDim2.new(1, -20, 0, 20)
    weightLabel.Position = UDim2.new(0, 10, 0, 54)
    local effMaxW = LootLogic.GetEffectiveMaxWeight(currentLoadout.MaxWeight, currentUpgrades.Pockets)
    weightLabel.Text = Locale.Format("WeightLabel", 0.0, effMaxW)
    weightLabel.TextColor3 = Color3.fromRGB(200, 200, 200)
    weightLabel.TextSize = 13
    weightLabel.Font = Enum.Font.GothamMedium
    weightLabel.TextXAlignment = Enum.TextXAlignment.Left
    weightLabel.BackgroundTransparency = 1

    local controlsHint = Instance.new("TextLabel")
    controlsHint.Parent = card
    controlsHint.Size = UDim2.new(1, -20, 0, 20)
    controlsHint.Position = UDim2.new(0, 10, 0, 100)
    controlsHint.Text = Locale.Get("ControlsHint")
    controlsHint.TextColor3 = Color3.fromRGB(150, 160, 180)
    controlsHint.TextSize = 11
    controlsHint.Font = Enum.Font.Gotham
    controlsHint.TextXAlignment = Enum.TextXAlignment.Left
    controlsHint.BackgroundTransparency = 1

    -- Окно рюкзака (B)
    local invModal = Instance.new("Frame")
    invModal.Parent = hud
    invModal.Size = UDim2.new(0, 440, 0, 380)
    invModal.Position = UDim2.new(0.5, -220, 0.5, -190)
    invModal.BackgroundColor3 = Color3.fromRGB(18, 22, 28)
    invModal.Visible = false
    invModal.ZIndex = 15
    Instance.new("UICorner", invModal).CornerRadius = UDim.new(0, 10)

    local title = Instance.new("TextLabel")
    title.Parent = invModal
    title.Size = UDim2.new(1, -20, 0, 40)
    title.Position = UDim2.new(0, 15, 0, 5)
    title.Text = Locale.Get("BackpackTitle")
    title.TextColor3 = Color3.fromRGB(0, 255, 180)
    title.TextSize = 16
    title.Font = Enum.Font.GothamBold
    title.TextXAlignment = Enum.TextXAlignment.Left
    title.BackgroundTransparency = 1
    title.ZIndex = 16

    local scroll = Instance.new("ScrollingFrame")
    scroll.Parent = invModal
    scroll.Size = UDim2.new(1, -30, 1, -60)
    scroll.Position = UDim2.new(0, 15, 0, 45)
    scroll.BackgroundTransparency = 1
    scroll.BorderSizePixel = 0
    scroll.ScrollBarThickness = 5
    scroll.ZIndex = 16
    Instance.new("UIListLayout", scroll).Padding = UDim.new(0, 6)

    local function RefreshInventoryList()
        for _, child in scroll:GetChildren() do
            if child:IsA("Frame") then child:Destroy() end
        end

        for index, item in ipairs(currentInventoryData.Items) do
            local row = Instance.new("Frame")
            row.Parent = scroll
            row.Size = UDim2.new(1, -10, 0, 44)
            row.BackgroundColor3 = Color3.fromRGB(28, 33, 42)
            row.ZIndex = 17
            Instance.new("UICorner", row).CornerRadius = UDim.new(0, 6)

            local itemName = item.NameKey and Locale.Get(item.NameKey) or item.Name
            local fragileTag = item.Fragile and (" " .. Locale.Get("FragileTag")) or ""

            local nameLabel = Instance.new("TextLabel")
            nameLabel.Parent = row
            nameLabel.Size = UDim2.new(0.65, 0, 1, 0)
            nameLabel.Position = UDim2.new(0, 10, 0, 0)
            nameLabel.Text = string.format("%s ($%d, %.1f kg%s)", itemName, item.Value, item.Weight, fragileTag)
            nameLabel.TextColor3 = item.Fragile and Color3.fromRGB(255, 140, 180) or Color3.fromRGB(255, 255, 255)
            nameLabel.TextSize = 12
            nameLabel.Font = Enum.Font.GothamMedium
            nameLabel.TextXAlignment = Enum.TextXAlignment.Left
            nameLabel.BackgroundTransparency = 1
            nameLabel.ZIndex = 18

            local dropBtn = Instance.new("TextButton")
            dropBtn.Parent = row
            dropBtn.Size = UDim2.new(0, 85, 0, 28)
            dropBtn.Position = UDim2.new(1, -95, 0.5, -14)
            dropBtn.Text = Locale.Get("DropButton")
            dropBtn.BackgroundColor3 = Color3.fromRGB(160, 45, 45)
            dropBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
            dropBtn.Font = Enum.Font.GothamBold
            dropBtn.TextSize = 11
            dropBtn.ZIndex = 18
            Instance.new("UICorner", dropBtn).CornerRadius = UDim.new(0, 4)

            dropBtn.MouseButton1Click:Connect(function()
                dropItemEvent:FireServer(index)
            end)
        end
    end

    local function handleInventoryAction(_actionName: string, inputState: Enum.UserInputState, _inputObject: InputObject)
        if inputState == Enum.UserInputState.Begin then
            invModal.Visible = not invModal.Visible
            if invModal.Visible then RefreshInventoryList() end
            return Enum.ContextActionResult.Sink
        end
        return Enum.ContextActionResult.Pass
    end

    ContextActionService:BindAction("ToggleInventory", handleInventoryAction, true, Enum.KeyCode.B, Enum.KeyCode.DPadLeft)
    ContextActionService:SetTitle("ToggleInventory", "🎒")
    ContextActionService:SetPosition("ToggleInventory", UDim2.new(1, -225, 1, -165))

    -- Комплекты
    local loadoutModal = Instance.new("Frame")
    loadoutModal.Parent = hud
    loadoutModal.Name = "LoadoutModal"
    loadoutModal.Size = UDim2.new(0, 500, 0, 300)
    loadoutModal.AnchorPoint = Vector2.new(0.5, 0.5)
    loadoutModal.Position = UDim2.new(0.5, 0, 0.5, 0)
    loadoutModal.BackgroundColor3 = Color3.fromRGB(18, 22, 28)
    loadoutModal.Visible = false
    loadoutModal.ZIndex = 55
    Instance.new("UICorner", loadoutModal).CornerRadius = UDim.new(0, 12)

    local loadoutTitle = Instance.new("TextLabel")
    loadoutTitle.Parent = loadoutModal
    loadoutTitle.Size = UDim2.new(1, -60, 0, 42)
    loadoutTitle.Position = UDim2.new(0, 18, 0, 8)
    loadoutTitle.BackgroundTransparency = 1
    loadoutTitle.Text = Locale.Get("LoadoutsTitle")
    loadoutTitle.TextColor3 = Color3.fromRGB(240, 180, 40)
    loadoutTitle.Font = Enum.Font.GothamBlack
    loadoutTitle.TextSize = 18
    loadoutTitle.TextXAlignment = Enum.TextXAlignment.Left
    loadoutTitle.ZIndex = 56

    local loadoutClose = Instance.new("TextButton")
    loadoutClose.Parent = loadoutModal
    loadoutClose.Size = UDim2.new(0, 32, 0, 32)
    loadoutClose.Position = UDim2.new(1, -44, 0, 10)
    loadoutClose.Text = "X"
    loadoutClose.ZIndex = 56
    loadoutClose.MouseButton1Click:Connect(function() loadoutModal.Visible = false end)

    local loadoutScroll = Instance.new("ScrollingFrame")
    loadoutScroll.Parent = loadoutModal
    loadoutScroll.Size = UDim2.new(1, -32, 1, -62)
    loadoutScroll.Position = UDim2.new(0, 16, 0, 52)
    loadoutScroll.BackgroundTransparency = 1
    loadoutScroll.BorderSizePixel = 0
    loadoutScroll.CanvasSize = UDim2.new(0, 0, 0, #Config.Loadouts * 88)
    loadoutScroll.ZIndex = 56
    local loadoutLayout = Instance.new("UIListLayout")
    loadoutLayout.Padding = UDim.new(0, 8)
    loadoutLayout.Parent = loadoutScroll

    local function RefreshLoadoutsUI()
        for _, child in loadoutScroll:GetChildren() do
            if child:IsA("Frame") then child:Destroy() end
        end

        for index, loadout in ipairs(Config.Loadouts) do
            local isOwned = ownedLoadouts[loadout.Id] == true
            local isEquipped = currentLoadout.Id == loadout.Id
            local row = Instance.new("Frame")
            row.Parent = loadoutScroll
            row.Size = UDim2.new(1, -8, 0, 78)
            row.BackgroundColor3 = Color3.fromRGB(28, 33, 42)
            row.LayoutOrder = index
            row.ZIndex = 57
            Instance.new("UICorner", row).CornerRadius = UDim.new(0, 7)

            local lName = loadout.NameKey and Locale.Get(loadout.NameKey) or loadout.Name
            local lDesc = loadout.DescKey and Locale.Get(loadout.DescKey) or loadout.Description

            local info = Instance.new("TextLabel")
            info.Parent = row
            info.Size = UDim2.new(1, -150, 1, -8)
            info.Position = UDim2.new(0, 12, 0, 4)
            info.BackgroundTransparency = 1
            info.Text = string.format("%s\n%s", lName, lDesc)
            info.TextColor3 = Color3.fromRGB(235, 240, 245)
            info.Font = Enum.Font.GothamMedium
            info.TextSize = 12
            info.TextWrapped = true
            info.TextXAlignment = Enum.TextXAlignment.Left
            info.ZIndex = 58

            local action = Instance.new("TextButton")
            action.Parent = row
            action.Size = UDim2.new(0, 124, 0, 38)
            action.Position = UDim2.new(1, -136, 0.5, -19)
            action.Font = Enum.Font.GothamBold
            action.TextSize = 12
            action.ZIndex = 58
            Instance.new("UICorner", action).CornerRadius = UDim.new(0, 6)

            if isEquipped then
                action.Text = Locale.Get("Equipped")
                action.BackgroundColor3 = Color3.fromRGB(45, 105, 85)
                action.TextColor3 = Color3.fromRGB(255, 255, 255)
                action.Active = false
                action.AutoButtonColor = false
            elseif isOwned then
                action.Text = Locale.Get("Select")
                action.BackgroundColor3 = Color3.fromRGB(45, 105, 155)
                action.TextColor3 = Color3.fromRGB(255, 255, 255)
                action.MouseButton1Click:Connect(function()
                    selectLoadoutEvent:FireServer(loadout.Id)
                end)
            else
                action.Text = TEST_MODE and Locale.Get("GetFree") or Locale.Format("BuyCost", loadout.Cost)
                action.BackgroundColor3 = Color3.fromRGB(190, 115, 30)
                action.TextColor3 = Color3.fromRGB(255, 255, 255)
                action.MouseButton1Click:Connect(function()
                    selectLoadoutEvent:FireServer(loadout.Id)
                end)
            end
        end
        loadoutScroll.CanvasSize = UDim2.new(0, 0, 0, #Config.Loadouts * 86)
    end

    local previousSelectedByModal: { [GuiObject]: GuiObject? } = {}

    local function openModalWithFocus(modal: GuiObject, defaultTarget: GuiObject)
        modal.Visible = true
        if UserInputService.GamepadEnabled then
            local currentSelected = GuiService.SelectedObject
            if currentSelected and not currentSelected:IsDescendantOf(modal) then
                previousSelectedByModal[modal] = currentSelected
            end
            GuiService.SelectedObject = defaultTarget
        end
    end

    local function closeModalWithFocus(modal: GuiObject)
        modal.Visible = false
        local prev = previousSelectedByModal[modal]
        previousSelectedByModal[modal] = nil
        if UserInputService.GamepadEnabled then
            if prev and prev.Parent and prev:IsDescendantOf(hud) then
                GuiService.SelectedObject = prev
            elseif GuiService.SelectedObject and GuiService.SelectedObject:IsDescendantOf(modal) then
                GuiService.SelectedObject = nil
            end
        end
    end

    local loadoutsButton = Instance.new("TextButton")
    loadoutsButton.Parent = card
    loadoutsButton.Size = UDim2.new(0, 96, 0, 24)
    loadoutsButton.Position = UDim2.new(1, -104, 0, 166)
    loadoutsButton.Text = Locale.Get("LoadoutsButton")
    loadoutsButton.TextSize = 10
    loadoutsButton.Font = Enum.Font.GothamBold
    loadoutsButton.TextColor3 = Color3.fromRGB(255, 255, 255)
    loadoutsButton.BackgroundColor3 = Color3.fromRGB(45, 85, 125)
    loadoutsButton.ZIndex = 10
    loadoutsButton.Selectable = true
    Instance.new("UICorner", loadoutsButton).CornerRadius = UDim.new(0, 5)
    loadoutsButton.Activated:Connect(function()
        if loadoutModal.Visible then
            closeModalWithFocus(loadoutModal)
        else
            RefreshLoadoutsUI()
            openModalWithFocus(loadoutModal, loadoutClose)
        end
    end)

    -- Guide / Onboarding Modal ([H] or Guide button) — responsive with ScrollingFrame
    local helpModal = Instance.new("Frame")
    helpModal.Name = "HelpModal"
    helpModal.Parent = hud
    helpModal.Size = UDim2.fromScale(0.88, 0.72)
    helpModal.AnchorPoint = Vector2.new(0.5, 0.5)
    helpModal.Position = UDim2.fromScale(0.5, 0.5)
    helpModal.BackgroundColor3 = Color3.fromRGB(18, 22, 28)
    helpModal.Visible = false
    helpModal.ZIndex = 90
    Instance.new("UICorner", helpModal).CornerRadius = UDim.new(0, 12)
    local helpSizeConstraint = Instance.new("UISizeConstraint")
    helpSizeConstraint.MaxSize = Vector2.new(520, 380)
    helpSizeConstraint.MinSize = Vector2.new(260, 220)
    helpSizeConstraint.Parent = helpModal

    local helpTitle = Instance.new("TextLabel")
    helpTitle.Parent = helpModal
    helpTitle.Size = UDim2.new(1, -36, 0, 36)
    helpTitle.Position = UDim2.fromOffset(18, 10)
    helpTitle.BackgroundTransparency = 1
    helpTitle.Text = Locale.Get("HelpTitle")
    helpTitle.TextColor3 = Color3.fromRGB(0, 255, 180)
    helpTitle.Font = Enum.Font.GothamBlack
    helpTitle.TextSize = 16
    helpTitle.TextScaled = false
    helpTitle.TextWrapped = true
    helpTitle.TextXAlignment = Enum.TextXAlignment.Left
    helpTitle.ZIndex = 91

    local helpScroll = Instance.new("ScrollingFrame")
    helpScroll.Parent = helpModal
    helpScroll.Size = UDim2.new(1, -32, 1, -112)
    helpScroll.Position = UDim2.fromOffset(16, 52)
    helpScroll.BackgroundTransparency = 1
    helpScroll.BorderSizePixel = 0
    helpScroll.ScrollBarThickness = 5
    helpScroll.CanvasSize = UDim2.new(0, 0, 0, 0)
    helpScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
    helpScroll.ScrollingDirection = Enum.ScrollingDirection.Y
    helpScroll.Selectable = false
    helpScroll.ZIndex = 91

    local helpBody = Instance.new("TextLabel")
    helpBody.Parent = helpScroll
    helpBody.Size = UDim2.new(1, -10, 0, 0)
    helpBody.AutomaticSize = Enum.AutomaticSize.Y
    helpBody.BackgroundTransparency = 1
    helpBody.Text = Locale.Get("HelpBody")
    helpBody.TextColor3 = Color3.fromRGB(225, 232, 240)
    helpBody.Font = Enum.Font.GothamMedium
    helpBody.TextSize = 13
    helpBody.TextWrapped = true
    helpBody.TextXAlignment = Enum.TextXAlignment.Left
    helpBody.TextYAlignment = Enum.TextYAlignment.Top
    helpBody.ZIndex = 92

    local helpClose = Instance.new("TextButton")
    helpClose.Parent = helpModal
    helpClose.Size = UDim2.fromOffset(140, 36)
    helpClose.AnchorPoint = Vector2.new(0.5, 1)
    helpClose.Position = UDim2.new(0.5, 0, 1, -14)
    helpClose.Text = Locale.Get("HelpClose")
    helpClose.BackgroundColor3 = Color3.fromRGB(35, 135, 95)
    helpClose.TextColor3 = Color3.new(1, 1, 1)
    helpClose.Font = Enum.Font.GothamBold
    helpClose.TextSize = 13
    helpClose.Selectable = true
    helpClose.ZIndex = 92
    Instance.new("UICorner", helpClose).CornerRadius = UDim.new(0, 6)
    helpClose.Activated:Connect(function()
        closeModalWithFocus(helpModal)
    end)

    local helpButton = Instance.new("TextButton")
    helpButton.Parent = card
    helpButton.Size = UDim2.fromOffset(72, 24)
    helpButton.Position = UDim2.fromOffset(8, 166)
    helpButton.Text = Locale.Get("HelpButton")
    helpButton.TextSize = 10
    helpButton.Font = Enum.Font.GothamBold
    helpButton.TextColor3 = Color3.new(1, 1, 1)
    helpButton.BackgroundColor3 = Color3.fromRGB(45, 110, 95)
    helpButton.Selectable = true
    helpButton.ZIndex = 10
    Instance.new("UICorner", helpButton).CornerRadius = UDim.new(0, 5)
    helpButton.Activated:Connect(function()
        if helpModal.Visible then
            closeModalWithFocus(helpModal)
        else
            openModalWithFocus(helpModal, helpClose)
        end
    end)

    -- Settings Modal (SFX Volume + Language) — responsive with ScrollingFrame & Gamepad nav
    local settingsModal = Instance.new("Frame")
    settingsModal.Name = "SettingsModal"
    settingsModal.Parent = hud
    settingsModal.Size = UDim2.fromScale(0.86, 0.65)
    settingsModal.AnchorPoint = Vector2.new(0.5, 0.5)
    settingsModal.Position = UDim2.fromScale(0.5, 0.5)
    settingsModal.BackgroundColor3 = Color3.fromRGB(18, 22, 28)
    settingsModal.Visible = false
    settingsModal.ZIndex = 90
    Instance.new("UICorner", settingsModal).CornerRadius = UDim.new(0, 12)
    local settingsSizeConstraint = Instance.new("UISizeConstraint")
    settingsSizeConstraint.MaxSize = Vector2.new(430, 290)
    settingsSizeConstraint.MinSize = Vector2.new(260, 200)
    settingsSizeConstraint.Parent = settingsModal

    local settingsTitle = Instance.new("TextLabel")
    settingsTitle.Parent = settingsModal
    settingsTitle.Size = UDim2.new(1, -60, 0, 38)
    settingsTitle.Position = UDim2.fromOffset(18, 8)
    settingsTitle.BackgroundTransparency = 1
    settingsTitle.Text = Locale.Get("SettingsTitle")
    settingsTitle.TextColor3 = Color3.fromRGB(240, 190, 70)
    settingsTitle.Font = Enum.Font.GothamBlack
    settingsTitle.TextSize = 16
    settingsTitle.TextXAlignment = Enum.TextXAlignment.Left
    settingsTitle.ZIndex = 91

    local settingsClose = Instance.new("TextButton")
    settingsClose.Parent = settingsModal
    settingsClose.Size = UDim2.fromOffset(30, 30)
    settingsClose.Position = UDim2.new(1, -40, 0, 10)
    settingsClose.Text = "X"
    settingsClose.BackgroundColor3 = Color3.fromRGB(140, 45, 45)
    settingsClose.TextColor3 = Color3.new(1, 1, 1)
    settingsClose.Font = Enum.Font.GothamBold
    settingsClose.Selectable = true
    settingsClose.ZIndex = 92
    Instance.new("UICorner", settingsClose).CornerRadius = UDim.new(0, 6)
    settingsClose.Activated:Connect(function()
        closeModalWithFocus(settingsModal)
    end)

    local settingsScroll = Instance.new("ScrollingFrame")
    settingsScroll.Parent = settingsModal
    settingsScroll.Size = UDim2.new(1, -32, 1, -60)
    settingsScroll.Position = UDim2.fromOffset(16, 48)
    settingsScroll.BackgroundTransparency = 1
    settingsScroll.BorderSizePixel = 0
    settingsScroll.ScrollBarThickness = 4
    settingsScroll.CanvasSize = UDim2.new(0, 0, 0, 0)
    settingsScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
    settingsScroll.ScrollingDirection = Enum.ScrollingDirection.Y
    settingsScroll.Selectable = false
    settingsScroll.ZIndex = 91

    local settingsLayout = Instance.new("UIListLayout")
    settingsLayout.Padding = UDim.new(0, 8)
    settingsLayout.SortOrder = Enum.SortOrder.LayoutOrder
    settingsLayout.Parent = settingsScroll

    local volLabel = Instance.new("TextLabel")
    volLabel.Parent = settingsScroll
    volLabel.LayoutOrder = 1
    volLabel.Size = UDim2.new(1, 0, 0, 22)
    volLabel.BackgroundTransparency = 1
    volLabel.Text = Locale.Get("SettingsSfxVolume")
    volLabel.TextColor3 = Color3.fromRGB(220, 225, 235)
    volLabel.Font = Enum.Font.GothamBold
    volLabel.TextSize = 12
    volLabel.TextXAlignment = Enum.TextXAlignment.Left
    volLabel.ZIndex = 92

    local volRow = Instance.new("Frame")
    volRow.Parent = settingsScroll
    volRow.LayoutOrder = 2
    volRow.Size = UDim2.new(1, 0, 0, 34)
    volRow.BackgroundTransparency = 1
    volRow.ZIndex = 92
    local volRowLayout = Instance.new("UIListLayout")
    volRowLayout.FillDirection = Enum.FillDirection.Horizontal
    volRowLayout.Padding = UDim.new(0.03, 0)
    volRowLayout.Parent = volRow

    local volBtns: { { Mult: number, Btn: TextButton, Key: string } } = {}
    local volSpecs = {
        { Mult = 0, Key = "SettingsVolumeOff" },
        { Mult = 0.5, Key = "SettingsVolumeLow" },
        { Mult = 1.0, Key = "SettingsVolumeFull" },
    }
    local function refreshSettingsStyles()
        for _, entry in ipairs(volBtns) do
            local active = math.abs(sfxVolumeMultiplier - entry.Mult) < 0.01
            entry.Btn.BackgroundColor3 = active and Color3.fromRGB(40, 130, 95) or Color3.fromRGB(36, 42, 52)
            entry.Btn.Text = Locale.Get(entry.Key)
        end
    end
    for _, spec in ipairs(volSpecs) do
        local b = Instance.new("TextButton")
        b.Parent = volRow
        b.Size = UDim2.new(0.31, 0, 1, 0)
        b.Text = Locale.Get(spec.Key)
        b.TextColor3 = Color3.new(1, 1, 1)
        b.Font = Enum.Font.GothamBold
        b.TextSize = 11
        b.TextWrapped = true
        b.Selectable = true
        b.ZIndex = 92
        Instance.new("UICorner", b).CornerRadius = UDim.new(0, 6)
        b.Activated:Connect(function()
            sfxVolumeMultiplier = spec.Mult
            refreshSettingsStyles()
        end)
        table.insert(volBtns, { Mult = spec.Mult, Btn = b, Key = spec.Key })
    end

    local langLabel = Instance.new("TextLabel")
    langLabel.Parent = settingsScroll
    langLabel.LayoutOrder = 3
    langLabel.Size = UDim2.new(1, 0, 0, 22)
    langLabel.BackgroundTransparency = 1
    langLabel.Text = Locale.Get("SettingsLanguage")
    langLabel.TextColor3 = Color3.fromRGB(220, 225, 235)
    langLabel.Font = Enum.Font.GothamBold
    langLabel.TextSize = 12
    langLabel.TextXAlignment = Enum.TextXAlignment.Left
    langLabel.ZIndex = 92

    local langRow = Instance.new("Frame")
    langRow.Parent = settingsScroll
    langRow.LayoutOrder = 4
    langRow.Size = UDim2.new(1, 0, 0, 36)
    langRow.BackgroundTransparency = 1
    langRow.ZIndex = 92
    local langRowLayout = Instance.new("UIListLayout")
    langRowLayout.FillDirection = Enum.FillDirection.Horizontal
    langRowLayout.Padding = UDim.new(0.04, 0)
    langRowLayout.Parent = langRow

    local enBtn = Instance.new("TextButton")
    enBtn.Parent = langRow
    enBtn.Size = UDim2.new(0.48, 0, 1, 0)
    enBtn.Text = "English (EN)"
    enBtn.TextColor3 = Color3.new(1, 1, 1)
    enBtn.Font = Enum.Font.GothamBold
    enBtn.TextSize = 12
    enBtn.Selectable = true
    enBtn.ZIndex = 92
    Instance.new("UICorner", enBtn).CornerRadius = UDim.new(0, 6)

    local ruBtn = Instance.new("TextButton")
    ruBtn.Parent = langRow
    ruBtn.Size = UDim2.new(0.48, 0, 1, 0)
    ruBtn.Text = "Русский (RU)"
    ruBtn.TextColor3 = Color3.new(1, 1, 1)
    ruBtn.Font = Enum.Font.GothamBold
    ruBtn.TextSize = 12
    ruBtn.Selectable = true
    ruBtn.ZIndex = 92
    Instance.new("UICorner", ruBtn).CornerRadius = UDim.new(0, 6)

    -- Wire explicit Gamepad directional navigation inside SettingsModal
    settingsClose.NextSelectionDown = volBtns[3].Btn
    volBtns[1].Btn.NextSelectionUp = settingsClose
    volBtns[1].Btn.NextSelectionRight = volBtns[2].Btn
    volBtns[1].Btn.NextSelectionDown = enBtn
    volBtns[2].Btn.NextSelectionLeft = volBtns[1].Btn
    volBtns[2].Btn.NextSelectionRight = volBtns[3].Btn
    volBtns[2].Btn.NextSelectionUp = settingsClose
    volBtns[2].Btn.NextSelectionDown = enBtn
    volBtns[3].Btn.NextSelectionLeft = volBtns[2].Btn
    volBtns[3].Btn.NextSelectionUp = settingsClose
    volBtns[3].Btn.NextSelectionDown = ruBtn
    enBtn.NextSelectionRight = ruBtn
    enBtn.NextSelectionUp = volBtns[1].Btn
    ruBtn.NextSelectionLeft = enBtn
    ruBtn.NextSelectionUp = volBtns[3].Btn

    local function updateLangBtnColors()
        local isRu = Locale.GetLanguage() == "ru"
        enBtn.BackgroundColor3 = (not isRu) and Color3.fromRGB(40, 130, 95) or Color3.fromRGB(36, 42, 52)
        ruBtn.BackgroundColor3 = isRu and Color3.fromRGB(40, 130, 95) or Color3.fromRGB(36, 42, 52)
    end
    updateLangBtnColors()
    refreshSettingsStyles()

    local settingsButton = Instance.new("TextButton")
    settingsButton.Parent = card
    settingsButton.Size = UDim2.fromOffset(54, 24)
    settingsButton.Position = UDim2.fromOffset(86, 166)
    settingsButton.Text = "⚙"
    settingsButton.TextSize = 13
    settingsButton.Font = Enum.Font.GothamBold
    settingsButton.TextColor3 = Color3.new(1, 1, 1)
    settingsButton.BackgroundColor3 = Color3.fromRGB(55, 62, 75)
    settingsButton.Selectable = true
    settingsButton.ZIndex = 10
    Instance.new("UICorner", settingsButton).CornerRadius = UDim.new(0, 5)
    settingsButton.Activated:Connect(function()
        if settingsModal.Visible then
            closeModalWithFocus(settingsModal)
        else
            openModalWithFocus(settingsModal, volBtns[1].Btn)
        end
    end)

    enBtn.Activated:Connect(function()
        Locale.SetLanguage("en")
        updateLangBtnColors()
    end)
    ruBtn.Activated:Connect(function()
        Locale.SetLanguage("ru")
        updateLangBtnColors()
    end)

    UserInputService.InputBegan:Connect(function(input, gp)
        if input.KeyCode == Enum.KeyCode.Escape or input.KeyCode == Enum.KeyCode.ButtonB then
            if settingsModal.Visible then
                closeModalWithFocus(settingsModal)
                return
            elseif helpModal.Visible then
                closeModalWithFocus(helpModal)
                return
            end
        end
        if gp then return end
        if input.KeyCode == Enum.KeyCode.H then
            if helpModal.Visible then
                closeModalWithFocus(helpModal)
            else
                openModalWithFocus(helpModal, helpClose)
            end
        end
    end)

    activeModalCloseHook = function(): boolean
        if settingsModal.Visible then
            closeModalWithFocus(settingsModal)
            return true
        end
        if helpModal.Visible then
            closeModalWithFocus(helpModal)
            return true
        end
        if loadoutModal.Visible then
            closeModalWithFocus(loadoutModal)
            return true
        end
        return false
    end

    loadoutsUpdatedEvent.OnClientEvent:Connect(function(newOwnedLoadouts)
        if type(newOwnedLoadouts) == "table" then
            ownedLoadouts = newOwnedLoadouts
            if loadoutModal.Visible then RefreshLoadoutsUI() end
        end
    end)

    local ownershipSuccess, savedOwnedLoadouts = pcall(function()
        return getOwnedLoadoutsFunction:InvokeServer()
    end)
    if ownershipSuccess and type(savedOwnedLoadouts) == "table" then
        ownedLoadouts = savedOwnedLoadouts
    end

    UserInputService.InputBegan:Connect(function(input, gp)
        if gp then return end
        if input.KeyCode == Enum.KeyCode.L then
            loadoutModal.Visible = not loadoutModal.Visible
            if loadoutModal.Visible then RefreshLoadoutsUI() end
        end
    end)

    -- Черный рынок
    local marketModal = Instance.new("Frame")
    marketModal.Parent = hud
    marketModal.Name = "MarketModal"
    marketModal.Size = UDim2.new(0, 520, 0, 320)
    marketModal.Position = UDim2.new(0.5, -260, 0.5, -160)
    marketModal.BackgroundColor3 = Color3.fromRGB(18, 22, 28)
    marketModal.Visible = false
    marketModal.ZIndex = 50
    Instance.new("UICorner", marketModal).CornerRadius = UDim.new(0, 12)

    local mTitle = Instance.new("TextLabel")
    mTitle.Parent = marketModal
    mTitle.Size = UDim2.new(1, -40, 0, 45)
    mTitle.Position = UDim2.new(0, 20, 0, 8)
    mTitle.Text = Locale.Get("MarketTitle")
    mTitle.TextColor3 = Color3.fromRGB(240, 180, 40)
    mTitle.Font = Enum.Font.GothamBlack
    mTitle.TextSize = 16
    mTitle.TextXAlignment = Enum.TextXAlignment.Left
    mTitle.BackgroundTransparency = 1
    mTitle.ZIndex = 51

    local mClose = Instance.new("TextButton")
    mClose.Parent = marketModal
    mClose.Size = UDim2.new(0, 32, 0, 32)
    mClose.Position = UDim2.new(1, -42, 0, 12)
    mClose.Text = "X"
    mClose.TextColor3 = Color3.fromRGB(255, 255, 255)
    mClose.BackgroundColor3 = Color3.fromRGB(160, 40, 40)
    mClose.Font = Enum.Font.GothamBold
    mClose.ZIndex = 52
    Instance.new("UICorner", mClose).CornerRadius = UDim.new(0, 6)
    mClose.Activated:Connect(function() marketModal.Visible = false end)

    local activeMarketTab = "Upgrades"
    local ownedHideoutDecos: { [string]: boolean } = {}

    local mTabBar = Instance.new("Frame")
    mTabBar.Parent = marketModal
    mTabBar.Size = UDim2.new(1, -40, 0, 28)
    mTabBar.Position = UDim2.fromOffset(20, 50)
    mTabBar.BackgroundTransparency = 1
    mTabBar.ZIndex = 51
    local mTabLayout = Instance.new("UIListLayout")
    mTabLayout.FillDirection = Enum.FillDirection.Horizontal
    mTabLayout.Padding = UDim.new(0, 8)
    mTabLayout.Parent = mTabBar

    local mTabUpgradesBtn = Instance.new("TextButton")
    mTabUpgradesBtn.Parent = mTabBar
    mTabUpgradesBtn.Size = UDim2.new(0.48, 0, 1, 0)
    mTabUpgradesBtn.Text = Locale.Get("MarketTabUpgrades")
    mTabUpgradesBtn.Font = Enum.Font.GothamBold
    mTabUpgradesBtn.TextSize = 11
    mTabUpgradesBtn.ZIndex = 52
    Instance.new("UICorner", mTabUpgradesBtn).CornerRadius = UDim.new(0, 5)

    local mTabDecorBtn = Instance.new("TextButton")
    mTabDecorBtn.Parent = mTabBar
    mTabDecorBtn.Size = UDim2.new(0.48, 0, 1, 0)
    mTabDecorBtn.Text = Locale.Get("MarketTabDecor")
    mTabDecorBtn.Font = Enum.Font.GothamBold
    mTabDecorBtn.TextSize = 11
    mTabDecorBtn.ZIndex = 52
    Instance.new("UICorner", mTabDecorBtn).CornerRadius = UDim.new(0, 5)

    local mScroll = Instance.new("ScrollingFrame")
    mScroll.Parent = marketModal
    mScroll.Size = UDim2.new(1, -40, 1, -96)
    mScroll.Position = UDim2.new(0, 20, 0, 84)
    mScroll.BackgroundTransparency = 1
    mScroll.BorderSizePixel = 0
    mScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
    mScroll.CanvasSize = UDim2.new(0, 0, 0, 0)
    mScroll.ZIndex = 51
    Instance.new("UIListLayout", mScroll).Padding = UDim.new(0, 8)

    local function updateMarketTabStyles()
        mTabUpgradesBtn.BackgroundColor3 = activeMarketTab == "Upgrades" and Color3.fromRGB(40, 120, 95) or Color3.fromRGB(28, 33, 42)
        mTabUpgradesBtn.TextColor3 = activeMarketTab == "Upgrades" and Color3.new(1, 1, 1) or Color3.fromRGB(165, 175, 190)
        mTabDecorBtn.BackgroundColor3 = activeMarketTab == "Decor" and Color3.fromRGB(40, 120, 95) or Color3.fromRGB(28, 33, 42)
        mTabDecorBtn.TextColor3 = activeMarketTab == "Decor" and Color3.new(1, 1, 1) or Color3.fromRGB(165, 175, 190)
    end

    local function RefreshMarketUI()
        updateMarketTabStyles()
        for _, child in mScroll:GetChildren() do
            if child:IsA("Frame") then child:Destroy() end
        end

        if activeMarketTab == "Decor" then
            for _, deco in ipairs(HideoutDecoConfig.Items) do
                local row = Instance.new("Frame")
                row.Parent = mScroll
                row.Size = UDim2.new(1, -10, 0, 62)
                row.BackgroundColor3 = Color3.fromRGB(28, 33, 42)
                row.ZIndex = 52
                Instance.new("UICorner", row).CornerRadius = UDim.new(0, 6)

                local infoLabel = Instance.new("TextLabel")
                infoLabel.Parent = row
                infoLabel.Size = UDim2.new(0.65, 0, 1, -6)
                infoLabel.Position = UDim2.new(0, 12, 0, 3)
                infoLabel.Text = string.format("%s\n%s", Locale.Get(deco.NameKey), Locale.Get(deco.DescKey))
                infoLabel.TextColor3 = Color3.fromRGB(255, 255, 255)
                infoLabel.Font = Enum.Font.GothamMedium
                infoLabel.TextSize = 11
                infoLabel.TextWrapped = true
                infoLabel.TextXAlignment = Enum.TextXAlignment.Left
                infoLabel.BackgroundTransparency = 1
                infoLabel.ZIndex = 53

                local buyBtn = Instance.new("TextButton")
                buyBtn.Parent = row
                buyBtn.Size = UDim2.new(0, 110, 0, 36)
                buyBtn.Position = UDim2.new(1, -120, 0.5, -18)
                buyBtn.Font = Enum.Font.GothamBold
                buyBtn.TextSize = 12
                buyBtn.ZIndex = 53
                Instance.new("UICorner", buyBtn).CornerRadius = UDim.new(0, 6)

                if ownedHideoutDecos[deco.Id] then
                    buyBtn.Text = Locale.Get("DecoOwned")
                    buyBtn.BackgroundColor3 = Color3.fromRGB(45, 105, 85)
                    buyBtn.TextColor3 = Color3.fromRGB(210, 255, 220)
                    buyBtn.Active = false
                else
                    buyBtn.Text = Locale.Format("BuyCost", deco.Cost)
                    buyBtn.BackgroundColor3 = Color3.fromRGB(220, 140, 30)
                    buyBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
                    buyBtn.Activated:Connect(function()
                        buyHideoutDecoEvent:FireServer(deco.Id)
                    end)
                end
            end
            return
        end

        for uKey, uData in pairs(LootLogic.UpgradesConfig) do
            local currentLvl = currentUpgrades[uKey] or 0
            local nextCost = LootLogic.GetUpgradeCost(uKey, currentLvl)

            local row = Instance.new("Frame")
            row.Parent = mScroll
            row.Size = UDim2.new(1, -10, 0, 60)
            row.BackgroundColor3 = Color3.fromRGB(28, 33, 42)
            row.ZIndex = 52
            Instance.new("UICorner", row).CornerRadius = UDim.new(0, 6)

            local upgName = uData.NameKey and Locale.Get(uData.NameKey) or uData.Name

            local infoLabel = Instance.new("TextLabel")
            infoLabel.Parent = row
            infoLabel.Size = UDim2.new(0.65, 0, 1, 0)
            infoLabel.Position = UDim2.new(0, 12, 0, 0)
            infoLabel.Text = Locale.Format("UpgradeLevelInfo", upgName, currentLvl, uData.MaxLevel, uData.BonusPerLevel)
            infoLabel.TextColor3 = Color3.fromRGB(255, 255, 255)
            infoLabel.Font = Enum.Font.GothamMedium
            infoLabel.TextSize = 12
            infoLabel.TextXAlignment = Enum.TextXAlignment.Left
            infoLabel.BackgroundTransparency = 1
            infoLabel.ZIndex = 53

            local buyBtn = Instance.new("TextButton")
            buyBtn.Parent = row
            buyBtn.Size = UDim2.new(0, 110, 0, 36)
            buyBtn.Position = UDim2.new(1, -120, 0.5, -18)
            buyBtn.ZIndex = 53
            Instance.new("UICorner", buyBtn).CornerRadius = UDim.new(0, 6)

            if nextCost then
                buyBtn.Text = Locale.Format("BuyUpgradeCost", nextCost)
                buyBtn.BackgroundColor3 = Color3.fromRGB(220, 140, 30)
                buyBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
                buyBtn.Activated:Connect(function()
                    buyUpgradeEvent:FireServer(uKey)
                end)
            else
                buyBtn.Text = Locale.Get("MaxLevel")
                buyBtn.BackgroundColor3 = Color3.fromRGB(60, 65, 75)
                buyBtn.TextColor3 = Color3.fromRGB(180, 180, 180)
            end
        end
    end

    mTabUpgradesBtn.Activated:Connect(function()
        activeMarketTab = "Upgrades"
        RefreshMarketUI()
    end)
    mTabDecorBtn.Activated:Connect(function()
        activeMarketTab = "Decor"
        RefreshMarketUI()
    end)

    hideoutDecoUpdatedEvent.OnClientEvent:Connect(function(newDecos)
        if type(newDecos) == "table" then
            ownedHideoutDecos = newDecos
            if marketModal.Visible then
                RefreshMarketUI()
            end
        end
    end)
    hideoutDecoUpdatedEvent:FireServer()

    upgradesUpdatedEvent.OnClientEvent:Connect(function(newUpgrades, openUI)
        currentUpgrades = newUpgrades
        spotBeam.Range = LootLogic.GetEffectiveFlashlightRange(75, currentUpgrades.Battery)
        local effW = LootLogic.GetEffectiveMaxWeight(currentLoadout.MaxWeight, currentUpgrades.Pockets)
        weightLabel.Text = Locale.Format("WeightLabel", currentInventoryData.TotalWeight, effW)

        if openUI then marketModal.Visible = true end
        if marketModal.Visible then RefreshMarketUI() end
    end)

    -- =========================================================================
    -- ГАРДЕРОБ И МАГАЗИН МАСОК (Wardrobe Modal)
    -- =========================================================================
    local playerCosmeticsData: { Owned: { [string]: boolean }, EquippedMask: string?, EquippedGrapple: string? } = {
        Owned = { DefaultGrapple = true },
        EquippedMask = nil,
        EquippedGrapple = "DefaultGrapple"
    }

    local wardrobeModal = Instance.new("Frame")
    wardrobeModal.Name = "WardrobeModal"
    wardrobeModal.Parent = hud
    wardrobeModal.Size = UDim2.new(0, 540, 0, 360)
    wardrobeModal.AnchorPoint = Vector2.new(0.5, 0.5)
    wardrobeModal.Position = UDim2.new(0.5, 0, 0.5, 0)
    wardrobeModal.BackgroundColor3 = Color3.fromRGB(18, 20, 28)
    wardrobeModal.Visible = false
    wardrobeModal.ZIndex = 80
    Instance.new("UICorner", wardrobeModal).CornerRadius = UDim.new(0, 12)

    local wTitle = Instance.new("TextLabel")
    wTitle.Parent = wardrobeModal
    wTitle.Size = UDim2.new(1, -50, 0, 45)
    wTitle.Position = UDim2.new(0, 20, 0, 8)
    wTitle.Text = "🎭 " .. Locale.Get("WardrobeTitle")
    wTitle.TextColor3 = Color3.fromRGB(255, 140, 220)
    wTitle.Font = Enum.Font.GothamBlack
    wTitle.TextSize = 18
    wTitle.TextXAlignment = Enum.TextXAlignment.Left
    wTitle.BackgroundTransparency = 1
    wTitle.ZIndex = 81

    local wClose = Instance.new("TextButton")
    wClose.Parent = wardrobeModal
    wClose.Size = UDim2.new(0, 32, 0, 32)
    wClose.Position = UDim2.new(1, -42, 0, 10)
    wClose.Text = "X"
    wClose.TextColor3 = Color3.fromRGB(255, 255, 255)
    wClose.Font = Enum.Font.GothamBold
    wClose.TextSize = 14
    wClose.BackgroundColor3 = Color3.fromRGB(45, 50, 60)
    wClose.ZIndex = 81
    Instance.new("UICorner", wClose).CornerRadius = UDim.new(0, 8)
    wClose.MouseButton1Click:Connect(function()
        wardrobeModal.Visible = false
    end)

    local wList = Instance.new("ScrollingFrame")
    wList.Parent = wardrobeModal
    wList.Size = UDim2.new(1, -32, 1, -65)
    wList.Position = UDim2.new(0, 16, 0, 55)
    wList.BackgroundTransparency = 1
    wList.BorderSizePixel = 0
    wList.ScrollBarThickness = 5
    wList.ZIndex = 81
    local wLayout = Instance.new("UIListLayout")
    wLayout.Padding = UDim.new(0, 8)
    wLayout.Parent = wList

    local function RefreshWardrobeUI()
        for _, child in wList:GetChildren() do
            if child:IsA("Frame") then child:Destroy() end
        end

        local items = CosmeticsConfig.Items
        for _, item in ipairs(items) do
            local card = Instance.new("Frame")
            card.Parent = wList
            card.Size = UDim2.new(1, -8, 0, 65)
            card.BackgroundColor3 = Color3.fromRGB(26, 30, 40)
            card.ZIndex = 82
            Instance.new("UICorner", card).CornerRadius = UDim.new(0, 8)

            local itemName = item.NameKey and Locale.Get(item.NameKey) or item.Name
            local itemDesc = item.DescKey and Locale.Get(item.DescKey) or item.Description
            local catTag = item.Category == "Mask" and Locale.Get("CosmeticMaskTag") or Locale.Get("CosmeticGrappleTag")

            local nameLbl = Instance.new("TextLabel")
            nameLbl.Parent = card
            nameLbl.Size = UDim2.new(1, -160, 0, 22)
            nameLbl.Position = UDim2.new(0, 12, 0, 8)
            nameLbl.Text = string.format("%s [%s]", itemName, catTag)
            nameLbl.TextColor3 = Color3.fromRGB(240, 240, 250)
            nameLbl.Font = Enum.Font.GothamBold
            nameLbl.TextSize = 14
            nameLbl.TextXAlignment = Enum.TextXAlignment.Left
            nameLbl.BackgroundTransparency = 1
            nameLbl.ZIndex = 83

            local descLbl = Instance.new("TextLabel")
            descLbl.Parent = card
            descLbl.Size = UDim2.new(1, -160, 0, 26)
            descLbl.Position = UDim2.new(0, 12, 0, 32)
            descLbl.Text = itemDesc
            descLbl.TextColor3 = Color3.fromRGB(160, 170, 185)
            descLbl.Font = Enum.Font.Gotham
            descLbl.TextSize = 11
            descLbl.TextXAlignment = Enum.TextXAlignment.Left
            descLbl.TextWrapped = true
            descLbl.BackgroundTransparency = 1
            descLbl.ZIndex = 83

            local actionBtn = Instance.new("TextButton")
            actionBtn.Parent = card
            actionBtn.Size = UDim2.new(0, 130, 0, 36)
            actionBtn.Position = UDim2.new(1, -142, 0.5, -18)
            actionBtn.Font = Enum.Font.GothamBold
            actionBtn.TextSize = 13
            actionBtn.ZIndex = 83
            Instance.new("UICorner", actionBtn).CornerRadius = UDim.new(0, 6)

            local isOwned = playerCosmeticsData.Owned[item.Id] == true
            local isEquipped = (item.Category == "Mask" and playerCosmeticsData.EquippedMask == item.Id)
                or (item.Category == "Grapple" and playerCosmeticsData.EquippedGrapple == item.Id)

            if isEquipped then
                actionBtn.Text = "★ " .. Locale.Get("CosmeticEquipped")
                actionBtn.BackgroundColor3 = Color3.fromRGB(50, 180, 90)
                actionBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
                actionBtn.MouseButton1Click:Connect(function()
                    equipCosmeticEvent:FireServer(item.Id)
                end)
            elseif isOwned then
                actionBtn.Text = Locale.Get("CosmeticEquip")
                actionBtn.BackgroundColor3 = Color3.fromRGB(60, 130, 220)
                actionBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
                actionBtn.MouseButton1Click:Connect(function()
                    equipCosmeticEvent:FireServer(item.Id)
                end)
            else
                actionBtn.Text = Locale.Format("BuyCost", item.Cost)
                actionBtn.BackgroundColor3 = Color3.fromRGB(220, 150, 30)
                actionBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
                actionBtn.MouseButton1Click:Connect(function()
                    buyCosmeticEvent:FireServer(item.Id)
                end)
            end
        end

        wList.CanvasSize = UDim2.new(0, 0, 0, #items * 74)
    end

    cosmeticsUpdatedEvent.OnClientEvent:Connect(function(newCosmetics)
        if type(newCosmetics) == "table" then
            playerCosmeticsData = newCosmetics
            if wardrobeModal.Visible then
                RefreshWardrobeUI()
            end
        end
    end)

    local commandModal
    local RefreshCommandRoom

    openHideoutStationEvent.OnClientEvent:Connect(function(stationName)
        if stationName == "Armory" then
            marketModal.Visible = false
            loadoutModal.Visible = true
            RefreshLoadoutsUI()
        elseif stationName == "Workshop" then
            loadoutModal.Visible = false
            marketModal.Visible = true
            RefreshMarketUI()
        elseif stationName == "Command" then
            commandModal.Visible = true
            RefreshCommandRoom()
        elseif stationName == "Wardrobe" then
            marketModal.Visible = false
            loadoutModal.Visible = false
            commandModal.Visible = false
            wardrobeModal.Visible = true
            RefreshWardrobeUI()
        end
    end)

    -- Command room
    commandModal = Instance.new("Frame")
    commandModal.Name = "CommandRoomModal"
    commandModal.Parent = hud
    commandModal.Size = UDim2.new(0, 520, 0, 390)
    commandModal.AnchorPoint = Vector2.new(0.5, 0.5)
    commandModal.Position = UDim2.new(0.5, 0, 0.5, 0)
    commandModal.BackgroundColor3 = Color3.fromRGB(15, 23, 29)
    commandModal.Visible = false
    commandModal.ZIndex = 70
    Instance.new("UICorner", commandModal).CornerRadius = UDim.new(0, 10)

    local commandTitle = Instance.new("TextLabel")
    commandTitle.Parent = commandModal
    commandTitle.Size = UDim2.new(1, -170, 0, 36)
    commandTitle.Position = UDim2.new(0, 16, 0, 8)
    commandTitle.BackgroundTransparency = 1
    commandTitle.Text = Locale.Get("CommandTitle")
    commandTitle.TextColor3 = Color3.fromRGB(100, 220, 160)
    commandTitle.Font = Enum.Font.GothamBold
    commandTitle.TextSize = 16
    commandTitle.TextXAlignment = Enum.TextXAlignment.Left
    commandTitle.ZIndex = 71

    local commandClose = Instance.new("TextButton")
    commandClose.Parent = commandModal
    commandClose.Size = UDim2.new(0, 34, 0, 30)
    commandClose.Position = UDim2.new(1, -46, 0, 10)
    commandClose.Text = "X"
    commandClose.TextColor3 = Color3.new(1, 1, 1)
    commandClose.BackgroundColor3 = Color3.fromRGB(135, 45, 45)
    commandClose.Font = Enum.Font.GothamBold
    commandClose.ZIndex = 72
    commandClose.MouseButton1Click:Connect(function()
        commandModal.Visible = false
        local character = player.Character
        local humanoid = character and character:FindFirstChildOfClass("Humanoid")
        if humanoid then
            local camera = workspace.CurrentCamera
            camera.CameraSubject = humanoid
        end
    end)

    local commandRefresh = Instance.new("TextButton")
    commandRefresh.Parent = commandModal
    commandRefresh.Size = UDim2.new(0, 100, 0, 30)
    commandRefresh.Position = UDim2.new(1, -154, 0, 10)
    commandRefresh.Text = Locale.Get("CommandRefresh")
    commandRefresh.TextColor3 = Color3.new(1, 1, 1)
    commandRefresh.BackgroundColor3 = Color3.fromRGB(45, 90, 115)
    commandRefresh.Font = Enum.Font.GothamBold
    commandRefresh.TextSize = 12
    commandRefresh.ZIndex = 72

    -- Вкладки управления (Контракты / Лидерборд / Отряд)
    local activeCommandTab = "Contracts"
    local tabContainer = Instance.new("Frame")
    tabContainer.Parent = commandModal
    tabContainer.Size = UDim2.new(1, -32, 0, 32)
    tabContainer.Position = UDim2.new(0, 16, 0, 46)
    tabContainer.BackgroundTransparency = 1
    tabContainer.ZIndex = 71

    local tabLayout = Instance.new("UIListLayout")
    tabLayout.FillDirection = Enum.FillDirection.Horizontal
    tabLayout.Padding = UDim.new(0, 8)
    tabLayout.Parent = tabContainer

    local tabBtns: { [string]: TextButton } = {}

    local function createTabBtn(id: string, label: string)
        local btn = Instance.new("TextButton")
        btn.Name = "Tab_" .. id
        btn.Parent = tabContainer
        btn.Size = UDim2.new(0.31, 0, 1, 0)
        btn.Text = label
        btn.Font = Enum.Font.GothamBold
        btn.TextSize = 12
        btn.ZIndex = 72
        Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 6)
        tabBtns[id] = btn
        return btn
    end

    local tabContractsBtn = createTabBtn("Contracts", "📋 " .. Locale.Get("TabContracts"))
    local tabLeaderboardBtn = createTabBtn("Leaderboard", "🏆 " .. Locale.Get("TabLeaderboard"))
    local tabSquadBtn = createTabBtn("Squad", "📡 " .. Locale.Get("TabSpectate"))

    local commandStatus = Instance.new("TextLabel")
    commandStatus.Parent = commandModal
    commandStatus.Size = UDim2.new(1, -32, 0, 20)
    commandStatus.Position = UDim2.new(0, 16, 0, 82)
    commandStatus.BackgroundTransparency = 1
    commandStatus.Text = ""
    commandStatus.TextColor3 = Color3.fromRGB(180, 195, 205)
    commandStatus.Font = Enum.Font.Gotham
    commandStatus.TextSize = 11
    commandStatus.TextXAlignment = Enum.TextXAlignment.Left
    commandStatus.ZIndex = 71

    local commandList = Instance.new("ScrollingFrame")
    commandList.Parent = commandModal
    commandList.Size = UDim2.new(1, -32, 1, -112)
    commandList.Position = UDim2.new(0, 16, 0, 104)
    commandList.BackgroundTransparency = 1
    commandList.BorderSizePixel = 0
    commandList.ScrollBarThickness = 5
    commandList.ZIndex = 71
    local commandLayout = Instance.new("UIListLayout")
    commandLayout.Padding = UDim.new(0, 6)
    commandLayout.Parent = commandList

    local function updateTabStyles()
        for id, btn in tabBtns do
            if id == activeCommandTab then
                btn.BackgroundColor3 = Color3.fromRGB(40, 120, 95)
                btn.TextColor3 = Color3.new(1, 1, 1)
            else
                btn.BackgroundColor3 = Color3.fromRGB(24, 32, 40)
                btn.TextColor3 = Color3.fromRGB(160, 175, 185)
            end
        end
    end

    RefreshCommandRoom = function()
        for _, child in commandList:GetChildren() do
            if child:IsA("Frame") then child:Destroy() end
        end
        updateTabStyles()

        if activeCommandTab == "Contracts" then
            commandStatus.Text = Locale.Get("ContractsModalTitle")
            local success, data = pcall(function()
                return getDailyContractsFunction:InvokeServer()
            end)
            if not success or type(data) ~= "table" or type(data.Contracts) ~= "table" then
                commandStatus.Text = Locale.Get("CommandFailed")
                return
            end

            local contracts = data.Contracts
            local completedMap = data.Completed or {}
            local progressMap = data.Progress or {}

            for index, contract in ipairs(contracts) do
                local card = Instance.new("Frame")
                card.Parent = commandList
                card.Size = UDim2.new(1, -8, 0, 64)
                card.BackgroundColor3 = Color3.fromRGB(25, 34, 42)
                card.LayoutOrder = index
                card.ZIndex = 72
                Instance.new("UICorner", card).CornerRadius = UDim.new(0, 6)

                local isDone = completedMap[contract.Id] == true

                local titleLabel = Instance.new("TextLabel")
                titleLabel.Parent = card
                titleLabel.Size = UDim2.new(1, -130, 0, 24)
                titleLabel.Position = UDim2.new(0, 12, 0, 8)
                titleLabel.BackgroundTransparency = 1
                titleLabel.Text = contract.TitleKey and Locale.Get(contract.TitleKey) or contract.Title
                titleLabel.TextColor3 = isDone and Color3.fromRGB(140, 230, 170) or Color3.fromRGB(240, 245, 250)
                titleLabel.Font = Enum.Font.GothamBold
                titleLabel.TextSize = 13
                titleLabel.TextXAlignment = Enum.TextXAlignment.Left
                titleLabel.ZIndex = 73

                local rewardLabel = Instance.new("TextLabel")
                rewardLabel.Parent = card
                rewardLabel.Size = UDim2.new(0.5, 0, 0, 20)
                rewardLabel.Position = UDim2.new(0, 12, 0, 34)
                rewardLabel.BackgroundTransparency = 1
                rewardLabel.Text = Locale.Format("ContractReward", contract.RewardCash)
                rewardLabel.TextColor3 = Color3.fromRGB(255, 215, 60)
                rewardLabel.Font = Enum.Font.GothamMedium
                rewardLabel.TextSize = 12
                rewardLabel.TextXAlignment = Enum.TextXAlignment.Left
                rewardLabel.ZIndex = 73

                local statusBadge = Instance.new("TextLabel")
                statusBadge.Parent = card
                statusBadge.Size = UDim2.new(0, 110, 0, 28)
                statusBadge.Position = UDim2.new(1, -120, 0.5, -14)
                statusBadge.Font = Enum.Font.GothamBold
                statusBadge.TextSize = 11
                statusBadge.ZIndex = 73
                Instance.new("UICorner", statusBadge).CornerRadius = UDim.new(0, 4)

                if isDone then
                    statusBadge.Text = "✔ " .. Locale.Get("ContractCompleted")
                    statusBadge.BackgroundColor3 = Color3.fromRGB(30, 110, 65)
                    statusBadge.TextColor3 = Color3.fromRGB(210, 255, 220)
                else
                    local curProg = progressMap[contract.Id] or 0
                    statusBadge.Text = string.format("%d / %d", math.min(curProg, contract.TargetAmount), contract.TargetAmount)
                    statusBadge.BackgroundColor3 = Color3.fromRGB(45, 55, 68)
                    statusBadge.TextColor3 = Color3.fromRGB(210, 220, 230)
                end
            end
            commandList.CanvasSize = UDim2.new(0, 0, 0, #contracts * 70)

        elseif activeCommandTab == "Leaderboard" then
            commandStatus.Text = Locale.Get("LeaderboardTitle")
            local success, topPlayers = pcall(function()
                return getLeaderboardFunction:InvokeServer()
            end)
            if not success or type(topPlayers) ~= "table" then
                commandStatus.Text = Locale.Get("CommandFailed")
                return
            end

            if #topPlayers == 0 then
                local emptyLabel = Instance.new("TextLabel")
                emptyLabel.Parent = commandList
                emptyLabel.Size = UDim2.new(1, -8, 0, 48)
                emptyLabel.BackgroundTransparency = 1
                emptyLabel.Text = Locale.Get("LeaderboardEmpty")
                emptyLabel.TextColor3 = Color3.fromRGB(160, 175, 185)
                emptyLabel.Font = Enum.Font.Gotham
                emptyLabel.TextSize = 13
                emptyLabel.ZIndex = 72
                commandList.CanvasSize = UDim2.new(0, 0, 0, 60)
            else
                for index, entry in ipairs(topPlayers) do
                    local row = Instance.new("Frame")
                    row.Parent = commandList
                    row.Size = UDim2.new(1, -8, 0, 44)
                    row.BackgroundColor3 = index == 1 and Color3.fromRGB(35, 45, 50) or Color3.fromRGB(25, 34, 42)
                    row.LayoutOrder = index
                    row.ZIndex = 72
                    Instance.new("UICorner", row).CornerRadius = UDim.new(0, 6)

                    local rankColor = Color3.fromRGB(210, 220, 230)
                    if index == 1 then
                        rankColor = Color3.fromRGB(255, 215, 60)
                    elseif index == 2 then
                        rankColor = Color3.fromRGB(200, 215, 225)
                    elseif index == 3 then
                        rankColor = Color3.fromRGB(205, 140, 90)
                    end

                    local rankLabel = Instance.new("TextLabel")
                    rankLabel.Parent = row
                    rankLabel.Size = UDim2.new(0, 44, 1, 0)
                    rankLabel.Position = UDim2.new(0, 10, 0, 0)
                    rankLabel.BackgroundTransparency = 1
                    rankLabel.Text = "#" .. tostring(index)
                    rankLabel.TextColor3 = rankColor
                    rankLabel.Font = Enum.Font.GothamBlack
                    rankLabel.TextSize = 14
                    rankLabel.TextXAlignment = Enum.TextXAlignment.Left
                    rankLabel.ZIndex = 73

                    local nameLabel = Instance.new("TextLabel")
                    nameLabel.Parent = row
                    nameLabel.Size = UDim2.new(0.55, 0, 1, 0)
                    nameLabel.Position = UDim2.new(0, 56, 0, 0)
                    nameLabel.BackgroundTransparency = 1
                    nameLabel.Text = entry.UserName or ("Player_" .. tostring(entry.UserId))
                    nameLabel.TextColor3 = Color3.fromRGB(240, 245, 250)
                    nameLabel.Font = Enum.Font.GothamMedium
                    nameLabel.TextSize = 13
                    nameLabel.TextXAlignment = Enum.TextXAlignment.Left
                    nameLabel.ZIndex = 73

                    local cashLabel = Instance.new("TextLabel")
                    cashLabel.Parent = row
                    cashLabel.Size = UDim2.new(0, 120, 1, 0)
                    cashLabel.Position = UDim2.new(1, -130, 0, 0)
                    cashLabel.BackgroundTransparency = 1
                    cashLabel.Text = "$" .. tostring(entry.Value)
                    cashLabel.TextColor3 = Color3.fromRGB(100, 225, 160)
                    cashLabel.Font = Enum.Font.GothamBold
                    cashLabel.TextSize = 13
                    cashLabel.TextXAlignment = Enum.TextXAlignment.Right
                    cashLabel.ZIndex = 73
                end
                commandList.CanvasSize = UDim2.new(0, 0, 0, #topPlayers * 50)
            end

        elseif activeCommandTab == "Squad" then
            local success, roster = pcall(function()
                return getRaidStatusFunction:InvokeServer()
            end)
            if not success or type(roster) ~= "table" then
                commandStatus.Text = Locale.Get("CommandFailed")
                return
            end

            local activeCount = 0
            for index, entry in ipairs(roster) do
                if entry.CanSpectate then activeCount += 1 end
                local row = Instance.new("Frame")
                row.Parent = commandList
                row.Size = UDim2.new(1, -8, 0, 48)
                row.BackgroundColor3 = Color3.fromRGB(27, 37, 44)
                row.LayoutOrder = index
                row.ZIndex = 72
                Instance.new("UICorner", row).CornerRadius = UDim.new(0, 6)

                local nameLabel = Instance.new("TextLabel")
                nameLabel.Parent = row
                nameLabel.Size = UDim2.new(0.62, 0, 1, 0)
                nameLabel.Position = UDim2.new(0, 12, 0, 0)
                nameLabel.BackgroundTransparency = 1
                local localizedStatus = entry.StatusKey and Locale.Get(entry.StatusKey) or Locale.Resolve(entry.Status)
                nameLabel.Text = entry.DisplayName .. "  —  " .. localizedStatus
                nameLabel.TextColor3 = Color3.fromRGB(230, 235, 240)
                nameLabel.Font = Enum.Font.GothamMedium
                nameLabel.TextSize = 12
                nameLabel.TextXAlignment = Enum.TextXAlignment.Left
                nameLabel.ZIndex = 73

                if entry.CanSpectate then
                    local watchButton = Instance.new("TextButton")
                    watchButton.Parent = row
                    watchButton.Size = UDim2.new(0, 112, 0, 30)
                    watchButton.Position = UDim2.new(1, -122, 0.5, -15)
                    watchButton.Text = Locale.Get("CommandSpectate")
                    watchButton.TextColor3 = Color3.new(1, 1, 1)
                    watchButton.BackgroundColor3 = Color3.fromRGB(40, 115, 85)
                    watchButton.Font = Enum.Font.GothamBold
                    watchButton.TextSize = 11
                    watchButton.ZIndex = 73
                    watchButton.MouseButton1Click:Connect(function()
                        local target = Players:GetPlayerByUserId(entry.UserId)
                        local targetCharacter = target and target.Character
                        local targetHumanoid = targetCharacter and targetCharacter:FindFirstChildOfClass("Humanoid")
                        if targetHumanoid and targetHumanoid.Health > 0 then
                            local camera = workspace.CurrentCamera
                            camera.CameraSubject = targetHumanoid
                            commandStatus.Text = Locale.Format("SpectatingTarget", entry.DisplayName)
                        else
                            commandStatus.Text = Locale.Get("SpectateUnavailable")
                        end
                    end)
                end
            end

            commandStatus.Text = Locale.Format("CommandActiveCount", activeCount)
            commandList.CanvasSize = UDim2.new(0, 0, 0, #roster * 54)
        end
    end

    tabContractsBtn.MouseButton1Click:Connect(function()
        activeCommandTab = "Contracts"
        RefreshCommandRoom()
    end)

    tabLeaderboardBtn.MouseButton1Click:Connect(function()
        activeCommandTab = "Leaderboard"
        RefreshCommandRoom()
    end)

    tabSquadBtn.MouseButton1Click:Connect(function()
        activeCommandTab = "Squad"
        RefreshCommandRoom()
    end)

    commandRefresh.MouseButton1Click:Connect(RefreshCommandRoom)

    contractsUpdatedEvent.OnClientEvent:Connect(function()
        if commandModal.Visible and activeCommandTab == "Contracts" then
            RefreshCommandRoom()
        end
    end)

    loadoutAppliedEvent.OnClientEvent:Connect(function(appliedLoadout, appliedUpgrades)
        currentLoadout = appliedLoadout
        if appliedUpgrades then currentUpgrades = appliedUpgrades end
        spotBeam.Range = LootLogic.GetEffectiveFlashlightRange(75, currentUpgrades.Battery)
        local effW = LootLogic.GetEffectiveMaxWeight(currentLoadout.MaxWeight, currentUpgrades.Pockets)
        weightLabel.Text = Locale.Format("WeightLabel", currentInventoryData.TotalWeight, effW)
        if loadoutModal.Visible then RefreshLoadoutsUI() end
    end)

    inventoryUpdatedEvent.OnClientEvent:Connect(function(invData, message)
        if invData and invData.TotalValue ~= nil then
            currentInventoryData = invData
            lootLabel.Text = Locale.Format("LootLabel", invData.TotalValue)
            local effW = LootLogic.GetEffectiveMaxWeight(currentLoadout.MaxWeight, currentUpgrades.Pockets)
            weightLabel.Text = Locale.Format("WeightLabel", invData.TotalWeight, effW)
            if invModal.Visible then RefreshInventoryList() end
        end
        if message then
            local resolvedMessage = Locale.Resolve(message)
            if resolvedMessage ~= "" then
                PlayLocalSFX("Pickup")
                ShowToast(resolvedMessage)
            end
        end
    end)

    currentPhaseValue.Changed:Connect(function(phase)
        if phase == "LobbyPhase" or phase == "LootPhase" then
            currentExtractionMode = "inactive"
            currentExtractionRemaining = 0
            extractionLabel.Text = Locale.Get("ExtractionInactive")
        end
    end)

    extractionProgressEvent.OnClientEvent:Connect(function(remaining, completed)
        if currentPhaseValue.Value ~= "ExtractionPhase" then return end
        if completed then
            currentExtractionMode = "success"
            extractionLabel.Text = Locale.Get("ExtractionSuccess")
        elseif remaining < 0 then
            currentExtractionMode = "aborted"
            extractionLabel.Text = Locale.Get("ExtractionAborted")
        else
            currentExtractionMode = "progress"
            currentExtractionRemaining = remaining
            extractionLabel.Text = Locale.Format("ExtractionProgress", remaining)
        end
    end)

    local function formatSummaryDetails(escaped: boolean, lootValue: number, itemCount: number, totalCash: number, breakdown: any?): string
        if not escaped then
            return Locale.Format("SummaryFailedDetails", totalCash)
        end
        if type(breakdown) == "table" then
            local lines = {
                Locale.Format("SummaryItemsLine", itemCount),
                Locale.Format("SummaryBaseLootLine", breakdown.BaseLootValue or lootValue),
            }
            local streakPct = breakdown.StreakBonusPercent or 0
            if streakPct > 0 then
                table.insert(lines, Locale.Format("SummaryStreakBonusLine", streakPct))
            end
            local coopPct = breakdown.CoopBonusPercent or 0
            if coopPct > 0 then
                table.insert(lines, Locale.Format("SummaryCoopBonusLine", coopPct))
            end
            table.insert(lines, Locale.Format("SummaryPayoutLine", breakdown.FinalPayout or lootValue))
            table.insert(lines, Locale.Format("SummaryBalanceLine", breakdown.TotalCash or totalCash))
            return table.concat(lines, "\n")
        end
        return Locale.Format("SummarySuccessDetails", itemCount, lootValue, totalCash)
    end

    raidSummaryEvent.OnClientEvent:Connect(function(escaped, lootValue, itemCount, totalCash, breakdown)
        lastSummaryData = {
            Escaped = escaped == true,
            LootValue = lootValue or 0,
            ItemCount = itemCount or 0,
            TotalCash = totalCash or 0,
            Breakdown = breakdown,
        }
        summaryTitle.Text = escaped and Locale.Get("SummarySuccessTitle") or Locale.Get("SummaryFailedTitle")
        summaryTitle.TextColor3 = escaped and Color3.fromRGB(0, 255, 180) or Color3.fromRGB(255, 130, 100)
        summaryDetails.Text = formatSummaryDetails(escaped == true, lootValue or 0, itemCount or 0, totalCash or 0, breakdown)
        summaryModal.Visible = true
    end)

    local cardScale = Instance.new("UIScale")
    cardScale.Parent = card
    local modalScales = {}
    for _, panel in {summaryModal, replayModal, invModal, loadoutModal, marketModal, wardrobeModal, commandModal} do
        local scale = Instance.new("UIScale")
        scale.Parent = panel
        modalScales[panel] = scale
    end
    local function fitHUD()
        local size = hud.AbsoluteSize
        local compact = size.X < 800
        cardScale.Scale = math.min(1, size.X / 520)
        toastContainer.Position = if size.X < 1000 then UDim2.fromOffset(10, 125) else UDim2.fromOffset(20, 20)
        toastContainer.Size = UDim2.fromOffset(if compact then math.min(340, size.X * 0.44) else 340, 180)
        for panel, scale in modalScales do
            scale.Scale = math.clamp(math.min((size.X - 12) / panel.Size.X.Offset, (size.Y - 16) / panel.Size.Y.Offset), 0.1, 1)
        end
    end
    hud:GetPropertyChangedSignal("AbsoluteSize"):Connect(fitHUD)
    fitHUD()

    Locale.OnLanguageChanged(function()
        lootLabel.Text = Locale.Format("LootLabel", currentInventoryData.TotalValue)
        if cashValue then
            cashLabel.Text = Locale.Format("BalanceLabel", cashValue.Value)
        end
        local effMax = LootLogic.GetEffectiveMaxWeight(currentLoadout.MaxWeight, currentUpgrades.Pockets)
        weightLabel.Text = Locale.Format("WeightLabel", currentInventoryData.TotalWeight, effMax)
        controlsHint.Text = Locale.Get("ControlsHint")
        alertLabel.Text = Locale.Format("AlertLevelText", currentAlertLevel)
        healthText.Text = Locale.Format("HealthLabel", currentHp, currentMaxHp)
        if currentExtractionMode == "success" then
            extractionLabel.Text = Locale.Get("ExtractionSuccess")
        elseif currentExtractionMode == "aborted" then
            extractionLabel.Text = Locale.Get("ExtractionAborted")
        elseif currentExtractionMode == "progress" then
            extractionLabel.Text = Locale.Format("ExtractionProgress", currentExtractionRemaining)
        else
            extractionLabel.Text = Locale.Get("ExtractionInactive")
        end

        downedTitle.Text = Locale.Get("DownedBannerTitle")
        downedTimerLabel.Text = Locale.Format("DownedBannerTimer", currentDownedRemaining)
        loadoutsButton.Text = Locale.Get("LoadoutsButton")
        helpButton.Text = Locale.Get("HelpButton")
        helpTitle.Text = Locale.Get("HelpTitle")
        helpBody.Text = Locale.Get("HelpBody")
        helpClose.Text = Locale.Get("HelpClose")
        settingsTitle.Text = Locale.Get("SettingsTitle")
        volLabel.Text = Locale.Get("SettingsSfxVolume")
        langLabel.Text = Locale.Get("SettingsLanguage")
        refreshSettingsStyles()
        updateLangBtnColors()

        title.Text = Locale.Get("BackpackTitle")
        RefreshInventoryList()

        loadoutTitle.Text = Locale.Get("LoadoutsTitle")
        RefreshLoadoutsUI()

        mTitle.Text = Locale.Get("MarketTitle")
        mTabUpgradesBtn.Text = Locale.Get("MarketTabUpgrades")
        mTabDecorBtn.Text = Locale.Get("MarketTabDecor")
        RefreshMarketUI()

        wTitle.Text = "🎭 " .. Locale.Get("WardrobeTitle")
        RefreshWardrobeUI()

        commandTitle.Text = Locale.Get("CommandTitle")
        commandRefresh.Text = Locale.Get("CommandRefresh")
        tabContractsBtn.Text = "📋 " .. Locale.Get("TabContracts")
        tabLeaderboardBtn.Text = "🏆 " .. Locale.Get("TabLeaderboard")
        tabSquadBtn.Text = "📡 " .. Locale.Get("TabSpectate")
        if commandModal.Visible then
            RefreshCommandRoom()
        end

        summaryClose.Text = Locale.Get("SummaryContinue")
        replayButton.Text = Locale.Get("ViewReplayButton")
        if lastSummaryData then
            summaryTitle.Text = lastSummaryData.Escaped and Locale.Get("SummarySuccessTitle") or Locale.Get("SummaryFailedTitle")
            summaryDetails.Text = formatSummaryDetails(
                lastSummaryData.Escaped,
                lastSummaryData.LootValue,
                lastSummaryData.ItemCount,
                lastSummaryData.TotalCash,
                lastSummaryData.Breakdown
            )
        end

        repTitle.Text = Locale.Get("ReplayTitle")
        repLegend.Text = Locale.Get("ReplayLegend")
    end)
end

task.spawn(CreateMainUI)

-- ==========================================
-- ТАЙМЕР РАУНДА
-- ==========================================
local function CreateTimerUI()
    local playerGui = player:WaitForChild("PlayerGui")
    local timerGui = Instance.new("ScreenGui")
    timerGui.Parent = playerGui
    timerGui.Name = "TimerHUD"
    timerGui.ResetOnSpawn = false

    local topBar = Instance.new("Frame")
    topBar.Parent = timerGui
    topBar.Size = UDim2.new(0, 260, 0, 45)
    topBar.Position = UDim2.new(0.5, -130, 0, 15)
    topBar.BackgroundColor3 = Color3.fromRGB(20, 24, 30)
    topBar.BackgroundTransparency = 0.2
    Instance.new("UICorner", topBar).CornerRadius = UDim.new(0, 8)

    local phaseLabel = Instance.new("TextLabel")
    phaseLabel.Parent = topBar
    phaseLabel.Size = UDim2.new(1, 0, 1, 0)
    phaseLabel.Text = "..."
    phaseLabel.TextColor3 = Color3.fromRGB(255, 255, 255)
    phaseLabel.TextSize = 16
    phaseLabel.Font = Enum.Font.GothamBold
    phaseLabel.BackgroundTransparency = 1

    local startRaidButton = Instance.new("TextButton")
    startRaidButton.Parent = timerGui
    startRaidButton.Size = UDim2.new(0, 220, 0, 42)
    startRaidButton.Position = UDim2.new(0.5, -110, 0, 68)
    startRaidButton.BackgroundColor3 = Color3.fromRGB(35, 135, 85)
    startRaidButton.TextColor3 = Color3.new(1, 1, 1)
    startRaidButton.Text = Locale.Get("StartRaidButton")
    startRaidButton.Font = Enum.Font.GothamBold
    startRaidButton.TextSize = 15
    startRaidButton.Visible = currentPhaseValue.Value == "LobbyPhase"
    Instance.new("UICorner", startRaidButton).CornerRadius = UDim.new(0, 8)

    phaseLabel.TextScaled = true
    local function fitTimer()
        local width = timerGui.AbsoluteSize.X
        if width < 800 then
            local available = math.min(260, math.floor(width * 0.45))
            topBar.Position = UDim2.fromOffset(8, 15)
            topBar.Size = UDim2.fromOffset(available, 45)
            startRaidButton.Position = UDim2.fromOffset(8, 68)
            startRaidButton.Size = UDim2.fromOffset(available, 42)
        else
            topBar.Position = UDim2.new(0.5, -130, 0, 15)
            topBar.Size = UDim2.fromOffset(260, 45)
            startRaidButton.Position = UDim2.new(0.5, -110, 0, 68)
            startRaidButton.Size = UDim2.fromOffset(220, 42)
        end
    end
    timerGui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fitTimer)
    fitTimer()
    local limit = Instance.new("UITextSizeConstraint")
    limit.MaxTextSize = 16
    limit.Parent = phaseLabel
    local finishTime = 0

    local function updateTimerTexts()
        local phase = currentPhaseValue.Value
        local inLobby = phase == "LobbyPhase"
        local ready = player:GetAttribute("RaidReady") == true
        local eligible = player:GetAttribute("ReadyEligible") == true
        startRaidButton.Visible = inLobby and eligible
        startRaidButton.Active = startRaidButton.Visible
        startRaidButton.Text = Locale.Get(if ready then "CancelReady" else "StartRaidButton")
        startRaidButton.BackgroundColor3 = if ready then Color3.fromRGB(152, 72, 48) else Color3.fromRGB(35, 135, 85)
        phaseLabel.TextColor3 = Color3.fromRGB(255, 220, 100)
        local left = math.max(0, math.ceil(finishTime - os.clock()))
        if inLobby then
            local seconds = currentPhaseValue:GetAttribute("ReadySeconds") or 0
            local count = currentPhaseValue:GetAttribute("ReadyCount") or 0
            local total = currentPhaseValue:GetAttribute("EligibleCount") or 0
            if not eligible then
                phaseLabel.Text = Locale.Get("ReadyUnavailable")
            elseif seconds > 0 then
                phaseLabel.Text = Locale.Format("ReadyCountdown", count, total, seconds)
            else
                phaseLabel.Text = Locale.Format("ReadyCount", count, total)
            end
        elseif not player:GetAttribute("RaidParticipant") then
            phaseLabel.Text = Locale.Get("RaidWaiting")
        elseif phase == "LootPhase" then
            phaseLabel.Text = Locale.Format("LootPhaseTimer", left)
            phaseLabel.TextColor3 = Color3.fromRGB(0, 220, 255)
        elseif phase == "ExtractionPhase" then
            phaseLabel.Text = Locale.Format("ExtractionPhaseTimer", left)
            phaseLabel.TextColor3 = Color3.fromRGB(0, 255, 140)
        end
    end

    startRaidButton.Activated:Connect(function()
        if currentPhaseValue.Value ~= "LobbyPhase" or not player:GetAttribute("ReadyEligible") then return end
        startRaidEvent:FireServer(not player:GetAttribute("RaidReady"), currentPhaseValue:GetAttribute("LobbyId"))
    end)

    stateChangedEvent.OnClientEvent:Connect(function(phase, dur)
        finishTime = os.clock() + dur
        if phase == "LobbyPhase" then isCrouched = false end
        updateTimerTexts()
    end)
    Locale.OnLanguageChanged(updateTimerTexts)
    currentPhaseValue.Changed:Connect(updateTimerTexts)
    currentPhaseValue.AttributeChanged:Connect(updateTimerTexts)
    for _, key in ipairs({"RaidReady", "ReadyEligible", "RaidParticipant"}) do
        player:GetAttributeChangedSignal(key):Connect(updateTimerTexts)
    end
    updateTimerTexts()
    while timerGui.Parent do
        task.wait(0.5)
        if currentPhaseValue.Value ~= "LobbyPhase" then updateTimerTexts() end
    end
end

task.spawn(CreateTimerUI)

-- ==========================================
-- ИНДИКАТОР НОЧНОГО СОБЫТИЯ
-- ==========================================
local function CreateNightEventUI()
    local playerGui = player:WaitForChild("PlayerGui")
    local oldGui = playerGui:FindFirstChild("NightEventGui")
    if oldGui then oldGui:Destroy() end

    local gui = Instance.new("ScreenGui")
    gui.Name = "NightEventGui"
    gui.ResetOnSpawn = false
    gui.Parent = playerGui

    local TweenService = game:GetService("TweenService")

    local banner = Instance.new("Frame")
    banner.Name = "Banner"
    banner.Size = UDim2.new(0, 390, 0, 82)
    banner.Position = UDim2.new(0.5, -195, 0, -100)
    banner.BackgroundColor3 = Color3.fromRGB(18, 22, 28)
    banner.BackgroundTransparency = 0.08
    banner.Visible = false
    banner.Parent = gui
    Instance.new("UICorner", banner).CornerRadius = UDim.new(0, 10)

    local title = Instance.new("TextLabel")
    title.Size = UDim2.new(1, -20, 0, 30)
    title.Position = UDim2.new(0, 10, 0, 7)
    title.BackgroundTransparency = 1
    title.Font = Enum.Font.GothamBlack
    title.TextSize = 20
    title.TextColor3 = Color3.fromRGB(255, 200, 80)
    title.Text = ""
    title.Parent = banner

    local description = Instance.new("TextLabel")
    description.Size = UDim2.new(1, -24, 0, 36)
    description.Position = UDim2.new(0, 12, 0, 39)
    description.BackgroundTransparency = 1
    description.Font = Enum.Font.GothamMedium
    description.TextSize = 12
    description.TextWrapped = true
    description.TextColor3 = Color3.fromRGB(235, 235, 235)
    description.Text = ""
    description.Parent = banner

    local generation = 0
    banner.AnchorPoint = Vector2.new(0.5, 0)
    local hiddenPosition = UDim2.new(0.5, 0, 0, -100)

    local function showEvent(eventName: string, eventDesc: string)
        if type(eventName) ~= "string" or eventName == "" then return end
        generation += 1
        local currentGeneration = generation
        title.Text = eventName
        description.Text = type(eventDesc) == "string" and eventDesc or ""
        banner.Visible = true
        banner.Position = hiddenPosition
        banner.Size = UDim2.fromOffset(math.min(390, gui.AbsoluteSize.X - 12), 82)
        local visiblePosition = UDim2.new(0.5, 0, 0, if gui.AbsoluteSize.X < 1000 then 224 else 70)
        banner.BackgroundTransparency = 0.08

        TweenService:Create(
            banner,
            TweenInfo.new(0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
            { Position = visiblePosition }
        ):Play()

        task.delay(5, function()
            if currentGeneration ~= generation then return end
            local hideTween = TweenService:Create(
                banner,
                TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
                { Position = hiddenPosition, BackgroundTransparency = 1 }
            )
            hideTween:Play()
            hideTween.Completed:Wait()
            if currentGeneration == generation then
                banner.Visible = false
            end
        end)
    end

    local lastEventId: string? = nil
    local lastRawEventName: string? = nil
    local lastRawEventDesc: string? = nil

    local function resolveEventTexts(eventId: any, fallbackName: any, fallbackDesc: any): (string, string)
        local nameKey = "Event_" .. tostring(eventId) .. "_Name"
        local descKey = "Event_" .. tostring(eventId) .. "_Desc"
        local translatedName = Locale.Get(nameKey)
        local translatedDesc = Locale.Get(descKey)
        local finalName = translatedName ~= nameKey and translatedName or tostring(fallbackName or "")
        local finalDesc = translatedDesc ~= descKey and translatedDesc or tostring(fallbackDesc or "")
        return finalName, finalDesc
    end

    Locale.OnLanguageChanged(function()
        if banner.Visible and lastEventId then
            local nameText, descText = resolveEventTexts(lastEventId, lastRawEventName, lastRawEventDesc)
            title.Text = nameText
            description.Text = descText
        end
    end)

    nightEventEvent.OnClientEvent:Connect(function(eventId, eventName, eventDescription)
        lastEventId = tostring(eventId)
        lastRawEventName = eventName
        lastRawEventDesc = eventDescription
        local finalName, finalDesc = resolveEventTexts(eventId, eventName, eventDescription)
        showEvent(finalName, finalDesc)
    end)

    if currentNightEventValue.Value ~= "" then
        showEvent(currentNightEventValue.Value, "")
    end
end

task.spawn(CreateNightEventUI)
