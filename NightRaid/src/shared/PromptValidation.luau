--!strict
-- Pure server-side validation rules for raid ProximityPrompt interactions (NR-002).
local PromptValidation = {}

PromptValidation.DEFAULT_DISTANCE_TOLERANCE = 4

export type RaidPromptContext = {
    IsConnected: boolean,
    HasCharacter: boolean,
    HasHumanoid: boolean,
    IsAlive: boolean,
    HasRootPart: boolean,
    Phase: string,
    IsParticipant: boolean,
    IsEliminated: boolean,
    IsDowned: boolean,
    Distance: number,
    MaxActivationDistance: number,
    Tolerance: number?,
    TargetAvailable: boolean,
    AlreadyClaimed: boolean,
}

function PromptValidation.IsActiveRaidPhase(phase: string): boolean
    return phase == "LootPhase" or phase == "ExtractionPhase"
end

function PromptValidation.IsWithinPromptRange(
    distance: number,
    maxActivationDistance: number,
    tolerance: number?
): boolean
    if type(distance) ~= "number" or distance ~= distance or distance == math.huge or distance < 0 then
        return false
    end
    if type(maxActivationDistance) ~= "number"
        or maxActivationDistance ~= maxActivationDistance
        or maxActivationDistance == math.huge
        or maxActivationDistance <= 0 then
        return false
    end
    local tol = if type(tolerance) == "number" and tolerance == tolerance and tolerance >= 0
        then tolerance
        else PromptValidation.DEFAULT_DISTANCE_TOLERANCE
    return distance <= (maxActivationDistance + tol)
end

function PromptValidation.CanTriggerRaidPrompt(ctx: RaidPromptContext): boolean
    if ctx.AlreadyClaimed or not ctx.TargetAvailable then
        return false
    end
    if not ctx.IsConnected or not ctx.HasCharacter or not ctx.HasHumanoid or not ctx.IsAlive or not ctx.HasRootPart then
        return false
    end
    if not PromptValidation.IsActiveRaidPhase(ctx.Phase) then
        return false
    end
    if not ctx.IsParticipant or ctx.IsEliminated or ctx.IsDowned then
        return false
    end
    return PromptValidation.IsWithinPromptRange(ctx.Distance, ctx.MaxActivationDistance, ctx.Tolerance)
end

return PromptValidation
