-- Visual shells only. Server parts still own every prompt, raycast and collision.
local AssetService = game:GetService("AssetService")
local Encoding = game:GetService("EncodingService")
local RunService = game:GetService("RunService")
local Tags = game:GetService("CollectionService")
local started = os.clock()
local MapConfigs = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("MapConfigs"))
local geometry = require(script.Parent.SliceGeometry)
local V = Vector3.new
local CF = CFrame.new
local rgb = Color3.fromRGB
local library = {}
local function dim(color,factor)
    return Color3.new():Lerp(color,factor)
end

local function decorative(p)
    p.Anchored = true
    p.CanCollide = false
    p.CanTouch = false
    p.CanQuery = false
    p.CastShadow = false
    return p
end

-- Palette, signed positions in 1/256 stud units and indexed, flat-shaded triangles.
local truckKey = "Warehouse_Truck_A"
local depot=table.clone(require(script.Parent.Env95))
local shift=require(script.Parent.Shift96)
for name,entry in shift do
    depot[name]=entry
end
local sharedAtlas
local function makeAtlas(isDepot)
    local size = if isDepot then Vector2.new(512,512) else Vector2.new(1024,1024)
    local compressed = Encoding:Base64Decode(buffer.fromstring(require(if isDepot then script.Parent.EnvAtlas95 else script.Parent.TruckAtlas)))
    local pixels = Encoding:DecompressBuffer(compressed,Enum.CompressionAlgorithm.Zstd)
    assert(buffer.len(pixels)==size.X*size.Y*4,"Invalid truck atlas size")
    local img = assert(AssetService:CreateEditableImage({Size=size}),"image budget exhausted")
    img:WritePixelsBuffer(Vector2.zero,size,pixels)
    return img
end

local function decode(name, entry, mesh)
    local data = Encoding:Base64Decode(buffer.fromstring(entry[2]))
    if depot[name] then
        data=Encoding:DecompressBuffer(data,Enum.CompressionAlgorithm.Zstd)
    end
    local vertices, faces, palette = buffer.readu16(data,0), buffer.readu16(data,2), buffer.readu8(data,4)
    local colors, points, normals = {}, {}, {}
    local cursor = 5
    for i = 0, palette-1 do
        local base = rgb(buffer.readu8(data,cursor), buffer.readu8(data,cursor+1), buffer.readu8(data,cursor+2))
        colors[i] = {}
        for shade=1,15 do
            colors[i][shade] = mesh:AddColor(dim(base,shade/15),1)
        end
        cursor += 3
    end
    local low, high = V(200,200,200), V(-200,-200,-200)
    for i = 0, vertices-1 do
        local pos = V(buffer.readi16(data,cursor),buffer.readi16(data,cursor+2),buffer.readi16(data,cursor+4))/256
        points[i] = mesh:AddVertex(pos)
        low, high = low:Min(pos), high:Max(pos)
        cursor += 6
    end
    local uvCursor = cursor + faces*10
    local atlas=if depot[name] then sharedAtlas else nil
    if name==truckKey then
        local ok,result = pcall(makeAtlas)
        if ok then
            atlas=result
        else
            warn("NightRaid: using truck vertex colors",result)
        end
    end
    local uvIds = {}
    local function readUV()
        local key = buffer.readu32(data,uvCursor)
        uvCursor += 4
        if not uvIds[key] then
            uvIds[key] = mesh:AddUV(Vector2.new(key%65536,math.floor(key/65536))/65535)
        end
        return uvIds[key]
    end
    for i = 1, faces do
        local a = points[buffer.readu16(data,cursor)]
        local b = points[buffer.readu16(data,cursor+2)]
        local c = points[buffer.readu16(data,cursor+4)]
        local tint = colors[buffer.readu8(data,cursor+6)]
        local shades = {tint[buffer.readu8(data,cursor+7)],tint[buffer.readu8(data,cursor+8)],tint[buffer.readu8(data,cursor+9)]}
        cursor += 10
        local ab = mesh:GetPosition(b) - mesh:GetPosition(a)
        local ac = mesh:GetPosition(c) - mesh:GetPosition(a)
        local normal = ab:Cross(ac)
        if normal.Magnitude > 0 then
            local face = mesh:AddTriangle(a,b,c)
            local axis = normal.Unit
            local id = normals[axis] or mesh:AddNormal(axis)
            normals[axis] = id
            mesh:SetFaceNormals(face,{id,id,id})
            if atlas then
                mesh:SetFaceUVs(face,{readUV(),readUV(),readUV()})
            else
                mesh:SetFaceColors(face,shades)
            end
        end
        if i%1500 == 0 then
            RunService.Heartbeat:Wait()
        end
    end
    local center = (low+high)/2
    for _,id in points do
        mesh:SetPosition(id,mesh:GetPosition(id)-center)
    end
    local status,content = AssetService:CreateDataModelContentAsync(Content.fromObject(mesh))
    assert(status==Enum.CreateContentResult.Success, name.." "..tostring(status))
    local template = decorative(AssetService:CreateMeshPartAsync(content,{
        CollisionFidelity = Enum.CollisionFidelity.Box,
    }))
    template.CastShadow = not shift[name] and name ~= "Warehouse_Treads_A" and name ~= "Workshop_Conduit_A"
    template.Name = name
    template.Color = rgb(171,174,183)
    if depot[name] then
        template.Color=rgb(202,207,218)
        if atlas then
            template.TextureContent=Content.fromObject(atlas)
        end
    elseif name==truckKey then
        template.Color=Color3.new(1,1,1)
        if atlas then
            template.TextureContent=Content.fromObject(atlas)
        end
        script:SetAttribute("TruckMode",if atlas then "EditableImage" else "VertexColor")
    end
    if name=="Taser96" or name=="Launcher96" then
        template.Color=rgb(158,164,177)
    end
    template.Material = Enum.Material[entry[1]]
    library[name] = {template,CF(center),content,atlas}
end

local function place(parent,name,origin)
    local resource = library[name]
    if not resource then return nil end
    local o = resource[1]:Clone()
    o.CFrame = origin * resource[2]
    o.Parent = parent
    return o
end

local function panel(parent, name, size, cf, color, material)
    local o = decorative(Instance.new("Part"))
    o.Name, o.Size, o.CFrame = name, size, cf
    o.Color = color
    o.Material = material or Enum.Material.Metal
    o.Parent = parent
    return o
end

local function sign(parent, cf, w, h, word, tint)
    local plate = panel(parent,"Stencil",V(w,h,.02),cf,tint)
    plate.Transparency = 1
    local gui = Instance.new("SurfaceGui")
    gui.Face = Enum.NormalId.Back
    gui.CanvasSize = Vector2.new(120*w,120*h)
    gui.LightInfluence = .36
    gui.Parent = plate
    local label = Instance.new("TextLabel")
    label.Size = UDim2.fromScale(1,1)
    label.BackgroundTransparency = 1
    label.TextColor3 = tint
    label.TextScaled = true
    label.Font = Enum.Font.GothamBlack
    label.Text = word
    label.Parent = gui
end

local function illuminate(parent, position, color, strength, range)
    local light = Instance.new("PointLight")
    light.Color = color
    light.Brightness = strength
    light.Range = range
    light.Shadows = false
    light.Parent = parent
    parent.Position = position
    return light
end
local amber = rgb(255,176,90)
local cyan = rgb(40,215,192)
local ice = rgb(166,198,255)
local neon = Enum.Material.Neon

local function workshop(bench)
    local zone = bench.Parent
    local origin = bench.CFrame * CF(0,.5,0)
    for _,suffix in {"Bench","Tools","Grapple","Lamp"} do
        place(bench,"Workshop_"..suffix.."_A",origin)
    end
    if library.Workshop_Bench_A then
        bench.LocalTransparencyModifier = 1
        panel(bench,"OakEdge",V(11.9,.215,.03),origin*CF(0,-.18,1.555),rgb(81,43,24),Enum.Material.Wood)
    end
    place(bench,"Workshop_Conduit_A",origin*CF(0,-1.95,-18.68))
    local cabinet = zone:FindFirstChild("StorageCabinet")
    if cabinet and library.Workshop_Locker_A then
        place(cabinet,"Workshop_Locker_A",cabinet.CFrame)
        cabinet.LocalTransparencyModifier = 1
    end
    for _,o in zone:GetChildren() do
        if (o.Name=="Tool" and library.Workshop_Tools_A) or (o.Name=="AccentStrip" and library.Workshop_Bench_A) then
            o.LocalTransparencyModifier = 1
        elseif o.Name=="StationLight" then
            o.LocalTransparencyModifier = 1
            local light = o:FindFirstChildOfClass("PointLight")
            if light then
                light.Color = rgb(255,203,153)
                light.Brightness = .7
            end
        end
    end
    sign(bench,origin*CF(2.84,4.48,-1.32),3.49,.74,"WORKSHOP",rgb(154,141,127))
    sign(bench,origin*CF(-3.61,4.48,-1.32),1.75,.69,"B-04",rgb(166,112,59))
    local shade = panel(bench,"TaskLight",V(.08,1.66,1.66),origin*CF(0,4.91,.18)*CFrame.Angles(0,0,math.pi/2),rgb(167,98,35),neon)
    shade.Shape = Enum.PartType.Cylinder
    local taskLight=illuminate(shade,shade.Position,rgb(255,183,107),1.25,10)
    taskLight.Shadows=true
    local rim=Instance.new("Attachment")
    rim.Position=V(-4,3.8,3.5)
    rim.Parent=bench
    local fill=Instance.new("PointLight")
    fill.Color=rgb(153,196,255)
    fill.Range=9
    fill.Brightness=.56
    fill.Parent=rim
    -- Concealed amber lamp under the drawers and a painted service wall.
    local rail=panel(bench,"ToeLight",V(8,.06,.12),origin*CF(0,-2.36,1.26),rgb(148,85,33),neon)
    local wash=Instance.new("SurfaceLight")
    wash.Face=Enum.NormalId.Bottom
    wash.Color=rgb(255,168,74)
    wash.Range=6
    wash.Angle=135
    wash.Brightness=1.6
    wash.Parent=rail
    for _,x in {-6.55,6.55} do
        panel(bench,"Upright",V(.19,8,.35),origin*CF(x,1.45,-1.92),rgb(48,58,66))
        panel(bench,"Trim",V(.21,.65,.38),origin*CF(x,3,-1.92),rgb(196,133,44))
    end
    panel(bench,"Lintel",V(13.3,.28,.46),origin*CF(0,5.55,-1.94),rgb(42,52,68))
    for _,x in {-6.14,6.14} do
        local marker=panel(bench,"ServiceLight",V(.11,1.28,.14),origin*CF(x,3.54,-1.56),rgb(197,124,56),neon)
        illuminate(marker,marker.Position,rgb(255,166,81),.55,6)
    end
    panel(bench,"Terminal",V(1.28,.866,.02),origin*CF(-5.11,.86,.237),rgb(13,86,99),neon)
    sign(bench,origin*CF(-5.11,.86,.255),1.14,.72,"🔧",cyan)
    panel(bench,"Key",V(.21,.045,.21),origin*CF(-4.54,.36,.52),cyan,neon)
end

local function warehouse(folder)
    local lights = {}
    local grade=Instance.new("ColorCorrectionEffect")
    grade.Name="WarehouseGrade"
    grade.TintColor=rgb(249,250,255)
    grade.Contrast=-.025
    grade.Saturation=-.08
    local lighting=game:GetService("Lighting")
    grade.Parent=lighting
    local defaultExposure=lighting.ExposureCompensation
    local exposure=RunService.Heartbeat:Connect(function(dt)
        local camera=workspace.CurrentCamera
        if not camera then return end
        local p=camera.CFrame.Position
        local receiving=math.clamp((-p.Z-72)/23,0,1)*math.clamp((54-math.abs(p.X))/18,0,1)
        local shelves=math.clamp((63-math.abs(p.Z))/16,0,1)*math.clamp((45-math.abs(p.X+10))/16,0,1)
        local target=defaultExposure-.83*math.max(receiving,shelves)
        if lighting.FogEnd<=110 then
            target=defaultExposure
        end
        lighting.ExposureCompensation+=(target-lighting.ExposureCompensation)*(1-math.exp(-dt*3))
    end)
    local function strip(pos,size,col,power,range)
        local fixture = panel(folder,"BayLight",size,CF(pos),dim(col,.58),neon)
        local light=illuminate(fixture,pos,col,power,range)
        light.Shadows=pos.Y==21.5 and pos.Z==-12
        table.insert(lights,{light,col})
    end
    place(folder,"Warehouse_Bay_A",CF(-16,0,-77.91))
    sign(folder,CF(-.65,7.85,-77.42),11.8,5.75,"B-04",rgb(213,215,207))
    panel(folder,"BayNumber",V(4.09,4,.09),CF(0,8,-37.924),rgb(27,39,55))
    sign(folder,CF(0,8.48,-37.84),3.94,1.85,"B-04",rgb(232,218,191))
    for j=-2,2 do
        panel(folder,"BayStripe",V(.34,.81,.065),CF(j*.63,6.83,-37.84)*CFrame.Angles(0,0,-.55),rgb(252,176,50))
    end
    strip(V(-10,13,-65),V(3,.19,.4),amber,1.6,28)
    strip(V(-16,12.4,-76),V(5,.28,.44),amber,3,23)
    strip(V(0,11,-75),V(2,.24,.4),amber,1.2,17)
    for _,z in {-54,-32,-12,3} do
        place(folder,"Warehouse_Truss_A",CF(-10,22,z))
        for _,x in {-16,-4} do
            strip(V(x,21.5,z),V(6.6,.18,1.57),ice,.38,34)
        end
    end
    place(folder,"Warehouse_Treads_A",CF(-10,0,0))
    -- Each rack mesh is one 12-stud bay with three decks in an 18-stud frame.
    for _,shelf in MapConfigs.Get("Warehouse").Shelves do
        local x = shelf.Pos.X
        local floor = shelf.Pos.Y - shelf.Size.Y/2
        local scale = V(shelf.Size.X/8, shelf.Size.Y/18, shelf.Size.Z/36)
        for bay=-1,1 do
            local origin = CF(x,floor,shelf.Pos.Z + bay*shelf.Size.Z/3)
            local variant=if shelf.Size.Y==18 then "RackTall" elseif shelf.Size.Y==15 then "RackMedium" elseif bay==1 then "RackWorn" else "RackLow"
            local rack = place(folder,variant,origin)
            if not rack then
                rack=place(folder,if x<0 then "Warehouse_Rack_Orange" else "Warehouse_Rack_Blue",origin)
            end
            if rack then
                local center = origin:PointToObjectSpace(rack.Position)
                local fit=if rack.Name==variant then V(1,1,1) else scale
                rack.Size *= fit
                rack.CFrame = origin * CF(center * fit)
            end
        end
        local side = x + (if x<0 then 1 else -1)*(shelf.Size.X/2+.3)
        for _,z in {shelf.Pos.Z+shelf.Size.Z/2-.8,shelf.Pos.Z-shelf.Size.Z/2+3} do
            local pos=V(side,shelf.Pos.Y,z)
            strip(pos,V(.51,1.03,.58),amber,.84,16)
            place(folder,"Shared_Cage_A",CF(pos))
        end
    end
    -- Light the landings from the side so the deck cannot shadow the entire flight.
    for _,x in {-88,58} do
        strip(V(x,14,-61.6),V(3,.16,.4),amber,.84,20)
    end
    strip(V(-86,8,105),V(3,.18,1),rgb(188,220,179),1.2,24)
    strip(V(34,9,119),V(4,.18,1),ice,1.3,30)
    strip(V(-34,9,119),V(4,.18,1),ice,1.3,30)
    for _,side in {-1,1} do
        local rack=place(folder,if side==1 then "RackEmpty" else "RackPartial",CF(39*side,0,113))
        if rack then
            local factor=15/(if side==1 then 15 else 18)
            rack.Size*=V(1,factor,1)
            rack.CFrame=CF(39*side,rack.Position.Y*factor,113)
        end
    end
    for _,x in {-40,-30,-20,-10,0,10,20,30,40} do
        place(folder,"Rail",CF(x,12.5,-69))
    end
    for _,ends in {{V(-100,0,-65),V(-76,0,-65)},{V(70,0,-65),V(46,0,-65)}} do
        place(folder,"Stairs",CFrame.lookAt(ends[1],ends[2])*CF(0,-.55,-.84))
    end
    -- Battery-backed fixtures stay local to wayfinding and work surfaces.
    for _,pos in {V(-34,8,-111),V(20,9,-29),V(-103,9,-9),V(98,9,54),
        V(-60,21,-70),V(87,10,-92),V(60,9,-18),V(-81,10,106),V(-68,8,105),V(-59,16,-59),V(30,9,130),V(-30,9,130),V(0,9,82),
        V(-88,10,-64),V(58,10,-64),V(-10,9,-38),V(-10,9,15),V(0,10,-121)} do
        local color=if pos.Z==82 then cyan elseif pos.Z==-64 then amber else ice
        local ceiling=if pos.X==-103 then 18 elseif pos.X==98 then 16 elseif pos.X==-60 or pos.X==-59 then 25
            elseif pos.X==87 then 15 elseif pos.Z==105 or pos.Z==106 then 18 elseif pos.Z==-18 then 34
            elseif pos.Z==-38 then 22 elseif pos.Z==82 then 18 else 60
        local drop=ceiling-pos.Y
        panel(folder,"ReserveDrop",V(.08,drop,.08),CF(pos+V(0,drop/2,0)),rgb(57,66,79))
        local marker=panel(folder,"Reserve",V(3,.13,.35),CF(pos),dim(color,.64),neon)
        illuminate(marker,pos,color,if pos.X==-81 then 1.65 elseif pos.X==-59 then .32 else .68,24)
    end
    local function detail(name,x,y,z,yaw)
        place(folder,name,CF(x,y,z)*CFrame.Angles(0,math.rad(yaw or 0),0))
    end
    detail("Cold96",-103,1,-16)
    detail("Plan96",-60,21,-75.75)
    detail("Clock96",-65.7,21,-75.75)
    detail("Blinds96",-61,19.3,-54)
    detail("Plan96",105.9,7,-90,-90)
    detail("Drain96",-103,.043,0)
    detail("Drain96",98,.043,51)
    for _,x in {-25,5} do
        sign(folder,CF(x,9.4,-33.35)*CFrame.Angles(0,math.pi,0),5,1.35,if x<0 then "B / 01" else "B / 02",amber)
    end
    sign(folder,CF(-103,9.7,-15.31),8,1.6,"−18 °C   /   C-02",ice)
    sign(folder,CF(20,5.97,-37.4),5,1,"CHARGE  04",amber)
    for _,side in {-1,1} do
        detail("Bump96",18*side,0,-148.3)
        detail("Bump96",30*side,0,148.3,180)
        detail("BayMark96",18*side,.08,-133)
        detail("BayMark96",30*side,.08,135,180)
        detail("Mirror96",-10+side*12,8,-33.6,180)
        panel(folder,"Bracket",V(.15,.16,.9),CF(-10+side*12,8,-33.1),rgb(61,74,85))
        detail("Skirt96",60,if side==1 then 2.2 else 6.3,-38.72)
        for z=-130,130,20 do
            detail("Skirt96",side*148.96,2.1,z,-90*side)
        end
        for z=-100,100,50 do
            detail("Warehouse_Truss_A",side*68,54,z)
        end
        local edge=panel(folder,"DoorEdge",V(.14,9,.14),CF(60+side*9,5,-19.2),amber,neon)
        edge.Transparency=.23
    end
    local function dress(o)
        if not o:IsA("BasePart") then return end
        local v = o.Position
        if o.Parent and o.Parent.Name=="Sectors" then
            if (o.Name=="ForkFrame" and library.Fork96) or (o.Name=="Console" and library.CCTV96) then
                o.LocalTransparencyModifier=1
            elseif shift[o.Name] then
                local base=o.CFrame*CF(0,-o.Size.Y/2,0)
                if place(o,o.Name,base) then
                    o.LocalTransparencyModifier=1
                    if o.Name=="Bundle96" and v.X>0 then
                        local film=place(o,"Wrap96",base)
                        if film then
                            film.Transparency=.72
                        end
                    end
                end
            end
        end
        if (o.Name=="DispatchPost" or o.Name=="DispatchShelf") and library.RackEmpty and library.RackPartial then
            o.LocalTransparencyModifier=1
        elseif o.Name=="CardboardBox" then
            local alt=(math.floor(v.Z/12)+math.floor(v.Y/6)+math.sign(v.X+1))%3==0
            local variants={"BoxSmall","BoxMedium","BoxLarge","Wrapped","Case","Crate","Reinforced"}
            local kind=variants[1+math.floor(v.Z+v.Y*2+v.X)%#variants]
            local freight=place(o,kind,o.CFrame)
            if freight then
                freight.Size=o.Size*V(.98,.99,.97)
                freight.CFrame=o.CFrame
            else
                freight=place(o,if alt then "Warehouse_Freight_B" else "Warehouse_Freight_A",o.CFrame*CF(0,-1,0))
            end
            if freight then
                o.LocalTransparencyModifier = 1
            end
        elseif o.Name=="ShelfPlank" or o.Name=="ShelfPost" then
            if library.RackTall and library.RackMedium and library.RackLow and library.RackWorn then
                o.LocalTransparencyModifier=1
            end
            o.Material=Enum.Material.Metal
            o.Color=if v.X<0 then rgb(113,64,43) else rgb(44,68,93)
        elseif o.Name=="LampPart" and v.X==0 and v.Z==0 then
            local source = o:FindFirstChildOfClass("PointLight") or o:WaitForChild("PointLight",2)
            if source then
                local function update()
                    local emergency=source.Color==rgb(255,30,30)
                    grade.Brightness=if source.Enabled then .018 else 0
                    for _,entry in lights do
                        local light=entry[1]
                        light.Color=if emergency then source.Color else entry[2]
                        light.Enabled=source.Enabled
                        light.Parent.Material=if source.Enabled then neon else Enum.Material.Metal
                        light.Parent.Color=if source.Enabled then dim(light.Color,.58) else rgb(40,47,58)
                    end
                end
                source:GetPropertyChangedSignal("Color"):Connect(update)
                source:GetPropertyChangedSignal("Enabled"):Connect(update)
                update()
            end
        end
    end
    local hazardLink
    local hazards=workspace:FindFirstChild("Hazards")
    if hazards then
        local function tintLaser(o)
            if o.Name=="AlarmLaser" and o:IsA("BasePart") and not o:FindFirstChild("LaserPost") then
                o.Color=rgb(143,13,28)
                o.LocalTransparencyModifier=.24
                -- Emitters follow the real hazard and disappear with it.
                for _,signX in {-1,1} do
                    local tip=o.CFrame*CF(signX*o.Size.X/2,0,0)
                    local height=o.Position.Y+.3
                    panel(o,"LaserPost",V(.38,height,.48),tip*CF(0,.3-height/2,0),rgb(36,43,58))
                    panel(o,"Optic",V(.49,.22,.24),tip,rgb(159,27,24),neon)
                end
            end
        end
        hazardLink=hazards.ChildAdded:Connect(tintLaser)
        for _,laser in hazards:GetChildren() do
            tintLaser(laser)
        end
    end
    local dressedGuards = {}
    local function patrol(guard)
        if not (library.Warehouse_Patrol_A and library.Warehouse_Boot_A) then return end
        if guard.Name~="GuardNPC" or dressedGuards[guard] then return end
        dressedGuards[guard] = true
        local root=guard:WaitForChild("HumanoidRootPart",5)
        local head=guard:WaitForChild("Head",5)
        if not (root and head and guard.Parent and folder.Parent) then return end
        local shell=place(folder,"Warehouse_Patrol_A",root.CFrame)
        local legs={place(folder,"Warehouse_Boot_A",root.CFrame),place(folder,"Warehouse_Boot_A",root.CFrame)}
        local previous=root.Position
        local phase=0
        local swing=0
        local torch=panel(folder,"Torch",V(.31,.31,.06),root.CFrame,amber,neon)
        local beam=Instance.new("SpotLight")
        beam.Range=13
        beam.Brightness=1.5
        beam.Angle=42
        beam.Color=rgb(255,226,171)
        beam.Parent=torch
        local stateLamp=head:FindFirstChildOfClass("SpotLight")
        local track
        track=RunService.RenderStepped:Connect(function(dt)
            if not guard.Parent or not folder.Parent or not root.Parent or not head.Parent then
                track:Disconnect()
                root.LocalTransparencyModifier=0
                head.LocalTransparencyModifier=0
                for _,leg in legs do
                    leg:Destroy()
                end
                torch:Destroy()
                shell:Destroy()
                return
            end
            local pos=root.Position
            root.LocalTransparencyModifier=1
            head.LocalTransparencyModifier=1
            local travel=((pos-previous)*V(1,0,1)).Magnitude
            previous=pos
            phase+=math.min(travel,1)*1.6
            swing+=(math.min(travel/math.max(dt,1/240)/7,1)-swing)*math.min(dt*12,1)
            local stunned=stateLamp and stateLamp.Color==rgb(0,180,255)
            local stride=if stunned then 0 else math.sin(phase)*swing
            beam.Enabled=not stunned
            torch.Color=if stateLamp then stateLamp.Color else amber
            beam.Color=torch.Color
            local frame=root.CFrame*CFrame.Angles(0,math.pi,0)
            shell.CFrame=frame*CF(0,.085*stride^2,0)*CFrame.Angles(if stunned then -.22 else 0,stride*.065,0)*library.Warehouse_Patrol_A[2]
            for i,leg in legs do
                local side=i*2-3
                leg.Transparency=shell.Transparency
                leg.CFrame=frame*CF(side*.48,-.4,0)*CFrame.Angles(side*stride*.54,0,0)*library.Warehouse_Boot_A[2]
            end
            local pose=shell.CFrame*library.Warehouse_Patrol_A[2]:Inverse()
            torch.CFrame=CF(pose:PointToWorldSpace(V(1.26,.43,2.2)))*root.CFrame.Rotation
        end)
    end
    local watch=workspace.ChildAdded:Connect(patrol)
    local removed
    removed=Tags:GetInstanceRemovedSignal("WarehouseSlice"):Connect(function(old)
        if old~=folder then return end
        removed:Disconnect()
        watch:Disconnect()
        if hazardLink then
            hazardLink:Disconnect()
        end
        exposure:Disconnect()
        lighting.ExposureCompensation=defaultExposure
        grade:Destroy()
    end)
    for _, current in workspace:GetChildren() do
        if current.Name == "GuardNPC" then task.spawn(patrol,current) end
    end
    -- The tag may replicate before Sectors or before its children on later raids.
    local function onChild(o)
        if o.Name=="Sectors" and o:IsA("Folder") then
            o.ChildAdded:Connect(dress)
            for _,part in o:GetChildren() do
                dress(part)
            end
        else
            dress(o)
        end
    end
    folder.ChildAdded:Connect(onChild)
    for _,o in folder:GetChildren() do
        onChild(o)
    end
end

-- One tracker per raid. Collectible identity is supplied by the existing prompt.
local function watchLoot(folder)
    local items=workspace:WaitForChild("LootItems")
    local active={}
    local player=game:GetService("Players").LocalPlayer
    local selected
    local function focus()
        local camera=workspace.CurrentCamera
        local char=player.Character
        local root=char and char:FindFirstChild("HumanoidRootPart")
        local best,score=nil,math.huge
        if camera and root and player:GetAttribute("RaidParticipant") and not player:GetAttribute("Eliminated")
            and not player:GetAttribute("IsDowned") then
            local params=RaycastParams.new()
            params.FilterDescendantsInstances={char}
            local eye=camera.CFrame.Position
            for item,row in active do
                local distance=(item.Position-root.Position).Magnitude
                if distance>row.range or item.Parent~=items or not row.prompt.Enabled then continue end
                local _,visible=camera:WorldToViewportPoint(item.Position)
                if not visible then continue end
                local ray=item.Position-eye
                local cost=(1-camera.CFrame.LookVector:Dot(ray.Unit))*32+distance*.09
                if selected==item then
                    cost-=.08
                end
                if cost>=score then continue end
                local hit=workspace:Raycast(eye,ray,params)
                if hit and hit.Instance~=item then continue end
                local near=workspace:Raycast(root.Position,item.Position-root.Position,params)
                if near and near.Instance~=item then continue end
                best,score=item,cost
            end
        end
        if best~=selected then
            if selected and active[selected] then
                active[selected].prompt.MaxActivationDistance=0
            end
            if best then
                active[best].prompt.MaxActivationDistance=active[best].range
            end
            selected=best
        end
    end
    local function add(o)
        if not o:IsA("BasePart") or active[o] then return end
        local prompt=o:FindFirstChildOfClass("ProximityPrompt") or o:WaitForChild("ProximityPrompt",3)
        if not prompt or o.Parent~=items or not folder.Parent or active[o] then return end
        local range=math.min(prompt.MaxActivationDistance,10)
        prompt.MaxActivationDistance=0
        prompt.RequiresLineOfSight=true
        local id=string.match(prompt:GetAttribute("ObjectKey") or "","^Loot_(%w+)$")
        local key="Shared_"..(id or "LootCase").."_A"
        local mesh=place(o,if library[key] then key else "Shared_LootCase_A",o.CFrame)
        local details={}
        if not mesh then
            mesh=panel(o,"FallbackCase",V(1.48,.9,1.22),o.CFrame,rgb(51,62,81))
        end
        mesh.Color=if mesh:IsA("MeshPart") then rgb(218,220,224) else mesh.Color
        local scale=math.min(1,1.92/math.max(mesh.Size.X,mesh.Size.Z))
        mesh.Size*=scale
        local beacon=panel(o,"LootSignal",V(.25,.07,.07),o.CFrame,dim(o.Color,.72),neon)
        o.LocalTransparencyModifier=1
        if not mesh:IsA("MeshPart") then
            for _,x in {-.47,.47} do
                table.insert(details,{panel(o,"CaseBand",V(.115,.94,1.26),o.CFrame,rgb(141,157,167)),CF(x,0,0)})
            end
            table.insert(details,{panel(o,"Latch",V(.38,.22,.07),o.CFrame,rgb(238,162,70)),CF(0,.1,-.63)})
        end
        active[o]={shell=mesh,signal=beacon,prompt=prompt,range=range,details=details,key=key}
    end
    local link=items.ChildAdded:Connect(add)
    for _,o in items:GetChildren() do
        task.spawn(add,o)
    end
    local track
    local elapsed=.1
    track=RunService.RenderStepped:Connect(function(dt)
        elapsed+=dt
        if elapsed>=.075 then
            elapsed=0
            focus()
        end
        for o,pair in active do
            local shell,signal=pair.shell,pair.signal
            if o.Parent~=items or not folder.Parent then
                for _,d in pair.details do
                    d[1]:Destroy()
                end
                o.LocalTransparencyModifier=0
                shell:Destroy()
                signal:Destroy()
                active[o]=nil
            else
                if not shell:IsA("MeshPart") and (library[pair.key] or library.Shared_LootCase_A) then
                    shell:Destroy()
                    for _,d in pair.details do
                        d[1]:Destroy()
                    end
                    table.clear(pair.details)
                    shell=place(o,if library[pair.key] then pair.key else "Shared_LootCase_A",o.CFrame)
                    shell.Color=rgb(218,220,224)
                    shell.Size*=math.min(1,1.92/math.max(shell.Size.X,shell.Size.Z))
                    pair.shell,pair.last=shell,nil
                end
                if pair.last==o.CFrame then continue end
                -- Keep the silhouette upright on a tumbling 1.4-stud physics carrier.
                local p=o.CFrame
                local bottom=(math.abs(p.RightVector.Y)+math.abs(p.UpVector.Y)+math.abs(p.LookVector.Y))*.7
                local base=CF(p.Position-V(0,bottom,0))
                shell.CFrame=base*CF(0,shell.Size.Y/2,0)
                for _,d in pair.details do
                    d[1].CFrame=shell.CFrame*d[2]
                end
                signal.CFrame=base*CF(0,shell.Size.Y+.06,0)
                pair.last=p
            end
        end
        if not folder.Parent then
            link:Disconnect()
            track:Disconnect()
        end
    end)
end

local function prop(proxy)
    local key=proxy:GetAttribute("Mesh")
    if not key or not proxy:IsA("BasePart") or not proxy:IsDescendantOf(workspace) then return end
    local upgrade=key:match("^Warehouse_(%w+)_A$")
    if upgrade=="Desk" or upgrade=="Security" then
        local name=if upgrade=="Desk" then "Office96" else "CCTV96"
        if place(proxy,name,proxy.CFrame*CF(0,-proxy.Size.Y/2,0)) then
            proxy.LocalTransparencyModifier=1
            return
        end
    end
    if upgrade=="Storage" then
        upgrade=if proxy.Position.X < -80 then "Wrapped" elseif proxy.Position.Z>90 then "Reinforced" else "Crate"
    end
    local shell=place(proxy,if library[upgrade] then upgrade else key,proxy.CFrame)
    if not shell then
        if proxy.Transparency==1 and proxy.CanCollide then
            proxy.Transparency=.15
        end
        return
    end
    shell.Size=proxy.Size
    shell.CFrame=proxy.CFrame
    if proxy.Name=="VaultDoor" then
        local function update()
            shell.Transparency=if proxy.CanCollide then 0 else 1
            proxy.LocalTransparencyModifier=if proxy.CanCollide then 1 else 0
        end
        proxy:GetPropertyChangedSignal("CanCollide"):Connect(update)
        update()
    else
        proxy.LocalTransparencyModifier=1
    end
end

local function listen(tag, decorate)
    Tags:GetInstanceAddedSignal(tag):Connect(decorate)
    for _,o in Tags:GetTagged(tag) do
        decorate(o)
    end
end

listen("WarehouseSlice",watchLoot)
-- One editable mesh at a time. Prioritize the lobby, then warm the shared cache.
local count=0
local function loadTemplate(name,entry)
    local mesh
    local ok,failure=pcall(function()
        mesh=assert(AssetService:CreateEditableMesh(),"Mesh API unavailable or over budget")
        decode(name,entry,mesh)
    end)
    if mesh then
        mesh:Destroy()
    end
    if ok then
        count+=1
    else
        warn("NightRaid: skipped",name,failure)
    end
end
for name,entry in geometry do
    if name:match("^Workshop_") then
        loadTemplate(name,entry)
    end
end
if count>0 then
    listen("WorkshopSlice",workshop)
end
script:SetAttribute("WorkshopMs",math.round((os.clock()-started)*1000))
for name,entry in geometry do
    if not name:match("^Workshop_") then
        if name==truckKey then
            local source = game:GetService("ReplicatedStorage"):FindFirstChild(truckKey)
            if source and source:IsA("MeshPart") then
                library[name]={decorative(source:Clone()),CF()}
                script:SetAttribute("TruckMode","Static")
                count+=1
            else
                loadTemplate(name,require(script.Parent.Truck94))
            end
        else
            loadTemplate(name,entry)
        end
    end
end
local okAtlas,resultAtlas=pcall(makeAtlas,true)
if okAtlas then
    sharedAtlas=resultAtlas
else
    warn("NightRaid: depot vertex fallback",resultAtlas)
end
script:SetAttribute("DepotTextured",okAtlas)
for name,entry in depot do
    loadTemplate(name,entry)
end
require(script.Parent.GrappleView).setArt(place)
require(script.Parent.GadgetSkins)(place,library)
script:SetAttribute("Templates",count)
script:SetAttribute("DecodeMs",math.round((os.clock()-started)*1000))
-- Attach cosmetics to the individual streamed part, never to the shared lobby.
local function fixture(part)
    if not part:IsA("BasePart") or part:FindFirstChild("StationArt") then return end
    local art = Instance.new("Folder")
    art.Name = "StationArt"
    art.Parent = part
    local function fit(name, size, offset)
        local mesh = place(art,name,part.CFrame)
        if mesh then
            mesh.Size = size
            mesh.CFrame = part.CFrame * offset
        end
        return mesh
    end
    local steel = rgb(48,58,74)
    if part.Name == "LockerBank" then
        if fit("Workshop_Locker_A",part.Size,CF()) then
            part.LocalTransparencyModifier = 1
        else
            for _,x in {-1.16,1.16} do
                panel(art,"Door",V(2.2,5.7,.08),part.CFrame*CF(x,0,1.23),steel)
                panel(art,"Handle",V(.14,.72,.16),part.CFrame*CF(x+.74,0,1.34),rgb(191,152,229))
            end
        end
    elseif part.Name == "DisplayWeapon" then
        if fit("Launcher96",V(.75,.85,2.4),CF(.24,0,0)) then
            part.LocalTransparencyModifier = 1
        end
    elseif part.Name == "WeaponRack" then
        for _,z in {-3.35,3.35} do
            panel(art,"RackRail",V(.22,5,.22),part.CFrame*CF(.56,0,z),rgb(208,125,44))
        end
    elseif part.Name == "OperatorDesk" then
        for _,x in {-6,0,6} do
            panel(art,"Keyboard",V(2.6,.12,.84),part.CFrame*CF(x,.56,0),steel)
            for row = -1,1 do
                panel(art,"Keys",V(2.28,.04,.11),part.CFrame*CF(x,.64,row*.21),rgb(112,141,148))
            end
            panel(art,"Support",V(.4,1,2.7),part.CFrame*CF(x,-1,0),steel)
        end
    elseif part.Name == "DealerCounter" then
        fit("Case",V(2.6,1.1,1.5),CF(-2.2,2.05,0))
        fit("BoxSmall",V(1.45,1.25,1.45),CF(2.6,2.125,0))
        panel(art,"CounterTrim",V(8,.12,.1),part.CFrame*CF(0,1.3,1.04),rgb(218,152,68))
    end
end
listen("HideoutFixture",fixture)
listen("NRProp",prop)
if count==0 then return end

-- Scope the client lighting override to the two dressed areas.
local lighting=game:GetService("Lighting")
local initial=lighting.GlobalShadows
local elapsed=0
RunService.Heartbeat:Connect(function(dt)
    elapsed+=dt
    if elapsed<.2 or not workspace.CurrentCamera then return end
    elapsed=0
    local p=workspace.CurrentCamera.CFrame.Position
    local facility=workspace:FindFirstChild("HeistFacility")
    local active=facility and facility:HasTag("WarehouseSlice")
    if not active then
        for _,bench in Tags:GetTagged("WorkshopSlice") do
            if (bench.Position-p).Magnitude<28 then
                active=true
                break
            end
        end
    end
    if lighting.GlobalShadows~=(active or initial) then
        lighting.GlobalShadows=active or initial
    end
end)
listen("WarehouseSlice",warehouse)
script:SetAttribute("ReadyMs",math.round((os.clock()-started)*1000))
