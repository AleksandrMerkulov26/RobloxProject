-- Server lifecycle with simulated raycasts and ownership. No physics engine here.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local Vector3 = require("@lune/roblox").Vector3
local now, last, allowed = 0, -1, true
local start, heartbeat, hit, force
local automatic, owner, canOwn = true, nil, true
local events, noise, destroyed, checks = {}, 0, 0, 0
local function check(value, label)
    assert(value, label)
    checks += 1
end
local hum = {Health = 100, AutoRotate = true, Parent = true}
local root = {
    Position = Vector3.zero, AssemblyLinearVelocity = Vector3.zero,
    IsA = function(_, name) return name == "BasePart" end,
    CanSetNetworkOwnership = function() return canOwn end,
    GetNetworkOwnershipAuto = function() return automatic end,
    GetNetworkOwner = function() return owner end,
    SetNetworkOwner = function(_, who) automatic, owner = false, who end,
    SetNetworkOwnershipAuto = function() automatic = true end,
}
local taserEquipped = false
local otherTool = false
local char = {
    FindFirstChild = function(_, name)
        if name == "HumanoidRootPart" then return root end
        if name == "Taser" and taserEquipped then return {} end
        return nil
    end,
    FindFirstChildOfClass = function(_, class)
        if class == "Tool" then
            if taserEquipped or otherTool then return {} end
            return nil
        end
        return hum
    end,
}
root.Parent = char
local player = {Character = char, GetAttribute = function(_, k) return k == "IsDowned" and not allowed end}
local anchor = {Anchored = true, IsDescendantOf = function(self) return not self.gone end}
local target = Vector3.new(100, 0, 0)
local rejections = 0
local facility, broadcast = {}, {}
local effect = {
    FireClient = function(_, recipient, source, _, active)
        assert(recipient == source and active == false)
        rejections += 1
    end,
    OnServerEvent = {Connect = function(_, fn) start = fn end},
    FireAllClients = function(_, sender, point, active, character, origin, map)
        table.insert(events, active)
        broadcast = {sender, point, character, origin, map}
    end,
}
local run = {Heartbeat = {Connect = function(_, fn) heartbeat = fn end}}
local service = luau.load(fs.readFile("src/server/GrappleService.luau"), {
    environment = {
        game = {GetService = function() return run end},
        os = {clock = function() return now end},
        Vector3 = Vector3,
        Enum = {RaycastFilterType = {Exclude = 1}, PositionAlignmentMode = {OneAttachment = 1}},
        RaycastParams = {new = function() return {} end},
        workspace = {FindFirstChild = function() return facility end, Raycast = function() return hit end},
        Instance = {new = function(kind)
            local obj = {Destroy = function() destroyed += 1 end}
            if kind == "AlignPosition" then force = obj end
            return obj
        end},
    },
})()
service.bind(effect, function() return allowed end, function() return {GrappleDistance = 100, GrappleSpeed = 85} end,
    function(_, _, cooldown)
        if now - last < cooldown then return false end
        last = now
        return true
    end, function(v) return typeof(v) == "Vector3" and v.Magnitude < math.huge end,
    function() noise += 1 end)

local function reject(point, label)
    now += 1
    local before = rejections
    start(player, point, true)
    check(rejections == before + 1, label .. " clears pending request")
    check(#events == 0 and noise == 0 and automatic, label)
end
reject(target, "no surface")
hit = {Position = target, Distance = 100, Instance = anchor}
taserEquipped = true
reject(target, "equipped taser blocks grapple")
taserEquipped = false
otherTool = true
reject(target, "other tool occupies hand")
otherTool = false
reject("bad", "type")
reject(Vector3.new(0/0, 0, 0), "nonfinite")
reject(Vector3.new(101, 0, 0), "outside kit range")
reject(Vector3.new(7, 0, 0), "inside arrival radius")
reject(Vector3.new(80, 0, 0), "mismatched hit")
anchor.Anchored = false
reject(target, "moving surface")
anchor.Anchored, anchor.gone = true, true
reject(target, "outside facility")
anchor.gone, canOwn = false, false
reject(target, "ownership unavailable")
canOwn, allowed = true, false
reject(target, "ineligible")
allowed = true
now += 1
start(player, target, true)
check(events[1] and not automatic and owner == nil and not hum.AutoRotate, "server owns pull")
check(force.MaxVelocity == 85 and force.Position == target and noise == 1, "server kit and target")
check(broadcast[1] == player and broadcast[2] == hit.Position and broadcast[3] == char, "replicate verified character and impact")
check(broadcast[4] == root.Position and broadcast[5] == facility, "replicate original segment and map")
start(player, target, true)
check(#events == 1, "one active pull")
start(player, nil, false)
check(events[2] == false and automatic and hum.AutoRotate and destroyed == 2, "immediate cancel")
start(player, target, true)
check(#events == 2, "cancel does not reset cooldown")
local function begin()
    now += 2
    root.Position = Vector3.zero
    start(player, target, true)
    assert(events[#events] == true and not automatic)
end
begin()
taserEquipped = true
heartbeat()
check(automatic and hum.AutoRotate and events[#events] == false, "equipping taser releases pull")
taserEquipped = false
begin()
root.AssemblyLinearVelocity = Vector3.new(95, 10, 0)
service.endRaidPull(player, effect)
check(automatic and hum.AutoRotate and events[#events] == false, "release before teleport without heartbeat")
check(root.AssemblyLinearVelocity == Vector3.zero, "no pull velocity in hideout")
service.endRaidPull(player, effect)
heartbeat()
begin()
root.Position = Vector3.new(94, 0, 0)
heartbeat()
check(automatic and root.AssemblyLinearVelocity == Vector3.new(25, 30, 0), "bounded arrival")
begin()
now += 0.41
heartbeat()
check(automatic and events[#events] == false, "stalled")
begin()
now += 1.81
root.Position = target
heartbeat()
check(automatic and root.AssemblyLinearVelocity.Y <= 20, "timeout without boost")
begin()
allowed = false
heartbeat()
check(automatic and not hum.AutoRotate, "do not override downed state")
allowed, hum.AutoRotate = true, true
begin()
anchor.gone = true
heartbeat()
check(automatic, "map removed")
anchor.gone = false
begin()
player.Character = nil
heartbeat()
check(automatic, "character removed")
player.Character = char
automatic, owner = false, {Parent = true}
local previous = owner
begin()
start(player, nil, false)
check(not automatic and owner == previous, "restore manual ownership")
check(destroyed == noise * 2 and #events == noise * 2, "balanced cleanup")

-- A remote confirmation can arrive after a teleport, still inside maxRange.
-- These cases must reject before any visual instances are created.
local fake = {WaitForChild = function(self) return self end}
local view = luau.load(fs.readFile("src/client/GrappleView.luau"), {
    environment = {
        game = {GetService = function() return fake end},
        workspace = {FindFirstChild = function() return facility end},
        require = function() return {GrappleDistance = 150, Loadouts = {}} end,
        Vector3 = Vector3,
        CFrame = require("@lune/roblox").CFrame,
        Color3 = require("@lune/roblox").Color3,
    },
})()
root.Position = Vector3.new(10,0,45)
check(not view.start(player,root,target,Vector3.zero,facility), "off-axis delayed launch")
root.Position = Vector3.new(10,0,0)
check(not view.start(player,root,target,Vector3.zero,{}), "stale map confirmation")
print("Grapple:", checks, "checks passed")

-- Render lifecycle for two visible characters. This does not emulate replication.
do
    local roblox = require("@lune/roblox")
    local fsView = require("@lune/fs")
    local loader = require("@lune/luau")
    local scene = roblox.Instance.new("Folder")
    local roster = {}
    local render,remove
    local services = {
        Players={
            GetPlayers=function() return roster end,
            PlayerRemoving={Connect=function(_,fn) remove=fn end},
        },
        RunService={BindToRenderStep=function(_,_,_,fn) render=fn end},
        ReplicatedStorage={WaitForChild=function(self) return self end},
    }
    roblox.implementMethod("Model","PivotTo",function() end)
    local view = loader.load(fsView.readFile("src/client/GrappleView.luau"),{
        environment={
            game={GetService=function(_,key) return services[key] end},
            workspace=scene, Instance=roblox.Instance, Enum=roblox.Enum,
            Vector3=roblox.Vector3, Color3=roblox.Color3, CFrame=roblox.CFrame,
            require=function() return {GrappleDistance=90,Loadouts={}} end,
        },injectGlobals=true,
    })()
    view.bind()
    local function child(class,name,parent)
        local o=roblox.Instance.new(class)
        o.Name=name
        o.Parent=parent
        return o
    end
    for _,hand in {"Right Arm","RightHand"} do
        local avatar=child("Model","Avatar",scene)
        child("Part",hand,avatar).Position=roblox.Vector3.zero
        child("Part","HumanoidRootPart",avatar).Position=roblox.Vector3.zero
        child("Humanoid","Humanoid",avatar).Health=100
        table.insert(roster,{Character=avatar,RaidParticipant=true,GetAttribute=function(self,k) return self[k] end})
    end
    local function expect(n)
        render()
        local counts={GrappleLauncher=0,GrappleMuzzle=0,GrappleHook=0}
        for _,o in scene:GetDescendants() do
            if counts[o.Name] then counts[o.Name]+=1 end
            assert(o.ClassName~="WeldConstraint","stale weld")
        end
        for key,value in counts do assert(value==n,key.." count "..value.." expected "..n) end
    end
    expect(2)
    -- The template cache often finishes after the first character has spawned.
    view.setArt(function(parent,name)
        return child("MeshPart",name,parent)
    end)
    expect(2)
    for _,name in {"Launcher96","Hook96"} do
        local count=0
        for _,o in scene:GetDescendants() do
            if o.Name==name then count+=1 end
        end
        assert(count==2,"failed late upgrade "..name)
    end
    for _,p in roster do
        for i=1,10 do
            local tool=child("Tool",if i%2==0 then "Taser" else "Other",p.Character)
            expect(1)
            assert(view.start(p,p.Character.HumanoidRootPart)==false,"late start while equipped")
            tool:Destroy()
            expect(2)
        end
        p.IsDowned=true
        expect(1)
        p.IsDowned=false
        expect(2)
        p.Character.Humanoid.Health=0
        expect(1)
        p.Character.Humanoid.Health=100
        expect(2)
    end
    for i=1,5 do
        for _,p in roster do p.RaidParticipant=false end
        expect(0)
        for _,p in roster do p.RaidParticipant=true end
        expect(2)
    end
    while #roster>0 do remove(table.remove(roster)) end
    expect(0)
    print("Grapple view: two rigs, 20 switches and five participation cycles passed (mock render)")
end
