-- Build the real layout against Lune instances. No rendering, pathfinding or physics.
local rb = require("@lune/roblox")
local luau = require("@lune/luau")
local fs = require("@lune/fs")
local layout = luau.load(fs.readFile("src/server/WarehouseLayout.luau"), {
    environment = rb,
    injectGlobals = true,
})()
local geometry = require("../src/client/SliceGeometry")
local depot = require("../src/client/Env95")
local scene = rb.Instance.new("Folder")
local door = rb.Instance.new("Part")
door.Name = "VaultDoor"
door.Parent = scene
layout.build(scene, door)
local marks, models, lights, stairs, ladders = {}, 0, 0, 0, 0
for _,o in scene:GetDescendants() do
    if o:IsA("TextLabel") then
        local code = o.Text:match("([A-H]%-%d%d)")
        if code then marks[code] = true end
    elseif o:IsA("PointLight") then
        lights += 1
        assert(o.Range > 0 and o.Brightness > 0)
    elseif o:IsA("BasePart") and o ~= door then
        assert(o.Anchored, o.Name)
        assert(o.Size.X > 0 and o.Size.Y > 0 and o.Size.Z > 0, o.Name)
        if o.Name == "StairFlight" then stairs += 1 end
        if o.Name == "ServiceLadder" then ladders += 1 end
    end
    if o:HasTag("NRProp") then
        local key = o:GetAttribute("Mesh")
        assert(geometry[key] or depot[key:match("^Warehouse_(%w+)_A$")], tostring(key))
        assert(not o.CanCollide or o.Transparency < 1, "Invisible obstacle: "..key)
        models += 1
    end
end
assert(door:GetAttribute("Mesh") == "Warehouse_Door_A")
for _,id in {"A-01","B-04","C-02","D-03","E-01","F-05","G-07","H-02"} do
    assert(marks[id], id)
end
assert(stairs >= 3 and ladders >= 3 and lights > 0)
print("Warehouse: 8 sector signs,", models, "mesh references,", lights, "lamps,", stairs, "stairs,", ladders, "ladders")

-- Check the patrol against the real second floor and both physical ramp endpoints.
local fake = {WaitForChild = function(self) return self end}
local maps = luau.load(fs.readFile("src/shared/MapConfigs.luau"), {
    environment = {
        game = {GetService = function() return fake end},
        require = function() return {Get = function(key) return key end} end,
        Vector3 = rb.Vector3, Color3 = rb.Color3, Enum = rb.Enum,
    },
})()
local patrol = maps.Get("Warehouse").GuardWaypoints
local upper = false
local rampCrossings = 0
for i,point in patrol do
    local nextPoint = patrol[i % #patrol + 1]
    if point.Y == 15 and point.X < -46 then upper = true end
    if math.abs(point.Y - nextPoint.Y) > 8 then
        local joined = false
        for _,ramp in scene:GetDescendants() do
            if ramp.Name ~= "StairFlight" or not ramp.CanCollide then continue end
            local half = ramp.Size.Z / 2
            local first = ramp.CFrame:PointToObjectSpace(point)
            local last = ramp.CFrame:PointToObjectSpace(nextPoint)
            if first.Z * last.Z < 0 and math.abs(first.X)<1 and math.abs(last.X)<1
                and math.abs(math.abs(first.Z)-half)<7 and math.abs(math.abs(last.Z)-half)<7 then
                joined = true
            end
        end
        assert(joined, "Guard patrol changes floor without a matching ramp")
        rampCrossings += 1
    end
end
assert(upper and rampCrossings == 2, "Expected office patrol via two different landings")

-- Route decisions only. Engine pathfinding and locomotion require a Studio run.
local route = luau.load(fs.readFile("src/server/WarehouseRoute.luau"), {
    environment = rb, injectGlobals = true,
})()
local V=rb.Vector3.new
local cases={
    {V(-114,3,-80),V(-61,15,-65),V(-103,3,-65),false},
    {V(84,3,-70),V(32,15,-65),V(73,3,-65),false},
    {V(-102,3,-65),V(0,15,-65),V(-73,15.5,-65),true},
    {V(72,3,-65),V(0,15,-65),V(43,15.5,-65),true},
    {V(-88,9,-65),V(-57,15,-65),V(-73,15.5,-65),true},
    {V(58,9,-65),V(65,3,-82),V(73,3,-65),true},
    {V(-74,15,-65),V(-130,3,-78),V(-103,3,-65),true},
    {V(42,15,-65),V(74,3,-65),V(73,3,-65),true},
    {V(17,15,-64),V(80,39,-18),V(17,39,-19),true},
    {V(17,39,-19),V(0,3,-100),V(17,15.5,-64),true},
    {V(17,3,-64),V(55,39,-18),V(73,3,-65),false},
    {V(19,15,-65),V(-60,15,-65),V(-60,15,-65),false},
}
for i,row in cases do
    local nextPoint,direct=route(row[1],row[2])
    assert(nextPoint==row[3] and direct==row[4], "route decision "..i.." got "..tostring(nextPoint))
end
print("Warehouse: 12 route decisions passed (no physics)")

local stun = require("../src/server/SecurityStun")
local security = rb.Instance.new("Folder")
local function npc(name)
    local model = rb.Instance.new("Model")
    model.Name = name
    model.Parent = security
    local part = rb.Instance.new("Part")
    part.Parent = model
    model.PrimaryPart = part
    return model, part
end
local guard, chest = npc("GuardNPC")
local second, arm = npc("GuardNPC")
local guards = {guard, second}
local dog, paw = npc("PatrolDog")
local otherDog = npc("PatrolDog")
assert(stun.apply(chest, guards, security, 10))
assert(stun.active(guard, 11) and not stun.active(dog, 11))
assert(not stun.apply(chest, guards, security, 14))
assert(stun.apply(paw, guards, security, 14))
assert(not stun.active(guard, 15) and stun.active(dog, 15))
assert(not stun.active(otherDog, 15) and not stun.active(dog, 19))
assert(not stun.apply(security, guards, security, 20))
assert(stun.apply(chest, guards, security, 20))
assert(stun.apply(arm, guards, security, 21))
assert(not stun.active(guard, 25) and stun.active(second, 25))
assert(not stun.active(dog, 25))
security:Destroy()
print("Security: independent stun timers and expiry passed")

local patrols = require("../src/server/WarehousePatrols")
local anchors = {}
for n=1,13 do anchors[n] = V(n, 0, 0) end
local routes = patrols(anchors)
assert(#routes == 2 and routes[1] ~= routes[2])
for _,point in routes[1] do assert(point.X >= 4 and point.X <= 8) end
for _,point in routes[2] do assert(point.X >= 10 and point.X <= 13) end
assert(#routes[1] == 8 and #routes[2] == 4)
print("Warehouse: upper and ground patrol loops passed")

-- Shared kit inventory and collision envelopes used by the client shell.
local kitCount=0
for key,entry in depot do
    assert(type(entry[2])=="string" and #entry[2]>100, key)
    kitCount+=1
end
assert(kitCount==31,"Unexpected depot inventory")
for _,id in {"RackLow","RackMedium","RackTall","RackPartial","RackEmpty","RackWorn","Gate","Jack","Canister"} do
    assert(depot[id],id)
end
local posts,shelves=0,0
for _,o in scene:GetDescendants() do
    if o.Name=="DispatchPost" then posts+=1 end
    if o.Name=="DispatchShelf" then shelves+=1 end
    if o:IsA("BasePart") and o.CanCollide and o~=door then
        local valid,pos=pcall(function() return o.CFrame.Position end)
        if not valid then pos=o.Position end
        if pos.Z>88 and pos.Z<140 then
            assert(math.abs(pos.X)>11 or pos.Y>10,"Blocked dispatch centerline: "..o.Name)
        end
    end
end
assert(posts==8 and shelves==6,"Both outbound frames require real supports")
print("Depot: 31 sources, two dispatch frames and open centerline passed")
