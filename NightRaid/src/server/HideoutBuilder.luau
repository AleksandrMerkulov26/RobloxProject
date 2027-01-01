--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Locale = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Locale"))

-- Builds a personal underground hideout with readable lighting and detailed stations.
local HideoutBuilder = {}

local PLOT_SPACING = 100
local PLOT_ORIGIN = Vector3.new(300, 120, 0)

local COLORS = {
    floor = Color3.fromRGB(38, 43, 51),
    wall = Color3.fromRGB(55, 62, 72),
    dark = Color3.fromRGB(25, 29, 36),
    metal = Color3.fromRGB(83, 94, 108),
    warm = Color3.fromRGB(255, 190, 105),
    blue = Color3.fromRGB(90, 190, 235),
    green = Color3.fromRGB(100, 205, 145),
    red = Color3.fromRGB(220, 90, 75),
}

local function createPart(parent: Instance, name: string, size: Vector3, position: Vector3, color: Color3, material: Enum.Material?, options: { transparency: number?, canCollide: boolean? }?): Part
    local part = Instance.new("Part")
    part.Name = name
    part.Size = size
    part.Position = position
    part.Anchored = true
    part.Material = material or Enum.Material.Concrete
    part.Color = color
    part.TopSurface = Enum.SurfaceType.Smooth
    part.BottomSurface = Enum.SurfaceType.Smooth
    if options then
        if options.transparency then part.Transparency = options.transparency end
        if options.canCollide ~= nil then part.CanCollide = options.canCollide end
    end
    part.Parent = parent
    return part
end

local function addLight(parent: Instance, name: string, color: Color3, brightness: number, range: number, position: Vector3)
    local fixture = createPart(parent, name, Vector3.new(5, 0.25, 1), position, color, Enum.Material.Neon, { canCollide = false })
    local light = Instance.new("PointLight")
    light.Name = "AreaLight"
    light.Color = color
    light.Brightness = brightness
    light.Range = range
    light.Shadows = false
    light.Parent = fixture
    return fixture
end

local function addLabel(parent: Instance, title: string, accent: Color3, center: Vector3)
    local board = createPart(parent, "StationSign", Vector3.new(10, 2.2, 0.35), center + Vector3.new(0, 5.2, -7), COLORS.dark, Enum.Material.Metal)
    local gui = Instance.new("SurfaceGui")
    gui.Face = Enum.NormalId.Back
    gui.CanvasSize = Vector2.new(600, 140)
    gui.Parent = board

    local label = Instance.new("TextLabel")
    label.Size = UDim2.fromScale(1, 1)
    label.BackgroundTransparency = 1
    label.Text = title
    label.TextColor3 = accent
    label.TextScaled = true
    label.Font = Enum.Font.GothamBold
    label.Parent = gui
end

local function addZone(parent: Instance, name: string, title: string, center: Vector3, accent: Color3, stationType: string)
    local zone = Instance.new("Model")
    zone.Name = name
    zone.Parent = parent

    createPart(zone, "RaisedPlatform", Vector3.new(27, 0.35, 21), center + Vector3.new(0, 0.2, 0), COLORS.dark, Enum.Material.Metal)
    createPart(zone, "Floor", Vector3.new(26, 0.2, 20), center + Vector3.new(0, 0.45, 0), COLORS.floor, Enum.Material.Concrete)

    createPart(zone, "AccentStrip", Vector3.new(22, 0.12, 0.35), center + Vector3.new(0, 0.62, 9.2), accent, Enum.Material.Neon, { canCollide = false })

    local console = createPart(zone, "MainStation", Vector3.new(8, 3.2, 2), center + Vector3.new(0, 2.25, -5), COLORS.metal, Enum.Material.Metal)
    createPart(zone, "ConsoleScreen", Vector3.new(6.8, 1.8, 0.15), console.Position + Vector3.new(0, 0.45, -1.08), accent, Enum.Material.Neon, { canCollide = false })
    addLabel(zone, title, accent, center)

    if stationType == "Armory" then
        for i = -1, 1 do
            local rack = createPart(zone, "WeaponRack", Vector3.new(1, 5, 7), center + Vector3.new(i * 8, 3, 4), COLORS.metal, Enum.Material.DiamondPlate)
            createPart(zone, "RackShelf", Vector3.new(1.4, 0.25, 7.5), rack.Position + Vector3.new(0, -1, 0), COLORS.warm, Enum.Material.Metal)
            for j = -1, 1 do
                createPart(zone, "DisplayWeapon", Vector3.new(0.25, 0.35, 4), rack.Position + Vector3.new(0.7, j * 1.25, 0), COLORS.dark, Enum.Material.Metal, { canCollide = false })
            end
        end
    elseif stationType == "Workshop" then
        createPart(zone, "Workbench", Vector3.new(12, 1, 3), center + Vector3.new(0, 2, 4), COLORS.metal, Enum.Material.DiamondPlate)
        for i = -2, 2 do
            createPart(zone, "Tool", Vector3.new(0.35, 2 + (i % 2), 0.35), center + Vector3.new(i * 2, 3.4, 3), accent, Enum.Material.Metal)
        end
        createPart(zone, "StorageCabinet", Vector3.new(3, 5, 3), center + Vector3.new(10, 3, -3), COLORS.dark, Enum.Material.Metal)
    elseif stationType == "Command" then
        for i = -1, 1 do
            local screen = createPart(zone, "Monitor", Vector3.new(5, 3, 0.3), center + Vector3.new(i * 6, 4, 2), COLORS.dark, Enum.Material.Metal)
            createPart(zone, "MonitorDisplay", Vector3.new(4.5, 2.5, 0.12), screen.Position + Vector3.new(0, 0, -0.22), COLORS.blue, Enum.Material.Neon, { canCollide = false })
        end
        createPart(zone, "OperatorDesk", Vector3.new(18, 1, 3), center + Vector3.new(0, 2, 6), COLORS.metal, Enum.Material.Metal)
    elseif stationType == "Wardrobe" then
        for _, side in {-1, 1} do
            createPart(zone, "LockerBank", Vector3.new(4.8, 6, 2.4),
                center + Vector3.new(side * 8, 3.55, -5), COLORS.metal, Enum.Material.Metal)
        end
    elseif stationType == "Living" then
        createPart(zone, "BunkBed", Vector3.new(7, 1, 3), center + Vector3.new(-5, 1.6, 3), COLORS.metal, Enum.Material.Metal)
        createPart(zone, "Mattress", Vector3.new(6.6, 0.45, 2.7), center + Vector3.new(-5, 2.3, 3), Color3.fromRGB(75, 95, 112), Enum.Material.Fabric)
        createPart(zone, "Locker", Vector3.new(3, 6, 3), center + Vector3.new(9, 3, -2), COLORS.metal, Enum.Material.Metal)
        createPart(zone, "Seat", Vector3.new(4, 1, 2), center + Vector3.new(4, 1.2, 5), Color3.fromRGB(85, 65, 52), Enum.Material.Fabric)
    end

    addLight(zone, "StationLight", accent, 0.31, 24, center + Vector3.new(0, 9, 0))

    local stationPrompt = Instance.new("ProximityPrompt")
    stationPrompt.Name = "StationPrompt"
    stationPrompt.ActionText = Locale.Get("Select")
    stationPrompt.ObjectText = title
    stationPrompt:SetAttribute("ActionKey", "Select")
    stationPrompt:SetAttribute("ObjectKey", "Station" .. stationType)
    stationPrompt.KeyboardKeyCode = Enum.KeyCode.E
    stationPrompt.HoldDuration = 0
    stationPrompt.MaxActivationDistance = 10
    stationPrompt.RequiresLineOfSight = false
    stationPrompt.Parent = console
    if stationType == "Workshop" then
        zone.Workbench:AddTag("WorkshopSlice")
    end

    return zone, stationPrompt
end

-- Local coordinates are relative to the foundation centre. Decorative parts
-- must never intercept prompts, camera rays or character movement.
local function addInterior(model: Model, origin: Vector3)
    local shell = Instance.new("Folder")
    shell.Name = "Interior"
    local function trim(name: string, size: Vector3, offset: Vector3, tint: Color3, material: Enum.Material)
        local part = createPart(shell, name, size, origin + offset, tint, material, { canCollide = false })
        part.CanQuery = false
        part.CanTouch = false
        part.CastShadow = false
    end

    local steel = Enum.Material.Metal
    for _, side in {-1, 1} do
        trim("TunnelWall", Vector3.new(1, 14, 16), Vector3.new(side * 6.5, 9, 35), COLORS.wall, Enum.Material.Concrete)
        trim("TunnelSlab", Vector3.new(14, 1, 16), Vector3.new(0, 9 + side * 7.5, 35), COLORS.dark, steel)
        trim("TunnelGuide", Vector3.new(0.1, 0.16, 16), Vector3.new(side * 5.95, 4, 35), COLORS.warm, steel)
        trim("EntryWall", Vector3.new(32, 18, 1), Vector3.new(side * 22, 11, 26.5), COLORS.wall, Enum.Material.Concrete)
        trim("EntrySkirt", Vector3.new(32, 4, 0.2), Vector3.new(side * 22, 4, 25.9), COLORS.dark, Enum.Material.DiamondPlate)
        trim("EntryRail", Vector3.new(32, 0.18, 0.25), Vector3.new(side * 22, 6, 25.85), COLORS.warm, steel)
        trim("WallSkirt", Vector3.new(0.22, 4, 62), Vector3.new(side * 37.88, 4, -4), COLORS.dark, Enum.Material.DiamondPlate)
        trim("SafetyRail", Vector3.new(0.32, 0.18, 62), Vector3.new(side * 37.82, 6, -4), COLORS.warm, steel)
        trim("SupplyDuct", Vector3.new(2.4, 1.25, 62), Vector3.new(side * 33, 18.1, -4), COLORS.metal, steel)
        trim("SignBracket", Vector3.new(0.8, 17.8, 0.65), Vector3.new(side * 13, 11, -34.65), COLORS.dark, steel)
        for _, depth in {-12, 13} do
            trim("LampHousing", Vector3.new(5.6, 0.85, 1.45), Vector3.new(side * 16, 19.56, depth), COLORS.metal, steel)
        end
    end
    for _, depth in {-33, -16, 4, 24} do
        trim("CrossBeam", Vector3.new(76, 1.1, 0.8), Vector3.new(0, 19.44, depth), COLORS.wall, steel)
        for _, side in {-1, 1} do
            trim("Pier", Vector3.new(0.9, 16.9, 1), Vector3.new(side * 37.5, 10.45, depth), COLORS.metal, steel)
            trim("DuctBand", Vector3.new(2.55, 1.5, 0.42), Vector3.new(side * 33, 18.1, depth), COLORS.dark, steel)
        end
    end

    -- Lounge kit. Keep the existing collision cores under the cushions and top.
    local leather = Color3.fromRGB(102, 65, 48)
    local wood = Color3.fromRGB(137, 95, 62)
    for _, dx in {-3, 0, 3} do
        trim("Cushion", Vector3.new(2.92, 0.42, 3.1), Vector3.new(22 + dx, 4.65, 17.6), leather, Enum.Material.Leather)
        trim("Backrest", Vector3.new(2.92, 2.25, 0.8), Vector3.new(22 + dx, 5.52, 19.58), leather, Enum.Material.Leather)
    end
    for _, side in {-1, 1} do
        trim("Armrest", Vector3.new(0.52, 1.15, 3.95), Vector3.new(22 + side * 4.75, 4.99, 18), leather, Enum.Material.Leather)
        trim("TableBand", Vector3.new(0.28, 1.15, 3.08), Vector3.new(22 + side * 2.55, 3.3, 13), COLORS.dark, steel)
    end
    trim("TableTop", Vector3.new(6.18, 0.2, 3.18), Vector3.new(22, 3.97, 13), wood, Enum.Material.WoodPlanks)
    trim("FieldRadio", Vector3.new(1.6, 0.88, 0.7), Vector3.new(23.6, 4.51, 13.45), COLORS.metal, steel)
    trim("Tuner", Vector3.new(0.65, 0.12, 0.06), Vector3.new(23.86, 4.63, 13.08), COLORS.green, Enum.Material.Neon)
    trim("Antenna", Vector3.new(0.06, 1.1, 0.06), Vector3.new(23, 5.5, 13.5), COLORS.dark, steel)
    trim("EntryLintel", Vector3.new(12, 4, 1), Vector3.new(0, 18, 26.5), COLORS.wall, Enum.Material.Concrete)
    trim("Shutter", Vector3.new(12, 14, 0.3), Vector3.new(0, 9, 42.7), COLORS.metal, steel)
    for row = 1, 13 do
        trim("ShutterSeam", Vector3.new(12, 0.09, 0.12), Vector3.new(0, 2 + row, 42.52), COLORS.dark, steel)
    end
    shell.Parent = model
end

function HideoutBuilder.Build(userId: number, slot: number, savedData: any): (Model, CFrame, ProximityPrompt, { [string]: ProximityPrompt })
    local plotPosition = PLOT_ORIGIN + Vector3.new(((slot - 1) % 4) * PLOT_SPACING, 0, math.floor((slot - 1) / 4) * PLOT_SPACING)
    local model = Instance.new("Model")
    model.Name = "Hideout_" .. tostring(userId)
    model:SetAttribute("OwnerUserId", userId)
    model:SetAttribute("Level", savedData.Level or 1)
    model:SetAttribute("OriginX", plotPosition.X)
    model:SetAttribute("OriginY", plotPosition.Y)
    model:SetAttribute("OriginZ", plotPosition.Z)

    local hideouts = workspace:FindFirstChild("Hideouts")
    if not hideouts then
        hideouts = Instance.new("Folder")
        hideouts.Name = "Hideouts"
        hideouts.Parent = workspace
    end
    model.Parent = hideouts

    local x, y, z = plotPosition.X, plotPosition.Y, plotPosition.Z
    createPart(model, "Foundation", Vector3.new(80, 4, 64), Vector3.new(x, y, z - 5), COLORS.dark, Enum.Material.Metal)
    createPart(model, "BackWall", Vector3.new(80, 18, 2), Vector3.new(x, y + 11, z - 36), COLORS.wall, Enum.Material.Concrete)
    createPart(model, "LeftWall", Vector3.new(2, 18, 64), Vector3.new(x - 39, y + 11, z - 5), COLORS.wall, Enum.Material.Concrete)
    createPart(model, "RightWall", Vector3.new(2, 18, 64), Vector3.new(x + 39, y + 11, z - 5), COLORS.wall, Enum.Material.Concrete)
    createPart(model, "Roof", Vector3.new(80, 2, 64), Vector3.new(x, y + 21, z - 5), COLORS.dark, Enum.Material.Metal)

    addLight(model, "CeilingLight_A", COLORS.warm, 0.56, 38, Vector3.new(x - 16, y + 19, z - 12))
    addLight(model, "CeilingLight_B", Color3.fromRGB(192, 220, 244), 0.56, 38, Vector3.new(x + 16, y + 19, z - 12))
    addLight(model, "CeilingLight_C", COLORS.warm, 0.56, 38, Vector3.new(x - 16, y + 19, z + 13))
    addLight(model, "CeilingLight_D", Color3.fromRGB(192, 220, 244), 0.56, 38, Vector3.new(x + 16, y + 19, z + 13))

    addInterior(model, plotPosition)
    local stationPrompts = {}
    for _, side in {-1, 1} do
        addLight(model, "StoreLight", COLORS.warm, 0.65, 26, Vector3.new(x + side * 26, y + 18.5, z - 23))
    end
    local _, armoryPrompt = addZone(model, "Armory", Locale.Get("StationArmory"), Vector3.new(x - 17, y + 2.2, z - 10), COLORS.warm, "Armory")
    local _, workshopPrompt = addZone(model, "Workshop", Locale.Get("StationWorkshop"), Vector3.new(x + 17, y + 2.2, z - 10), COLORS.blue, "Workshop")
    local _, commandPrompt = addZone(model, "Command", Locale.Get("StationCommand"), Vector3.new(x - 17, y + 2.2, z + 13), COLORS.green, "Command")
    local _, wardrobePrompt = addZone(model, "Wardrobe", Locale.Get("StationWardrobe"), Vector3.new(x + 17, y + 2.2, z + 13), Color3.fromRGB(185, 140, 220), "Wardrobe")

    stationPrompts.Armory = armoryPrompt
    stationPrompts.Workshop = workshopPrompt
    stationPrompts.Command = commandPrompt
    stationPrompts.Wardrobe = wardrobePrompt

    -- Неоновая вывеска синдиката над базой
    local signPart = createPart(model, "NeonSign", Vector3.new(24, 2, 0.4), Vector3.new(x, y + 15, z - 35), Color3.fromRGB(255, 140, 40), Enum.Material.Neon)
    local signBB = Instance.new("BillboardGui")
    signBB.Size = UDim2.new(0, 320, 0, 50)
    signBB.AlwaysOnTop = false
    signBB.Parent = signPart
    local signLabel = Instance.new("TextLabel")
    signLabel.Size = UDim2.new(1, 0, 1, 0)
    signLabel.Text = "★ NIGHT RAID: SYNDICATE DEN ★"
    signLabel.TextColor3 = Color3.fromRGB(255, 230, 120)
    signLabel.Font = Enum.Font.GothamBlack
    signLabel.TextSize = 16
    signLabel.BackgroundTransparency = 1
    signLabel.Parent = signBB

    -- Диван и столик в зоне отдыха
    createPart(model, "LivingSofa", Vector3.new(10, 2.5, 4), Vector3.new(x + 22, y + 3.2, z + 18), Color3.fromRGB(45, 30, 25), Enum.Material.Leather)
    createPart(model, "LivingTable", Vector3.new(6, 1.8, 3), Vector3.new(x + 22, y + 2.9, z + 13), Color3.fromRGB(60, 45, 35), Enum.Material.Wood)

    -- =========================================================================
    -- ВИЗУАЛЬНАЯ ТРОФЕЙНАЯ ВИТРИНА (Trophy Pedestals)
    -- =========================================================================
    local trophies = savedData.Trophies or {}
    local trophyList = {
        { Id = "Crown", Name = Locale.Get("Loot_Crown"), Color = Color3.fromRGB(255, 215, 0), Pos = Vector3.new(x - 12, y + 3, z - 21) },
        { Id = "GoldBar", Name = Locale.Get("Loot_GoldBar"), Color = Color3.fromRGB(255, 190, 30), Pos = Vector3.new(x - 4, y + 3, z - 21) },
        { Id = "DiamondNecklace", Name = Locale.Get("Loot_DiamondNecklace"), Color = Color3.fromRGB(180, 255, 255), Pos = Vector3.new(x + 4, y + 3, z - 21) },
        { Id = "PrototypeLaser", Name = Locale.Get("Loot_PrototypeLaser"), Color = Color3.fromRGB(255, 50, 100), Pos = Vector3.new(x + 12, y + 3, z - 21) },
    }

    for _, tData in ipairs(trophyList) do
        -- Мраморный постамент
        createPart(model, "Pedestal_" .. tData.Id, Vector3.new(3, 3, 3), tData.Pos, Color3.fromRGB(30, 33, 40), Enum.Material.Marble)
        -- Стеклянный колпак
        createPart(model, "GlassCover_" .. tData.Id, Vector3.new(2.8, 2.6, 2.8), tData.Pos + Vector3.new(0, 2.8, 0), Color3.fromRGB(200, 230, 255), Enum.Material.Glass, { transparency = 0.7, canCollide = false })

        -- Подсветка постамента
        local pLight = Instance.new("PointLight")
        pLight.Range = 8
        pLight.Brightness = 0.32
        pLight.Color = tData.Color
        pLight.Parent = model:FindFirstChild("Pedestal_" .. tData.Id)

        local isUnlocked = trophies[tData.Id] == true
        local trophyItem = createPart(
            model,
            "TrophyItem_" .. tData.Id,
            Vector3.new(1.2, 1.2, 1.2),
            tData.Pos + Vector3.new(0, 2.5, 0),
            isUnlocked and tData.Color or Color3.fromRGB(60, 65, 75),
            isUnlocked and Enum.Material.Neon or Enum.Material.Metal,
            { transparency = isUnlocked and 0 or 0.7, canCollide = false }
        )

        local tBB = Instance.new("BillboardGui")
        tBB.Size = UDim2.new(0, 120, 0, 25)
        tBB.StudsOffset = Vector3.new(0, 2.2, 0)
        tBB.AlwaysOnTop = true
        tBB.Parent = trophyItem

        local tLabel = Instance.new("TextLabel")
        tLabel.Size = UDim2.new(1, 0, 1, 0)
        tLabel.Text = isUnlocked and string.format("★ %s ★", tData.Name) or string.format("[🔒 %s]", tData.Name)
        tLabel.TextColor3 = isUnlocked and Color3.fromRGB(255, 230, 100) or Color3.fromRGB(150, 150, 160)
        tLabel.Font = Enum.Font.GothamBold
        tLabel.TextSize = 11
        tLabel.BackgroundTransparency = 1
        tLabel.Parent = tBB
    end

    local counter = createPart(model, "DealerCounter", Vector3.new(8, 3, 2), Vector3.new(x, y + 3.5, z - 23), Color3.fromRGB(75, 49, 31), Enum.Material.Wood)
    local prompt = Instance.new("ProximityPrompt")
    prompt.ActionText = Locale.Get("OpenMarketPrompt")
    prompt.ObjectText = Locale.Get("StationDealer")
    prompt:SetAttribute("ActionKey", "OpenMarketPrompt")
    prompt:SetAttribute("ObjectKey", "StationDealer")
    prompt.KeyboardKeyCode = Enum.KeyCode.E
    prompt.HoldDuration = 0
    prompt.MaxActivationDistance = 9
    prompt.RequiresLineOfSight = false
    prompt.Parent = counter

    HideoutBuilder.UpdateDecos(userId, savedData.Decos or {})

    local spawnCFrame = CFrame.new(x, y + 5, z + 20)
    model:AddTag("PersonalDen")
    return model, spawnCFrame, prompt, stationPrompts
end

function HideoutBuilder.UpdateDecos(userId: number, decos: { [string]: boolean })
    local hideouts = workspace:FindFirstChild("Hideouts")
    local model = hideouts and hideouts:FindFirstChild("Hideout_" .. tostring(userId))
    if not model then return end

    local x = model:GetAttribute("OriginX") :: number?
    local y = model:GetAttribute("OriginY") :: number?
    local z = model:GetAttribute("OriginZ") :: number?
    if not x or not y or not z then return end

    local existingFolder = model:FindFirstChild("HideoutDecos")
    if existingFolder then
        existingFolder:Destroy()
    end

    local decoFolder = Instance.new("Folder")
    decoFolder.Name = "HideoutDecos"
    decoFolder.Parent = model

    if decos.NeonSign then
        local baseSign = model:FindFirstChild("NeonSign") :: Part?
        if baseSign then
            baseSign.Color = Color3.fromRGB(0, 255, 200)
            local signLight = baseSign:FindFirstChild("DecoSignLight") :: PointLight?
            if not signLight then
                local l = Instance.new("PointLight")
                l.Name = "DecoSignLight"
                l.Color = Color3.fromRGB(0, 255, 200)
                l.Range = 26
                l.Brightness = 2.4
                l.Parent = baseSign
            end
        end
        createPart(decoFolder, "Deco_NeonEmblemL", Vector3.new(1.6, 1.6, 0.5), Vector3.new(x - 13.5, y + 15, z - 35), Color3.fromRGB(0, 255, 200), Enum.Material.Neon, { canCollide = false })
        createPart(decoFolder, "Deco_NeonEmblemR", Vector3.new(1.6, 1.6, 0.5), Vector3.new(x + 13.5, y + 15, z - 35), Color3.fromRGB(0, 255, 200), Enum.Material.Neon, { canCollide = false })
    end

    if decos.TacticalMap then
        createPart(decoFolder, "Deco_TacticalMapBase", Vector3.new(8, 2.2, 6), Vector3.new(x, y + 3.1, z + 2), COLORS.dark, Enum.Material.Metal)
        createPart(decoFolder, "Deco_TacticalMapHolo", Vector3.new(7, 0.2, 5), Vector3.new(x, y + 4.3, z + 2), Color3.fromRGB(60, 210, 255), Enum.Material.Neon, { canCollide = false })
    end

    if decos.ArmoredDoor then
        -- Open central blast-door frame (10-stud wide x 12-stud tall passage from y+2 to y+14)
        createPart(decoFolder, "Deco_ArmoredDoorPillarL", Vector3.new(2, 12, 1.5), Vector3.new(x - 6, y + 8, z + 26), Color3.fromRGB(70, 78, 92), Enum.Material.DiamondPlate)
        createPart(decoFolder, "Deco_ArmoredDoorPillarR", Vector3.new(2, 12, 1.5), Vector3.new(x + 6, y + 8, z + 26), Color3.fromRGB(70, 78, 92), Enum.Material.DiamondPlate)
        createPart(decoFolder, "Deco_ArmoredDoorLintel", Vector3.new(14, 2, 1.5), Vector3.new(x, y + 15, z + 26), Color3.fromRGB(70, 78, 92), Enum.Material.DiamondPlate)
        createPart(decoFolder, "Deco_ArmoredDoorTrim", Vector3.new(14.4, 0.5, 1.8), Vector3.new(x, y + 16.25, z + 26), Color3.fromRGB(240, 170, 40), Enum.Material.Metal, { canCollide = false })
        createPart(decoFolder, "Deco_ArmoredDoorLightL", Vector3.new(0.4, 1.2, 0.2), Vector3.new(x - 6, y + 10, z + 25.15), Color3.fromRGB(0, 255, 140), Enum.Material.Neon, { canCollide = false })
        createPart(decoFolder, "Deco_ArmoredDoorLightR", Vector3.new(0.4, 1.2, 0.2), Vector3.new(x + 6, y + 10, z + 25.15), Color3.fromRGB(0, 255, 140), Enum.Material.Neon, { canCollide = false })
    end

    if decos.GoldTrophyStand then
        -- Positioned cleanly above the y+2 foundation top, framing all 4 pedestals (z-22.5..z-19.5, x-13.5..x+13.5)
        local frontTrim = createPart(decoFolder, "Deco_GoldTrophyFrontTrim", Vector3.new(30, 0.4, 1.2), Vector3.new(x, y + 2.2, z - 18.8), Color3.fromRGB(255, 205, 45), Enum.Material.Metal, { canCollide = false })
        createPart(decoFolder, "Deco_GoldTrophySideL", Vector3.new(1.0, 0.4, 4.4), Vector3.new(x - 14.5, y + 2.2, z - 20.4), Color3.fromRGB(255, 205, 45), Enum.Material.Metal, { canCollide = false })
        createPart(decoFolder, "Deco_GoldTrophySideR", Vector3.new(1.0, 0.4, 4.4), Vector3.new(x + 14.5, y + 2.2, z - 20.4), Color3.fromRGB(255, 205, 45), Enum.Material.Metal, { canCollide = false })
        local trimLight = Instance.new("PointLight")
        trimLight.Color = Color3.fromRGB(255, 215, 80)
        trimLight.Range = 16
        trimLight.Brightness = 1.2
        trimLight.Parent = frontTrim
    end
end

function HideoutBuilder.UpdateTrophy(userId: number, trophyId: string)
    local hideouts = workspace:FindFirstChild("Hideouts")
    local model = hideouts and hideouts:FindFirstChild("Hideout_" .. tostring(userId))
    if not model then return end

    local trophyItem = model:FindFirstChild("TrophyItem_" .. trophyId) :: Part?
    if not trophyItem then return end

    local trophyColors: { [string]: Color3 } = {
        Crown = Color3.fromRGB(255, 215, 0),
        GoldBar = Color3.fromRGB(255, 190, 30),
        DiamondNecklace = Color3.fromRGB(180, 255, 255),
        PrototypeLaser = Color3.fromRGB(255, 50, 100),
    }
    local color = trophyColors[trophyId] or Color3.fromRGB(255, 215, 0)
    trophyItem.Color = color
    trophyItem.Material = Enum.Material.Neon
    trophyItem.Transparency = 0

    local bb = trophyItem:FindFirstChildOfClass("BillboardGui")
    local label = bb and bb:FindFirstChildOfClass("TextLabel")
    if label then
        label.Text = string.format("★ %s ★", Locale.Get("Loot_" .. trophyId))
        label.TextColor3 = Color3.fromRGB(255, 230, 100)
    end
end

return HideoutBuilder
