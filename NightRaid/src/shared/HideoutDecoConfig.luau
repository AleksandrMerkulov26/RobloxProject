--!strict
local HideoutDecoConfig = {}

export type DecoItem = {
    Id: string,
    NameKey: string,
    DescKey: string,
    Cost: number,
}

HideoutDecoConfig.Items = {
    {
        Id = "NeonSign",
        NameKey = "Deco_NeonSign_Name",
        DescKey = "Deco_NeonSign_Desc",
        Cost = 1000,
    },
    {
        Id = "TacticalMap",
        NameKey = "Deco_TacticalMap_Name",
        DescKey = "Deco_TacticalMap_Desc",
        Cost = 1500,
    },
    {
        Id = "ArmoredDoor",
        NameKey = "Deco_ArmoredDoor_Name",
        DescKey = "Deco_ArmoredDoor_Desc",
        Cost = 2500,
    },
    {
        Id = "GoldTrophyStand",
        NameKey = "Deco_GoldTrophyStand_Name",
        DescKey = "Deco_GoldTrophyStand_Desc",
        Cost = 5000,
    },
}

function HideoutDecoConfig.GetItem(id: string): DecoItem?
    for _, item in ipairs(HideoutDecoConfig.Items) do
        if item.Id == id then
            return item
        end
    end
    return nil
end

function HideoutDecoConfig.CanPurchase(playerCash: number, ownedDecos: { [string]: boolean }, decoId: string): (boolean, number)
    local item = HideoutDecoConfig.GetItem(decoId)
    if not item then
        return false, playerCash
    end
    if ownedDecos[decoId] == true then
        return false, playerCash
    end
    if type(playerCash) ~= "number" or playerCash ~= playerCash or playerCash < item.Cost then
        return false, playerCash
    end
    return true, playerCash - item.Cost
end

return HideoutDecoConfig
