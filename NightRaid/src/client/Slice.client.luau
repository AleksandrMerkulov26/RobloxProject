-- Visual shells only. Server parts still own every prompt, raycast and collision.
local AssetService = game:GetService("AssetService")
local Encoding = game:GetService("EncodingService")
local RunService = game:GetService("RunService")
local Tags = game:GetService("CollectionService")
local started = os.clock()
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
local function decode(name, entry, mesh)
    local data = Encoding:Base64Decode(buffer.fromstring(entry[2]))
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
            mesh:SetFaceColors(face,shades)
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
    template.CastShadow = name ~= "Warehouse_Treads_A" and name ~= "Workshop_Conduit_A"
    template.Name = name
    template.Color = rgb(171,174,183)
    template.Material = Enum.Material[entry[1]]
    library[name] = {template,CF(center),content}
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
    fill.Brightness=.72
    fill.Parent=rim
    panel(bench,"Terminal",V(1.28,.866,.02),origin*CF(-5.11,.86,.237),rgb(13,86,99),neon)
    sign(bench,origin*CF(-5.11,.86,.255),1.14,.72,"🔧",cyan)
    panel(bench,"Key",V(.21,.045,.21),origin*CF(-4.54,.36,.52),cyan,neon)
end

local function warehouse(folder)
    local lights = {}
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
    strip(V(-10,14,-49),V(3,.19,.4),amber,1.6,28)
    strip(V(-16,12.4,-76),V(5,.28,.44),amber,3,23)
    strip(V(0,11,-75),V(2,.24,.4),amber,1.2,17)
    for _,z in {-54,-32,-12,3} do
        place(folder,"Warehouse_Truss_A",CF(-10,22,z))
        for _,x in {-16,-4} do
            strip(V(x,21.5,z),V(6.6,.18,1.57),ice,1.08,36)
        end
    end
    place(folder,"Warehouse_Treads_A",CF(-10,0,0))
    for _,x in {-25,5} do
        for _,z in {-27,-15,-3} do
            place(folder,if x<0 then "Warehouse_Rack_Orange" else "Warehouse_Rack_Blue",CF(x,0,z))
        end
        local side = if x<0 then -20.7 else .7
        strip(V(side,9,2.2),V(.51,1.03,.58),amber,.84,16)
        strip(V(side,9,-30),V(.51,1.03,.58),amber,1.35,16)
        for _,z in {2.2,-30} do
            place(folder,"Shared_Cage_A",CF(side,9,z))
        end
        for _,dx in {-8,8} do
            local pos=V(x+dx,2.5,5)
            panel(folder,"LaserHead",V(.52,.92,.6),CF(pos),rgb(36,43,58))
            panel(folder,"Optic",V(.59,.25,.32),CF(pos),rgb(132,27,24),neon)
        end
    end
    local function dress(o)
        if not o:IsA("BasePart") then return end
        local v = o.Position
        if o.Name=="CardboardBox" and v.Z<3 and (v.X==-25 or v.X==5) then
            local alt=(math.floor(v.Z/12)+math.floor(v.Y/6)+math.sign(v.X+1))%3==0
            local freight=place(o,if alt then "Warehouse_Freight_B" else "Warehouse_Freight_A",o.CFrame*CF(0,-1,0))
            if freight then
                o.LocalTransparencyModifier = 1
            end
        elseif (o.Name=="ShelfPlank" or o.Name=="ShelfPost") and v.Z<4 and v.X>-31 then
            o.Material=Enum.Material.Metal
            o.Color=if v.X<0 then rgb(113,64,43) else rgb(44,68,93)
        elseif o.Name=="LampPart" and v.X==0 and v.Z==0 then
            local source = o:FindFirstChildOfClass("PointLight") or o:WaitForChild("PointLight",2)
            if source then
                local function update()
                    local emergency=source.Color==rgb(255,30,30)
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
    local hazards=workspace:FindFirstChild("Hazards")
    if hazards then
        local function tintLaser(o)
            if o.Name=="AlarmLaser" and o:IsA("BasePart") and o.Position.Z==5 then
                o.Color=rgb(143,13,28)
                o.LocalTransparencyModifier=.24
            end
        end
        local link=hazards.ChildAdded:Connect(tintLaser)
        folder.Destroying:Once(function()
            link:Disconnect()
        end)
        for _,laser in hazards:GetChildren() do
            tintLaser(laser)
        end
    end
    local function patrol(guard)
        if not (library.Warehouse_Patrol_A and library.Warehouse_Boot_A) then return end
        if guard.Name~="GuardNPC" then return end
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
        local track
        track=RunService.RenderStepped:Connect(function(dt)
            if not guard.Parent or not folder.Parent then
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
            local nearby=pos.X>-32 and pos.X<13 and pos.Z<12 and pos.Z>-55
            root.LocalTransparencyModifier=if nearby then 1 else 0
            head.LocalTransparencyModifier=root.LocalTransparencyModifier
            shell.Transparency=if nearby then 0 else 1
            torch.Transparency=shell.Transparency
            beam.Enabled=nearby
            local travel=((pos-previous)*V(1,0,1)).Magnitude
            previous=pos
            phase+=math.min(travel,1)*1.6
            swing+=(math.min(travel/math.max(dt,1/240)/7,1)-swing)*math.min(dt*12,1)
            local stride=math.sin(phase)*swing
            local frame=root.CFrame*CFrame.Angles(0,math.pi,0)
            shell.CFrame=frame*CF(0,.085*stride^2,0)*CFrame.Angles(0,stride*.065,0)*library.Warehouse_Patrol_A[2]
            for i,leg in legs do
                local side=i*2-3
                leg.Transparency=shell.Transparency
                leg.CFrame=frame*CF(side*.48,-.4,0)*CFrame.Angles(side*stride*.54,0,0)*library.Warehouse_Boot_A[2]
            end
            torch.CFrame=root.CFrame*CF(-1.26,.43,-2.2)
        end)
    end
    local watch=workspace.ChildAdded:Connect(patrol)
    folder.Destroying:Once(function()
        watch:Disconnect()
    end)
    local current=workspace:FindFirstChild("GuardNPC")
    if current then
        task.spawn(patrol,current)
    end
    for _,o in folder:GetChildren() do
        dress(o)
    end
    folder.ChildAdded:Connect(dress)
end

local function loot(o)
    if not o:IsA("BasePart") then return end
    local facility=workspace:FindFirstChild("HeistFacility")
    if not facility or not Tags:HasTag(facility,"WarehouseSlice") then return end
    local pos=o.Position
    if pos.X < -31 or pos.X > 10 or pos.Z < -35 or pos.Z > 7 then return end
    local name="Shared_LootCase_A"
    if not library[name] then return end
    local offset=CF(0,-.7,0)*library[name][2]
    local shell=place(o,name,o.CFrame*CF(0,-.7,0))
    shell.Color=rgb(230,232,240)
    o.LocalTransparencyModifier=1
    local beacon=panel(o,"LootSignal",V(.33,.145,.05),o.CFrame*CF(0,.12,.87),dim(o.Color,.53),neon)
    local glow=illuminate(beacon,beacon.Position,rgb(255,215,156),1.25,7)
    glow.Shadows=false
    local connection
    connection=RunService.RenderStepped:Connect(function()
        if not o:IsDescendantOf(workspace) then
            connection:Disconnect()
            return
        end
        shell.CFrame=o.CFrame*offset
        beacon.CFrame=o.CFrame*CF(0,.12,.87)
    end)
end

local count=0
for name,entry in geometry do
    if name=="Warehouse_Lift_A" then continue end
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
script:SetAttribute("Templates",count)
script:SetAttribute("DecodeMs",math.round((os.clock()-started)*1000))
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
    local active=facility and facility:HasTag("WarehouseSlice") and math.abs(p.X+10)<35 and math.abs(p.Z+23)<50
    if not active then
        for _,bench in Tags:GetTagged("WorkshopSlice") do
            if (bench.Position-p).Magnitude<28 then
                active=true
                break
            end
        end
    end
    lighting.GlobalShadows=active or initial
end)
local function listen(tag, decorate)
    Tags:GetInstanceAddedSignal(tag):Connect(decorate)
    for _,o in Tags:GetTagged(tag) do
        decorate(o)
    end
end
listen("WorkshopSlice",workshop)
listen("WarehouseSlice",warehouse)
local items=workspace:WaitForChild("LootItems")
items.ChildAdded:Connect(loot)
for _,o in items:GetChildren() do
    loot(o)
end

script:SetAttribute("ReadyMs",math.round((os.clock()-started)*1000))
