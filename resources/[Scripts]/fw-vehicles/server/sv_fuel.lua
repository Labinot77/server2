local VehicleFuel = {}

RegisterNetEvent("fw-vehicles:Server:FuelHelicopter")
AddEventHandler("fw-vehicles:Server:FuelHelicopter", function(Data, NetId)
    local Source = source
    local Player = FW.Functions.GetPlayer(Source)
    if Player == nil then return end

-- todo: calculate based on fuel level
    -- local Price = math.random(1000, 7500)

    local Fuel = GetVehicleMeta(NetId, 'Fuel')
    local Price = FW.Shared.CalculateTax("Gas", math.ceil((100 - Fuel) * Config.FuelPrice * 2))

    TriggerClientEvent("fw-phone:Client:Notification", Player.PlayerData.source, "fuel-aircraft-" .. Player.PlayerData.citizenid, "fas fa-gas-pump", { "white", "rgb(38, 50, 56)" }, "Zakelijke Facturatie", exports['fw-businesses']:NumberWithCommas(tonumber(Price)) .. " incl. tax", false, true, "fw-vehicles:Server:AcceptHeliFuelCharge", "fw-phone:Client:RemoveNotificationById", { Id = "fuel-aircraft-" .. Player.PlayerData.citizenid, Amount = Price, NetId = NetId })
end)

RegisterNetEvent('fw-vehicles:Server:AcceptHeliFuelCharge')
AddEventHandler('fw-vehicles:Server:AcceptHeliFuelCharge', function(Data)
    local Source = source
    local Player = FW.Functions.GetPlayer(Source)
    if Player == nil then return end

    if exports['fw-financials']:RemoveMoneyFromAccount('1001', '1', Player.PlayerData.charinfo.account, Data.Amount, 'PURCHASE', 'Vliegvaartuig Benzine', false) then
        TriggerClientEvent('fw-phone:Client:UpdateNotification', Source, Data.Id, true, true, false, "Payment Completed!", true)
        TriggerClientEvent("fw-vehicles:Client:Fuel:StartRefuel", Source, {Liters = 100})
    else
        TriggerClientEvent('fw-phone:Client:UpdateNotification', Source, Data.Id, true, true, false, "Payment Refused!", true)
    end
end)

-- What Liters cost incl. BTW (the bill's amount). Also used by the pump screens' totals (sv_pumps.lua).
function FuelCost(Liters)
    return (Liters * Config.FuelPrice) * 1.17
end

-- Bill on Target's phone (citizenid). Returns false when that player isn't online.
function SendFuelBill(Plate, Target, Liters)
    local Player = FW.Functions.GetPlayerByCitizenId(Target)
    if Player == nil then return false end

    local Price = FuelCost(Liters)
    TriggerClientEvent("fw-phone:Client:Notification", Player.PlayerData.source, "fuel-bill-" .. Player.PlayerData.citizenid, "fas fa-gas-pump", { "white", "rgb(38, 50, 56)" }, "Tankstation", exports['fw-businesses']:NumberWithCommas(tonumber(Price)) .. " incl. BTW", false, true, "fw-vehicles:Server:Fuel:PayBill", "fw-phone:Client:RemoveNotificationById", { Id = "fuel-bill-" .. Player.PlayerData.citizenid, Amount = Price, Plate = Plate, Liters = Liters })
    return true
end

RegisterNetEvent("fw-vehicles:Server:Fuel:SendBill")
AddEventHandler("fw-vehicles:Server:Fuel:SendBill", SendFuelBill)

RegisterNetEvent("fw-vehicles:Server:Fuel:PayBill")
AddEventHandler("fw-vehicles:Server:Fuel:PayBill", function(Data)
    local Source = source
    local Player = FW.Functions.GetPlayer(Source)
    if Player == nil then return end

    if exports['fw-financials']:RemoveMoneyFromAccount('1001', '1', Player.PlayerData.charinfo.account, Data.Amount, 'PURCHASE', math.ceil(Data.Liters) .. ' liter aan brandstof gekocht.', false) then
        TriggerClientEvent('fw-phone:Client:UpdateNotification', Source, Data.Id, true, true, false, "Transactie Voltooid!", true)
        VehicleFuel[Data.Plate] = Data.Liters -- paid litres (truthy: IsBillPaid callers keep working)
        OnFuelBillPaid(Data.Plate, Data.Liters) -- a pump waiting for this bill starts fueling (sv_pumps.lua)

        local _, Deduction = FW.Shared.DeductTax("Gas", Data.Amount)
        exports['fw-financials']:AddMoneyToAccount('1001', "1", "1", Deduction, 'TAX', 'Betaling benzinepomp ' .. Data.Plate .. " (" .. math.ceil(Data.Liters) .. " liter)") -- Tax to the state
    else
        TriggerClientEvent('fw-phone:Client:UpdateNotification', Source, Data.Id, true, true, false, "Transactie Geweigerd!", true)
    end
end)

RegisterNetEvent("fw-vehicles:Server:Fuel:SetPaidState")
AddEventHandler("fw-vehicles:Server:Fuel:SetPaidState", function(Plate)
    VehicleFuel[Plate] = false
end)

FW.Functions.CreateCallback("fw-vehicles:Server:Fuel:IsBillPaid", function(Source, Cb, Plate)
    Cb(VehicleFuel[Plate])
end)

-- Paid litres for a plate (number), nil / false = nothing paid. Set = what's left after a stopped / finished fill.
function GetPaidFuel(Plate) return VehicleFuel[Plate] end
function SetPaidFuel(Plate, Liters) VehicleFuel[Plate] = Liters end