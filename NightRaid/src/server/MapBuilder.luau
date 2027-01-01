--!strict
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Locale = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Locale"))
local MapConfigs = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("MapConfigs"))
local PromptValidation = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("PromptValidation"))
local Remotes = require(script.Parent:WaitForChild("Remotes"))
local WarehouseLayout = require(script.Parent:WaitForChild("WarehouseLayout"))
type MapConfig = MapConfigs.MapConfig

local MapBuilder = {}

local isRaidParticipantFn: ((player: Player) -> boolean)?
local isPlayerEliminatedFn: ((player: Player) -> boolean)?
local isPlayerDownedFn: ((player: Player) -> boolean)?
local isPlayerEscapedFn: ((player: Player) -> boolean)?

function MapBuilder.SetDependencies(deps: {
    IsRaidParticipant: ((player: Player) -> boolean)?,
    IsPlayerEliminated: ((player: Player) -> boolean)?,
    IsPlayerDowned: ((player: Player) -> boolean)?,
    IsPlayerEscaped: ((player: Player) -> boolean)?,
})
    isRaidParticipantFn = deps.IsRaidParticipant
    isPlayerEliminatedFn = deps.IsPlayerEliminated
    isPlayerDownedFn = deps.IsPlayerDowned
    isPlayerEscapedFn = deps.IsPlayerEscaped
end

local function canTriggerMapPrompt(
    player: Player,
    targetPart: BasePart,
    prompt: ProximityPrompt,
    alreadyClaimed: boolean
): boolean
    -- Security dependencies are mandatory: never allow an interaction when
    -- participant/state validation has not been wired by the server bootstrap.
    if not isRaidParticipantFn or not isPlayerEliminatedFn or not isPlayerDownedFn or not isPlayerEscapedFn then
        return false
    end
    if isPlayerEscapedFn(player) then
        return false
    end
    local character = player.Character
    local humanoid = character and character:FindFirstChildOfClass("Humanoid")
    local hrp = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
    local distance = math.huge
    if hrp and targetPart.Parent then
        local localPos = targetPart.CFrame:PointToObjectSpace(hrp.Position)
        local halfSize = targetPart.Size * 0.5
        local clamped = Vector3.new(
            math.clamp(localPos.X, -halfSize.X, halfSize.X),
            math.clamp(localPos.Y, -halfSize.Y, halfSize.Y),
            math.clamp(localPos.Z, -halfSize.Z, halfSize.Z)
        )
        distance = (localPos - clamped).Magnitude
    end

    local isParticipant = isRaidParticipantFn(player)
    local isElim = isPlayerEliminatedFn(player)
    local isDowned = isPlayerDownedFn(player)

    return PromptValidation.CanTriggerRaidPrompt({
        IsConnected = player.Parent == Players,
        HasCharacter = character ~= nil,
        HasHumanoid = humanoid ~= nil,
        IsAlive = humanoid ~= nil and humanoid.Health > 0,
        HasRootPart = hrp ~= nil,
        Phase = Remotes.CurrentPhase.Value,
        IsParticipant = isParticipant,
        IsEliminated = isElim,
        IsDowned = isDowned,
        Distance = distance,
        MaxActivationDistance = prompt.MaxActivationDistance,
        TargetAvailable = targetPart.Parent ~= nil,
        AlreadyClaimed = alreadyClaimed,
    })
end

local weaponsContainer = workspace:FindFirstChild("GroundWeapons") :: Folder?
if not weaponsContainer then
    local folder = Instance.new("Folder")
    folder.Name = "GroundWeapons"
    folder.Parent = workspace
    weaponsContainer = folder
end

local hazardsContainer = workspace:FindFirstChild("Hazards") :: Folder?
if not hazardsContainer then
    local folder = Instance.new("Folder")
    folder.Name = "Hazards"
    folder.Parent = workspace
    hazardsContainer = folder
end

local objectivesContainer = workspace:FindFirstChild("Objectives") :: Folder?
if not objectivesContainer then
    local folder = Instance.new("Folder")
    folder.Name = "Objectives"
    folder.Parent = workspace
    objectivesContainer = folder
end

function MapBuilder.ClearMap()
    local oldFacility = workspace:FindFirstChild("HeistFacility")
    if oldFacility then
        oldFacility:Destroy()
    end
end

function MapBuilder.ClearObjectives()
    if objectivesContainer then
        objectivesContainer:ClearAllChildren()
    end
end

function MapBuilder.ClearHazards()
    if hazardsContainer then
        hazardsContainer:ClearAllChildren()
    end
end

-- Archive wayfinding is removed with HeistFacility. Keep decoration out of
-- grapple, camera and guard raycasts, including the trim around doorways.
local function dressArchive(facility: Folder)
    local metal = Color3.fromRGB(28, 38, 48)
    local amber = Color3.fromRGB(245, 174, 76)
    local cyan = Color3.fromRGB(100, 207, 234)
    local function detail(name: string, pos: Vector3, size: Vector3, color: Color3): Part
        local part = Instance.new("Part")
        part.Name = name
        part.Anchored = true
        part.CanCollide = false
        part.CanQuery = false
        part.CanTouch = false
        part.CastShadow = false
        part.Position = pos
        part.Size = size
        part.Color = color
        part.Material = Enum.Material.Metal
        part.Parent = facility
        return part
    end

    local function placard(pos: Vector3, width: number, title: string, accent: Color3)
        local panel = detail("ArchiveSign", pos, Vector3.new(width, 3, 0.3), metal)
        local gui = Instance.new("SurfaceGui")
        gui.Face = Enum.NormalId.Back
        gui.CanvasSize = Vector2.new(width * 32, 96)
        gui.LightInfluence = 0.25
        gui.Parent = panel
        local label = Instance.new("TextLabel")
        label.Size = UDim2.fromScale(1, 1)
        label.BackgroundTransparency = 1
        label.TextColor3 = accent
        label.Text = title
        label.Font = Enum.Font.GothamBold
        label.TextSize = 58
        label.Parent = gui
    end

    local function portal(x: number, z: number, title: string, accent: Color3)
        placard(Vector3.new(x, 12.6, z + 1.17), 16, title, accent)
        for _, side in {-1, 1} do
            detail("DoorJamb", Vector3.new(x + side * 5.4, 5.5, z + 1.16), Vector3.new(0.8, 11, 0.3), accent)
        end
        detail("Threshold", Vector3.new(x, 0.025, z + 1.6), Vector3.new(10, 0.04, 0.6), accent)
    end
    portal(-40, 5, "01   SECURITY", amber)
    portal(40, 15, "02   SERVERS", cyan)
    placard(Vector3.new(0, 10.74, 38.8), 34, "01  <     ARCHIVE     >  02", Color3.fromRGB(220, 224, 211))
    placard(Vector3.new(0, 13.45, -61.83), 18, "03   VAULT", amber)

    -- Records cabinets on the solid room dividers, facing the hall.
    for _, side in {-1, 1} do
        local z = if side < 0 then 6 else 16
        local accent = if side < 0 then amber else cyan
        for bay = 0, 2 do
            local x = side * (51 + bay * 6)
            detail("FileCase", Vector3.new(x, 4, z + 0.22), Vector3.new(5.9, 8, 0.44), metal)
            for row = 1, 4 do
                local y = row * 1.9 - 0.85
                detail("FileDrawer", Vector3.new(x, y, z + 0.49), Vector3.new(5.56, 1.72, 0.14), Color3.fromRGB(70, 87, 94))
                detail("IndexTab", Vector3.new(x - 1.8, y, z + 0.59), Vector3.new(1.05, 0.44, 0.08), accent)
                detail("Pull", Vector3.new(x + 0.5, y, z + 0.64), Vector3.new(1.6, 0.22, 0.18), metal)
            end
        end
    end
end

function MapBuilder.BuildMap(
    mapConfig: MapConfig,
    onVaultUnlocked: (doorPosition: Vector3, player: Player, withKeycard: boolean) -> ()
): { Vector3 }
    MapBuilder.ClearMap()

    local facility = Instance.new("Folder")
    facility.Name = "HeistFacility"
    facility.Parent = workspace

    local lootSpawnPoints: { Vector3 } = {}

    local function createPart(
        name: string,
        size: Vector3,
        pos: Vector3,
        color: Color3?,
        material: Enum.Material?,
        transparency: number?,
        canCollide: boolean?
    ): Part
        local part = Instance.new("Part")
        part.Name = name
        part.Size = size
        part.Position = pos
        part.Anchored = true
        part.Material = material or Enum.Material.Concrete
        part.Color = color or Color3.fromRGB(45, 48, 55)
        part.Transparency = transparency or 0
        part.CanCollide = if canCollide ~= nil then canCollide else true
        part.CastShadow = false
        part.Parent = facility
        return part
    end

    -- 1. Пол с плитками и вариативностью
    local floorTileSize = 40
    local halfX = math.floor(mapConfig.FloorSize.X / 2)
    local halfZ = math.floor(mapConfig.FloorSize.Z / 2)
    -- Clip the last row and column to the floor bounds on every map.
    for x = -halfX, halfX - 1, floorTileSize do
        local width = math.min(floorTileSize, halfX - x)
        for z = -halfZ, halfZ - 1, floorTileSize do
            local depth = math.min(floorTileSize, halfZ - z)
            local tileColor = if ((x + z + floorTileSize) / floorTileSize) % 2 == 0
                then Color3.fromRGB(32, 34, 38)
                else Color3.fromRGB(28, 30, 34)
            createPart("FloorTile", Vector3.new(width, 10, depth), Vector3.new(x + width / 2, -5, z + depth / 2), tileColor, Enum.Material.Concrete)
        end
    end

    -- 2. Внешние стены и перегородки
    for _, wall in ipairs(mapConfig.Walls) do
        createPart(wall.Name, wall.Size, wall.Position, wall.Color, wall.Material, wall.Transparency, wall.CanCollide)
    end

    -- 3. Крыша
    createPart("Roof", Vector3.new(mapConfig.FloorSize.X, 2, mapConfig.FloorSize.Z), Vector3.new(0, mapConfig.RoofY or 34, 0), Color3.fromRGB(20, 22, 25), Enum.Material.Metal)

    -- 4. Опорные колонны
    for _, pPos in ipairs(mapConfig.Pillars) do
        createPart("Pillar", Vector3.new(4, mapConfig.PillarHeight or 32, 4), pPos, Color3.fromRGB(60, 65, 75), Enum.Material.Metal)
    end

    -- 5. Подвесные балки
    for _, beam in ipairs(mapConfig.Beams) do
        createPart(beam.Name, beam.Size, beam.Position, beam.Color or Color3.fromRGB(80, 85, 95), beam.Material or Enum.Material.Metal)
    end

    -- 6. Контейнеры
    for _, c in ipairs(mapConfig.Containers) do
        local container = createPart("Container", c.Size, c.Pos, c.Color, Enum.Material.DiamondPlate)
        table.insert(lootSpawnPoints, c.Pos + Vector3.new(0, c.Size.Y / 2 + 1.5, 0))

        -- Углы контейнера для реализма
        createPart("ContTrimT", Vector3.new(c.Size.X + 0.4, 0.6, c.Size.Z + 0.4), c.Pos + Vector3.new(0, c.Size.Y / 2, 0), Color3.fromRGB(30, 32, 36), Enum.Material.Metal)
        createPart("ContTrimB", Vector3.new(c.Size.X + 0.4, 0.6, c.Size.Z + 0.4), c.Pos - Vector3.new(0, c.Size.Y / 2, 0), Color3.fromRGB(30, 32, 36), Enum.Material.Metal)
    end

    -- 7. Индустриальные многоярусные стеллажи (Shelves)
    if mapConfig.Shelves then
        for sIdx, shelf in ipairs(mapConfig.Shelves) do
            local sPos = shelf.Pos
            local sSize = shelf.Size
            local levels = shelf.Levels or 3
            local shelfColor = shelf.Color or Color3.fromRGB(190, 85, 25)

            -- 4 вертикальные стойки
            local hx = sSize.X / 2 - 0.4
            local hz = sSize.Z / 2 - 0.4
            local cornerOffsets = {
                Vector3.new(-hx, 0, -hz),
                Vector3.new(hx, 0, -hz),
                Vector3.new(-hx, 0, hz),
                Vector3.new(hx, 0, hz),
            }
            for _, cOff in ipairs(cornerOffsets) do
                createPart("ShelfPost", Vector3.new(0.8, sSize.Y, 0.8), sPos + cOff, shelfColor, Enum.Material.Metal)
            end

            -- Полки на уровнях
            local levelHeight = sSize.Y / levels
            for lvl = 1, levels do
                local curY = (sPos.Y - sSize.Y / 2) + (lvl * levelHeight)
                local plank = createPart("ShelfPlank", Vector3.new(sSize.X, 0.4, sSize.Z), Vector3.new(sPos.X, curY, sPos.Z), Color3.fromRGB(120, 85, 55), Enum.Material.Wood)

                -- Картонные коробки на полках
                for bIdx = -1, 1 do
                    local boxPos = Vector3.new(sPos.X, curY + 1.2, sPos.Z + (bIdx * (sSize.Z / 3.5)))
                    createPart("CardboardBox", Vector3.new(sSize.X * 0.7, 2, sSize.Z / 4), boxPos, Color3.fromRGB(165, 125, 75), Enum.Material.WoodPlanks)
                end

                -- Точка лута на полке
                local rise = if mapConfig.Id == "Warehouse" then 2.95 else 2.5
                table.insert(lootSpawnPoints, Vector3.new(sPos.X, curY + rise, sPos.Z))
            end
        end
    end

    -- 8. Пропсы и мебель (Props)
    if mapConfig.Props then
        for _, prop in ipairs(mapConfig.Props) do
            local pPos = prop.Pos
            local pType = prop.Type

            if pType == "BarrelStack" then
                local bColor = prop.Color or Color3.fromRGB(180, 45, 45)
                local barrelOffsets = {
                    Vector3.new(-1.6, 0, -1.6),
                    Vector3.new(1.6, 0, -1.6),
                    Vector3.new(0, 0, 1.4),
                    Vector3.new(0, 4.2, 0), -- 4-я бочка сверху
                }
                for _, bOff in ipairs(barrelOffsets) do
                    local barrel = Instance.new("Part")
                    barrel.Name = "MetalBarrel"
                    barrel.Shape = Enum.PartType.Cylinder
                    barrel.Size = Vector3.new(4.2, 3.2, 3.2)
                    barrel.CFrame = CFrame.new(pPos + bOff) * CFrame.Angles(0, 0, math.rad(90))
                    barrel.Color = bColor
                    barrel.Material = Enum.Material.Metal
                    barrel.Anchored = true
                    barrel.CastShadow = false
                    barrel.Parent = facility
                end
            elseif pType == "PalletStack" then
                for pIdx = 0, 3 do
                    createPart("Pallet", Vector3.new(6, 0.8, 6), pPos + Vector3.new(0, pIdx * 0.8, 0), Color3.fromRGB(140, 105, 65), Enum.Material.WoodPlanks)
                end
            elseif pType == "Crate" then
                local cColor = prop.Color or Color3.fromRGB(150, 115, 70)
                createPart("CargoCrate", Vector3.new(5, 5, 5), pPos, cColor, Enum.Material.WoodPlanks)
                -- Стальная обвязка ящика
                createPart("CrateBand", Vector3.new(5.2, 0.4, 5.2), pPos, Color3.fromRGB(50, 55, 65), Enum.Material.Metal)
            elseif pType == "ServerRack" then
                createPart("ServerFrame", Vector3.new(4, 9, 3), pPos, Color3.fromRGB(25, 28, 35), Enum.Material.Metal)
                -- Мигающие неоновые диоды
                local led1 = createPart("ServerLED_G", Vector3.new(3.4, 0.3, 0.2), pPos + Vector3.new(0, 2, 1.5), Color3.fromRGB(50, 255, 100), Enum.Material.Neon)
                local led2 = createPart("ServerLED_B", Vector3.new(3.4, 0.3, 0.2), pPos + Vector3.new(0, 0, 1.5), Color3.fromRGB(60, 180, 255), Enum.Material.Neon)
                local led3 = createPart("ServerLED_R", Vector3.new(3.4, 0.3, 0.2), pPos - Vector3.new(0, 2, 1.5), Color3.fromRGB(255, 80, 60), Enum.Material.Neon)
            elseif pType == "Desk" then
                createPart("DeskTop", Vector3.new(8, 0.6, 4), pPos + Vector3.new(0, 1.5, 0), Color3.fromRGB(65, 70, 80), Enum.Material.SmoothPlastic)
                createPart("DeskLegL", Vector3.new(0.6, 3, 3.6), pPos + Vector3.new(-3.6, 0, 0), Color3.fromRGB(40, 45, 50), Enum.Material.Metal)
                createPart("DeskLegR", Vector3.new(0.6, 3, 3.6), pPos + Vector3.new(3.6, 0, 0), Color3.fromRGB(40, 45, 50), Enum.Material.Metal)
                -- Монитор компьютера
                createPart("MonitorStand", Vector3.new(0.8, 1, 0.8), pPos + Vector3.new(0, 2.3, 0), Color3.fromRGB(30, 32, 38), Enum.Material.Metal)
                createPart("MonitorScreen", Vector3.new(3.2, 2.0, 0.3), pPos + Vector3.new(0, 3.3, 0), Color3.fromRGB(80, 190, 255), Enum.Material.Neon)
            end
        end
    end

    -- 9. Подвесные мостики (Catwalks) с перилами и лестницами
    if mapConfig.Catwalks then
        for _, cw in ipairs(mapConfig.Catwalks) do
            local cwPos = cw.Pos
            local cwSize = cw.Size
            createPart("CatwalkDeck", cwSize, cwPos, Color3.fromRGB(55, 60, 70), Enum.Material.DiamondPlate)

            -- Перила по бокам (Handrails)
            local railHeight = 3.5
            local railThickness = 0.4
            -- Левые перила
            createPart("RailLeft", Vector3.new(cwSize.X, railThickness, railThickness), cwPos + Vector3.new(0, railHeight, -cwSize.Z / 2), Color3.fromRGB(220, 160, 40), Enum.Material.Metal)
            createPart("RailLeftMid", Vector3.new(cwSize.X, railThickness, railThickness), cwPos + Vector3.new(0, railHeight / 2, -cwSize.Z / 2), Color3.fromRGB(80, 85, 95), Enum.Material.Metal)
            -- Правые перила
            createPart("RailRight", Vector3.new(cwSize.X, railThickness, railThickness), cwPos + Vector3.new(0, railHeight, cwSize.Z / 2), Color3.fromRGB(220, 160, 40), Enum.Material.Metal)
            createPart("RailRightMid", Vector3.new(cwSize.X, railThickness, railThickness), cwPos + Vector3.new(0, railHeight / 2, cwSize.Z / 2), Color3.fromRGB(80, 85, 95), Enum.Material.Metal)

            -- Лестница, если указана
            if cw.StairsPos then
                local stPos = cw.StairsPos
                local rampLength = math.sqrt(math.pow(cwPos.Y, 2) + 200)
                local ramp = createPart("CatwalkStairs", Vector3.new(6, 1, 28), stPos, Color3.fromRGB(65, 70, 80), Enum.Material.DiamondPlate)
                ramp.CFrame = CFrame.new(stPos) * CFrame.Angles(math.rad(30), 0, 0)
            end
        end
    end

    -- 10. Промышленные трубы (Pipes)
    if mapConfig.Pipes then
        for _, pipe in ipairs(mapConfig.Pipes) do
            local delta = pipe.To - pipe.From
            local length = delta.Magnitude
            local mid = (pipe.From + pipe.To) / 2
            local radius = pipe.Radius or 1.0
            local pColor = pipe.Color or Color3.fromRGB(190, 150, 40)

            local pPart = Instance.new("Part")
            pPart.Name = "IndustrialPipe"
            pPart.Shape = Enum.PartType.Cylinder
            pPart.Size = Vector3.new(length, radius * 2, radius * 2)
            pPart.CFrame = CFrame.lookAt(mid, pipe.To) * CFrame.Angles(0, math.rad(90), 0)
            pPart.Color = pColor
            pPart.Material = Enum.Material.Metal
            pPart.Anchored = true
            pPart.CastShadow = false
            pPart.Parent = facility
        end
    end

    -- 11. Дополнительные точки спавна лута
    for _, lPos in ipairs(mapConfig.AdditionalLootSpawns) do
        table.insert(lootSpawnPoints, lPos)
    end

    -- 12. Освещение (настенные лампы)
    for _, lPos in ipairs(mapConfig.Lamps) do
        local lampPart = createPart("LampPart", Vector3.new(4, 1, 1), lPos, Color3.fromRGB(255, 140, 50), Enum.Material.Neon)
        local pLight = Instance.new("PointLight")
        pLight.Range = 32
        pLight.Brightness = 1.2
        pLight.Color = Color3.fromRGB(255, 160, 70)
        pLight.Shadows = false
        pLight.Parent = lampPart
    end

    -- 13. Предупреждающая напольная полосатая разметка перед хранилищем
    local vPos = mapConfig.Vault.DoorPos
    local stripePad = createPart("SafetyStripe", Vector3.new(mapConfig.Vault.DoorSize.X + 6, 0.1, 8), vPos + Vector3.new(0, -vPos.Y + 0.1, 4), Color3.fromRGB(230, 180, 20), Enum.Material.Metal)
    local subStripe = createPart("SafetyStripeBlack", Vector3.new(mapConfig.Vault.DoorSize.X + 6, 0.12, 1.2), vPos + Vector3.new(0, -vPos.Y + 0.12, 4), Color3.fromRGB(25, 25, 25), Enum.Material.Metal)

    -- 14. Хранилище с дверью и терминалом
    for _, vWall in ipairs(mapConfig.Vault.Walls) do
        createPart(vWall.Name, vWall.Size, vWall.Position, vWall.Color or Color3.fromRGB(20, 22, 25), vWall.Material or Enum.Material.Metal)
    end

    local vaultDoor = createPart("VaultDoor", mapConfig.Vault.DoorSize, mapConfig.Vault.DoorPos, Color3.fromRGB(180, 50, 50), Enum.Material.DiamondPlate)

    local doorPrompt = Instance.new("ProximityPrompt")
    doorPrompt.ActionText = Locale.Get("HackVaultPrompt")
    doorPrompt.ObjectText = Locale.Get("VaultDoorName")
    doorPrompt:SetAttribute("ActionKey", "HackVaultPrompt")
    doorPrompt:SetAttribute("ObjectKey", "VaultDoorName")
    doorPrompt.KeyboardKeyCode = Enum.KeyCode.E
    doorPrompt.HoldDuration = 2.0
    doorPrompt.MaxActivationDistance = 9
    doorPrompt.RequiresLineOfSight = false
    doorPrompt.Parent = vaultDoor

    local isVaultUnlocked = false
    doorPrompt.Triggered:Connect(function(player: Player)
        if not canTriggerMapPrompt(player, vaultDoor, doorPrompt, isVaultUnlocked) then return end

        local character = player.Character
        local hasKeycard = character and character:FindFirstChild("Keycard") ~= nil
            or (player:FindFirstChild("Backpack") and (player:FindFirstChild("Backpack") :: Backpack):FindFirstChild("Keycard") ~= nil)

        doorPrompt.Enabled = false
        vaultDoor.Transparency = 0.8
        vaultDoor.CanCollide = false
        vaultDoor.Color = Color3.fromRGB(50, 200, 80)

        if hasKeycard then
            local card = character and character:FindFirstChild("Keycard") or (player:FindFirstChild("Backpack") and (player:FindFirstChild("Backpack") :: Backpack):FindFirstChild("Keycard"))
            if card then card:Destroy() end
        end

        if onVaultUnlocked then
            onVaultUnlocked(vaultDoor.Position, player, hasKeycard)
        end
        -- Mark the target consumed only after the unlock operation completed.
        isVaultUnlocked = true
    end)

    for _, vLootPos in ipairs(mapConfig.Vault.LootPositions) do
        table.insert(lootSpawnPoints, vLootPos)
    end

    if mapConfig.Id == "Warehouse" then
        WarehouseLayout.build(facility, vaultDoor)
        facility:AddTag("WarehouseSlice")
    elseif mapConfig.Id == "Archive" then
        dressArchive(facility)
    end
    return lootSpawnPoints
end

function MapBuilder.SpawnKeycard(spawnPositions: { Vector3 })
    if not objectivesContainer then return end
    objectivesContainer:ClearAllChildren()

    if #spawnPositions == 0 then return end
    local chosenPos = spawnPositions[math.random(1, #spawnPositions)]

    local cardPart = Instance.new("Part")
    cardPart.Name = "KeycardPickup"
    cardPart.Size = Vector3.new(1.2, 0.2, 0.8)
    cardPart.Position = chosenPos
    cardPart.Anchored = true
    cardPart.CanCollide = false
    cardPart.Material = Enum.Material.Neon
    cardPart.Color = Color3.fromRGB(0, 255, 200)
    cardPart.CastShadow = false
    cardPart.Parent = objectivesContainer

    local light = Instance.new("PointLight")
    light.Color = Color3.fromRGB(0, 255, 200)
    light.Range = 10
    light.Brightness = 2.0
    light.Parent = cardPart

    local prompt = Instance.new("ProximityPrompt")
    prompt.ActionText = Locale.Get("TakePrompt")
    prompt.ObjectText = Locale.Get("KeycardItemName")
    prompt:SetAttribute("ActionKey", "TakePrompt")
    prompt:SetAttribute("ObjectKey", "KeycardItemName")
    prompt.KeyboardKeyCode = Enum.KeyCode.E
    prompt.HoldDuration = 0.5
    prompt.MaxActivationDistance = 8
    prompt.RequiresLineOfSight = false
    prompt.Parent = cardPart

    local isCardClaimed = false
    prompt.Triggered:Connect(function(player: Player)
        if not canTriggerMapPrompt(player, cardPart, prompt, isCardClaimed) then return end
        local backpack = player:FindFirstChild("Backpack")
        if not backpack then return end

        isCardClaimed = true
        prompt.Enabled = false

        local tool = Instance.new("Tool")
        tool.Name = "Keycard"
        tool.RequiresHandle = true
        tool.CanBeDropped = false

        local handle = Instance.new("Part")
        handle.Name = "Handle"
        handle.Size = Vector3.new(1.2, 0.2, 0.8)
        handle.Color = Color3.fromRGB(0, 255, 200)
        handle.Material = Enum.Material.Neon
        handle.Parent = tool

        tool.Parent = backpack
        cardPart:Destroy()
    end)
end

function MapBuilder.SpawnLasers(
    lasersConfig: { { Pos: Vector3, Size: Vector3 } },
    onLaserHit: (player: Player, laserPos: Vector3) -> (),
    applyPlayerDamage: ((humanoid: Humanoid, damage: number) -> ())?
)
    if not hazardsContainer then return end
    hazardsContainer:ClearAllChildren()

    local playerHitTimes: { [Player]: number } = {}

    for _, lData in ipairs(lasersConfig) do
        local laser = Instance.new("Part")
        laser.Name = "AlarmLaser"
        laser.Size = lData.Size
        laser.Position = lData.Pos
        laser.Anchored = true
        laser.CanCollide = false
        laser.Material = Enum.Material.Neon
        laser.Color = Color3.fromRGB(255, 0, 50)
        laser.CastShadow = false
        laser.Parent = hazardsContainer

        laser.Touched:Connect(function(hit)
            local char = hit.Parent
            local pHum = char and char:FindFirstChildOfClass("Humanoid")
            local player = char and Players:GetPlayerFromCharacter(char)
            if not pHum or not player or pHum.Health <= 0 or player.Character ~= char then return end
            if not isRaidParticipantFn or not isRaidParticipantFn(player) then return end
            if isPlayerEscapedFn and isPlayerEscapedFn(player) then return end
            if player:GetAttribute("Eliminated") == true or player:GetAttribute("IsDowned") == true then return end

            local now = os.clock()
            local lastHit = playerHitTimes[player]
            if lastHit and now - lastHit < 1 then return end

            playerHitTimes[player] = now
            if applyPlayerDamage then
                applyPlayerDamage(pHum, 10)
            else
                pHum:TakeDamage(10)
            end
            if onLaserHit then
                onLaserHit(player, laser.Position)
            end
        end)
    end
end

function MapBuilder.ClearGroundWeapons()
    if weaponsContainer then
        weaponsContainer:ClearAllChildren()
    end
end

function MapBuilder.ClearAll()
    MapBuilder.ClearMap()
    MapBuilder.ClearGroundWeapons()
    MapBuilder.ClearHazards()
    MapBuilder.ClearObjectives()
end

function MapBuilder.SpawnGroundWeapons(spawnPositions: { Vector3 })
    if not weaponsContainer then return end
    weaponsContainer:ClearAllChildren()

    for _, spawnPos in ipairs(spawnPositions) do
        local weaponPart = Instance.new("Part")
        weaponPart.Name = "TaserPickup"
        weaponPart.Size = Vector3.new(1.8, 0.6, 1.2)
        weaponPart.CFrame = CFrame.new(spawnPos)
        weaponPart.Material = Enum.Material.Metal
        weaponPart.Color = Color3.fromRGB(240, 200, 30)
        weaponPart.Anchored = true
        weaponPart.CanCollide = false
        weaponPart.CastShadow = false
        weaponPart.Parent = weaponsContainer

        local prompt = Instance.new("ProximityPrompt")
        prompt.ActionText = Locale.Get("TakePrompt")
        prompt.ObjectText = Locale.Get("TaserPickupName")
        prompt:SetAttribute("ActionKey", "TakePrompt")
        prompt:SetAttribute("ObjectKey", "TaserPickupName")
        prompt.KeyboardKeyCode = Enum.KeyCode.E
        prompt.HoldDuration = 0.5
        prompt.MaxActivationDistance = 8
        prompt.RequiresLineOfSight = false
        prompt.Parent = weaponPart

        local isWeaponClaimed = false
        prompt.Triggered:Connect(function(player: Player)
            if not canTriggerMapPrompt(player, weaponPart, prompt, isWeaponClaimed) then return end
            local backpack = player:FindFirstChild("Backpack")
            if not backpack then return end

            isWeaponClaimed = true
            prompt.Enabled = false

            local tool = Instance.new("Tool")
            tool.Name = "Taser"
            tool.RequiresHandle = true
            tool.CanBeDropped = false

            local handle = Instance.new("Part")
            handle.Name = "Handle"
            handle.Size = Vector3.new(1.8, 0.6, 1.2)
            handle.Color = Color3.fromRGB(240, 200, 30)
            handle.Material = Enum.Material.Metal
            handle.Parent = tool

            tool.Parent = backpack
            weaponPart:Destroy()
        end)
    end
end

return MapBuilder
