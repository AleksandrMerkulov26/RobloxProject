-- Client lifecycle only. Both rigs are visible to the same simulated observer.
local roblox=require("@lune/roblox")
local fs=require("@lune/fs")
local loader=require("@lune/luau")
local CF=roblox.CFrame.new
local function child(class,name,parent)
    local obj=roblox.Instance.new(class)
    obj.Name=name
    obj.Parent=parent
    return obj
end
local world=child("Folder","Workspace",nil)
local roster={}
local onAdded,render
local services={
    Players={
        GetPlayerFromCharacter=function(_,char) return roster[char] end,
    },
    RunService={
        RenderStepped={Connect=function(_,fn) render=fn end},
    },
}
roblox.implementProperty("Folder","DescendantAdded",function()
    return {Connect=function(_,fn) onAdded=fn end}
end)
local source=fs.readFile("src/client/GadgetSkins.luau")
local init=loader.load(source,{
    environment={
        game={GetService=function(_,key) return services[key] end},
        workspace=world,Instance=roblox.Instance,Enum=roblox.Enum,
        CFrame=roblox.CFrame,Vector2=roblox.Vector2,UDim2=roblox.UDim2,
    },injectGlobals=true,
})()
local function place(parent,name,origin)
    local mesh=child("MeshPart",name,parent)
    mesh.CFrame=origin
    return mesh
end
local pickup=child("Part","TaserPickup",world)
pickup.CFrame=CF()
init(place,{Taser96={false,CF()}})
assert(pickup.LocalTransparencyModifier==1 and pickup:FindFirstChild("Taser96"))
for _,limb in {"Right Arm","RightHand"} do
    local char=child("Model","Avatar",world)
    local arm=child("Part",limb,char)
    arm.CFrame=CF(12,4,0)
    arm.Size=roblox.Vector3.new(1,2,1)
    local hum=child("Humanoid","Humanoid",char)
    hum.Health=100
    roster[char]={RaidParticipant=true,GetAttribute=function(self,k) return self[k] end}
    local tool=child("Tool","Taser",char)
    local handle=child("Part","Handle",tool)
    onAdded(handle)
    render()
    local mesh=assert(handle:FindFirstChild("Taser96"))
    assert(mesh.CFrame.Position.X>11 and handle.LocalTransparencyModifier==1)
    for _=1,10 do
        tool.Parent=nil
        tool.Parent=char
        onAdded(handle)
        render()
        assert(#handle:GetChildren()==1 and mesh.Parent==handle)
    end
    for _,state in {"IsDowned","Eliminated","RaidParticipant"} do
        roster[char][state]=state~="RaidParticipant"
        render()
        assert(#handle:GetChildren()==0)
        roster[char][state]=state=="RaidParticipant"
        render()
        assert(#handle:GetChildren()==1)
    end
    hum.Health=0
    render()
    assert(#handle:GetChildren()==0)
    hum.Health=100
    render()
    tool.Parent=nil
    render()
    assert(#handle:GetChildren()==0 and handle.LocalTransparencyModifier==0)
    tool.Parent=char
    onAdded(handle)
    render()
    tool:Destroy()
    render()
end
print("GadgetSkins: pickup and rapid switches on two mock rigs passed")
