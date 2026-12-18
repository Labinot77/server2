-- Tracks which units are free. A loading player gets a random free unit; leaving / crashing frees it.
-- The unit is a fw-housing virtual house while it's yours: Decorate (F1), tablet, crates. Furniture is saved per
-- character in unit coordinates, so it comes back in whatever unit you get next time.
FW = exports['fw-core']:GetCoreObject()

local Occupant = {} -- [AptId] = { Source, Cid }
local BySource = {} -- [Source] = AptId
local Loading = {}  -- [Source] = true while the character's furniture is read

local function Notify(Src, Msg, Type) TriggerClientEvent('FW:Notify', Src, Msg, Type or 'primary') end
local function T(V) return { x = V.x, y = V.y, z = V.z } end

-- // Door: locked, owner + keyholders (with Doors access) can open it \\ --

local function SetDoor(A, House, Lock)
    if GetResourceState('fw-doors') ~= 'started' then return end
    local Cids = {}
    if House then
        Cids[1] = House.Owner
        for _, K in ipairs(House.Keyholders or {}) do
            local Access = House.MloData and House.MloData.Access and House.MloData.Access[K]
            if K ~= House.Owner and (not Access or Access.Doors ~= false) then Cids[#Cids + 1] = K end
        end
    end
    exports['fw-doors']:SetRuntimeDoor({ Info = A.DoorInfo, Model = '3dp_apt_door_01', Coords = A.Door, CitizenIds = Cids, Locked = true })
    if Lock then exports['fw-doors']:SetDoorLocked(A.DoorInfo, true) end
end

-- // fw-housing \\ --

local function RegisterDefs()
    local Defs = {}
    for _, A in ipairs(Config.Apartments) do
        Defs[A.Id] = {
            Label = A.Label, Price = 0, Class = 0, Spawn = A.Entry,
            Zone = { points = GetZonePoints(A), minZ = A.Origin.z + Config.Room.Floor - 0.3, maxZ = A.Origin.z + Config.Room.Ceiling },
            -- wall colour: the room's plaster + the shell's unit walls (their own texture, hallways untouched)
            Surfaces = { Txd = '3dp_apt_txd', Walls = { '3dp_apt_plaster02_d', '3dp_apt_unit_wall' } },
            Stash = Config.Stash, MaxDecorations = Config.MaxDecorations, -- one safe; the tablet is furniture (cl_tablet.lua)
        }
    end
    exports['fw-housing']:RegisterVirtualMlos(Defs)
end

local function ApplyHouse(A, Cid, Data)
    local Decor = {}
    for _, D in ipairs(Data.Furniture) do
        Decor[#Decor + 1] = {
            Id = D.Id, Model = D.Model, Type = D.Type, Wall = D.Wall, Tint = D.Tint,
            Coords = T(ToWorld(A.Origin, D.Coords)), Rot = T(RotToWorld(A.Origin, D.Rot)),
        }
    end
    local House = {
        Mlo = A.Id, Owner = Cid, Keyholders = Data.Keyholders, Name = 'apt-' .. Cid, Label = A.Label,
        Coords = A.Entry, Decorations = Decor, MloData = Data.MloData,
    }
    exports['fw-housing']:SetVirtualHouse(A.HouseId, House)
    SetDoor(A, House, true)
end

-- Decorate save / tablet change: store it for the character, in unit coordinates.
AddEventHandler('fw-housing:Server:VirtualSaved', function(HouseId, House)
    local A = GetApartmentByHouseId(HouseId)
    local O = A and Occupant[A.Id]
    if not O or House.Owner ~= O.Cid or House.Mlo ~= A.Id then return end

    local Furniture = {}
    for _, D in ipairs(House.Decorations or {}) do
        Furniture[#Furniture + 1] = {
            Id = D.Id, Model = D.Model, Type = D.Type, Wall = D.Wall, Tint = D.Tint,
            Coords = ToLocal(A.Origin, D.Coords), Rot = RotToLocal(A.Origin, D.Rot),
        }
    end
    SetDoor(A, House) -- keyholders may have changed
    if not DB.Save(O.Cid, Furniture, House.Keyholders or { O.Cid }, House.MloData or {}) then
        Notify(O.Source, 'Your apartment could not be saved, try again.', 'error')
    end
end)

-- The unit's first tablet: the owner's client works out the upright spot by the door (it needs the model's size),
-- we check it and add it as furniture, saved like any other.
RegisterNetEvent('fw-apartments:Server:Tablet:Default', function(C, R)
    local Src = source
    local A = Apartments[BySource[Src] or '']
    local O = A and Occupant[A.Id]
    if not O or O.Source ~= Src or type(C) ~= 'table' or type(R) ~= 'table' then return end
    local Coords, Rot = vector3(tonumber(C.x) or 0, tonumber(C.y) or 0, tonumber(C.z) or 0), vector3(tonumber(R.x) or 0, tonumber(R.y) or 0, tonumber(R.z) or 0)
    if #(Coords - ToWorld(A.Origin, Config.Tablet.Wall)) > 1.0 then return end
    local House = exports['fw-housing']:GetVirtualHouse(A.HouseId)
    if not House or House.Owner ~= O.Cid then return end
    for _, D in ipairs(House.Decorations or {}) do
        if D.Model == Config.Tablet.Model then return end
    end
    House.Decorations[#House.Decorations + 1] = { Model = Config.Tablet.Model, Type = 'furniture', Coords = T(Coords), Rot = T(Rot) }
    exports['fw-housing']:SetVirtualHouse(A.HouseId, House)
    TriggerEvent('fw-housing:Server:VirtualSaved', A.HouseId, exports['fw-housing']:GetVirtualHouse(A.HouseId))
end)

-- // Assign / release \\ --

local function SendAssignment(Src, A)
    TriggerClientEvent('fw-apartments:Client:Assigned', Src, { Id = A.Id, Label = A.Label, Tower = A.Tower, Floor = A.Floor, Unit = A.Unit, Entry = A.Entry })
end

local function Release(Src)
    local AptId = BySource[Src]
    if not AptId then return end
    local A = Apartments[AptId]
    BySource[Src], Occupant[AptId] = nil, nil
    exports['fw-housing']:SetVirtualHouse(A.HouseId, nil) -- furniture despawns for everyone
    SetDoor(A, nil, true)
    for _, P in ipairs(GetPlayers()) do -- nobody stays locked inside
        P = tonumber(P)
        if IsInApartment(A, GetEntityCoords(GetPlayerPed(P))) then TriggerClientEvent('fw-apartments:Client:Evict', P, A.Outside) end
    end
    if GetPlayerName(Src) then TriggerClientEvent('fw-apartments:Client:Released', Src) end
end

local function Assign(Src, Cid)
    Loading[Src] = true
    local Data = DB.Load(Cid)
    Loading[Src] = nil
    local Player = FW.Functions.GetPlayer(Src)
    if not Player or Player.PlayerData.citizenid ~= Cid or BySource[Src] then return end
    if not Data then return Notify(Src, 'Your apartment could not be loaded.', 'error') end

    local Free = {}
    for _, A in ipairs(Config.Apartments) do
        if not Occupant[A.Id] then Free[#Free + 1] = A end
    end
    if #Free == 0 then return Notify(Src, 'Every apartment is taken right now.', 'error') end

    local A = Free[math.random(#Free)]
    Occupant[A.Id], BySource[Src] = { Source = Src, Cid = Cid }, A.Id
    ApplyHouse(A, Cid, Data)
    SendAssignment(Src, A)
end

-- Sent by the client when its character is loaded (and when this resource starts).
RegisterNetEvent('fw-apartments:Server:Request', function()
    local Src = source
    local Player = FW.Functions.GetPlayer(Src)
    if not Player or Loading[Src] then return end
    local Cid, AptId = Player.PlayerData.citizenid, BySource[Src]
    if AptId and Occupant[AptId].Cid == Cid then return SendAssignment(Src, Apartments[AptId]) end
    Release(Src) -- switched character
    Assign(Src, Cid)
end)

AddEventHandler('playerDropped', function() Release(source) end) -- leaving and crashing (timeout) both end here

-- Sleep / logout to the character selector (fw-housing wardrobes use this).
RegisterNetEvent('fw-apartments:Server:Logout', function()
    local Src = source
    if not FW.Functions.GetPlayer(Src) then return end
    Release(Src)
    TriggerClientEvent('fw-radio:onRadioDrop', Src)
    FW.Player.Logout(Src)
    Citizen.Wait(500)
    TriggerClientEvent('fw-characters:Client:ShowSelector', Src)
end)

-- Visitors: the unit of a resident, by apartment number (metadata.apartmentid).
FW.Functions.CreateCallback('fw-apartments:Server:Find', function(Src, Cb, Number)
    for AptId, O in pairs(Occupant) do
        local P = FW.Functions.GetPlayer(O.Source)
        if P and tostring(P.PlayerData.metadata.apartmentid) == tostring(Number) then
            local A = Apartments[AptId]
            return Cb({ Label = A.Label, Outside = A.Outside, Tower = A.Tower, Floor = A.Floor })
        end
    end
    Cb(false)
end)

FW.Commands.Add('aptstatus', 'Apartments: total / occupied / available', {}, false, function(Src)
    local Used = 0
    for _ in pairs(Occupant) do Used = Used + 1 end
    TriggerClientEvent('chatMessage', Src, 'APARTMENTS', 'warning',
        ('Total Apartments: %d | Occupied: %d | Available: %d'):format(#Config.Apartments, Used, #Config.Apartments - Used))
end, 'admin')

-- // Startup, and fw-housing / fw-doors restarts \\ --

local function Restore()
    for _, A in ipairs(Config.Apartments) do
        local O = Occupant[A.Id]
        local Data = O and DB.Load(O.Cid)
        if Data and Occupant[A.Id] == O then ApplyHouse(A, O.Cid, Data) else SetDoor(A, nil, true) end
    end
end

Citizen.CreateThread(function()
    DB.Init()
    while GetResourceState('fw-housing') ~= 'started' or GetResourceState('fw-doors') ~= 'started' do Citizen.Wait(500) end
    Citizen.Wait(2000)
    RegisterDefs()
    Restore()
end)

AddEventHandler('onResourceStart', function(Res)
    if Res == 'fw-housing' then SetTimeout(3000, function() RegisterDefs() Restore() end)
    elseif Res == 'fw-doors' then SetTimeout(1500, Restore) end
end)
