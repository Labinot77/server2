FW = exports['fw-core']:GetCoreObject()
LoggedIn = false

DispatchOpen = false
PlayerJob, Alerts, Calls = {}, {}, {}
Units = { Police = {}, EMS = {}, DOC = {} }
MdwOpen = false

RegisterNetEvent('FW:Client:OnPlayerLoaded')
AddEventHandler('FW:Client:OnPlayerLoaded', function()
    PlayerJob = FW.Functions.GetPlayerData().job
    LoggedIn = true

    Alerts = FW.SendCallback("fw-mdw:Client:GetAlerts")
    Calls = FW.SendCallback("fw-mdw:Client:GetCalls")
    Units = FW.SendCallback("fw-mdw:Client:GetUnits")

    exports['fw-ui']:SendUIMessage("Dispatch", "SetAlerts", {Calls = Calls, Alerts = Alerts})
    exports['fw-ui']:SendUIMessage("Dispatch", "SetUnits", Units)
end)

RegisterNetEvent('FW:Client:OnPlayerUnload')
AddEventHandler('FW:Client:OnPlayerUnload', function()
    LoggedIn = false
    TriggerServerEvent("fw-mdw:Server:PlayerDisconnect")
end)

RegisterNetEvent('FW:Client:OnJobUpdate')
AddEventHandler('FW:Client:OnJobUpdate', function(JobInfo)
    PlayerJob = FW.Functions.GetPlayerData().job
end)
RegisterNetEvent("FW:Client:SetDuty")
AddEventHandler("FW:Client:SetDuty", function()
    Citizen.SetTimeout(100, function()
        local PlayerData = FW.Functions.GetPlayerData()
        PlayerJob = PlayerData.job
    end)
end)

-- Code
local InsidePublicRecords = false

Citizen.CreateThread(function()
    exports['PolyZone']:CreateBox({
        center = vector3(-552.69, -194.2, 38.22),
        length = 1.4,
        width = 1.0,
    }, {
        name = "mdw_public_records",
        heading = 30,
        minZ = 37.22,
        maxZ = 39.42,
        IsMultiple = false,
        debugPoly = false,
    }, function(IsInside)
        InsidePublicRecords = IsInside
        if not IsInside then
            exports['fw-ui']:HideInteraction()
            return
        end

        exports['fw-ui']:ShowInteraction("[E] Openbare Databank")
        Citizen.CreateThread(function()
            while InsidePublicRecords do
                if IsControlJustReleased(0, 38) then
                    exports['fw-ui']:HideInteraction()
                    TriggerEvent('fw-mdw:Client:OpenMDW', true, 'pd')
                end

                Citizen.Wait(4)
            end
        end)
    end)
end)
