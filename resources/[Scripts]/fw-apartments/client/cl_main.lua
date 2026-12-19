FW = exports['fw-core']:GetCoreObject()
MyApt = nil -- { Id, Label, Tower, Floor, Unit, Entry } from the server

local WantEnter, InsideApartment = false, false

local function Notify(Msg, Type) FW.Functions.Notify(Msg, Type or 'primary') end

local function RequestApartment()
    local Data = FW.Functions.GetPlayerData()
    if Data and Data.citizenid then TriggerServerEvent('fw-apartments:Server:Request') end
end

-- One PolyZone per unit. fw-menu asks this to hide "Place Garage" inside a unit.
Citizen.CreateThread(function()
    local Zones = {}
    for _, A in ipairs(Config.Apartments) do
        Zones[#Zones + 1] = PolyZone:Create(GetZonePoints(A), {
            name = A.Id, minZ = A.Origin.z + Config.Room.Floor - 0.3, maxZ = A.Origin.z + Config.Room.Ceiling,
        })
    end
    ComboZone:Create(Zones, { name = 'fw-apartments' }):onPlayerInOut(function(Inside) InsideApartment = Inside end)
end)

exports('IsInApartment', function() return InsideApartment end)

local function Teleport(C)
    local Ped = PlayerPedId()
    DoScreenFadeOut(250)
    while not IsScreenFadedOut() do Citizen.Wait(0) end
    FreezeEntityPosition(Ped, true)
    SetEntityCoords(Ped, C.x, C.y, C.z, false, false, false, false)
    SetEntityHeading(Ped, C.w or 0.0)
    local Timeout = GetGameTimer() + 6000
    while not HasCollisionLoadedAroundEntity(Ped) and GetGameTimer() < Timeout do
        RequestCollisionAtCoord(C.x, C.y, C.z)
        Citizen.Wait(100)
    end
    -- Wait for the apartment IPL/interior to stream in
    local Interior = GetInteriorAtCoords(C.x, C.y, C.z)
    if Interior ~= 0 then
        PinInteriorInMemory(Interior)
        while not IsInteriorReady(Interior) and GetGameTimer() < Timeout + 4000 do Citizen.Wait(100) end
    end
    Citizen.Wait(Config.LoadDelay or 1500)
    SetEntityCoords(Ped, C.x, C.y, C.z, false, false, false, false)
    FreezeEntityPosition(Ped, false)
    DoScreenFadeIn(500)
end

local function IsBlocked(Number)
    local Job = FW.Functions.GetPlayerData().job.name
    return exports['fw-cityhall']:IsLockdownActive('apartments-' .. tostring(Number)) and Job ~= 'police' and Job ~= 'judge'
end

local function GoHome()
    if not MyApt then
        WantEnter = true
        RequestApartment()
        return Notify('Waiting for an apartment..')
    end
    if IsBlocked(FW.Functions.GetPlayerData().metadata.apartmentid) then return Notify('You can\'t do this right now..', 'error') end
    Teleport(MyApt.Entry)
end

local function VisitApartment()
    local Result = exports['fw-ui']:CreateInput({ { Label = 'Apartment number', Icon = 'fas fa-hashtag', Name = 'Number', Type = 'number' } })
    local Number = Result and Result.Number
    if not Number or Number == '' then return end
    if IsBlocked(Number) then return Notify('You can\'t do this right now..', 'error') end
    local Found = FW.SendCallback('fw-apartments:Server:Find', Number)
    if not Found then return Notify('Nobody with that apartment number is home.', 'error') end
    Notify(('%s, %s floor %d.'):format(Found.Label, Config.Towers[Found.Tower].Label, Found.Floor))
    Teleport(Found.Outside)
end

-- // Server \\ --

RegisterNetEvent('fw-apartments:Client:Assigned', function(Info)
    MyApt = Info
    Notify(('Your apartment: %s (floor %d)'):format(Info.Label, Info.Floor), 'success')
    if WantEnter then WantEnter = false GoHome() end
end)

RegisterNetEvent('fw-apartments:Client:Released', function() MyApt = nil end)
RegisterNetEvent('fw-apartments:Client:Evict', function(Outside) Teleport(Outside) end)
RegisterNetEvent('FW:Client:OnPlayerLoaded', function() MyApt = nil SetTimeout(1000, RequestApartment) end)
RegisterNetEvent('FW:Client:OnPlayerUnload', function() MyApt, WantEnter = nil, false end)
AddEventHandler('onClientResourceStart', function(Res) if Res == GetCurrentResourceName() then RequestApartment() end end)

-- // Used by other resources (spawn selector, character creator) \\ --

RegisterNetEvent('fw-apartments:Client:EnterApartment', GoHome)
RegisterNetEvent('fw-apartment:Client:WakeUp', GoHome)
RegisterNetEvent('fw-apartments:Client:CreateCharacter', function()
    FreezeEntityPosition(PlayerPedId(), false)
    TriggerEvent('fw-clothes:Client:CreateCharacter')
end)

-- // Building: mailboxes, street door (the elevator is cl_elevator.lua) \\ --

RegisterNetEvent('fw-apartments:Client:GoHome', GoHome)
RegisterNetEvent('fw-apartments:Client:Visit', VisitApartment)
RegisterNetEvent('fw-apartments:Client:Street', function(Data) Teleport(GetTowerPoint(Data.Tower, Config.Building.Street, 1)) end)

local function OpenDirectory(Tower, Inside)
    local Items = {
        { Icon = 'house-user', Title = 'My apartment', Desc = MyApt and MyApt.Label or 'No apartment yet', Data = { Event = 'fw-apartments:Client:GoHome', Type = 'Client' } },
        { Icon = 'magnifying-glass', Title = 'Visit an apartment', Desc = 'By apartment number', Data = { Event = 'fw-apartments:Client:Visit', Type = 'Client' } },
    }
    if Inside then
        Items[#Items + 1] = { Icon = 'door-open', Title = 'Leave the building', Data = { Event = 'fw-apartments:Client:Street', Type = 'Client', Tower = Tower } }
    end
    FW.Functions.OpenMenu({ MainMenuItems = Items })
end

Citizen.CreateThread(function()
    for Tower in pairs(Config.Towers) do
        exports['interact']:AddInteraction({
            coords = GetTowerPoint(Tower, Config.Building.Directory, 1).xyz, distance = 4.0, interactDst = 1.5,
            options = { { label = 'Apartments', action = function() OpenDirectory(Tower, true) end } },
        })
        exports['interact']:AddInteraction({
            coords = GetTowerPoint(Tower, Config.Building.Street, 1).xyz, distance = 4.0, interactDst = 1.5,
            options = { { label = 'Apartments', action = function() OpenDirectory(Tower, false) end } },
        })
    end
end)

RegisterCommand('apartment', function()
    if not MyApt then return Notify('You don\'t have an apartment yet.', 'error') end
    Notify(('%s: %s, floor %d, unit %d'):format(MyApt.Label, Config.Towers[MyApt.Tower].Label, MyApt.Floor, MyApt.Unit))
end, false)
