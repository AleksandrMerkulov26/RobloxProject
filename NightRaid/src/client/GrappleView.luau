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

local function piece(model, size, cf, color)
    local p = Instance.new("Part")
    p.Name = "GrappleDetail"
    p.Anchored = true
    p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = false, false, false, false
    p.Material = Enum.Material.Metal
    p.Size, p.CFrame, p.Color = size, cf, color
    p.Parent = model
    return p
end

-- Local -Z is the firing direction. The line ends at the hub, not at world zero.
local function hook()
    local model = Instance.new("Model")
    model.Name = "GrappleHook"
    local hub = piece(model,V(.19,.19,.38),CF(),steel)
    model.PrimaryPart = hub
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
    model.PrimaryPart = piece(model,V(.34,.32,.82),CF(),orange)
    piece(model,V(.38,.38,.16),CF(0,0,-.35),dark)
    piece(model,V(.19,.36,.19),CF(0,-.23,.16),dark)
    local muzzle = Instance.new("Attachment")
    muzzle.Position = V(0,0,-.44)
    muzzle.Parent = model.PrimaryPart
    local rig = {hand=hand, model=model, muzzle=muzzle, tip=hook()}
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

function View.start(player, root, target)
    View.clear(player)
    local delta = target-root.Position
    if delta.Magnitude < .1 or delta.Magnitude > maxRange+4 then return end
    local tip = hook()
    tip:PivotTo(CFrame.lookAt(target, target+delta.Unit)*CF(0,0,.18))
    tip.Parent = workspace
    local socket = Instance.new("Attachment")
    socket.Parent = tip.PrimaryPart
    local line = Instance.new("Beam")
    line.Name = "GrappleCable"
    line.Attachment1 = socket
    line.Width0, line.Width1 = .085, .065
    line.Color = ColorSequence.new(Color3.fromRGB(225,181,106))
    line.FaceCamera = true
    line.LightEmission = .35
    line.Parent = tip.PrimaryPart
    active[player] = {line=line,tip=tip,root=root,target=target,last=root.Position,untilTime=os.clock()+2.1}
end

local function update(player)
    local char = player.Character
    local hand = char and (char:FindFirstChild("RightHand") or char:FindFirstChild("Right Arm"))
    local root = char and char:FindFirstChild("HumanoidRootPart")
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    if not hand or not root or not hum or hum.Health<=0 or not char:IsDescendantOf(workspace)
        or not player:GetAttribute("RaidParticipant") or player:GetAttribute("IsDowned")
        or player:GetAttribute("Eliminated") then
        View.clear(player)
        unequip(player)
        return
    end
    local rig = rigs[player]
    if rig and rig.hand~=hand then
        unequip(player)
        rig=nil
    end
    rig = rig or equip(player,hand)
    local shot = active[player]
    -- Hide before drawing a teleport frame, even when the stop event is delayed.
    if shot and (shot.root~=root or os.clock()>shot.untilTime
        or (root.Position-shot.last).Magnitude>48
        or (root.Position-shot.target).Magnitude>maxRange+4) then
        View.clear(player)
        shot=nil
    end
    local grip = hand.CFrame*CF(0,-hand.Size.Y/2+.24,-.19)
    if shot then
        shot.last=root.Position
        local delta=shot.target-grip.Position
        if delta.Magnitude>.01 then grip=CFrame.lookAt(grip.Position,shot.target) end
    end
    rig.model:PivotTo(grip)
    if not rig.model.Parent then rig.model.Parent=workspace end
    if shot then
        if rig.tip.Parent then rig.tip.Parent=nil end
        if shot.line.Attachment0 ~= rig.muzzle then shot.line.Attachment0=rig.muzzle end
    else
        rig.tip:PivotTo(grip*CF(0,0,-.63))
        if not rig.tip.Parent then rig.tip.Parent=workspace end
    end
end

function View.bind()
    Players.PlayerRemoving:Connect(function(player)
        View.clear(player)
        unequip(player)
    end)
    RunService.RenderStepped:Connect(function()
        for _,player in Players:GetPlayers() do update(player) end
    end)
end

return View
