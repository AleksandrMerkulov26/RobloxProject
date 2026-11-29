--!strict
-- Pure coordinate projection for the tactical raid replay minimap.
local ReplayLogic = {}

function ReplayLogic.WorldToCanvas(
    worldX: number,
    worldZ: number,
    floorX: number?,
    floorZ: number?,
    canvasWidth: number?,
    canvasHeight: number?
): (number, number)
    local effFloorX = if type(floorX) == "number" and floorX > 0 then floorX else 160
    local effFloorZ = if type(floorZ) == "number" and floorZ > 0 then floorZ else 160
    local width = if type(canvasWidth) == "number" and canvasWidth > 0 then canvasWidth else 300
    local height = if type(canvasHeight) == "number" and canvasHeight > 0 then canvasHeight else 300

    local halfX = effFloorX / 2
    local halfZ = effFloorZ / 2
    local cx = math.clamp((worldX + halfX) / effFloorX * width, 0, width)
    local cz = math.clamp((worldZ + halfZ) / effFloorZ * height, 0, height)
    return cx, cz
end

return ReplayLogic
