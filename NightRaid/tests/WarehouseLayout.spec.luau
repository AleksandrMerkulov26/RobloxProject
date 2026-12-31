-- Build the real layout against Lune instances. No rendering, pathfinding or physics.
local rb = require("@lune/roblox")
local luau = require("@lune/luau")
local fs = require("@lune/fs")
local layout = luau.load(fs.readFile("src/server/WarehouseLayout.luau"), {
    environment = rb,
    injectGlobals = true,
})()
local geometry = require("../src/client/SliceGeometry")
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
        assert(geometry[key], tostring(key))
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
