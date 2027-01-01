-- Real hideout builds with in-memory instances. No network or persistent store.
local rb=require("@lune/roblox")
local lua=require("@lune/luau")
local fs=require("@lune/fs")
local serde=require("@lune/serde")
local world=rb.Instance.new("Folder")
local fake={WaitForChild=function(self) return self end}
local env=table.clone(rb)
env.workspace=world
env.game={GetService=function() return fake end}
env.require=function() return {Get=function(id) return id end} end
local function loadSource(file)
    return lua.load(fs.readFile("src/"..file..".luau"),{environment=env,injectGlobals=true})()
end
local builder=loadSource("server/HideoutBuilder")
local dress=loadSource("client/DenView")
local config=require("../src/shared/HideoutDecoConfig")
local kit=require("../src/client/DenGeometry")
local available=table.clone(kit)
for _,group in {require("../src/client/Env95"),require("../src/client/Shift96"),require("../src/client/SliceGeometry")} do
    for name,value in group do available[name]=value end
end
local refresh={}
rb.implementProperty("Model","DescendantAdded",function()
    return {Connect=function() end}
end)
rb.implementMethod("Part","GetPropertyChangedSignal",function(o,field)
    assert(field=="Transparency")
    return {Connect=function(_,fn) refresh[o.Name]=fn end}
end)
local function place(parent,name,cf)
    assert(available[name],name)
    local mesh=rb.Instance.new("MeshPart")
    mesh.Name=name
    mesh.Size=rb.Vector3.one
    mesh.CFrame=cf
    mesh.Parent=parent
    return mesh
end
local function none() return nil end
local players={}
local guard=assert(fs.readFile("src/server/init.server.luau"):match("local function canTriggerHideoutPrompt%(.-\nend"))
local allow=lua.load(guard.."\nreturn canTriggerHideoutPrompt",{
    environment={Players=players,PromptValidation=require("../src/shared/PromptValidation")},
})()
local function checkStations(model,spawn,dealer,stations)
    local count=0
    stations.Dealer=dealer
    for name,p in stations do
        assert(p:IsDescendantOf(model) and p.KeyboardKeyCode==rb.Enum.KeyCode.E)
        assert(p:GetAttribute("ObjectKey")=="Station"..name,name)
        local approach=p.Parent.Position+rb.Vector3.new(0,1,3)
        assert((approach-p.Parent.Position).Magnitude<=p.MaxActivationDistance)
        for _,o in model:GetDescendants() do
            if o:IsA("Part") and o.CanCollide then
                local d=approach-o.Position
                assert(math.abs(d.X)>o.Size.X/2+.8 or math.abs(d.Z)>o.Size.Z/2+.8
                    or math.abs(d.Y)>o.Size.Y/2+1.5,name.." blocked by "..o.Name)
            end
        end
        local avatar=rb.Instance.new("Model")
        local root=rb.Instance.new("Part")
        root.Name="HumanoidRootPart"
        root.Position=approach
        root.Parent=avatar
        local hum=rb.Instance.new("Humanoid")
        hum.Health=100
        hum.Parent=avatar
        local owner={Parent=players,Character=avatar}
        assert(allow(owner,owner,p))
        assert(not allow(owner,{Parent=players,Character=avatar},p))
        root.Position=approach+rb.Vector3.new(0,0,30)
        assert(not allow(owner,owner,p))
        avatar:Destroy()
        count+=1
    end
    assert(count==5 and spawn.Position.Z==20)
end
local ok,cash=config.CanPurchase(2500,{},"ArmoredDoor")
assert(ok and cash==0)
local saved=serde.decode("json",serde.encode("json",{Decos={ArmoredDoor=true},Trophies={GoldBar=true}}))
for _,n in {2,4} do
    local homes={}
    for i=1,n do
        local model,spawn,dealer,stations=builder.Build(100+i,i,if i==1 then saved else {})
        table.insert(homes,model)
        local floor=model.Foundation
        assert(floor.Size.X==80 and floor.Size.Z==64)
        assert(floor.Position.Z+floor.Size.Z/2==27 and floor.Position.Z-floor.Size.Z/2==-37)
        assert(model.BackWall.Position.Z==-36 and model.Roof.Position.Z==floor.Position.Z)
        assert(model.RightWall.Position.X-model.LeftWall.Position.X==78)
        assert(model:GetAttribute("OwnerUserId")==100+i)
        assert(model:GetAttribute("OriginX")==300+100*(i-1))
        assert((model.HideoutDecos:FindFirstChild("Deco_ArmoredDoorPillarL")~=nil)==(i==1))
        assert((model.TrophyItem_GoldBar.Transparency==0)==(i==1))
        checkStations(model,spawn,dealer,stations)
        dress(model,999,place,available,none)
        assert(not model:FindFirstChild("DenArt"))
        if i==1 then
            dress(model,101,place,available,none)
            local size=#model:GetDescendants()
            dress(model,101,place,available,none)
            assert(size==#model:GetDescendants())
            local amount=0
            for _,o in model:GetDescendants() do
                if o:IsA("MeshPart") then amount+=1 end
            end
            assert(amount>=40)
            print("Owner mesh placements",amount)
            builder.UpdateTrophy(101,"Crown")
            refresh.TrophyItem_Crown()
            assert(model.TrophyItem_Crown.DenCrown.Transparency==0)
        else
            model.LivingSofa.LocalTransparencyModifier=0
            dress(model,100+i,none,{},none)
            assert(not model:FindFirstChildWhichIsA("MeshPart",true))
            assert(model.TrophyItem_Crown.Transparency>0)
            assert(model.LivingSofa.LocalTransparencyModifier==0)
        end
    end
    for _,m in homes do m:Destroy() end
    print("Den",n,"isolated plots, five station approaches, fallback and trophy refresh passed")
end
