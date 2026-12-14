-- Lab cables (client): one cable item. The generator and every machine have one socket, the control unit has a
-- supply socket and 8 ports. Attach a cable at a socket and carry the free end: only sockets it can go into show
-- 'Plug in' (Lab.CanPair). Ropes show every plugged cable and every cable someone is carrying.
local Cfg = Config.Lab
local Holding = {}   -- [server id] = { Id, Socket } (everyone's, from the server)
local Mine = nil     -- my own Holding entry
local Busy = false

local function Me() return GetPlayerServerId(PlayerId()) end

-- Item check for the 'Attach' option, cached (Interact asks every frame).
local ItemCache = {}
local function HasItem(Item)
    local C = ItemCache[Item]
    if not C or GetGameTimer() > C.At then
        C = { Has = exports['fw-inventory']:HasEnoughOfItem(Item, 1), At = GetGameTimer() + 1000 }
        ItemCache[Item] = C
    end
    return C.Has
end

local function Plug(Label, Time)
    return FW.Functions.CompactProgressbar(Time, Label, false, true, { disableMovement = true, disableCarMovement = true, disableMouse = false, disableCombat = true },
        { animDict = 'mini@repair', anim = 'fixing_a_ped', flags = 1 }, {}, {}, false)
end

local function Call(Name, ...)
    local R = FW.SendCallback(Name, ...)
    if R ~= true then FW.Functions.Notify(type(R) == 'string' and R or 'That didn\'t work.', 'error') end
    return R == true
end

local function Attach(Obj, Socket)
    if Busy or Mine then return end
    Busy = true
    if Plug('Attaching the cable...', 2000) then Call('fw-illegal:Server:Lab:CableStart', Obj.Id, Socket) end
    Busy = false
end

local function Finish(Obj, Socket)
    if Busy or not Mine then return end
    Busy = true
    if Plug('Plugging in...', 2500) then Call('fw-illegal:Server:Lab:CableFinish', Obj.Id, Socket) end
    Busy = false
end

local function Cancel(Silent)
    if not Mine then return end
    FW.SendCallback('fw-illegal:Server:Lab:CableCancel')
    if not Silent then FW.Functions.Notify('You put the cable away.', 'primary') end
end

local function Unplug(Obj, Socket)
    if Busy or Mine then return end
    Busy = true
    if Plug('Unplugging...', 1800) then Call('fw-illegal:Server:Lab:Unplug', Obj.Id, Socket) end
    Busy = false
end

-- ── Socket points ──────────────────────────────────────────────────────────

table.insert(LabClient.Spawn, function(Obj)
    local Id = Obj.Id
    local Cable = Cfg.Cable
    for Socket in pairs(Cfg.Sockets[Obj.Type] or {}) do
        local M = LabModels[Obj.Type].Sockets[Socket]
        local Pos = Lab.Offset(Obj, M.Pos) + Lab.Dir(Obj, M.Dir) * 0.06
        local function O() return LabClient.Get(Id) end
        local function Free() local o = O() return o and not (o.Data.Links or {})[Socket] end
        LabClient.AddPoint(Obj, Pos, ('lab:%d:socket:%s'):format(Id, Socket), {
            { name = 'lab:attach', label = 'Attach a cable',
                canInteract = function() return not Mine and Free() and HasItem(Cable.Item) end,
                action = Placeables.Async(function() Attach(O(), Socket) end) },
            { name = 'lab:plug', label = 'Plug in the cable',
                canInteract = function() return Mine ~= nil and Lab.CanPair(LabClient.Get(Mine.Id), Mine.Socket, O(), Socket) end,
                action = Placeables.Async(function() Finish(O(), Socket) end) },
            { name = 'lab:drop', label = 'Put the cable away',
                canInteract = function() return Mine ~= nil and Mine.Id == Id and Mine.Socket == Socket end,
                action = Placeables.Async(function() Cancel() end) },
            { name = 'lab:unplug', label = 'Unplug the cable',
                canInteract = function() local o = O() return not Mine and o ~= nil and (o.Data.Links or {})[Socket] ~= nil end,
                action = Placeables.Async(function() Unplug(O(), Socket) end) },
        })
    end
end)

-- ── Ropes ──────────────────────────────────────────────────────────────────

local Ropes = {} -- [key] = { Rope, A, B } ; key = 'Id:Socket' (plugged, from the out end) or 'hold:ServerId'

local function DropRope(Key)
    local R = Ropes[Key]
    if R and DoesRopeExist(R.Rope) then DeleteRope(R.Rope) end
    Ropes[Key] = nil
end

local function SocketWorld(Obj, Socket)
    local Ent, M = Placeables.Entities[Obj.Id], LabModels[Obj.Type].Sockets[Socket]
    local P = M.Pos + M.Dir * 0.03
    return Ent, GetOffsetFromEntityInWorldCoords(Ent, P.x, P.y, P.z)
end

local function NewRope(EntA, A, EntB, B, Length, Type)
    RopeLoadTextures()
    local Deadline = GetGameTimer() + 3000
    while not RopeAreTexturesLoaded() and GetGameTimer() < Deadline do Citizen.Wait(0) end
    local Rope = AddRope(A.x, A.y, A.z, 0.0, 0.0, 0.0, Length, Type, Length, 0.5, 0.5, false, false, false, 1.0, false, 0)
    AttachEntitiesToRope(Rope, EntA, EntB, A.x, A.y, A.z, B.x, B.y, B.z, Length, false, false, nil, nil)
    return Rope
end

-- Plugged cables (one rope per cable, from its out end) + carried cables, for whatever is spawned.
local function RefreshRopes()
    local Want = {}
    for Id, Obj in pairs(Placeables.Objects) do
        for Socket, L in pairs(Obj.Data.Links or {}) do
            local Other = Placeables.Objects[L.Id]
            if Obj.Type == 'controller' and Other and Placeables.Entities[Id] and Placeables.Entities[L.Id] then -- one rope per cable, from the hub
                Want[Id .. ':' .. Socket] = { Obj, Socket, Other, L.Socket }
            end
        end
    end
    for Sid, H in pairs(Holding) do
        local Obj, Player = Placeables.Objects[H.Id], GetPlayerFromServerId(Sid)
        if Obj and Placeables.Entities[H.Id] and Player ~= -1 then Want['hold:' .. Sid] = { Obj, H.Socket, GetPlayerPed(Player), nil } end
    end

    for Key, R in pairs(Ropes) do
        local W = Want[Key]
        if not W or W[1].Id ~= R.A or (W[4] and W[3].Id ~= R.B) or (not W[4] and W[3] ~= R.B) then DropRope(Key) end
    end
    for Key, W in pairs(Want) do
        if not Ropes[Key] then
            local EntA, A = SocketWorld(W[1], W[2])
            local EntB, B
            if W[4] then EntB, B = SocketWorld(W[3], W[4]) else EntB, B = W[3], GetPedBoneCoords(W[3], 57005, 0.0, 0.0, 0.0) end
            local Cable = Cfg.Cable
            local Length = W[4] and (#(A - B) * 1.15 + 0.3) or Cable.Length
            Ropes[Key] = { Rope = NewRope(EntA, A, EntB, B, Length, Cable.Rope), A = W[1].Id, B = W[4] and W[3].Id or W[3] }
        end
    end
end

Placeables.OnChange(function() RefreshRopes() end)
Citizen.CreateThread(function() while true do Citizen.Wait(2000) RefreshRopes() end end) -- streaming in / out

RegisterNetEvent('fw-illegal:Client:Lab:Holding', function(Sid, H)
    Holding[Sid] = H
    if Sid == Me() then Mine = H end
    RefreshRopes()
end)

function InitLabCables()
    Holding = FW.SendCallback('fw-illegal:Server:Lab:GetHolding') or {}
    Mine = Holding[Me()]
end

-- Carrying a cable: walking out of its reach drops it.
Citizen.CreateThread(function()
    while true do
        Citizen.Wait(Mine and 500 or 1500)
        if Mine then
            local Obj = Placeables.Objects[Mine.Id]
            local Far = not Obj or #(GetEntityCoords(PlayerPedId()) - Lab.SocketPos(Obj, Mine.Socket)) > Cfg.Cable.Length + 1.0
            if Far or IsPedInAnyVehicle(PlayerPedId(), false) or IsEntityDead(PlayerPedId()) then
                FW.Functions.Notify('The cable slipped out of your hands.', 'error')
                Cancel(true)
            end
        end
    end
end)

AddEventHandler('onResourceStop', function(Res)
    if Res ~= GetCurrentResourceName() then return end
    for Key in pairs(Ropes) do DropRope(Key) end
end)
