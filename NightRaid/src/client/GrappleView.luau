-- Client-only art. Never move a physical character part or pick a hit on the client.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Config = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Config"))
local View = {}
local active = {}
local rigs = {}
local steel = Color3.fromRGB(162,177,191)
local orange = Color3.fromRGB(237,132,38)
local dark = Color3.fromRGB(43,54,69)
local V, CF = Vector3.new, CFrame.new
local maxRange = Config.GrappleDistance
for _,kit in Config.Loadouts do
    maxRange = math.max(maxRange, kit.GrappleDistance or 0)
end

local function piece(model, size, cf, color, material)
    local p = Instance.new("Part")
    p.Name = "GrappleDetail"
    p.Anchored = true
    p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = false, false, false, false
    p.Material = material or Enum.Material.Metal
    p.Size, p.CFrame, p.Color = size, cf, color
    p.Parent = model
    return p
end

local function cylinder(model, length, diameter, frame, color)
    local part = piece(model,V(length,diameter,diameter),frame,color)
    part.Shape = Enum.PartType.Cylinder
    return part
end

local alongBarrel = CFrame.Angles(0,math.pi/2,0)
local rubber = Color3.fromRGB(25,31,42)

-- Local -Z is the firing direction. The line ends at the hub, not at world zero.
local art
function View.setArt(place)
    art=place
end

local function hook()
    local model = Instance.new("Model")
    model.Name = "GrappleHook"
    local hub = piece(model,V(.16,.16,.38),CF(),steel)
    model.PrimaryPart = hub
    if art and art(model,"Hook96",CF()) then
        hub.Transparency=1
        return model
    end
    cylinder(model,.09,.26,CF(0,0,.115)*alongBarrel,orange)
    for i=0,2 do
        local angle = CFrame.Angles(0,0,i*math.pi*2/3)
        piece(model,V(.085,.35,.095),angle*CF(0,.19,-.09)*CFrame.Angles(-.55,0,0),steel)
        piece(model,V(.085,.10,.26),angle*CF(0,.33,-.08)*CFrame.Angles(.36,0,0),steel)
    end
    return model
end

local function equip(player, hand)
    local model = Instance.new("Model")
    model.Name = "GrappleLauncher"
    -- Insulated grip, transverse cable drum and stepped ferrule. The geometry is
    -- local to the launcher so the same model works with either hand rig.
    model.PrimaryPart = piece(model,V(.37,.26,1.08),CF(),dark)
    if art and art(model,"Launcher96",CF()) then
        model.PrimaryPart.Transparency=1
    else
        piece(model,V(.23,.45,.24),CF(0,-.29,.24)*CFrame.Angles(-.18,0,0),rubber,Enum.Material.Rubber)
        piece(model,V(.48,.1,.76),CF(0,-.12,-.14),orange)
        cylinder(model,.53,.42,CF(0,.12,.17),steel)
        for i=-2,2 do
            cylinder(model,.045,.44,CF(i*.076,.12,.17),dark)
        end
        for _,side in {-1,1} do
            cylinder(model,.075,.53,CF(side*.27,.12,.17),orange)
            cylinder(model,.055,.25,CF(side*.32,.12,.17),rubber)
            cylinder(model,.038,.12,CF(side*.36,.12,.17),steel)
        end
        cylinder(model,.42,.41,CF(0,0,-.43)*alongBarrel,dark)
        cylinder(model,.13,.48,CF(0,0,-.52)*alongBarrel,orange)
        cylinder(model,.095,.34,CF(0,0,-.65)*alongBarrel,steel)
        piece(model,V(.19,.055,.24),CF(0,.2,-.28),Color3.fromRGB(47,150,157),Enum.Material.Neon)
    end
    local muzzle = Instance.new("Attachment")
    muzzle.Name = "GrappleMuzzle"
    muzzle.Position = V(0,0,-.756)
    muzzle.Parent = model.PrimaryPart
    local rig = {hand=hand, model=model, muzzle=muzzle, tip=hook(), art=art}
    rigs[player] = rig
    return rig
end

function View.clear(player)
    local shot = active[player]
    if shot then
        shot.line:Destroy()
        shot.tip:Destroy()
        active[player] = nil
    end
end

local function unequip(player)
    local rig = rigs[player]
    if rig then
        rig.tip:Destroy()
        rig.model:Destroy()
        rigs[player] = nil
    end
end

-- The start event and character transforms use different replication paths.
-- Reject a stale segment even if both raids happen to be inside grapple range.
local function onSegment(point, origin, axis, distance)
    local offset = point-origin
    local nearest = axis * math.clamp(offset:Dot(axis),0,distance)
    return (offset-nearest).Magnitude <= 9
end

function View.start(player, root, target, origin, facility)
    View.clear(player)
    local char = player.Character
    if not char or root.Parent ~= char or char:FindFirstChildOfClass("Tool") then
        return false
    end
    local delta = target-origin
    local distance = delta.Magnitude
    if facility ~= workspace:FindFirstChild("HeistFacility") or not facility
        or distance < .1 or distance > maxRange+1
        or not onSegment(root.Position,origin,delta.Unit,distance) then return false end
    local tip = hook()
    tip.Name = "GrappleImpact"
    tip:PivotTo(CFrame.lookAlong(target,delta.Unit)*CF(0,0,.19))
    local socket = Instance.new("Attachment")
    socket.Name = "GrappleContact"
    socket.Position = V(0,0,-.19)
    socket.Parent = tip.PrimaryPart
    local line = Instance.new("Beam")
    line.Name = "GrappleCable"
    line.Attachment1 = socket
    line.Width0, line.Width1 = .085, .065
    line.Color = ColorSequence.new(Color3.fromRGB(225,181,106))
    line.FaceCamera = true
    line.LightEmission = .35
    line.Parent = tip.PrimaryPart
    active[player] = {line=line,tip=tip,root=root,target=target,facility=facility,
        origin=origin,axis=delta.Unit,distance=distance,last=root.Position}
    return true
end

local function update(player)
    local char = player.Character
    local hand = char and (char:FindFirstChild("RightHand") or char:FindFirstChild("Right Arm"))
    local root = char and char:FindFirstChild("HumanoidRootPart")
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    if not hand or char:FindFirstChildOfClass("Tool") or not root or not hum or hum.Health<=0 or not char:IsDescendantOf(workspace)
        or not player:GetAttribute("RaidParticipant") or player:GetAttribute("IsDowned")
        or player:GetAttribute("Eliminated") or (hand.Position-root.Position).Magnitude>7 then
        View.clear(player)
        unequip(player)
        return
    end
    local rig = rigs[player]
    if rig and (rig.hand~=hand or (rig.art~=art and not active[player])) then
        View.clear(player)
        unequip(player)
        rig=nil
    end
    rig = rig or equip(player,hand)
    local shot = active[player]
    -- Hide before drawing a teleport frame, even when the stop event is delayed.
    if shot and (shot.root~=root or shot.facility.Parent~=workspace
        or (root.Position-shot.last).Magnitude>48
        or not onSegment(root.Position,shot.origin,shot.axis,shot.distance)) then
        View.clear(player)
        shot=nil
    end
    local socket=hand:FindFirstChild("RightGripAttachment")
    local palm=if socket and socket:IsA("Attachment") then socket.WorldCFrame
        else hand.CFrame*CF(0,-hand.Size.Y/2+.22,0)
    local grip = palm*CF(.21,.29,-.24)
    if shot then
        shot.last=root.Position
        local delta=shot.target-grip.Position
        if delta.Magnitude>.01 then
            grip=CFrame.lookAt(grip.Position,shot.target)
        end
    end
    rig.model:PivotTo(grip)
    if not rig.model.Parent then
        rig.model.Parent=workspace
    end
    if shot then
        if rig.tip.Parent then
            rig.tip.Parent=nil
        end
        if shot.line.Attachment0 ~= rig.muzzle then
            shot.line.Attachment0=rig.muzzle
        end
        if not shot.tip.Parent then
            shot.tip.Parent=workspace
        end
    else
        rig.tip:PivotTo(grip*CF(0,0,-.89))
        if not rig.tip.Parent then
            rig.tip.Parent=workspace
        end
    end
end

function View.bind()
    Players.PlayerRemoving:Connect(function(player)
        View.clear(player)
        unequip(player)
    end)
    RunService:BindToRenderStep("NightRaidGrapple", Enum.RenderPriority.Character.Value + 1, function()
        for _,player in Players:GetPlayers() do
            update(player)
        end
    end)
end

return View
