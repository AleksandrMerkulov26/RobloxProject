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

-- Studio can deliver HoldEnded immediately before Triggered. Freeze elapsed
-- time at release so a short hold cannot mature while waiting for Triggered.
function CoopLogic.ConsumeReviveHold(starts: { [any]: number }, releases: { [any]: number }, rescuer: any, now: number): boolean
    local released = releases[rescuer]
    local valid = (not released or (now >= released and now - released <= CoopLogic.HOLD_TOLERANCE))
        and CoopLogic.CanCompleteHold(starts, rescuer, released or now)
    starts[rescuer] = nil
    releases[rescuer] = nil
    return valid
end

function CoopLogic.GetReviveHealth(rescuerRole: string?): number
    if rescuerRole == "Support" then
        return 75
    end
    return 45
end

export type ExtractionRewardBreakdown = {
    BaseLootValue: number,
    StreakBonusPercent: number,
    StreakPayout: number,
    CoopBonusPercent: number,
    FinalPayout: number,
}

function CoopLogic.CalculateCoopBonusPercent(survivingCount: number): number
    if survivingCount <= 1 then
        return 0
    end
    -- +15% за каждого выжившего напарника (до +45% для четверых)
    return math.min((survivingCount - 1) * 15, 45)
end

function CoopLogic.CountSurvivingParticipants(
    participants: { [any]: boolean },
    isConnected: (player: any) -> boolean,
    isEliminated: (player: any) -> boolean
): number
    local count = 0
    for participant, isActive in pairs(participants) do
        if isActive and isConnected(participant) and not isEliminated(participant) then
            count += 1
        end
    end
    return count
end

function CoopLogic.CalculateExtractionReward(
    baseLootValue: number,
    streakBonusPercent: number,
    survivingCount: number
): ExtractionRewardBreakdown
    local safeBase = math.max(0, math.floor(baseLootValue or 0))
    local safeStreakPercent = math.max(0, math.floor(streakBonusPercent or 0))
    local streakPayout = math.floor(safeBase * (100 + safeStreakPercent) / 100)
    local coopBonusPercent = CoopLogic.CalculateCoopBonusPercent(survivingCount)
    local finalPayout = math.floor(streakPayout * (100 + coopBonusPercent) / 100)

    return {
        BaseLootValue = safeBase,
        StreakBonusPercent = safeStreakPercent,
        StreakPayout = streakPayout,
        CoopBonusPercent = coopBonusPercent,
        FinalPayout = finalPayout,
    }
end

return CoopLogic
