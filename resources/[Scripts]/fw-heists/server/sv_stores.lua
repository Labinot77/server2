FW.Functions.CreateCallback("fw-heists:Server:Stores:GetRegisterState", function(Source, Cb, RegId)
    local Player = FW.Functions.GetPlayer(Source)
    if Player == nil then return end

    local Register = Config.Registers[RegId]
    Cb(Register.Busy or Register.Robbed)
end)

RegisterNetEvent("fw-heists:Server:SetRegisterState")
AddEventHandler("fw-heists:Server:SetRegisterState", function(Type, RegId, State)
    Config.Registers[RegId][Type] = State

    if Type == 'Robbed' and State then
        Citizen.SetTimeout((1000 * 60) * 30, function()
            Config.Registers[RegId]['Robbed'] = false
            Config.Registers[RegId]['Busy'] = false
        end)
    end
end)

RegisterNetEvent("fw-heists:Server:Stores:ReceiveReward")
AddEventHandler("fw-heists:Server:Stores:ReceiveReward", function(RegId)
    local Source = source
    local Player = FW.Functions.GetPlayer(Source)
    if Player == nil then return end

    if Config.Registers[RegId] == nil then return end
    if not Config.Registers[RegId].Robbed then return end
    if #(GetEntityCoords(GetPlayerPed(Source)) - Config.Registers[RegId].Coords) > 5.0 then return end

    local HasBuff = exports['fw-hud']:DoesPlayerHaveBuff(Source, 'Stores')
    Player.Functions.AddMoney('cash', HasBuff and math.random(100, 210) or math.random(80, 170), 'Store Robbery')
    if math.random(1, 100) > 45 and math.random(1, 100) < 80 then
        Player.Functions.AddItem('money-roll', HasBuff and math.random(2, 6) or math.random(1, 4), nil, nil, true)
    end

    if math.random() < 0.15 then -- 15% to get 2 EVD.
        Player.Functions.AddItem('heist-loot-usb', 1, false, nil, true)
    end
end)
