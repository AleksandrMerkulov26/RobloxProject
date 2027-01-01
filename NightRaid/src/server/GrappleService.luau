--!strict
-- The client supplies an aim point and a cancel request only.
local RunService = game:GetService("RunService")
local GrappleService = {}
type Pull = {
    root: BasePart, hum: Humanoid, anchor: BasePart, target: Vector3,
    force: AlignPosition, attachment: Attachment, started: number,
    bestDistance: number, lastProgress: number,
    direction: Vector3, autoRotate: boolean, automatic: boolean, owner: Player?,
}
local pulls: { [Player]: Pull } = {}

local function finish(player: Player, pull: Pull, boost: boolean, effect: RemoteEvent)
    pulls[player] = nil
    pull.force:Destroy()
    pull.attachment:Destroy()
    local root = pull.root
    if pull.hum.Parent and not player:GetAttribute("IsDowned") then
        pull.hum.AutoRotate = pull.autoRotate
    end
    if root.Parent and root:CanSetNetworkOwnership() then
        if boost then
            local d = pull.direction
            root.AssemblyLinearVelocity = Vector3.new(d.X * 25, 30, d.Z * 25)
        else
            local v = root.AssemblyLinearVelocity
            root.AssemblyLinearVelocity = Vector3.new(v.X * 0.5, math.clamp(v.Y, -20, 20), v.Z * 0.5)
        end
        if pull.automatic or (pull.owner and not pull.owner.Parent) then
            root:SetNetworkOwnershipAuto()
        else
            root:SetNetworkOwner(pull.owner)
        end
    end
    effect:FireAllClients(player, Vector3.zero, false)
end

function GrappleService.endRaidPull(player: Player, effect: RemoteEvent)
    local pull = pulls[player]
    if not pull then return end
    -- Do not carry pull velocity through a teleport to the hideout.
    if pull.root.Parent and pull.root:CanSetNetworkOwnership() then
        pull.root.AssemblyLinearVelocity = Vector3.zero
    end
    finish(player, pull, false, effect)
end

function GrappleService.bind(effect: RemoteEvent, allowed: (Player) -> boolean,
    loadoutFor: (Player) -> any, throttle: (Player, string, number) -> boolean,
    finite: (any) -> boolean, noise: (Vector3, number) -> ())
    local function tryStart(player: Player, target: any)
        if not allowed(player) or not finite(target) then return end
        if not throttle(player, "GrappleEffect", 0.15) then return end
        local char = player.Character
        local root = char and char:FindFirstChild("HumanoidRootPart")
        local hum = char and char:FindFirstChildOfClass("Humanoid")
        if not char or char:FindFirstChildOfClass("Tool") or not root or not root:IsA("BasePart") or not hum or hum.Health <= 0 then return end
        local kit = loadoutFor(player)
        local delta = target - root.Position
        local distance = delta.Magnitude
        if not (distance > 7 and distance <= kit.GrappleDistance) then return end
        local params = RaycastParams.new()
        params.FilterType = Enum.RaycastFilterType.Exclude
        params.FilterDescendantsInstances = {char}
        params.RespectCanCollide = true
        local hit = workspace:Raycast(root.Position, delta.Unit * (distance + 0.5), params)
        local map = workspace:FindFirstChild("HeistFacility")
        if not hit or not map or not hit.Instance:IsDescendantOf(map) or not hit.Instance.Anchored
            or (hit.Position - target).Magnitude > 1 or hit.Distance > kit.GrappleDistance
            or hit.Distance <= 7 or not root:CanSetNetworkOwnership() then return end

        local automatic = root:GetNetworkOwnershipAuto()
        local owner = root:GetNetworkOwner()
        root:SetNetworkOwner(nil)
        local attachment = Instance.new("Attachment")
        attachment.Parent = root
        local force = Instance.new("AlignPosition")
        force.Mode = Enum.PositionAlignmentMode.OneAttachment
        force.Attachment0 = attachment
        force.Position = hit.Position
        force.MaxForce = 1e6
        force.MaxVelocity = kit.GrappleSpeed
        force.Responsiveness = 45
        force.Parent = root
        pulls[player] = {
            root = root, hum = hum, anchor = hit.Instance, target = hit.Position,
            force = force, attachment = attachment, started = os.clock(),
            bestDistance = hit.Distance, lastProgress = os.clock(),
            direction = delta.Unit, autoRotate = hum.AutoRotate, automatic = automatic, owner = owner,
        }
        hum.AutoRotate = false
        -- Replicate the verified segment, including the exact raid instance. A late
        -- confirmation must never draw from a respawn or the next map's character.
        effect:FireAllClients(player, hit.Position, true, char, root.Position, map)
        noise(root.Position, 40)
    end

    effect.OnServerEvent:Connect(function(player: Player, target: any, start: any)
        if typeof(start) ~= "boolean" then return end
        local current = pulls[player]
        if current then
            if not start then
                finish(player, current, false, effect)
            end
        elseif start then
            tryStart(player, target)
            if not pulls[player] then
                -- Release only the requester's pending input on rejection.
                effect:FireClient(player, player, Vector3.zero, false)
            end
        end
    end)

    RunService.Heartbeat:Connect(function()
        for player, pull in pulls do
            local root = pull.root
            local distance = (pull.target - root.Position).Magnitude
            local now = os.clock()
            if distance < pull.bestDistance - 0.05 then
                pull.bestDistance = distance
                pull.lastProgress = now
            end
            if not allowed(player) or not player.Character or root.Parent ~= player.Character
                or player.Character:FindFirstChildOfClass("Tool")
                or pull.hum.Health <= 0 or not pull.anchor:IsDescendantOf(workspace)
                or now - pull.started >= 1.8 or now - pull.lastProgress > 0.4 or not root:CanSetNetworkOwnership()
                or root:GetNetworkOwner() ~= nil then
                finish(player, pull, false, effect)
            elseif distance <= 7 then
                finish(player, pull, true, effect)
            end
        end
    end)
end

return GrappleService
