-- Client art follows replicated objects. Never weld an anchored mesh to a character.
local players=game:GetService("Players")
local run=game:GetService("RunService")
local CF=CFrame.new

local function palm(character,side)
    local hand=character:FindFirstChild(side.."Hand") or character:FindFirstChild(side.." Arm")
    if not hand then return nil end
    local socket=hand:FindFirstChild(side.."GripAttachment")
    return if socket then socket.WorldCFrame else hand.CFrame*CF(0,-hand.Size.Y/2+.22,0)
end

local function brand(mesh)
    for _,face in {Enum.NormalId.Left,Enum.NormalId.Right} do
        local gui=Instance.new("SurfaceGui")
        gui.Face=face
        gui.CanvasSize=Vector2.new(320,210)
        gui.LightInfluence=.3
        gui.Parent=mesh
        local label=Instance.new("TextLabel")
        label.Position=UDim2.fromScale(.22,.13)
        label.Size=UDim2.fromScale(.56,.18)
        label.BackgroundTransparency=1
        label.Font=Enum.Font.GothamBlack
        label.TextScaled=true
        label.Text="NIGHTRAID"
        label.Parent=gui
    end
end

return function(place,library)
    local held={}
    local function onPart(part)
        if not part:IsA("BasePart") then return end
        if part.Name=="TaserPickup" and library.Taser96 then
            local mesh=place(part,"Taser96",part.CFrame*CFrame.Angles(0,math.pi/2,math.pi/2))
            brand(mesh)
            part.LocalTransparencyModifier=1
        elseif part.Name=="SmokeCloud" and library.Smoke96 then
            -- Infer the nearest matching throw only for the short release animation.
            local start=part.Position
            local best=5
            for _,p in players:GetPlayers() do
                local char=p.Character
                local root=char and char:FindFirstChild("HumanoidRootPart")
                local grip=char and palm(char,"Left")
                if root and grip then
                    local distance=((root.CFrame*CF(0,0,-10)).Position-part.Position).Magnitude
                    if distance<best then
                        best=distance
                        start=grip.Position
                    end
                end
            end
            local floor=RaycastParams.new()
            floor.RespectCanCollide=true
            local hit=workspace:Raycast(part.Position,Vector3.new(0,-8,0),floor)
            local finish=if hit then hit.Position+Vector3.new(0,.45,0) else part.Position
            local mesh=place(part,"Smoke96",CF(start))
            task.spawn(function()
                local t=0
                while mesh.Parent and t<1 do
                    t=math.min(1,t+run.RenderStepped:Wait()/.72)
                    mesh.CFrame=CF(start:Lerp(finish,t)+Vector3.new(0,6*t*(1-t),0))*CFrame.Angles(2*math.pi*t,0,0)
                end
            end)
        elseif part.Name=="Handle" and part.Parent and part.Parent.Name=="Taser" and library.Taser96 then
            -- A quick re-equip can precede the next RenderStepped cleanup.
            held[part]=held[part] or true
        end
    end
    workspace.DescendantAdded:Connect(onPart)
    for _,o in workspace:GetDescendants() do
        onPart(o)
    end
    run.RenderStepped:Connect(function()
        for handle,mesh in held do
            local char=handle.Parent and handle.Parent.Parent
            local p=char and players:GetPlayerFromCharacter(char)
            local hum=p and char:FindFirstChildOfClass("Humanoid")
            local grip=hum and hum.Health>0 and p:GetAttribute("RaidParticipant")
                and not p:GetAttribute("IsDowned") and not p:GetAttribute("Eliminated") and palm(char,"Right")
            if not handle.Parent then
                if mesh~=true and mesh.Parent then
                    mesh:Destroy()
                end
                held[handle]=nil
            elseif grip then
                local base=grip*CF(.12,.22,-.38)
                if mesh==true then
                    mesh=place(handle,"Taser96",base)
                    brand(mesh)
                    held[handle]=mesh
                end
                handle.LocalTransparencyModifier=1
                mesh.CFrame=base*library.Taser96[2]
            else
                if mesh~=true then
                    mesh:Destroy()
                end
                if handle:IsDescendantOf(workspace) then
                    handle.LocalTransparencyModifier=1
                    held[handle]=true
                else
                    handle.LocalTransparencyModifier=0
                    held[handle]=nil
                end
            end
        end
    end)
end
