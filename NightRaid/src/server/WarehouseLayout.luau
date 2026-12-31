--!strict
-- Warehouse-only routes, marked bays and mesh collision envelopes.
-- All spatial coordinates are world studs. Mesh fronts point toward local +Z.
local V = Vector3.new
local CF = CFrame.new
local rgb = Color3.fromRGB
local metal = Enum.Material.Metal
local tread = Enum.Material.DiamondPlate
local slab = Enum.Material.Concrete
local dark = rgb(31, 40, 55)
local steel = rgb(69, 84, 101)
local yellow = rgb(222, 145, 39)
local cold = rgb(137, 201, 255)
local warm = rgb(255, 180, 95)
local aqua = rgb(83, 219, 201)

local function build(facility: Folder, vaultDoor: Part)
    local sectors = Instance.new("Folder")
    sectors.Name = "Sectors"

    local function part(name: string, size: Vector3, pos: Vector3, color: Color3, material: Enum.Material?, trim: boolean?): Part
        local p = Instance.new("Part")
        p.Name = name
        p.Anchored = true
        p.Size = size
        p.Position = pos
        p.Color = color
        p.Material = material or metal
        p.CanTouch = false
        p.CanCollide = not trim
        p.CanQuery = not trim
        p.CastShadow = not trim
        p.Parent = sectors
        return p
    end

    local function beam(a: Vector3, b: Vector3, width: number, height: number, color: Color3): Part
        local p = part("Frame", V(width,height,(a-b).Magnitude), (a+b)/2, color, metal, true)
        p.CFrame = CFrame.lookAt(p.Position,b)
        return p
    end

    local function tag(p: Part, key: string)
        p:SetAttribute("Mesh", "Warehouse_"..key.."_A")
        p:AddTag("NRProp")
    end

    -- The bottom of each centred mesh is on the given support plane.
    local function prop(key: string, size: Vector3, foot: Vector3, yaw: number?, trim: boolean?)
        local p = part(key, size, foot+V(0,size.Y/2,0), dark, metal, trim)
        -- Keep collidable volumes readable before the mesh streams in and
        -- when the client cannot allocate meshes. Decorative shells have no hitbox.
        p.Transparency = if trim then 1 else 0
        p.CFrame *= CFrame.Angles(0,math.rad(yaw or 0),0)
        tag(p,key)
    end

    -- Zero yaw reads from the north, 180 from the south.
    local function sign(text: string, pos: Vector3, yaw: number, tint: Color3, width: number, height: number)
        local panel = part("Wayfinding", V(width,height,.24), pos, dark, metal, true)
        panel.CFrame *= CFrame.Angles(0,math.rad(yaw),0)
        local gui = Instance.new("SurfaceGui")
        gui.Face = Enum.NormalId.Front
        gui.CanvasSize = Vector2.new(width*36,height*36)
        gui.LightInfluence = .23
        gui.MaxDistance = 165
        gui.Parent = panel
        local name = Instance.new("TextLabel")
        name.Size = UDim2.fromScale(.94,.8)
        name.Position = UDim2.fromScale(.03,.07)
        name.BackgroundTransparency = 1
        name.TextColor3 = tint
        name.Font = Enum.Font.GothamBlack
        name.Text = text
        name.TextScaled = true
        name.Parent = gui
        local rule = Instance.new("Frame")
        rule.Size = UDim2.fromScale(1,.055)
        rule.Position = UDim2.fromScale(0,.945)
        rule.BackgroundColor3 = tint
        rule.BorderSizePixel = 0
        rule.Parent = gui
    end

    local function lamp(pos: Vector3, ceiling: number, color: Color3, range: number, power: number)
        if ceiling > pos.Y + 4 then
            local length = ceiling-pos.Y-4
            part("Suspension", V(.14,length,.14), pos+V(0,4+length/2,0), steel, metal, true)
        end
        prop("Pendant",V(5,4,2),pos,0,true)
        local lens = part("Lens",V(3.8,.12,1.3),pos,color:Lerp(dark,.45),Enum.Material.Neon,true)
        local l = Instance.new("PointLight")
        l.Color = color
        l.Range = range
        l.Brightness = power
        l.Parent = lens
    end

    local function ladder(x: number, z: number, height: number)
        local t=Instance.new("TrussPart")
        t.Name="ServiceLadder"
        t.Anchored=true
        t.Size=V(2,height,2)
        t.Position=V(x,height/2,z)
        t.Color=yellow
        t.Material=metal
        t.Parent=sectors
    end

    -- Use a walkable ramp for physics, treads and handrails for the silhouette.
    local function stairs(a: Vector3, b: Vector3, count: number)
        local frame=CFrame.lookAt((a+b)/2,b)
        local span=(b-a).Magnitude
        local ramp=part("StairFlight",V(7,.5,span),frame.Position,steel,tread)
        ramp.CFrame=frame*CF(0,-.25,0)
        for i=1,count do
            local step=frame*CF(0,.06,span*(.5-(i-.5)/count))
            local lip=part("Nosing",V(6.93,.14,.26),step.Position,if i%4==0 then yellow else dark,metal,true)
            lip.CFrame=step
        end
        for _,side in {-1,1} do
            local offset=frame.RightVector*side*3.5
            local hand=offset+V(0,3.2,0)
            beam(a+hand,b+hand,.22,.23,yellow)
            beam(a+offset,b+offset,.3,.57,dark)
            for i=0,3 do
                part("RailPost",V(.22,3.2,.22),a:Lerp(b,i/3)+offset+V(0,1.6,0),steel,metal,true)
            end
        end
    end

    -- A-01. The first sightline forks around the shutter into the two galleries.
    local cargo = V(6,4,5)
    local post = V(2,18,2)
    local bin = V(5,4,4)
    -- Visible low-cost fallback volumes, also used by navigation and sight rays.
    local function station(name: string, size: Vector3, foot: Vector3, yaw: number?)
        local p=part(name,size,foot+V(0,size.Y/2,0),steel)
        if yaw then
            p.CFrame *= CFrame.Angles(0,math.rad(yaw),0)
        end
    end
    station("Receiving96",V(7,3,3.8),V(-34,0,-115))
    station("Scale96",V(6,.27,5),V(-26,0,-117))
    station("Film96",V(5,4.84,1.8),V(-41,0,-116))
    station("Charge96",V(3.4,5,1.54),V(20,0,-38))
    station("Fork96",V(4.6,2.55,5.6),V(20,0,-33))
    part("ForkFrame",V(4.1,.3,4.18),V(20,6.85,-33.27),yellow)
    part("ForkFrame",V(2.2,2,.48),V(20,3.65,-34.49),dark)
    for _,side in {-1,1} do
        part("ForkFrame",V(.41,7.36,.5),V(20+1.58*side,3.82,-30.4),dark)
        part("ForkFrame",V(.5,.28,4.24),V(20+1.17*side,.23,-27.83),steel)
    end
    station("Files96",V(4,6,2),V(-51,12.5,-74.7))
    station("Lockers96",V(4,8,2),V(-71,0,-74))
    station("Server96",V(4,8,2),V(77,0,-99))
    station("Server96",V(4,8,2),V(101,0,-99))
    station("Spares96",V(4.8,4.1,1.8),V(97.5,0,60),180)
    station("Vent96",V(4,8,2),V(-93,0,112),90)
    for _,side in {-1,1} do
        station("Lockers96",V(4,8,2),V(60+side*7.9,0,-29),-90*side)
        station("Bundle96",V(4,2.45,2.82),V(side*30,0,127),180)
        station("Bundle96",V(4,2.45,2.82),V(side*17,0,-12))
        prop("Jack",V(3,4,6),V(side*18,0,-6))
        for j=0,3 do
            prop("PalletWood",V(4,.55,3),V(-36,j*.55,-107+side*2))
        end
    end

    local desk = V(7,5,4)
    local locker = V(5,7,2)
    local panel = V(4,6,1)
    local extinguisher = V(1.24,3.05,.93)
    prop("Truck",V(8.96,9.99,22.22),V(-18,0,-109),163)
    prop("Lift",V(11.55,8.05,5.54),V(14,0,-107),-28)
    prop("Jack",V(3,4,6),V(-9,0,-114),146)
    prop("Freight",V(6,2,9),V(0,0,-120))
    prop("Storage",cargo,V(24,0,-106))
    prop("Storage",cargo,V(24,4,-106))
    prop("Storage",cargo,V(24,0,-112))
    prop("Bin",bin,V(-27,0,-86))
    prop("Canister",extinguisher,V(9,1,-80.5),180,true)
    sign("A-01   /   RECEIVING",V(-1,15,-80.14),0,warm,26,4.7)
    -- From the receiving floor the player looks along +Z, so +X is screen left.
    sign("←   B-04",V(6,9,-80.14),0,aqua,12,3.3)
    sign("E-01   →",V(-8,9,-80.14),0,cold,12,3.3)
    for _,side in {-1,1} do
        part("Apron",V(.42,.035,50),V(6*side,.025,-115),yellow,metal,true)
        for j=0,6 do
            local line=part("DockStripe",V(3,.05,.6),V(7.5*side,.035,-99+j*2),yellow,metal,true)
            line.CFrame*=CFrame.Angles(0,side*.48,0)
        end
        prop("Pylon",post,V(side*30,0,-104))
        -- The truck roof sits just three studs below the left pendant.
        local power = if side < 0 then 0.08 else 1.75
        lamp(V(side*17,13,-113),60,if side==1 then warm else cold,35,power)
    end
    part("DockHeader",V(62,2,3),V(0,19,-104),steel)
    part("DockRim",V(61,.5,.3),V(0,19.5,-105.55),yellow,metal,true)
    lamp(V(0,13,-104),18,warm,29,1.15)
    lamp(V(0,13,-128),60,cold,40,1.85)
    lamp(V(21,15,-79),60,aqua,36,1.35)

    -- E-01. Both upper doorways meet the landings flush at y=12.5.
    part("OfficeFloor",V(30,1,24),V(-61,12,-65),steel,tread)
    part("OfficeRoof",V(30,1,24),V(-61,25.5,-65),steel)
    part("OfficeSpine",V(30,25,1),V(-61,12.5,-76.5),steel,slab)
    for _,x in {-75.5,-46.5} do
        for _,z in {-73,-57} do
            part("OfficePier",V(1,25,8),V(x,12.5,z),steel,slab)
        end
    end
    for _,x in {-72,-50} do
        part("OfficeJamb",V(6,12.5,1),V(x,18.75,-53.5),steel,slab)
        part("OfficeKnee",V(6,11.5,1),V(x,5.75,-53.5),dark,metal)
    end
    part("OfficeSill",V(16,3,1),V(-61,14,-53.5),steel)
    local glass=part("OfficeWindow",V(16,6,.45),V(-61,18.5,-53.5),cold,Enum.Material.Glass)
    glass.Transparency=.58
    part("OfficeLintel",V(16,3.5,1),V(-61,23.25,-53.5),steel)
    sign("E-01   /   ADMIN",V(-61,23.25,-52.87),180,cold,16,3.2)
    part("DispatchFrame",V(16,3,1),V(-61,10,-53.5),dark)
    sign("DISPATCH",V(-61,10,-52.87),180,warm,14,2.6)
    prop("Desk",desk,V(-60,12.5,-73))
    part("KeyCounter",V(6,3.2,1.8),V(-60,14.1,-67),rgb(122,83,60),Enum.Material.Wood)
    part("KeyTrim",V(6,.12,1.8),V(-60,15.77,-67),steel)
    prop("Desk",desk,V(-65,0,-72))
    prop("Locker",locker,V(-70,12.5,-74.7))
    prop("Storage",cargo,V(-53,0,-72))
    lamp(V(-60,7,-65),11.5,warm,23,1.75)
    stairs(V(-100,0,-65),V(-76,12.5,-65),14)
    stairs(V(70,0,-65),V(46,12.5,-65),14)
    part("CatwalkDeck",V(92,1,8),V(0,12,-65),steel,tread)
    for _,z in {-69,-61} do
        for x=-44,44,11 do
            part("RailPost",V(.24,3.2,.24),V(x,14.1,z),steel,metal,true)
        end
        for _,x in {-42,42} do
            part("Trestle",V(.65,11.5,.65),V(x,5.75,z),steel)
        end
        local length=if z==-69 then 92 else 58
        for _,y in {14,15.7} do
            part("Guardrail",V(length,.23,.26),V(-46+length/2,y,z),yellow)
            if z==-61 then
                part("Guardrail",V(24,.23,.26),V(34,y,z),yellow)
            end
        end
    end

    -- B-04. The trolley beam is also a playable high crossing. The north
    -- beam has a real opening at x=17 for clearance over the stair flight.
    stairs(V(17,12.5,-61),V(17,36,-22),20)
    part("CraneDeck",V(208,1,8),V(0,35.5,-18),steel,tread)
    for _,z in {-21.7,-14.3} do
        part("CraneGirder",V(208,2,1.2),V(0,34,z),yellow)
        for x=-100,100,20 do
            part("CraneGusset",V(1.4,2.2,1.35),V(x,34,z),dark,metal,true)
        end
    end
    for _,x in {-104,104} do
        part("GantryLeg",V(2,35,6),V(x,17.5,-18),steel)
        part("CraneRunner",V(5,2,66),V(x,33,-18),yellow)
        for _,z in {-46,10} do
            part("RunwayColumn",V(2,32,2),V(x,16,z),steel)
        end
    end
    part("Trolley",V(8,3,9),V(-14,32.4,-18),dark)
    for _,x in {-15,-13} do
        part("HoistCable",V(.13,4,.13),V(x,28.9,-18),steel,metal,true)
    end
    part("HoistBlock",V(3,2,1.8),V(-14,26,-18),yellow)
    sign("05 T",V(-14,26,-17),180,warm,2.6,1.3)
    -- Keep the first metre of both landings clear of the service columns.
    ladder(95,-13,36)
    ladder(-97,-13,36)
    lamp(V(-42,25,-18),35,warm,34,1.6)
    lamp(V(51,25,-18),35,cold,36,1.4)
    -- Light the top of the crane deck as well as the underside.
    -- These use the same switched circuit as the other sector lights.
    for _,x in {-86,-32,22,76} do
        lamp(V(x,49,-18),60,if x<0 then cold else warm,40,1.8)
    end
    lamp(V(-61,20,-64),25,cold,27,1.55)

    -- Distinct through-rooms with two open routes, a raised traversable
    -- roof and a clear interior lane. Each receives site-specific equipment.
    local function bay(code: string, origin: Vector3, yaw: number, width: number, depth: number, height: number, tint: Color3)
        local frame=CF(origin)*CFrame.Angles(0,math.rad(yaw),0)
        local function wall(name: string, x: number, y: number, z: number, w: number, h: number, d: number, color: Color3)
            local p=part(name,V(w,h,d),origin,color,metal)
            p.CFrame=frame*CF(x,y,z)
        end
        local half=width/2
        local reach=depth/2
        local wing=(width-14)/2
        wall("BayRoof",0,height+.5,0,width+1,1,depth+1,steel)
        wall("BayRear",0,height/2,-reach,width,height,1,steel)
        wall("BayWest",-half,height/2,0,1,height,depth,dark)
        for _,side in {-1,1} do
            wall("BayEast",half,height/2,side*(reach+6)/2,1,height,reach-6,dark)
            wall("BayFront",side*(half-wing/2),height/2,reach,wing,height,1,steel)
            wall("Portal",side*7.25,5,reach+.65,.6,10,.4,tint:Lerp(dark,.4))
        end
        wall("Header",0,(height+10)/2,reach,14,height-10,1,dark)
        wall("Header",half,(height+10)/2,0,1,height-10,12,dark)
        sign(code,frame*V(0,12,reach+.64),yaw+180,tint,18,3.5)
        lamp(frame*V(0,height-4,0),height,tint,30,1.85)
        lamp(frame*V(0,12,reach+5),60,tint,32,1.4)
    end

    -- C-02, cryogenic plant. Front opens south, side access to the east.
    bay("C-02   /   COLD",V(-102,0,4),0,40,42,18,cold)
    for _,x in {-115,-92} do
        prop("Chiller",V(8,6,3),V(x,0,-14))
        prop("Storage",cargo,V(x,0,-5))
    end
    prop("Storage",cargo,V(-93,0,8))
    prop("Compressor",V(5.7,4.03,2.61),V(-117,0,9),90)
    ladder(-123.5,15,20)
    -- D-03. Twins on a shared service wall, compressor and tool chests.
    bay("D-03   /   REPAIR",V(98,0,43),180,40,38,16,warm)
    for _,x in {90,105} do
        prop("Repair",V(9,7,4),V(x,0,59),180)
    end
    prop("Compressor",V(5.7,4.03,2.61),V(114,0,39),-90)
    prop("Canister",extinguisher,V(89,1,23),180,true)
    prop("Freight",V(6,2,9),V(97,0,41))
    prop("Bin",bin,V(84,0,28))
    ladder(119.5,49,18)
    -- F-05. Monitoring suite and electrical isolation.
    bay("F-05   /   CCTV",V(89,0,-86),0,36,30,15,aqua)
    prop("Security",V(13,9.5,1.18),V(87,0,-98))
    part("Console",V(13,3,2.7),V(87,1.5,-96.1),dark)
    prop("Panel",panel,V(96,1,-100),0,true)
    prop("Locker",locker,V(73,0,-89),90)
    prop("Desk",desk,V(76,0,-78),90)
    prop("Camera",V(1.4,1.8,2.4),V(77,8,-69.3))
    ladder(69.5,-81,16)
    -- G-07. The visual shutter lives on the original server-authoritative door.
    tag(vaultDoor,"Door")
    prop("Panel",V(1.7,3,.6),V(70,2,-19.67),0,true)
    sign("G-07   /   VAULT",V(60,13.4,-18.87),180,rgb(255,131,90),17,2.5)
    lamp(V(60,9,-30),13,warm,23,1.6)
    lamp(V(64,14,-10),60,warm,27,1.5)
    ladder(72,-30,16)
    -- H-02. Standby generation room, open east towards extraction.
    bay("H-02   /   POWER",V(-75,0,106),90,38,40,18,rgb(191,214,129))
    for _,z in {93,118} do
        prop("Generator",V(8,5,4),V(-92,0,z),90)
    end
    prop("Storage",cargo,V(-75,0,105))
    prop("Panel",panel,V(-94,1,106),90,true)
    prop("Canister",extinguisher,V(-54,1,115),90,true)
    ladder(-84,126.5,20)

    -- Return lane to extraction. Leave a 24-stud gap for the extraction pad.
    for _,side in {-1,1} do
        local x=side*17
        prop("Pylon",post,V(x,0,83))
        lamp(V(x,12,78),60,aqua,33,1.3)
        prop("Storage",cargo,V(side*28,0,97))
        prop("Storage",cargo,V(side*48,0,129))
        prop("Storage",cargo,V(side*83,0,-123))
        lamp(V(side*67,16,131),60,cold,41,1.55)
        lamp(V(side*100,16,75),60,warm,40,1.25)
    end
    part("ExitHeader",V(36,2,2),V(0,19,83),steel)
    sign("H-02     /     EVAC     /     D-03",V(0,17.7,81.85),0,aqua,30,3.25)
    -- Dispatch staging. Leave the approaches to the pad clear, even without meshes.
    for _,side in {-1,1} do
        local x=side*39
        for _,z in {107,119} do
            for _,dx in {-3.6,3.6} do
                part("DispatchPost",V(.8,15,.8),V(x+dx,7.5,z),steel)
            end
        end
        for j=1,3 do
            part("DispatchShelf",V(8,.35,12),V(x,j*5,113),steel)
        end
        prop("Barrier",V(7,2.25,1),V(x,0,103))
        prop("Gate",V(18,13,1),V(side*30,0,149.4),180,true)
        prop("Gate",V(18,13,1),V(side*18,0,-149.4),0,true)
        prop("Drum",V(2,3,2),V(side*31,0,96))
        prop("PalletWood",V(4,.55,3),V(side*25,0,101))
        for j=0,4 do
            local lane=part("SortLine",V(.28,.03,5),V(side*10,.025,90+j*9),aqua,metal,true)
            lane.CFrame*=CFrame.Angles(0,side*.12,0)
        end
    end
    sign("OUTBOUND   /   02",V(30,15,149.1),0,warm,18,3)
    sign("OUTBOUND   /   01",V(-30,15,149.1),0,warm,18,3)
    sign("SORT   /   B-04",V(0,15,82),0,aqua,14,2)
    prop("Cart",V(4,3.6,3),V(83,0,48))
    prop("PalletPlastic",V(4,.55,3),V(-112,0,5))
    for j=0,2 do
        prop("Duct",V(12,5,2),V(-114+j*12,12,2),0,true)
        prop("Cable",V(12,4,2),V(86+j*12,11,45),0,true)
        prop("Cable",V(12,4,2),V(-87+j*12,13,106),0,true)
    end
    sectors.Parent=facility
end

return { build = build }
