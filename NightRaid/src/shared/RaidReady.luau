--!strict
-- One server-owned lobby. Keys are player instances, never client-supplied IDs.
local RaidReady = {}
export type Roster = { [any]: boolean }
export type State = { ready: Roster, deadline: number?, locked: boolean }

function RaidReady.new(): State
    return { ready = {}, deadline = nil, locked = false }
end

function RaidReady.remove(state: State, key: any)
    state.ready[key] = nil
    if next(state.ready) == nil then state.deadline = nil end
end

function RaidReady.set(state: State, key: any, desired: any, eligible: boolean, now: number): boolean
    if state.locked or type(desired) ~= "boolean" then return false end
    if state.deadline and now >= state.deadline then return false end
    if not desired then
        RaidReady.remove(state, key)
    elseif eligible then
        state.ready[key] = true
        state.deadline = state.deadline or (now + 10)
    else
        return false
    end
    return true
end

-- Revalidate at the moment of launch. The returned roster is a detached snapshot.
function RaidReady.step(state: State, eligible: Roster, now: number): (Roster?, number, number, number)
    if state.locked then return nil, 0, 0, 0 end
    for key in state.ready do
        if not eligible[key] then RaidReady.remove(state, key) end
    end
    local total, count = 0, 0
    for key, allowed in eligible do
        if allowed then
            total += 1
            if state.ready[key] then count += 1 end
        end
    end
    local seconds = math.max(0, math.ceil((state.deadline or now) - now))
    if count > 0 and (count == total or seconds == 0) then
        state.locked = true
        return table.clone(state.ready), count, total, 0
    end
    return nil, count, total, seconds
end

return RaidReady
