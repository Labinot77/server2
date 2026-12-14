-- Lab network: cables between machine sockets (Obj.Data.Links[socket] = { Id, Socket } on both ends), what is
-- powered / controlled / heated through them, and plugging cables in socket by socket.
-- Processing: sv_lab_process.lua. Machine actions: sv_lab_actions.lua.
LabNet = { Holding = {} } -- Holding[src] = { Id, Socket, Kind }
local Cfg = Config.Lab
local MACHINES = { reactor = true, refiner = true, heater = true, collector = true, controller = true, generator = true }

-- ── Graph: the control unit is the hub, everything else is plugged straight into it ──

-- Machine (and its socket) on the other end of a socket's cable.
function LabNet.Other(Obj, Socket)
    local L = Obj.Data.Links and Obj.Data.Links[Socket]
    local O = L and Placeables.Get(L.Id)
    return O, O and L.Socket
end

-- The control unit a machine is plugged into (a control unit is its own hub).
function LabNet.Hub(Obj)
    if Obj.Type == 'controller' then return Obj end
    for S in pairs(Obj.Data.Links or {}) do
        local H = LabNet.Other(Obj, S)
        if H and H.Type == 'controller' then return H end
    end
end

-- Everything plugged into a control unit (generator included).
function LabNet.Members(Hub)
    local List = {}
    for S in pairs(Hub.Data.Links or {}) do
        local M = LabNet.Other(Hub, S)
        if M then List[#List + 1] = M end
    end
    return List
end

-- The whole lab an object belongs to (hub first), or just the object when it isn't plugged in.
function LabNet.Component(Obj)
    local Hub = LabNet.Hub(Obj)
    if not Hub then return { Obj } end
    local List = { Hub }
    for _, M in ipairs(LabNet.Members(Hub)) do List[#List + 1] = M end
    return List
end

-- First machine of a type in the lab matching Filter.
function LabNet.Find(Hub, Type, Filter)
    for _, M in ipairs(LabNet.Members(Hub)) do
        if M.Type == Type and (not Filter or Filter(M)) then return M end
    end
end

-- ── Power + heat ───────────────────────────────────────────────────────────

function LabNet.Powered(Obj)
    if Obj.Type == 'generator' then return Obj.Data.Running and Obj.Data.Fuel > 0 end
    local Hub = LabNet.Hub(Obj)
    if not Hub or not Hub.Data.MainOn then return false end
    local Gen = LabNet.Other(Hub, 'power_in')
    return Gen ~= nil and Gen.Type == 'generator' and LabNet.Powered(Gen)
end

-- Hottest switched-on heater in the reactor's lab, or nil.
function LabNet.HeatTemp(Obj)
    local Hub, Best = LabNet.Hub(Obj), nil
    if not Hub then return end
    for _, M in ipairs(LabNet.Members(Hub)) do
        if M.Type == 'heater' and M.Data.Output and (not Best or M.Data.Output > Best) then Best = M.Data.Output end
    end
    return Best
end

-- Machines drawing power from a generator.
function LabNet.Load(Gen)
    local Hub = LabNet.Other(Gen, 'power_out_1')
    if not Hub or not LabNet.Powered(Hub) then return 0 end
    local N = 1
    for _, M in ipairs(LabNet.Members(Hub)) do if M.Type ~= 'generator' and M.Type ~= 'collector' then N = N + 1 end end
    return N
end

-- ── Client view + sync ─────────────────────────────────────────────────────

local function Round(V, D) return V and math.floor(V * D + 0.5) / D end

-- Data for clients: the machine's own data + what the network gives it (rounded so ticks only sync real changes).
local function Public(Obj)
    local D, P = Obj.Data, {}
    for K, V in pairs(D) do if K ~= 'Since' and K ~= 'DriftNext' then P[K] = V end end
    P.Powered, P.Hub = LabNet.Powered(Obj), LabNet.Hub(Obj) and LabNet.Hub(Obj).Id or false
    P.HeatTemp = Round(LabNet.HeatTemp(Obj), 1)
    P.Temp, P.Pressure, P.Fuel, P.Output = Round(D.Temp, 1), Round(D.Pressure, 10), Round(D.Fuel, 10), Round(D.Output, 1)
    if D.Batch then
        P.Batch = {}
        for K, V in pairs(D.Batch) do P.Batch[K] = V end
        P.Batch.Work, P.Batch.Quality, P.Batch.Settle = Round(D.Batch.Work, 1), Round(D.Batch.Quality, 10), Round(D.Batch.Settle, 1)
    end
    if Obj.Type == 'generator' then P.Load = LabNet.Load(Obj) end
    return P
end

-- Sync a machine only when what players see changed.
function LabNet.Sync(Obj)
    local P = Public(Obj)
    local Sig = json.encode(P)
    if Sig == Obj.LastSig then return end
    Obj.LastSig = Sig
    Placeables.Sync(Obj)
end

function LabNet.SyncAll(Obj) for _, O in ipairs(LabNet.Component(Obj)) do LabNet.Sync(O) end end

-- ── Placeable hooks ────────────────────────────────────────────────────────

local Init = {
    generator = function(D, Info) D.Fuel, D.Running = math.min(Config.Lab.Generator.Capacity, tonumber(Info.Fuel) or 0), false end,
    controller = function(D) D.MainOn = false end,
    heater = function(D, Info) D.On, D.Setpoint, D.Drift = false, tonumber(Info.Setpoint) or 150, 0 end,
    reactor = function(D) D.Temp, D.Pressure = Cfg.Ambient, 1.0 end,
    refiner = function(D) D.Temp = Cfg.Ambient end,
    collector = function(D) D.Stored = {} end,
}

for Type in pairs(MACHINES) do
    Placeables.Hook(Type, {
        Public = Public,
        OnPlace = function(Obj, Info)
            Obj.Data = { Links = {} }
            Init[Type](Obj.Data, Info)
        end,
        OnLoad = function(Obj)
            Obj.Data.Links = Obj.Data.Links or {}
            for S, L in pairs(Obj.Data.Links) do -- drop one-sided / broken links
                local O = Placeables.Get(L.Id)
                if not O or not O.Data.Links or not O.Data.Links[L.Socket] or O.Data.Links[L.Socket].Id ~= Obj.Id then Obj.Data.Links[S] = nil end
            end
            if Type == 'generator' then Obj.Data.Running = false end -- engines don't survive a restart
        end,
        CanPickup = function(Obj)
            if next(Obj.Data.Links) then return false, 'Unplug every cable first.' end
            for _, H in pairs(LabNet.Holding) do if H.Id == Obj.Id then return false, 'Someone is holding a cable from it.' end end
            if Obj.Data.Running then return false, 'Stop the generator first.' end
            if Obj.Data.Batch then return false, 'There is a batch inside.' end
            if Obj.Data.Stored and #Obj.Data.Stored > 0 then return false, 'Empty the storage unit first.' end
            return true
        end,
        ItemInfo = function(Obj)
            if Type == 'generator' then return { Fuel = math.floor(Obj.Data.Fuel) } end
            if Type == 'heater' then return { Setpoint = Obj.Data.Setpoint } end
            return {}
        end,
    })
end

-- ── Cables ─────────────────────────────────────────────────────────────────

local Cable = Cfg.Cable
local function Near(Src, Pos) return Placeables.Near(Src, Pos, Cfg.ActionRange) end
local function Broadcast(Src) TriggerClientEvent('fw-illegal:Client:Lab:Holding', -1, Src, LabNet.Holding[Src]) end

-- Pick up the free end at a socket. The item is only taken when the other end is plugged in.
FW.Functions.CreateCallback('fw-illegal:Server:Lab:CableStart', function(Src, Cb, Id, Socket)
    local Player, Obj = FW.Functions.GetPlayer(Src), Placeables.Get(Id)
    if not Player or not Obj or type(Socket) ~= 'string' or not Lab.SocketDef(Obj.Type, Socket) or LabNet.Holding[Src] then return Cb(false) end
    if not Near(Src, Lab.SocketPos(Obj, Socket)) then return Cb(false) end
    if not Placeables.CanAccess(Src, Obj, Cfg.Access.Modify) then return Cb('This isn\'t your equipment.') end
    if Obj.Data.Links[Socket] then return Cb('Something is already plugged in there.') end
    if not Player.Functions.HasEnoughOfItem(Cable.Item, 1) then return Cb('You need a lab cable.') end
    LabNet.Holding[Src] = { Id = Obj.Id, Socket = Socket }
    Broadcast(Src)
    Cb(true)
end)

FW.Functions.CreateCallback('fw-illegal:Server:Lab:CableFinish', function(Src, Cb, Id, Socket)
    local Player, H = FW.Functions.GetPlayer(Src), LabNet.Holding[Src]
    local A, B = H and Placeables.Get(H.Id), Placeables.Get(Id)
    if not Player or not A or not B or type(Socket) ~= 'string' or not Near(Src, Lab.SocketPos(B, Socket)) then return Cb(false) end
    if not Placeables.CanAccess(Src, B, Cfg.Access.Modify) then return Cb('This isn\'t your equipment.') end
    if not Lab.CanPair(A, H.Socket, B, Socket) then return Cb('That cable doesn\'t go there.') end
    if not Player.Functions.RemoveItemByName(Cable.Item, 1, true) then return Cb('You need a lab cable.') end
    -- no yield since the checks: link both ends
    A.Data.Links[H.Socket] = { Id = B.Id, Socket = Socket }
    B.Data.Links[Socket] = { Id = A.Id, Socket = H.Socket }
    LabNet.Holding[Src] = nil
    Broadcast(Src)
    LabNet.Sync(A) LabNet.SyncAll(B)
    Cb(true)
end)

local function Drop(Src)
    if not LabNet.Holding[Src] then return end
    LabNet.Holding[Src] = nil
    Broadcast(Src)
end

FW.Functions.CreateCallback('fw-illegal:Server:Lab:CableCancel', function(Src, Cb) Drop(Src) Cb(true) end)
AddEventHandler('playerDropped', function() Drop(source) end)

-- Unplug at either end: the cable comes back as an item.
FW.Functions.CreateCallback('fw-illegal:Server:Lab:Unplug', function(Src, Cb, Id, Socket)
    local Player, Obj = FW.Functions.GetPlayer(Src), Placeables.Get(Id)
    if not Player or not Obj or type(Socket) ~= 'string' or not Obj.Data.Links[Socket] or not Near(Src, Lab.SocketPos(Obj, Socket)) then return Cb(false) end
    if not Placeables.CanAccess(Src, Obj, Cfg.Access.Modify) then return Cb('This isn\'t your equipment.') end
    local Other, OS = LabNet.Other(Obj, Socket)
    local Lab_ = LabNet.Component(Obj)
    Obj.Data.Links[Socket] = nil
    if Other then Other.Data.Links[OS] = nil end
    Player.Functions.AddItem(Cable.Item, 1, false, nil, true)
    for _, M in ipairs(Lab_) do LabNet.Sync(M) end
    LabNet.Sync(Obj) if Other then LabNet.Sync(Other) end
    Cb(true)
end)

FW.Functions.CreateCallback('fw-illegal:Server:Lab:GetHolding', function(Src, Cb) Cb(LabNet.Holding) end)
