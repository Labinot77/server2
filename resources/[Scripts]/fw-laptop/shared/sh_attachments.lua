-- Shared so client and server read laptop attachments the same way.
local function IsWorking(Item, CreateDate)
    return exports['fw-inventory']:CalculateQuality(Item, CreateDate or 0) > 1
end

function GetLaptopGrants(Info)
    local Grants = {}
    for _, Attachment in pairs(Info and Info.Attachments or {}) do
        local Cfg = Config.Attachments[Attachment.Item]
        if Cfg and IsWorking(Attachment.Item, Attachment.CreateDate) then
            for Grant in pairs(Cfg.Grants) do Grants[Grant] = true end
        end
    end
    return Grants
end

-- VPN in the pockets, or attached to a laptop the player carries.
function InventoryHasVPN(Inventory)
    for _, Slot in pairs(Inventory or {}) do
        if Slot then
            local Cfg = Config.Attachments[Slot.Item]
            if Cfg and Cfg.Grants.VPN and IsWorking(Slot.Item, Slot.CreateDate) then return true end
            if Slot.Item == "laptop" and GetLaptopGrants(Slot.Info).VPN then return true end
        end
    end
    return false
end
