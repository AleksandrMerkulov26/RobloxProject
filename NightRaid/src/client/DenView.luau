-- Dressing is local to the owner's plot. The server owns every collision,
-- prompt, unlock and purchased decoration, including the fallback geometry.
local CF=CFrame.new
local function yaw(angle)
    return CFrame.Angles(0,math.rad(angle),0)
end

local loungeTrim={
    Cushion=true,Backrest=true,Armrest=true,TableBand=true,
    TableTop=true,FieldRadio=true,Tuner=true,Antenna=true,
}
local stations={Armory="DenAmmo",Command="DenOps",Wardrobe="DenBench"}
local trophies={
    Crown="DenCrown",GoldBar="Shared_GoldBar_A",
    DiamondNecklace="Shared_DiamondNecklace_A",PrototypeLaser="Shared_PrototypeLaser_A",
}

return function(model,userId,place,library,sign)
    if model:GetAttribute("OwnerUserId")~=userId or model:FindFirstChild("DenArt") then return end
    local x,y,z=model:GetAttribute("OriginX"),model:GetAttribute("OriginY"),model:GetAttribute("OriginZ")
    if not x or not y or not z then return end
    local origin=CF(x,y,z)
    local art=Instance.new("Folder")
    art.Name="DenArt"
    art.Parent=model
    local function add(name,dx,dy,dz,rot)
        return place(art,name,origin*CF(dx,dy,dz)*yaw(rot or 0))
    end
    local lounge=add("DenLounge",22,0,18)
    add("DenEntry",0,2,25.9,180)
    for _,side in {-1,1} do
        add("DenWalk",0,2.045,side*9.65)
        for _,depth in {-12,12} do
            add("DenPipe",side*37.12,12,depth,-90*side)
            add("DenTray",side*8.6,18.42,depth)
        end
        -- Keep the side aisles clear between the service panels and stations.
        add(if side<0 then "RackWorn" else "RackLow",side*26,2,-30.5,90)
        add(if side<0 then "Case" else "Wrapped",side*16,2,-32)
        add("BoxMedium",side*16,5.04,-32,side*8)
        add("DenPanel",side*37.37,7.23,-4,-90*side)
        add("Server96",-17+side*7.7,2.75,7.9)
    end
    add("Plan96",-17,11.4,-34.68)
    add("Clock96",17,11.1,-34.63)
    if library.DenMarket then
        add("Smoke96",2.57,6.47,-23)
        add("Smoke96",1.82,6.47,-23)
    end
    if lounge then
        local light=Instance.new("PointLight")
        light.Range=10
        light.Brightness=.62
        light.Color=Color3.fromRGB(255,184,111)
        light.Parent=lounge
    end
    local function replace(o,key,base)
        if not key then return end
        local mesh=place(o,key,base)
        if mesh then
            o.LocalTransparencyModifier=1
            mesh.CastShadow=false
        end
        return mesh
    end
    local function dress(o)
        if not o:IsA("Part") or not o.Parent or o:IsDescendantOf(art) then return end
        local name,zone=o.Name,o.Parent.Name
        local foot=o.CFrame*CF(0,-o.Size.Y/2,0)
        if (name=="ConsoleScreen" and stations[zone] and library[stations[zone]])
            or (name=="RackShelf" and library.DenRack)
            or (name=="MonitorDisplay" and library.DenScreen)
            or lounge and ((zone=="Interior" and loungeTrim[name]) or (o.Parent==model
            and (name=="LivingSofa" or name=="LivingTable"))) then
            o.LocalTransparencyModifier=1
        elseif name=="MainStation" then
            replace(o,stations[zone],foot)
        elseif name=="AccentStrip" then
            o.Material=Enum.Material.Metal
        elseif name=="StationSign" and library.DenHeader then
            place(o,"DenHeader",o.CFrame*CF(0,0,-.28))

        elseif name=="LockerBank" then
            replace(o,"DenLockers",foot)
        elseif name=="WeaponRack" then
            replace(o,"DenRack",foot*yaw(90))
        elseif name=="DisplayWeapon" then
            local key=if math.abs(o.Position.Y-y-5.2)<.1 then "DenScout" else "DenCarbine"
            replace(o,key,o.CFrame*CF(.16,0,0)*yaw(90))
        elseif name=="OperatorDesk" then
            replace(o,"DenDesk",o.CFrame*CF(0,-1.45,0))
        elseif name=="Monitor" then
            replace(o,"DenScreen",foot)
        elseif name=="DealerCounter" then
            replace(o,"DenMarket",foot)
        elseif name:match("^Pedestal_") then
            replace(o,"DenDisplay",foot)
        elseif name:match("^TrophyItem_") then
            local key=trophies[name:match("^TrophyItem_(.+)$")]
            if not key then return end
            local mesh=replace(o,key,o.CFrame)
            if mesh then
                mesh.Size*=1.68/math.max(mesh.Size.X,mesh.Size.Y,mesh.Size.Z)
                mesh.CFrame=o.CFrame
                local function update()
                    local locked=o.Transparency>0
                    mesh.Transparency=if locked then .79 else 0
                    mesh.Color=if locked then Color3.fromRGB(70,80,89) else Color3.new(1,1,1)
                end
                o:GetPropertyChangedSignal("Transparency"):Connect(update)
                update()
            end
        end
    end
    model.DescendantAdded:Connect(dress)
    for _,o in model:GetDescendants() do
        dress(o)
    end
    if library.DenEntry then
        sign(art,origin*CF(0,17.9,25.1)*yaw(180),10,.69,"SYNDICATE   /   01",Color3.fromRGB(35,42,51))
    end
end
