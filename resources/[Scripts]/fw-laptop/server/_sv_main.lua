FW = exports['fw-core']:GetCoreObject()

FW.Functions.CreateUsableItem("laptop", function(Source, Item)
    local Player = FW.Functions.GetPlayer(Source)
	if Player.Functions.GetItemBySlot(Item.Slot) ~= nil then
        TriggerClientEvent('fw-laptop:Client:Open', Source, "Crime", Item.Slot)
    end
end)

exports("HasVPN", function(Source)
    local Player = FW.Functions.GetPlayer(Source)
    return Player ~= nil and InventoryHasVPN(Player.PlayerData.inventory)
end)