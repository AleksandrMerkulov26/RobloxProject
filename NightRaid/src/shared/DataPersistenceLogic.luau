--!strict
-- Pure persistence decision & retry helpers shared by DataService and deterministic tests.
local DataPersistenceLogic = {}

export type StatsSnapshot = {
    Cash: number,
    Raids: number,
    Streak: number,
}

function DataPersistenceLogic.ValidateSessionLock(record: any, sessionToken: string, now: number): boolean
    if type(record) ~= "table" then
        return false
    end
    local lock = record._SessionLock
    if type(lock) ~= "table" then
        return false
    end
    if lock.Token ~= sessionToken then
        return false
    end
    if type(lock.ExpiresAt) ~= "number" or lock.ExpiresAt <= now then
        return false
    end
    return true
end

function DataPersistenceLogic.ResolveStatsSnapshot(
    leaderstatsValues: StatsSnapshot?,
    mirroredStats: StatsSnapshot?
): StatsSnapshot?
    if leaderstatsValues then
        return {
            Cash = leaderstatsValues.Cash,
            Raids = leaderstatsValues.Raids,
            Streak = leaderstatsValues.Streak,
        }
    end
    if mirroredStats then
        return {
            Cash = mirroredStats.Cash,
            Raids = mirroredStats.Raids,
            Streak = mirroredStats.Streak,
        }
    end
    return nil
end

function DataPersistenceLogic.ExecuteSaveWithRetry(
    maxAttempts: number,
    attemptFn: (attempt: number) -> (boolean, any, boolean),
    waitFn: ((seconds: number) -> ())?
): (boolean, any)
    local attempts = math.max(1, math.floor(maxAttempts))
    local lastResult: any = nil

    for attempt = 1, attempts do
        local success, result, shouldRetry = attemptFn(attempt)
        lastResult = result
        if success then
            return true, result
        end
        if not shouldRetry then
            return false, result
        end
        if attempt < attempts and waitFn then
            waitFn(0.5 * attempt)
        end
    end

    return false, lastResult
end

export type LoadDecision = {
    Loaded: boolean,
    SessionOnly: boolean,
    PersistenceAvailable: boolean,
}

function DataPersistenceLogic.ResolveLoadDecision(
    isStudio: boolean,
    hasDataStoreObject: boolean,
    lockCallSuccess: boolean,
    lockAcquired: boolean
): LoadDecision
    if not hasDataStoreObject then
        if isStudio then
            return { Loaded = true, SessionOnly = true, PersistenceAvailable = false }
        end
        return { Loaded = false, SessionOnly = false, PersistenceAvailable = false }
    end

    if not lockCallSuccess then
        if isStudio then
            return { Loaded = true, SessionOnly = true, PersistenceAvailable = false }
        end
        return { Loaded = false, SessionOnly = false, PersistenceAvailable = true }
    end

    if not lockAcquired then
        -- Lock is held by another server; never enter temporary mode even in Studio.
        return { Loaded = false, SessionOnly = false, PersistenceAvailable = true }
    end

    return { Loaded = true, SessionOnly = false, PersistenceAvailable = true }
end

function DataPersistenceLogic.ResolveReadFailureDecision(isStudio: boolean): LoadDecision
    if isStudio then
        return { Loaded = true, SessionOnly = true, PersistenceAvailable = false }
    end
    return { Loaded = false, SessionOnly = false, PersistenceAvailable = false }
end

function DataPersistenceLogic.IsPlayerPersistenceAvailable(
    dataStoreReady: boolean,
    isSessionOnly: boolean,
    hasSessionToken: boolean
): boolean
    if isSessionOnly then
        return false
    end
    if hasSessionToken then
        return true
    end
    return dataStoreReady
end

function DataPersistenceLogic.CanAttemptPersistentSave(
    dataStoreReady: boolean,
    isDataLoaded: boolean,
    isSessionOnly: boolean,
    sessionToken: string?
): boolean
    return dataStoreReady
        and isDataLoaded
        and not isSessionOnly
        and type(sessionToken) == "string"
        and sessionToken ~= ""
end

return DataPersistenceLogic
