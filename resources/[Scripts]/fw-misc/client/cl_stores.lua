local function OpenStore(Store)
    if GetResourceState('fw-shops') == 'started' then
        exports['fw-shops']:OpenShop(Store)
    else
        FW.TriggerServer('fw-inventory:Server:OpenInventory', 'Store', Store)
    end
end

local function UseStore(Store)
    if not exports['fw-inventory']:CanOpenInventory() then
        return
    end

    if Store == 'DigitalDen' then
        local ClockedInEmployees = FW.SendCallback("fw-businesses:Server:GetClockedInEmployees", "Digital Den")
        if #ClockedInEmployees < 1 then
            exports['fw-shops']:OpenShop(Store)
        else
            FW.Functions.Notify("Spreek een van onze andere medewerkers aan..", "error")
        end
    elseif Store == 'DigitalDean' then
        local ClockedInEmployees = FW.SendCallback("fw-businesses:Server:GetClockedInEmployees", "Digital Dean")
        if #ClockedInEmployees < 1 then
            exports['fw-shops']:OpenShop("DigitalDen")
        else
            FW.Functions.Notify("Spreek een van onze andere medewerkers aan..", "error")
        end
    elseif Store == 'Locksmith' then
        local IsMechanicOnline = FW.SendCallback("fw-bennys:Server:IsMechanicOnline")
        if IsMechanicOnline then
            return FW.Functions.Notify("De locksmith is gesloten.. Ga langs een voertuigreparatie bedrijf..", "error")
        end

        exports['fw-shops']:OpenShop(Store)
    elseif Store == 'Weed' then
        local PlayerData = FW.Functions.GetPlayerData()
        if PlayerData.job.name == 'police' then return FW.Functions.Notify("Ik praat niet met de wouten..", "error") end

        local Time = exports['fw-sync']:GetCurrentTime()
        if (Time.Hour >= 20 and Time.Hour <= 23) or (Time.Hour >= 0 and Time.Hour <= 6) then
            exports['fw-shops']:OpenShop(Store)
        else
            FW.Functions.Notify("Kom later terug, ik heb nu niks voor je..", "error")
        end
    else
        OpenStore(Store)
    end
end

-- Shop peds: spawned while a player is near, the shop opens with the interact resource.
local SPAWN_DISTANCE = 50.0

local function AddStoreInteraction(Data)
    if GetResourceState('interact') ~= 'started' then return end
    Data.Interaction = exports['interact']:AddLocalEntityInteraction({
        entity = Data.Entity, offset = vector3(0.0, 0.0, 0.25), distance = 6.0, interactDst = 2.0,
        options = { { label = 'Open shop', action = function() Citizen.CreateThread(function() UseStore(Data.Store) end) end } },
    })
end

local function SpawnStorePed(Data)
    local Model = GetHashKey(Data.Ped)
    exports['fw-assets']:RequestModelHash(Data.Ped)
    Data.Entity = CreatePed(4, Model, Data.Coords.x, Data.Coords.y, Data.Coords.z, Data.Coords.w, false, true)
    SetModelAsNoLongerNeeded(Model)
    FreezeEntityPosition(Data.Entity, true)
    SetEntityInvincible(Data.Entity, true)
    SetPedDefaultComponentVariation(Data.Entity)
    SetBlockingOfNonTemporaryEvents(Data.Entity, true)
    TaskStartScenarioInPlace(Data.Entity, 'WORLD_HUMAN_STAND_MOBILE', 0, true)
    AddStoreInteraction(Data)
end

local function RemoveStorePed(Data)
    if Data.Interaction and GetResourceState('interact') == 'started' then exports['interact']:RemoveInteraction(Data.Interaction) end
    DeletePed(Data.Entity)
    Data.Entity, Data.Interaction = nil, nil
end

Citizen.CreateThread(function()
    while true do
        local Coords = GetEntityCoords(PlayerPedId())
        for _, Data in ipairs(Config.Stores) do
            local Near = #(Coords - Data.Coords.xyz) < SPAWN_DISTANCE
            if Near and not Data.Entity then
                SpawnStorePed(Data)
            elseif Data.Entity and not Near then
                RemoveStorePed(Data)
            end
        end
        Citizen.Wait(1500)
    end
end)

AddEventHandler('onClientResourceStart', function(Resource)
    if Resource ~= 'interact' then return end
    for _, Data in ipairs(Config.Stores) do
        if Data.Entity then AddStoreInteraction(Data) end
    end
end)

AddEventHandler('onResourceStop', function(Resource)
    if Resource ~= GetCurrentResourceName() then return end
    for _, Data in ipairs(Config.Stores) do
        if Data.Entity then RemoveStorePed(Data) end
    end
end)
