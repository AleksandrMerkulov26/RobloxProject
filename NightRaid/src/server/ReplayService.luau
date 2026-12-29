--!strict
local Players = game:GetService("Players")

local ReplayService = {}

export type ReplayFrame = {
    T: number, -- Время кадра (сек)
    GX: number, -- Guard X
    GZ: number, -- Guard Z
    GAngle: number, -- Guard угол поворота
    Players: { [number]: { X: number, Z: number, Downed: boolean } },
}

local MAX_FRAMES = 240 -- 60 секунд реплея (по 4 кадра в секунду)
local currentReplayBuffer: { ReplayFrame } = {}
local isRecording = false
local currentFloorSize: Vector3 = Vector3.new(160, 10, 160)

function ReplayService.SetMapFloorSize(floorSize: Vector3)
    currentFloorSize = floorSize
end

function ReplayService.StartRecording()
    currentReplayBuffer = {}
    isRecording = true
end

function ReplayService.StopRecording()
    isRecording = false
end

function ReplayService.RecordSnapshot(guardModel: Model?)
    if not isRecording then return end

    local gRoot = guardModel and guardModel.PrimaryPart
    local gx = gRoot and math.floor(gRoot.Position.X) or 0
    local gz = gRoot and math.floor(gRoot.Position.Z) or 0
    local gAngle = gRoot and math.floor(gRoot.Orientation.Y) or 0

    local playerPositions: { [number]: { X: number, Z: number, Downed: boolean } } = {}

    for _, player in ipairs(Players:GetPlayers()) do
        if player:GetAttribute("RaidParticipant") ~= true then continue end
        local char = player.Character
        local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
        if hrp then
            playerPositions[player.UserId] = {
                X = math.floor(hrp.Position.X),
                Z = math.floor(hrp.Position.Z),
                Downed = player:GetAttribute("IsDowned") == true,
            }
        end
    end

    local frame: ReplayFrame = {
        T = os.clock(),
        GX = gx,
        GZ = gz,
        GAngle = gAngle,
        Players = playerPositions,
    }

    table.insert(currentReplayBuffer, frame)

    if #currentReplayBuffer > MAX_FRAMES then
        table.remove(currentReplayBuffer, 1)
    end
end

function ReplayService.GetReplayDataForPlayer(userId: number): { { T: number, GX: number, GZ: number, GAngle: number, PX: number, PZ: number, Downed: boolean, FloorX: number, FloorZ: number } }
    local result = {}
    local startTime = currentReplayBuffer[1] and currentReplayBuffer[1].T or os.clock()
    local floorX = math.max(1, currentFloorSize.X)
    local floorZ = math.max(1, currentFloorSize.Z)

    for _, frame in ipairs(currentReplayBuffer) do
        local pData = frame.Players[userId]
        if pData then
            table.insert(result, {
                T = math.floor((frame.T - startTime) * 10) / 10,
                GX = frame.GX,
                GZ = frame.GZ,
                GAngle = frame.GAngle,
                PX = pData.X,
                PZ = pData.Z,
                Downed = pData.Downed,
                FloorX = floorX,
                FloorZ = floorZ,
            })
        end
    end

    return result
end

return ReplayService
