-- Gas pumps (Config.Pumps): who uses which pump side, where its nozzle is and what its screen shows. The server is
-- the only one deciding; every client gets the list and draws screens, nozzles and hoses itself (cl_pumps.lua).
-- Money and paid state stay in sv_fuel.lua (FuelCost, SendFuelBill, Get / SetPaidFuel, OnFuelBillPaid).
--   Pump = { Key, Model, Coords, Side, Owner, Stage, Nozzle ('hand' | 'vehicle'), Vehicle (net id), Offset, Plate,
--            Fuel, Liters, Cost, Added, Duration, StartedAt, Elapsed }
--   Stage: welcome -> insert -> amount -> payment -> paying -> fueling -> done

local Pumps = {}

local function Round(V) return math.floor(V * 10 + 0.5) / 10 end
local function Dist(Source, C) return #(GetEntityCoords(GetPlayerPed(Source)) - C) end

local function Out(P)
    P.Elapsed = P.StartedAt and GetGameTimer() - P.StartedAt or nil -- clients run the progress on their own clock
    return P
end

local function Set(Key, P)
    Pumps[Key] = P
    TriggerClientEvent('fw-vehicles:Client:Pump:Set', -1, Key, P and Out(P))
end

local function Release(Key) if Pumps[Key] then Set(Key, nil) end end

local function MineOf(Source)
    for Key, P in pairs(Pumps) do
        if P.Owner == Source then return Key end
    end
end

local function Paid(P) -- litres already paid for this plate (old bills count as the whole amount)
    local V = GetPaidFuel(P.Plate)
    return V == true and P.Liters or tonumber(V)
end

local function StartFueling(P, Liters)
    P.Stage, P.Liters, P.Cost = 'fueling', Liters, FuelCost(Liters)
    P.Duration, P.StartedAt = math.ceil(Liters / Config.Pump.FuelPerSecond * 1000), GetGameTimer()
end

local Actions = {}

Actions.take = function(P)
    if P.Nozzle then return end
    P.Nozzle, P.Stage = 'hand', 'insert'
    return true
end

Actions.amount = function(P, Liters)
    if P.Stage ~= 'amount' then return end
    local Room = Round(100 - P.Fuel)
    P.Liters = Round(math.max(0, math.min(Room, tonumber(Liters) or Room)))
    P.Cost, P.Prepaid = FuelCost(P.Liters), Paid(P)
    return true
end

Actions.insert = function(P, A)
    if P.Nozzle ~= 'hand' or type(A) ~= 'table' or type(A.Offset) ~= 'table' then return end
    local Veh = NetworkGetEntityFromNetworkId(tonumber(A.Vehicle) or 0)
    if Veh == 0 or not DoesEntityExist(Veh) or GetEntityType(Veh) ~= 2 then return end
    if #(GetEntityCoords(Veh) - P.Coords) > Config.Pumps[P.Model].HoseLength + 3.0 then return end
    local O = A.Offset
    for _, K in ipairs({ 'x', 'y', 'z' }) do
        if type(O[K]) ~= 'number' or math.abs(O[K]) > 6.0 then return end
    end
    P.Nozzle, P.Vehicle, P.Offset, P.Plate = 'vehicle', A.Vehicle, { x = O.x, y = O.y, z = O.z }, GetVehicleNumberPlateText(Veh)
    P.Fuel, P.Stage, P.Added = Round(math.max(0, math.min(100, tonumber(A.Fuel) or 0))), 'amount', nil
    return Actions.amount(P) -- FULL to start with
end

Actions.remove = function(P)
    if P.Nozzle ~= 'vehicle' or P.Stage == 'fueling' or P.Stage == 'paying' then return end
    P.Nozzle, P.Vehicle, P.Offset, P.Plate, P.Stage = 'hand', nil, nil, nil, 'insert'
    return true
end

Actions['continue'] = function(P)
    if P.Stage ~= 'amount' or P.Liters < 1 then return end
    local Prepaid = Paid(P)
    if Prepaid and Prepaid >= 1 then StartFueling(P, math.min(P.Liters, Prepaid)) else P.Stage = 'payment' end
    return true
end

Actions.back = function(P)
    if P.Stage == 'payment' then P.Stage = 'amount' elseif P.Stage == 'paying' then P.Stage = 'payment' else return end
    return true
end

-- Target = citizenid to send the bill to (invoice), nil = yourself (self-service).
Actions.pay = function(P, Target, Source)
    if P.Stage ~= 'payment' then return end
    local Player = FW.Functions.GetPlayer(Source)
    Target = type(Target) == 'string' and Target ~= '' and Target or (Player and Player.PlayerData.citizenid)
    if not Target or not SendFuelBill(P.Plate, Target, P.Liters) then return false, 'nobody' end
    P.Stage = 'paying'
    return true
end

-- Stopped (or finished): what went in is taken off the paid litres, the rest stays paid for next time.
Actions.stop = function(P, Added)
    if P.Stage ~= 'fueling' then return end
    local Max = P.Liters * math.min(1, (GetGameTimer() - P.StartedAt) / P.Duration) + 0.5
    P.Added = Round(math.max(0, math.min(P.Liters, Max, tonumber(Added) or 0)))
    local Left = Round((Paid(P) or 0) - P.Added)
    SetPaidFuel(P.Plate, Left >= 1 and Left or false)
    P.Stage, P.StartedAt = 'done', nil
    return true
end

Actions.finished = function(P)
    if P.Stage ~= 'fueling' or GetGameTimer() - P.StartedAt < P.Duration - 2000 then return end
    return Actions.stop(P, P.Liters)
end

-- sv_fuel.lua PayBill: the bill for Plate is paid, the pump waiting for it starts.
function OnFuelBillPaid(Plate, Liters)
    for Key, P in pairs(Pumps) do
        if P.Plate == Plate and P.Stage == 'paying' then
            StartFueling(P, math.min(P.Liters, Liters))
            Set(Key, P)
        end
    end
end

FW.Functions.CreateCallback('fw-vehicles:Server:Pump:Claim', function(Source, Cb, Model, Coords, Side)
    local M = Config.Pumps[Model]
    if not M or type(Coords) ~= 'table' or not M.Sides[Side] then return Cb({ false, 'invalid' }) end
    local C = vector3(tonumber(Coords.x) or 0.0, tonumber(Coords.y) or 0.0, tonumber(Coords.z) or 0.0)
    if Dist(Source, C) > 4.0 then return Cb({ false, 'far' }) end

    local Key = ('%.1f:%.1f:%.1f:%d'):format(C.x, C.y, C.z, Side) -- pump id (its position) + side
    local P = Pumps[Key]
    if P then return Cb(P.Owner == Source and { Key } or { false, 'busy' }) end
    if MineOf(Source) then return Cb({ false, 'other' }) end
    Set(Key, { Key = Key, Model = Model, Coords = C, Side = Side, Owner = Source, Stage = 'welcome' })
    Cb({ Key })
end)

FW.Functions.CreateCallback('fw-vehicles:Server:Pump:Action', function(Source, Cb, Key, Name, Args)
    local P, Fn = Pumps[Key], Actions[Name]
    if not P or P.Owner ~= Source then return Cb({ false }) end
    if Name == 'return' then Release(Key) return Cb({ true }) end
    if not Fn then return Cb({ false }) end
    local Ok, Err = Fn(P, Args, Source)
    if Ok then Set(Key, P) end
    Cb({ Ok == true, Err })
end)

RegisterNetEvent('fw-vehicles:Server:Pump:Sync', function()
    local List = {}
    for Key, P in pairs(Pumps) do List[Key] = Out(P) end
    TriggerClientEvent('fw-vehicles:Client:Pump:Sync', source, List)
end)

-- A button / key press on the user's panel: players nearby see that button go down.
RegisterNetEvent('fw-vehicles:Server:Pump:Press', function(Key, Id)
    local P = Pumps[Key]
    if not P or P.Owner ~= source or type(Id) ~= 'string' or #Id > 8 then return end
    for _, Player in ipairs(GetPlayers()) do
        if Dist(tonumber(Player), P.Coords) < 50.0 then TriggerClientEvent('fw-vehicles:Client:Pump:Press', Player, Key, Id) end
    end
end)

AddEventHandler('playerDropped', function()
    local Key = MineOf(source)
    if Key then Release(Key) end
end)

-- Owner gone or far beyond the hose for ~6s (crashed, teleported): the nozzle goes back.
CreateThread(function()
    local Away = {}
    while true do
        Wait(2000)
        for Key, P in pairs(Pumps) do
            local Far = GetPlayerPed(P.Owner) == 0 or Dist(P.Owner, P.Coords) > Config.Pumps[P.Model].HoseLength + 4.0
            Away[Key] = Far and (Away[Key] or 0) + 1 or nil
            if (Away[Key] or 0) >= 3 then Away[Key] = nil Release(Key) end
        end
        for Key in pairs(Away) do
            if not Pumps[Key] then Away[Key] = nil end
        end
    end
end)
