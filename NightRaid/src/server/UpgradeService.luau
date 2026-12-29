--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local LootLogic = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("LootLogic"))
local Remotes = require(script.Parent:WaitForChild("Remotes"))
local DataService = require(script.Parent:WaitForChild("DataService"))
local LoadoutService = require(script.Parent:WaitForChild("LoadoutService"))

local UpgradeService = {}

function UpgradeService.Init()
    Remotes.BuyUpgrade.OnServerEvent:Connect(function(player: Player, upgradeKey: any)
        if Remotes.CurrentPhase.Value ~= "LobbyPhase" then return end
        if type(upgradeKey) ~= "string" then return end
        if player.Parent == nil or not DataService.IsDataLoaded(player) then return end
        if not DataService.TryAcquirePurchaseLock(player) then return end

        local leaderstats = player:FindFirstChild("leaderstats")
        local cash = leaderstats and leaderstats:FindFirstChild("Cash") :: IntValue?
        if not cash then
            DataService.ReleasePurchaseLock(player)
            return
        end

        local upg = DataService.GetUpgrades(player)
        local currentLvl = (upg :: any)[upgradeKey] or 0
        local canBuy, newCash, newLvl = LootLogic.CanPurchaseUpgrade(cash.Value, upgradeKey, currentLvl)
        if canBuy then
            local previousCash = cash.Value
            local previousLevel = currentLvl

            cash.Value = newCash
            local upgDict: { [string]: any } = upg
            upgDict[upgradeKey] = newLvl
            DataService.SetUpgrades(player, upg)

            -- Keep the purchase lock until persistence and rollback are complete.
            if DataService.IsPersistenceAvailable(player) and not DataService.SavePlayerData(player, true) then
                cash.Value += previousCash - newCash
                upgDict[upgradeKey] = previousLevel
                DataService.SetUpgrades(player, upg)
                Remotes.InventoryUpdated:FireClient(
                    player,
                    {},
                    { Key = "SavePurchaseFailed" }
                )
                DataService.ReleasePurchaseLock(player)
                return
            end

            local curLoadout = LoadoutService.GetActiveLoadout(player)
            LoadoutService.ApplyLoadout(player, curLoadout)

            local upgradeConfig = LootLogic.UpgradesConfig[upgradeKey]
            local upgArg = if upgradeConfig.NameKey then { Key = upgradeConfig.NameKey } else upgradeConfig.Name
            Remotes.UpgradesUpdated:FireClient(player, upg, false)
            Remotes.InventoryUpdated:FireClient(
                player,
                {},
                { Key = "PurchasedUpgradeNotice", Args = { upgArg, newLvl } }
            )
        end

        DataService.ReleasePurchaseLock(player)
    end)
end

return UpgradeService
