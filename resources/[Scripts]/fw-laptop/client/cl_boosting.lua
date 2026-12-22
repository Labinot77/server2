-- Boosting app: every action goes to fw-boosting (server), which checks it and sends the new state back.
for _, Action in ipairs({ "GetState", "GetHistory", "OpenCard", "Start", "Cancel", "Decline", "Transfer", "Sell", "Unsell", "Buy" }) do
    RegisterNUICallback("Boosting/" .. Action, function(Data, Cb)
        Cb(FW.SendCallback("fw-boosting:Server:" .. Action, Data))
    end)
end

RegisterNetEvent("fw-boosting:Client:Update", function()
    if LaptopVisible then SendUIMessage("Boosting/Update") end
end)
