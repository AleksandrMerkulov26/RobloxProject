-- Load separate copies of the game service against one in-memory datastore.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")
local function noop() end
local function copy(t)
    if type(t) ~= "table" then return t end
    local out = {}
    for k,v in t do out[k] = copy(v) end
    return out
end
local function resume(co)
    local ok, value = coroutine.resume(co)
    assert(ok, tostring(value))
    return value
end
local function server(db, token, studio)
    local players, threads = {}, {}
    local p = {Name = token, UserId = 12, Parent = players, Kick = function(self) self.kicked = true end}
    local cash = {Value = 0}
    local stats = {Cash = cash, Raids = {Value = 0}, Streak = {Value = 0}}
    for _,v in stats do
        v.IsA = function() return true end
        v.GetPropertyChangedSignal = function() return {Connect = noop} end
    end
    function stats:FindFirstChild(k) return self[k] end
    function p:FindFirstChild(k) if k == "leaderstats" then return stats end end
    local store = {}
    function store:GetAsync(_, options)
        if db.readError then error("verification unavailable") end
        if options and options.UseCache == false then return copy(db.value) end
        return copy(db.stale or db.value)
    end
    function store:UpdateAsync(key, transform)
        assert(key == "Player_12")
        db.calls = (db.calls or 0) + 1
        if db.calls == db.failAt then error("simulated release failure") end
        if db.pause then
            db.pause = false
            coroutine.yield("network")
        end
        if (db.errors or 0) > 0 then
            db.errors -= 1
            error("simulated throttling")
        end
        local value = transform(copy(db.value))
        if db.deferCommit then
            db.late = transform
            error("timeout after transform, commit still pending")
        end
        if value ~= nil then db.value = copy(value) end
        if (db.lost or 0) > 0 then
            db.lost -= 1
            error("simulated lost acknowledgement")
        end
        return value
    end
    local lookup = {FindFirstChild = noop}
    function lookup:WaitForChild(k) return if k == "Shared" then self else k end
    local services = {
        Players = players, ReplicatedStorage = lookup,
        DataStoreService = {GetDataStore = function() return store end},
        HttpService = {GenerateGUID = function() return token end},
        RunService = {IsStudio = function() return studio == true end},
    }
    local handlers = {}
    local function remote(key)
        return {OnServerEvent = {Connect = function(_,fn) handlers[key] = fn end}}
    end
    local buy
    local event = {FireClient = noop}
    local modules = {
        DataPersistenceLogic = require("../src/shared/DataPersistenceLogic"),
        RaidProgression = require("../src/shared/RaidProgression"),
        Locale = {Get = function(k) return k end},
        Remotes = {CurrentPhase = {Value = "LobbyPhase"}, InventoryUpdated = event, UpgradesUpdated = event,
            SelectLoadout = remote("SelectLoadout"), BuyCosmetic = remote("BuyCosmetic"), EquipCosmetic = remote("EquipCosmetic"),
            GetOwnedLoadouts = {}, LoadoutsUpdated = event, LoadoutApplied = event, CosmeticsUpdated = event,
            BuyUpgrade = {OnServerEvent = {Connect = function(_,fn) buy = fn end}}},
    }
    local env = {
        Instance = {new = function(kind)
            assert(kind == "DataStoreGetOptions")
            return {UseCache = true}
        end},
        game = {GetService = function(_,k) return services[k] end},
        script = {Parent = lookup}, require = function(k) return assert(modules[k], k) end,
        Random = {new = function() return {NextInteger = function(_,low) return low end} end},
        Color3 = roblox.Color3, Vector3 = roblox.Vector3, Enum = roblox.Enum,
        os = {time = function() return 100000 + (db.now or 0) end, clock = function() return db.now or 0 end},
        print = noop, warn = noop,
        task = {
            spawn = function(fn)
                local co = coroutine.create(fn)
                table.insert(threads, co)
                resume(co)
            end,
            wait = function(dt)
                if dt >= 60 or db.step then return coroutine.yield(dt) end
                db.now = (db.now or 0) + dt
                if db.onWait then db.onWait() end
            end,
        },
    }
    for _,k in {"Config","LootLogic","ContractService","CosmeticsConfig","DataService","LoadoutService","CosmeticsService","UpgradeService"} do
        local dir = if k:match("Service$") and k ~= "ContractService" then "server" else "shared"
        modules[k] = luau.load(fs.readFile("src/"..dir.."/"..k..".luau"), {environment = env, debugName = k})()
    end
    modules.UpgradeService.Init()
    modules.CosmeticsService.Init()
    return modules.DataService, p, cash, threads, buy, stats, handlers, players
end
local count, failures = 0, 0
local function test(name, fn)
    local ok, err = pcall(fn)
    count += 1
    if not ok then failures += 1 end
    print(if ok then "PASS" else "FAIL", name, err or "")
end
test("lock, renew, reject second server, release, rejoin legacy", function()
    local db = {value = 321}
    local a,p,c,t = server(db,"A")
    local b,q,d = server(db,"B")
    assert(a.LoadPlayerData(p) and c.Value == 321)
    assert(not b.LoadPlayerData(q))
    db.now = 60
    resume(t[2])
    assert(db.value._SessionLock.ExpiresAt == 100240)
    c.Value = 444
    a.RemovePlayer(p)
    assert(not db.value._SessionLock and b.LoadPlayerData(q) and d.Value == 444)
end)
test("expired lease and takeover prevent stale writes and purchases", function()
    local db = {}
    local a,p,c = server(db,"A")
    local b,q = server(db,"B")
    assert(a.LoadPlayerData(p))
    db.now = 181
    assert(b.LoadPlayerData(q))
    c.Value = 500
    assert(not a.SavePlayerData(p) and db.value.Cash == nil)
    assert(p.kicked and not a.TryAcquirePurchaseLock(p))
end)
test("temporary outage at acquisition", function()
    local db = {errors = 1, value = 56}
    local a,p = server(db,"A")
    assert(not a.LoadPlayerData(p) and not a.SavePlayerData(p) and db.value == 56)
    assert(a.LoadPlayerData(p))
end)
test("studio fallback cannot write", function()
    local db = {errors = 1}
    local a,p = server(db,"A",true)
    assert(a.LoadPlayerData(p) and not a.IsPersistenceAvailable(p) and not a.SavePlayerData(p))
    assert(db.calls == 1)
end)
for n = 1,3 do
    test("throttle first "..n.." attempts", function()
        local db = {value = 45}
        local a,p,c = server(db,"A")
        assert(a.LoadPlayerData(p))
        db.errors = n
        c.Value = 90
        assert(a.SavePlayerData(p) == (n < 3))
        assert(db.calls == 1 + math.min(n + 1,3))
        assert(db.value.Cash == (if n < 3 then 90 else 45))
    end)
end
test("stale read must not overwrite cash", function()
    local db = {value = {Cash = 501}, stale = {Cash = 10}}
    local a,p = server(db,"A")
    assert(a.LoadPlayerData(p))
    a.RemovePlayer(p)
    assert(db.value.Cash == 501)
end)
test("reject malformed profile", function()
    local db = {value = {Cash = "500", Upgrades = "invalid"}}
    local a,p = server(db,"A")
    assert(not a.LoadPlayerData(p) and not a.SavePlayerData(p))
    assert(not db.value._SessionLock)
end)
test("preserve unknown fields and nested version", function()
    local db = {value = {Cash = 1, Extra = 4, Hideout = {Version = 2, Level = 3}}}
    local a,p = server(db,"A")
    assert(a.LoadPlayerData(p) and a.SavePlayerData(p))
    assert(db.value.Extra == 4 and db.value.Hideout.Version == 2)
end)
test("exit during delayed save serializes latest snapshot", function()
    local db = {value = 10}
    local a,p,c = server(db,"A")
    assert(a.LoadPlayerData(p))
    db.pause = true
    local co = coroutine.create(function() assert(a.SavePlayerData(p)) end)
    assert(resume(co) == "network")
    c.Value = 70
    db.onWait = function() db.onWait = nil resume(co) end
    a.RemovePlayer(p)
    assert(db.value.Cash == 70 and not db.value._SessionLock)
end)
test("upgrade rollback during disconnect", function()
    local db = {value = 100000}
    local a,p,c,_,buy = server(db,"A")
    assert(a.LoadPlayerData(p))
    db.pause, db.errors = true, 3
    local co = coroutine.create(function() buy(p,"Pockets") end)
    assert(resume(co) == "network" and c.Value < 100000)
    assert(not a.TryAcquirePurchaseLock(p))
    db.onWait = function() db.onWait = nil resume(co) end
    a.RemovePlayer(p)
    assert(db.value.Cash == 100000 and db.value.Upgrades.Pockets == 0 and not db.value._SessionLock)
end)
test("failed final save retains lease", function()
    local db = {value = 50}
    local a,p,c = server(db,"A")
    assert(a.LoadPlayerData(p))
    c.Value, db.errors = 100,3
    a.RemovePlayer(p)
    assert(db.value.Cash == 50 and db.value._SessionLock.Token == "A")
end)
test("shutdown joins removal already in progress", function()
    local db = {value = 12}
    local a,p,c = server(db,"A")
    assert(a.LoadPlayerData(p))
    db.pause, c.Value = true, 13
    local co = coroutine.create(function() a.RemovePlayer(p) end)
    assert(resume(co) == "network")
    db.onWait = function() db.onWait = nil resume(co) end
    assert(a.CloseProfiles({p},25))
    assert(db.calls == 3 and db.value.Cash == 13 and not db.value._SessionLock)
end)
test("shutdown waits for a 21 second purchase", function()
    local db = {value = 100000}
    local a,p,c,threads,buy = server(db,"A")
    assert(a.LoadPlayerData(p))
    db.pause = true
    local co = coroutine.create(function() buy(p,"Pockets") end)
    assert(resume(co) == "network")
    db.onWait = function()
        if db.now >= 21 then
            db.onWait = nil
            resume(co)
        end
    end
    db.step = true
    local close = coroutine.create(function() return a.CloseProfiles({p},25) end)
    resume(close)
    assert(not a.TryAcquirePurchaseLock(p))
    db.now = 20.1
    resume(threads[3])
    db.step = false
    -- The deferred finalizer has yielded while the purchase is still active.
    db.now = 21
    db.onWait()
    resume(threads[4])
    assert(resume(close) and db.value.Upgrades.Pockets == 1 and db.value.Cash == c.Value)
    assert(not db.value._SessionLock)
end)
test("shutdown reports exhausted retries", function()
    local db = {value = 32}
    local a,p = server(db,"A")
    assert(a.LoadPlayerData(p))
    db.errors = 3
    assert(not a.CloseProfiles({p},25) and db.value._SessionLock.Token == "A")
end)
test("shutdown deadline while purchase blocked", function()
    local db = {}
    local a,p = server(db,"A")
    assert(a.LoadPlayerData(p) and a.TryAcquirePurchaseLock(p))
    db.step = true
    local co = coroutine.create(function() return a.CloseProfiles({p},25) end)
    resume(co)
    db.now = 26
    assert(resume(co) == false and db.calls == 1)
end)
test("lease expiry on renewal disconnects", function()
    local db = {value = 77}
    local a,p,_,threads = server(db,"A")
    assert(a.LoadPlayerData(p))
    db.now = 180
    resume(threads[2])
    assert(p.kicked and not a.IsDataLoaded(p) and not a.SavePlayerData(p))
end)
test("disconnect before acquisition returns", function()
    local db = {value = 77, pause = true}
    local a,p = server(db,"A")
    local co = coroutine.create(function() return a.LoadPlayerData(p) end)
    assert(resume(co) == "network")
    p.Parent = nil
    a.RemovePlayer(p)
    assert(resume(co) == false and not db.value._SessionLock and db.value.Cash == 77)
end)
test("late renewal cannot recover another session", function()
    local db = {value = 44}
    local a,p,_,t = server(db,"A")
    assert(a.LoadPlayerData(p))
    db.errors, db.now = 1,60
    resume(t[2])
    db.now = 120
    resume(t[2])
    assert(db.value._SessionLock.ExpiresAt == 100300)
    db.value._SessionLock.Token = "other"
    resume(t[2])
    assert(p.kicked and db.value._SessionLock.Token == "other")
end)
for _,spec in {{"BuyCosmetic","Balaclava"}, {"SelectLoadout","Scout"}} do
    test(spec[1].." write failure rolls back cash and ownership", function()
        local db = {value = 100000}
        local a,p,c,_,_,_,handlers = server(db,"A")
        assert(a.LoadPlayerData(p))
        db.errors = 3
        db.onWait = function()
        db.onWait = nil
        assert(a.CheckAndCompleteContract(p,"LootValue1500",1500))
    end
    handlers[spec[1]](p,spec[2])
        assert(db.errors == 0 and c.Value == 100500)
        assert(not a.GetCosmetics(p).Owned.Balaclava and not a.GetOwnedLoadouts(p).Scout)
        assert(a.TryAcquirePurchaseLock(p))
    end)
end
test("staging refuses zero, wrong universe and live server before store access", function()
    local source = fs.readFile("staging/NR007.luau")
    local countStores = 0
    local function boot(id, studio, allow)
        local game = {GameId = id, BindToClose = noop}
        function game:GetService(name)
            if name == "RunService" then return {IsStudio = function() return studio end} end
            if name == "Players" then return {GetPlayers = function() return {} end} end
            assert(name == "DataStoreService")
            return {
                GetDataStore = function(_,key)
                    assert(key == "NR007_Staging_v1")
                    countStores += 1
                    return {UpdateAsync = function() return true end}
                end,
                GetRequestBudgetForRequestType = function() return 0 end,
            }
        end
        local text = source:gsub("local allowedUniverse = %d+", "local allowedUniverse = "..allow)
        return pcall(luau.load(text, {environment = {game = game, task = {spawn = noop}, print = noop,
            Enum = {DataStoreRequestType = {}}, script = {GetAttribute = noop}}}))
    end
    assert(not boot(100,true,0))
    assert(not boot(0,true,0))
    assert(not boot(101,true,100))
    assert(not boot(100,false,100))
    assert(countStores == 0)
    local ok, adapter = boot(100,true,100)
    assert(ok and countStores == 1 and adapter:UpdateAsync("synthetic",noop))
end)
test("malformed nested fields are not replaced with defaults", function()
    for _,profile in {{Cosmetics = {Owned = "bad"}}, {Contracts = {Progress = 1}}, {Hideout = {Version = false}}} do
        local db = {value = profile}
        local a,p = server(db,"A")
        assert(not a.LoadPlayerData(p) and not db.value._SessionLock)
    end
end)
test("preserve unknown nested upgrade and hideout fields", function()
    local db = {value = {Upgrades = {Extra = 1}, Hideout = {Extra = 2}}}
    local a,p = server(db,"A")
    assert(a.LoadPlayerData(p) and a.SavePlayerData(p))
    assert(db.value.Upgrades.Extra == 1 and db.value.Hideout.Extra == 2)
end)
test("dealer decor and trophies survive profile reopen", function()
    local db = {value = 100000}
    local a,p,c,_,_,_,_,players = server(db,"A")
    assert(a.LoadPlayerData(p))
    local source = fs.readFile("src/server/init.server.luau")
    local handler = assert(source:match("Remotes%.BuyHideoutDeco%.OnServerEvent:Connect%(.-\nend%)"))
    local fn
    local part = {Position = roblox.Vector3.zero, Health = 100, IsA = function() return true end}
    local model = {FindFirstChild = function() return part end, FindFirstChildOfClass = function() return part end}
    p.Character = model
    luau.load(handler, {environment = {
        HideoutBuilder = { UpdateDecos = noop }, Players = players, eliminatedPlayers = {}, CoopService = {IsDowned = function() return false end},
        playerHideouts = {[p] = {Model = model}}, canPerformAction = function() return true end,
        HideoutDecoConfig = require("../src/shared/HideoutDecoConfig"), DataService = a,
        Remotes = {CurrentPhase = {Value = "LobbyPhase"}, HideoutDecoUpdated = {FireClient = noop},
            InventoryUpdated = {FireClient = noop}, BuyHideoutDeco = {OnServerEvent = {
                Connect = function(_,callback) fn = callback end}}},
    }})()
    assert(a.UnlockTrophy(p,"Crown"))
    fn(p,"ArmoredDoor")
    fn(p,"ArmoredDoor")
    assert(c.Value==97500 and a.GetHideoutDecos(p).ArmoredDoor)
    a.RemovePlayer(p)
    local nextServer,q,balance=server(db,"B")
    assert(nextServer.LoadPlayerData(q))
    assert(balance.Value==97500 and nextServer.GetHideoutDecos(q).ArmoredDoor)
    assert(nextServer.GetTrophies(q).Crown and not nextServer.GetTrophies(q).GoldBar)
end)
test("dealer purchase rollback in the actual server callback", function()
    local db = {value = 100000}
    local a,p,c,_,_,_,_,players = server(db,"A")
    assert(a.LoadPlayerData(p))
    local source = fs.readFile("src/server/init.server.luau")
    local handler = assert(source:match("Remotes%.BuyHideoutDeco%.OnServerEvent:Connect%(.-\nend%)"))
    local fn
    local part = {Position = roblox.Vector3.zero, Health = 100, IsA = function() return true end}
    local model = {FindFirstChild = function() return part end, FindFirstChildOfClass = function() return part end}
    p.Character = model
    luau.load(handler, {environment = {
        Players = players, eliminatedPlayers = {}, CoopService = {IsDowned = function() return false end},
        playerHideouts = {[p] = {Model = model}}, canPerformAction = function() return true end,
        HideoutDecoConfig = require("../src/shared/HideoutDecoConfig"), DataService = a,
        Remotes = {CurrentPhase = {Value = "LobbyPhase"}, HideoutDecoUpdated = {FireClient = noop},
            InventoryUpdated = {FireClient = noop}, BuyHideoutDeco = {OnServerEvent = {
                Connect = function(_,callback) fn = callback end}}},
    }})()
    db.errors = 3
    db.onWait = function()
        db.onWait = nil
        assert(a.CheckAndCompleteContract(p,"LootValue1500",1500))
    end
    fn(p,"ArmoredDoor")
    assert(db.errors == 0 and c.Value == 100500 and not a.GetHideoutDecos(p).ArmoredDoor)
    assert(a.TryAcquirePurchaseLock(p))
end)
test("release failure blocks rejoin until lease expiry", function()
    local db = {value = 77}
    local a,p,c = server(db,"A")
    local b,q,d = server(db,"B")
    assert(a.LoadPlayerData(p))
    db.pause, c.Value = true, 80
    local co = coroutine.create(function() return a.CloseProfiles({p},25) end)
    db.step = true
    -- Pause the final save, then allow it to commit before the release request fails.
    local direct = coroutine.create(function() return a.SavePlayerData(p) end)
    assert(resume(direct) == "network")
    assert(resume(direct))
    db.step = false
    db.failAt = db.calls + 2
    assert(resume(co) == false and db.value.Cash == 80)
    assert(not b.LoadPlayerData(q))
    db.now = 181
    assert(b.LoadPlayerData(q) and d.Value == 80)
end)
for n = 1,3 do
    test("committed purchase survives "..n.." lost responses", function()
        local db = {value = 10000, stale = {Cash = 10000}}
        local a,p,c,_,buy = server(db,"A")
        assert(a.LoadPlayerData(p))
        db.lost = n
        buy(p,"Pockets")
        assert(c.Value == 9500 and a.GetUpgrades(p).Pockets == 1)
        a.RemovePlayer(p)
        assert(db.value.Cash == 9500 and db.value.Upgrades.Pockets == 1)
    end)
end
test("unverifiable purchase cannot be overwritten by removal", function()
    local db = {value = 10000}
    local a,p,_,_,buy = server(db,"A")
    assert(a.LoadPlayerData(p))
    db.lost, db.readError = 3, true
    buy(p,"Pockets")
    assert(p.kicked and not a.IsDataLoaded(p))
    a.RemovePlayer(p)
    assert(db.value.Cash == 9500 and db.value.Upgrades.Pockets == 1)
end)
for _, failed in {false,true} do
    test("contract during purchase + autosave, rollback="..tostring(failed), function()
        local db = {value = 10000}
        local a,p,c,threads,buy = server(db,"A")
        assert(a.LoadPlayerData(p))
        db.pause, db.errors = true, if failed then 3 else 0
        local purchase = coroutine.create(function() buy(p,"Pockets") end)
        assert(resume(purchase) == "network")
        local ok,reward = a.CheckAndCompleteContract(p,"LootValue1500",1500)
        assert(ok and reward == 500)
        local inconsistent = false
        db.onWait = function()
            db.onWait = nil
            resume(purchase)
            inconsistent = not failed and db.value.Contracts.Completed.LootValue1500 == true
        end
        resume(threads[1])
        assert(not inconsistent, "contract marked complete without corresponding credit")
        local expected = if failed then 10500 else 10000
        assert(c.Value == expected and db.value.Cash == expected, tostring(c.Value).."/"..tostring(db.value.Cash))
        assert(db.value.Contracts.Completed.LootValue1500 and not a.CheckAndCompleteContract(p,"LootValue1500",1500))
        assert(db.value.Upgrades.Pockets == (if failed then 0 else 1))
    end)
end
for _, takeover in {false,true} do
    test("uncertain read followed by delayed transform, takeover="..tostring(takeover), function()
        local db = {value = 10000}
        local a,p,_,_,buy = server(db,"A")
        assert(a.LoadPlayerData(p))
        db.deferCommit, db.readError = true,true
        buy(p,"Pockets")
        assert(p.kicked and not a.IsDataLoaded(p))
        a.RemovePlayer(p)
        db.deferCommit, db.readError = false,false
        assert(db.value.Cash == 10000)
        if takeover then
            db.now = 181
            local b,q,c = server(db,"B")
            assert(b.LoadPlayerData(q))
            c.Value = 11000
            assert(b.SavePlayerData(q))
        end
        local changed = db.late(copy(db.value))
        if changed then db.value = copy(changed) end
        if takeover then
            assert(not changed and db.value.Cash == 11000 and db.value._SessionLock.Token == "B")
        else
            assert(db.value.Cash == 9500 and db.value.Upgrades.Pockets == 1)
        end
    end)
end
print(count,"scenarios",failures,"failures")
assert(failures == 0)
