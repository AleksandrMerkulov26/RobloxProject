--!strict
-- Root-height checkpoints, not teleport destinations. Approach via normal pathfinding.
local V = Vector3.new
local west = {V(-103,3,-65), V(-73,15.5,-65)}
local east = {V(73,3,-65), V(43,15.5,-65)}
local crane = {V(17,15.5,-64), V(17,39,-19)}

return function(pos: Vector3, goal: Vector3): (Vector3, boolean)
    local flight
    local up = goal.Y > pos.Y
    local onCrane = math.abs(pos.X-17)<2.7 and pos.Z>=-64 and pos.Z<=-19
        and math.abs(pos.Y-15.5-math.clamp((pos.Z+61)/39,0,1)*23.5)<2
    if (pos.Y>18 and goal.Y<37) or (pos.Y>12 and goal.Y>37 and pos.Y<37)
        or (onCrane and pos.Y>16 and pos.Y<37) then
        flight = crane
    elseif (pos.Y<13 and goal.Y>13) or (pos.Y>5 and goal.Y<5) then
        local function cost(pair: {Vector3}): number
            local start = if up then 1 else 2
            return (pos-pair[start]).Magnitude + (goal-pair[3-start]).Magnitude
        end
        flight = if cost(west)<cost(east) then west else east
        if math.abs(pos.Z+65)<3 then
            if pos.X < -72 then
                flight=west
            elseif pos.X > 42 then
                flight=east
            end
        end
    else
        return goal,false
    end
    local from = if up then flight[1] else flight[2]
    local to = if up then flight[2] else flight[1]
    local axis = (to-from)*V(1,0,1)
    local t = (pos-from):Dot(axis)/axis:Dot(axis)
    local middle = from:Lerp(to,t)
    if t>=-.08 and t<=1.05 and ((pos-middle)*V(1,0,1)).Magnitude<=2.4
        and math.abs(pos.Y-middle.Y)<2.7 then
        return to,true
    end
    return from,false
end
