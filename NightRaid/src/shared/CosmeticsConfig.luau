--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Locale = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Locale"))

local CosmeticsConfig = {}

export type CosmeticItem = {
    Id: string,
    NameKey: string,
    DescKey: string,
    Name: string,
    Category: "Mask" | "Grapple",
    Cost: number,
    Description: string,
    Color: Color3?,
    NeonColor: Color3?,
}

CosmeticsConfig.Items = {
    -- Маски
    {
        Id = "Balaclava",
        NameKey = "Cosmetic_Balaclava_Name",
        DescKey = "Cosmetic_Balaclava_Desc",
        Name = Locale.Get("Cosmetic_Balaclava_Name"),
        Category = "Mask",
        Cost = 500,
        Description = Locale.Get("Cosmetic_Balaclava_Desc"),
        Color = Color3.fromRGB(25, 25, 30),
    },
    {
        Id = "OniCyber",
        NameKey = "Cosmetic_OniCyber_Name",
        DescKey = "Cosmetic_OniCyber_Desc",
        Name = Locale.Get("Cosmetic_OniCyber_Name"),
        Category = "Mask",
        Cost = 1500,
        Description = Locale.Get("Cosmetic_OniCyber_Desc"),
        Color = Color3.fromRGB(40, 20, 20),
        NeonColor = Color3.fromRGB(255, 40, 40),
    },
    {
        Id = "NightVision",
        NameKey = "Cosmetic_NightVision_Name",
        DescKey = "Cosmetic_NightVision_Desc",
        Name = Locale.Get("Cosmetic_NightVision_Name"),
        Category = "Mask",
        Cost = 2800,
        Description = Locale.Get("Cosmetic_NightVision_Desc"),
        Color = Color3.fromRGB(35, 40, 45),
        NeonColor = Color3.fromRGB(50, 255, 120),
    },
    {
        Id = "GoldHeist",
        NameKey = "Cosmetic_GoldHeist_Name",
        DescKey = "Cosmetic_GoldHeist_Desc",
        Name = Locale.Get("Cosmetic_GoldHeist_Name"),
        Category = "Mask",
        Cost = 6000,
        Description = Locale.Get("Cosmetic_GoldHeist_Desc"),
        Color = Color3.fromRGB(255, 205, 35),
        NeonColor = Color3.fromRGB(255, 235, 120),
    },

    -- Скины на кошку-крюк
    {
        Id = "NeonGrapple",
        NameKey = "Cosmetic_NeonGrapple_Name",
        DescKey = "Cosmetic_NeonGrapple_Desc",
        Name = Locale.Get("Cosmetic_NeonGrapple_Name"),
        Category = "Grapple",
        Cost = 1200,
        Description = Locale.Get("Cosmetic_NeonGrapple_Desc"),
        NeonColor = Color3.fromRGB(0, 255, 230),
    },
    {
        Id = "GoldChain",
        NameKey = "Cosmetic_GoldChain_Name",
        DescKey = "Cosmetic_GoldChain_Desc",
        Name = Locale.Get("Cosmetic_GoldChain_Name"),
        Category = "Grapple",
        Cost = 4500,
        Description = Locale.Get("Cosmetic_GoldChain_Desc"),
        Color = Color3.fromRGB(255, 215, 0),
        NeonColor = Color3.fromRGB(255, 230, 80),
    },
}

function CosmeticsConfig.GetItem(id: string): CosmeticItem?
    for _, item in ipairs(CosmeticsConfig.Items) do
        if item.Id == id then
            return item
        end
    end
    return nil
end

return CosmeticsConfig
