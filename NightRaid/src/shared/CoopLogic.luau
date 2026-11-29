--!strict
-- Pure co-op revive hold-validation & role-bonus helpers shared by CoopService and tests.
local CoopLogic = {}

CoopLogic.REVIVE_HOLD_DURATION = 3.0
CoopLogic.HOLD_TOLERANCE = 0.15

function CoopLogic.BeginHold(holdStartedAt: { [any]: number }, rescuer: any, now: number)
    holdStartedAt[rescuer] = now
end

function CoopLogic.EndHold(holdStartedAt: { [any]: number }, rescuer: any)
    holdStartedAt[rescuer] = nil
end

function CoopLogic.CanCompleteHold(
    holdStartedAt: { [any]: number },
    rescuer: any,
    now: number,
    requiredDuration: number?
): boolean
    local startedAt = holdStartedAt[rescuer]
    if type(startedAt) ~= "number" then
        return false
    end
    local duration = requiredDuration or CoopLogic.REVIVE_HOLD_DURATION
    return (now - startedAt) >= (duration - CoopLogic.HOLD_TOLERANCE)
end

function CoopLogic.GetReviveHealth(rescuerRole: string?): number
    if rescuerRole == "Support" then
        return 75
    end
    return 45
end

return CoopLogic
