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
