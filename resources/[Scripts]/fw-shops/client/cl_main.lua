FW = FW or exports['fw-core']:GetCoreObject()

local IsOpen = false

local function Close()
    IsOpen = false
    SetNuiFocus(false, false)
    SendNUIMessage({ action = 'close' })
    FW.TriggerServer('fw-shops:Server:Close')
end

local function OpenShop(Name)
    if IsOpen then return end

    local Shop = FW.SendCallback('fw-shops:Server:Open', Name)
    if not Shop then return end

    IsOpen = true
    SetNuiFocus(true, true)
    SendNUIMessage({ action = 'open', shop = Shop, tax = Shop.tax, currency = Config.Currency })
end
exports('OpenShop', OpenShop)

RegisterNUICallback('close', function(_, Cb)
    Close()
    Cb('ok')
end)

RegisterNUICallback('checkout', function(Data, Cb)
    FW.TriggerServer('fw-shops:Server:Checkout', Data.cart, Data.method)
    Cb('ok')
end)

RegisterNetEvent('fw-shops:Client:Result', function(Success, Message)
    SendNUIMessage({ action = 'result', success = Success, message = Message })
end)

AddEventHandler('onResourceStop', function(Resource)
    if Resource == GetCurrentResourceName() and IsOpen then SetNuiFocus(false, false) end
end)
