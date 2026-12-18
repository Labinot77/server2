RegisterNetEvent("fw-ui:Ready")
AddEventHandler("fw-ui:Ready", function()
    exports['PolyZone']:CreateBox(Config.Zones, {
        name = "banking_zone",
        IsMultiple = true,
    }, function(IsInside, Zone, Points)
        NearBank = IsInside
        if not NearBank then return end

        Citizen.CreateThread(function()
            exports['fw-ui']:ShowInteraction("[E] Bank")

            while NearBank do
                if IsControlJustPressed(0, 38) then
                    exports['fw-ui']:HideInteraction()
                    TriggerEvent('fw-financials:Client:OpenFinancial', true)
                end

                Citizen.Wait(4)
            end
            
            exports['fw-ui']:HideInteraction()
        end)
    end)
end)

  exports.interact:AddModelInteraction({
        modelData = {
            { model = 'prop_fleeca_atm', offset = vec3(0.0, 0.0, 1.0) },
            { model = 'prop_fleeca_atm_dui_01', offset = vec3(0.0, 0.0, 1.0) }, -- fw-dui screen copies (ATM in use)
            { model = 'prop_fleeca_atm_dui_02', offset = vec3(0.0, 0.0, 1.0) },
        },
        distance = 3.0,
        interactDst = 1.5,
        options = {
            {
                label = 'ATM',
                canInteract = function(entity) return not exports['fw-dui']:IsInUse(entity) and CanUseATM(entity) end, -- someone else on it / crowbar in hand / robbed
                action = function(entity, coords, args)
                    OpenATM(entity)
                end,
            },
        },
    })

    exports.interact:AddModelInteraction({
        modelData = {
            { model = 'prop_atm_01', offset = vec3(-0.05, -0.15, 1.1) },
            { model = 'prop_atm_01_dui_01', offset = vec3(-0.05, -0.15, 1.1) }, -- fw-dui screen copies (ATM in use)
            { model = 'prop_atm_01_dui_02', offset = vec3(-0.05, -0.15, 1.1) },
            { model = 'prop_atm_02', offset = vec3(-0.05, -0.15, 1.1) },
            { model = 'prop_atm_02_dui_01', offset = vec3(-0.05, -0.15, 1.1) },
            { model = 'prop_atm_02_dui_02', offset = vec3(-0.05, -0.15, 1.1) },
            { model = 'prop_atm_03', offset = vec3(0.0, -0.05, 1.0) },
            { model = 'prop_atm_03_dui_01', offset = vec3(0.0, -0.05, 1.0) },
            { model = 'prop_atm_03_dui_02', offset = vec3(0.0, -0.05, 1.0) },
        },
        distance = 3.0,
        interactDst = 1.5,
        options = {
            {
                label = 'ATM',
                canInteract = function(entity) return not exports['fw-dui']:IsInUse(entity) and CanUseATM(entity) end, -- someone else on it / crowbar in hand / robbed
                action = function(entity, coords, args)
                    OpenATM(entity)
                end,
            },
        },
    })