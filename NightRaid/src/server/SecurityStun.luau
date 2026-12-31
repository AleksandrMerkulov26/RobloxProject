--!strict
local stun = {}

function stun.active(target: Instance, now: number): boolean
    local deadline = target:GetAttribute("TaserUntil")
    return typeof(deadline) == "number" and now < deadline
end

function stun.apply(hit: Instance, guards: {Model}, security: Instance, now: number): boolean
    local target: Model? = nil
    for _, guard in guards do
        if guard.Parent and guard.PrimaryPart and hit:IsDescendantOf(guard) then
            target = guard
            break
        end
    end
    if not target then
        for _, dog in security:GetChildren() do
            if dog:IsA("Model") and dog.Name == "PatrolDog" and hit:IsDescendantOf(dog) then
                target = dog
                break
            end
        end
    end
    if not target or stun.active(target, now) then
        return false
    end
    target:SetAttribute("TaserUntil", now + 5)
    return true
end

return stun
