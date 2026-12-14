-- Gas pumps with screens (Config.Pumps): a fw-dui screen on every side, a nozzle you pick up and a hose to it.
-- The server (sv_pumps.lua) owns the state; every client draws it locally from that state:
--   screens  - idle page on every pump while inside a gas station zone; a pump side in use gets its own surface
--   nozzle   - a local object in the user's hand / in the vehicle's fuel cap, on every client within 80m
--   hose     - a local rope from the pump to that nozzle (engine physics, nothing per frame here)
-- Money, prices and fuel stay in the existing fuel system (sv_fuel.lua, SetFuelLevel, FuelEngineCheck).

local DUI = exports['fw-dui']
local SCREEN = 'fuel_pump'
local URL = ('nui://%s/html/pump/index.html'):format(GetCurrentResourceName())
local Me = GetPlayerServerId(PlayerId())
local P = Config.Pump

local States = {}   -- [Key] = server state of a pump side in use (+ Start: local clock of the fueling start)
local Shown = {}    -- [Key] = entity: pump sides with a surface on this client
local Visuals = {}  -- [Key] = { Pump, Nozzle, Rope, To, Mode }
local Building = {}
local Zones = {}    -- [gas station zone] = true while inside (zones may overlap)
local Mine, Hover, Busy, Fill = nil, nil, false, nil
local Light, Entry = 1.0, '' -- panel brightness (time of day); litres typed on the keypad (user's client only)

local ByHash = {}
for Model in pairs(Config.Pumps) do ByHash[joaat(Model)] = Model end

local function InZone() return next(Zones) ~= nil end
local function Notify(Text, Type) FW.Functions.Notify(Text, Type or 'error') end
local function SideOf(S) return Config.Pumps[S.Model].Sides[S.Side] end

local function Act(Name, Args)
    local R = Mine and FW.SendCallback('fw-vehicles:Server:Pump:Action', Mine, Name, Args)
    return R and R[1], R and R[2]
end

local function PumpOf(S)
    local E = GetClosestObjectOfType(S.Coords.x, S.Coords.y, S.Coords.z, 0.4, joaat(S.Model), false, false, false)
    return E ~= 0 and E or nil
end

local function Off(E, V) return GetOffsetFromEntityInWorldCoords(E, V.x, V.y, V.z) end
-- Blown up / broken (fw-dui hides its panel too, cl_render.lua IsBroken). A respawned pump is a new entity.
function PumpBroken(E) return HasObjectBeenBroken(E) or (GetEntityMaxHealth(E) > 0 and GetEntityHealth(E) <= 0) end
local function VehOf(S) return S.Vehicle and NetworkDoesNetworkIdExist(S.Vehicle) and NetToVeh(S.Vehicle) or 0 end

local function Anim(Dict, Name, Ms)
    RequestAnimDict(Dict)
    local T = GetGameTimer() + 2000
    while not HasAnimDictLoaded(Dict) and GetGameTimer() < T do Wait(0) end
    TaskPlayAnim(PlayerPedId(), Dict, Name, 8.0, -8.0, Ms, 49, 0, false, false, false)
    Wait(Ms)
    RemoveAnimDict(Dict)
end

-- ── Panel content (same on every client, built from the state) ───────────
-- The page is the pump's whole upper panel (2048 x 920): the screen, the arrow buttons beside it and the keypad.
-- Positions in % of the page (screen slots in % of the screen); the page draws from this, the cursor is tested on it.
local Screen = { 34.3, 17.7, 49.0, 61.8 }
local Slots = {
    L1 = { 3, 17, 20, 11 }, L2 = { 3, 33, 20, 11 }, L3 = { 3, 49, 20, 11 },
    R1 = { 77, 17, 20, 11 }, R2 = { 77, 33, 20, 11 }, R3 = { 77, 49, 20, 11 },
    BL = { 3, 83, 46, 12 }, BR = { 51, 83, 46, 12 },
}
local Arrows, Keys = {}, {} -- [slot] = the physical arrow button beside it, [key] = keypad key
local Layout = { screen = Screen, slots = Slots, arrows = Arrows, keys = Keys }
local Hits = {} -- { { Id, Rect (page %), Slot?, Key? } }

do
    for Slot, R in pairs(Slots) do
        local X, Y = Screen[1] + R[1] * Screen[3] / 100, Screen[2] + R[2] * Screen[4] / 100
        local W, H = R[3] * Screen[3] / 100, R[4] * Screen[4] / 100
        local Left = Slot == 'BL' or Slot:sub(1, 1) == 'L'
        Arrows[Slot] = { Left and 27.0 or 86.2, Y + H / 2 - 4.2, 4.3, 8.4 }
        Hits[#Hits + 1] = { Slot, { X, Y, W, H }, Slot }
        Hits[#Hits + 1] = { 'A' .. Slot, Arrows[Slot], Slot }
    end
    local Cols, Widths, Rows = { 3.8, 7.6, 11.4, 15.3 }, { 3.2, 3.2, 3.2, 4.4 }, { 33.5, 40.6, 47.7, 54.8 }
    local Grid = { { '1', '2', '3', 'back' }, { '4', '5', '6', 'cancel' }, { '7', '8', '9', 'clear' }, { 'minus', '0', 'plus', 'enter' } }
    for r, Row in ipairs(Grid) do
        for c, Id in ipairs(Row) do
            Keys[Id] = { Cols[c], Rows[r], Widths[c], 6.0 }
            Hits[#Hits + 1] = { 'K' .. Id, Keys[Id], nil, Id }
        end
    end
end

local function L(V) return ('%.1f L'):format(V) end
local function Money(V) return ('$%d'):format(math.ceil(V)) end
local function Info() return { { 'Fuel type', P.Grade }, { 'Price', ('$%.2f / L'):format(Config.FuelPrice) } } end

-- View = { title, prompt, fields = { { label, value } }, message, progress, buttons = { [slot] = { label, action, disabled } } }
local Views = {
    idle = function() return { title = 'Welcome to self-serve fuel', prompt = 'Use the pump to begin', fields = Info() } end,
    welcome = function()
        return { title = 'Welcome to self-serve fuel', prompt = 'Follow prompts', fields = Info(),
            buttons = { L3 = { 'Take nozzle', 'take' }, BL = { 'Exit', 'exit' } } }
    end,
    insert = function()
        return { title = 'Insert nozzle', prompt = 'Lift nozzle', fields = Info(), message = 'Insert the nozzle into your vehicle, then use the pump again',
            buttons = { BL = { 'Exit', 'exit' } } }
    end,
    amount = function(S)
        local Room = 100 - S.Fuel
        local B = {
            L3 = { 'Full', 'full' }, R1 = { 'More', 'more', S.Liters >= Room - 0.05 }, R2 = { 'Less', 'less', S.Liters <= 1 },
            BL = { 'Exit', 'exit' }, BR = { 'Continue', 'continue', S.Liters < 1 },
        }
        for i, V in ipairs(P.Steps) do B['L' .. i] = { V .. ' L', 'step' .. i, V > Room } end
        return { title = 'Select fuel amount', prompt = S.Prepaid and 'Prepaid: ' .. L(S.Prepaid) or 'Select amount', buttons = B,
            fields = { { 'Price', ('$%.2f / L'):format(Config.FuelPrice) }, { 'Current amount', ('%.1f / 100 L'):format(S.Fuel) }, { 'Amount to fill', L(S.Liters), true } } } -- true: shows keypad input
    end,
    payment = function(S)
        return { title = 'Select payment method', prompt = 'Insert payment', fields = { { 'Amount', L(S.Liters) }, { 'Total', Money(S.Cost) } },
            buttons = { L2 = { 'Invoice', 'invoice' }, R2 = { 'Card', 'card' }, BL = { 'Back', 'back' } } }
    end,
    paying = function(S)
        return { title = 'Awaiting payment', prompt = 'Processing', fields = { { 'Total', Money(S.Cost) } }, message = 'Confirm the payment on your phone',
            buttons = { BL = { 'Cancel', 'back' } } }
    end,
    fueling = function(S)
        return { title = 'Fueling in progress', prompt = 'Do not remove nozzle', buttons = { BR = { 'Stop fueling', 'stop' } },
            progress = { liters = S.Liters, duration = S.Duration, elapsed = GetGameTimer() - (S.Start or GetGameTimer()) } }
    end,
    done = function(S)
        return { title = 'Fueling complete', prompt = 'Thank you', fields = { { 'Added', L(S.Added or 0) } }, message = 'Return the nozzle to the pump',
            buttons = { BL = { 'Exit', 'exit' } } }
    end,
}

local function View(S)
    local V = Views[S and S.Stage or 'idle'](S)
    V.layout, V.light = Layout, Light
    return V
end

-- A surface for a pump side in use: only inside a gas station zone, near, with the pump streamed in.
local function Refresh(Key)
    local S = States[Key]
    local E = S and InZone() and #(GetEntityCoords(PlayerPedId()) - S.Coords) < 60.0 and PumpOf(S)
    if E and PumpBroken(E) then E = nil end
    if E and Shown[Key] then
        DUI:SetSurfaceContent(Key, View(S))
    elseif E then
        if DUI:AddSurface(Key, { Entity = E, Model = SideOf(S).Screen, Url = URL, Content = View(S), Static = true }) then Shown[Key] = E end
    elseif Shown[Key] then
        DUI:RemoveSurface(Key)
        Shown[Key] = nil
    end
end

local function RegisterScreen()
    local Models = {}
    for Model in pairs(Config.Pumps) do Models[#Models + 1] = Model end
    DUI:RegisterScreen(SCREEN, { Url = URL, Models = Models }) -- gives the pumps their (shared) idle page
    for _, Model in ipairs(Models) do DUI:SetModelIdle(Model, InZone()) end
end

AddEventHandler('fw-dui:Client:Idle', function(Name, Model)
    if Name == SCREEN then DUI:SendIdle(SCREEN, Model, 'content', View()) end
end)

-- ── Nozzle + hose (local on every client, from the state) ─────────────────

local function OwnerPed(S)
    if S.Owner == Me then return PlayerPedId() end
    local Pl = GetPlayerFromServerId(S.Owner)
    return Pl ~= -1 and GetPlayerPed(Pl) or nil
end

local function Attach(V, S)
    local N = P.Nozzle
    if S.Nozzle == 'hand' then
        local Ped = OwnerPed(S)
        if not Ped or Ped == 0 then return false end
        AttachEntityToEntity(V.Nozzle, Ped, GetPedBoneIndex(Ped, N.Bone), N.Pos.x, N.Pos.y, N.Pos.z, N.Rot.x, N.Rot.y, N.Rot.z, true, true, false, true, 1, true)
        V.To = Ped
    else
        local Veh = VehOf(S)
        if Veh == 0 then return false end
        local O, Flip = S.Offset, S.Offset.x > 0 and -1.0 or 1.0 -- right side: mirrored
        AttachEntityToEntity(V.Nozzle, Veh, 0, O.x, O.y, O.z, N.Vehicle.x, N.Vehicle.y, N.Vehicle.z * Flip, true, true, false, false, 1, true)
        V.To = Veh
    end
    V.Mode = S.Nozzle .. tostring(S.Vehicle)
    return true
end

local function Clear(Key)
    local V = Visuals[Key]
    Visuals[Key] = nil
    if not V then return end
    if V.Rope then DeleteRope(V.Rope) end
    if DoesEntityExist(V.Nozzle) then DeleteEntity(V.Nozzle) end
    if not next(Visuals) then RopeUnloadTextures() end
end

local function Build(Key, S)
    local Pump, Hash = PumpOf(S), joaat(P.Nozzle.Model)
    if not Pump or PumpBroken(Pump) then return end
    RequestModel(Hash)
    RopeLoadTextures()
    local T = GetGameTimer() + 3000
    while (not HasModelLoaded(Hash) or not RopeAreTexturesLoaded()) and GetGameTimer() < T do Wait(0) end
    if not States[Key] or not States[Key].Nozzle or Visuals[Key] or not HasModelLoaded(Hash) then return end

    local C = GetEntityCoords(Pump)
    local V = { Pump = Pump, Nozzle = CreateObject(Hash, C.x, C.y, C.z, false, false, false) }
    SetModelAsNoLongerNeeded(Hash)
    SetEntityCollision(V.Nozzle, false, false)
    Visuals[Key] = V
    if not Attach(V, States[Key]) then return Clear(Key) end

    local Len = Config.Pumps[S.Model].HoseLength
    local A, B = Off(Pump, SideOf(S).Hose), Off(V.Nozzle, P.Nozzle.Hose)
    V.Rope = AddRope(A.x, A.y, A.z, 0.0, 0.0, 0.0, Len, P.Rope, Len, 0.5, 0.5, false, false, false, 1.0, false, 0)
    AttachEntitiesToRope(V.Rope, Pump, V.Nozzle, A.x, A.y, A.z, B.x, B.y, B.z, Len, false, false, nil, nil)
end

CreateThread(function()
    while true do
        local C = GetEntityCoords(PlayerPedId())
        for Key, S in pairs(States) do
            local V = Visuals[Key]
            if Shown[Key] and PumpBroken(Shown[Key]) then Refresh(Key) end
            if not S.Nozzle or #(C - S.Coords) > 80.0 then
                if V then Clear(Key) end
            elseif not V then
                if not Building[Key] then
                    Building[Key] = true
                    CreateThread(function() Build(Key, S) Building[Key] = nil end)
                end
            elseif not DoesEntityExist(V.Pump) or not DoesEntityExist(V.Nozzle) or PumpBroken(V.Pump) then
                Clear(Key)
            elseif V.Mode ~= S.Nozzle .. tostring(S.Vehicle) or not DoesEntityExist(V.To) then
                if not Attach(V, S) then Clear(Key) end -- moved hand <-> vehicle, or the holder re-streamed
            end
        end
        for Key in pairs(Visuals) do
            if not States[Key] then Clear(Key) end
        end
        Wait(500)
    end
end)

-- ── My pump ────────────────────────────────────────────────────────────────

function PumpNozzleOut() return Mine ~= nil and States[Mine] ~= nil and States[Mine].Nozzle ~= nil end
function PumpNozzleInHand() return Mine ~= nil and States[Mine] ~= nil and States[Mine].Nozzle == 'hand' end
function PumpNozzleIn(Vehicle)
    local S = Mine and States[Mine]
    return S ~= nil and S.Nozzle == 'vehicle' and VehOf(S) == Vehicle
end
function IsMyPump(Entity) local S = Mine and States[Mine] return S ~= nil and PumpOf(S) == Entity end

-- Fueling on the user's client: the existing fuel level is changed here (SetFuelLevel), the server only checks.
local function EndFill(Finished)
    local F = Fill
    Fill = nil
    if not F or not States[F.Key] then return end
    local S = States[F.Key]
    local Added = Finished and S.Liters or S.Liters * math.min(1.0, (GetGameTimer() - S.Start) / S.Duration)
    if DoesEntityExist(F.Veh) then SetFuelLevel(F.Veh, F.Level + Added) end
    Act(Finished and 'finished' or 'stop', Added)
end

local function StartFill(S)
    local Veh = VehOf(S)
    if not DoesEntityExist(Veh) then return end
    local F = { Key = S.Key, Veh = Veh, Level = GetVehicleFuelLevel(Veh) }
    Fill = F
    CreateThread(function()
        while Fill == F do
            local Now = States[F.Key]
            if not Now or Now.Stage ~= 'fueling' then Fill = nil break end
            FuelEngineCheck(Veh)
            if GetGameTimer() - Now.Start >= Now.Duration then EndFill(true) break end
            Wait(250)
        end
    end)
end

-- While I have a pump: no fighting / jumping with the nozzle, nozzle back when the hose can't reach.
local function OwnerLoop(Key)
    CreateThread(function()
        local Next = 0
        while Mine == Key and States[Key] do
            local S = States[Key]
            if S.Nozzle == 'hand' then
                DisablePlayerFiring(PlayerId(), true)
                DisableControlAction(0, 22, true) -- jump
                DisableControlAction(0, 24, true) -- attack
                DisableControlAction(0, 25, true) -- aim
            end
            if S.Nozzle and GetGameTimer() > Next then
                Next = GetGameTimer() + 250
                local Pump, Veh = PumpOf(S), VehOf(S)
                local At = S.Nozzle == 'hand' and GetEntityCoords(PlayerPedId()) or (DoesEntityExist(Veh) and Off(Veh, S.Offset))
                local Why = (not Pump or PumpBroken(Pump)) and 'The pump is out of order'
                    or (not At or #(At - Off(Pump, SideOf(S).Hose)) > Config.Pumps[S.Model].HoseLength + 0.75)
                        and (S.Nozzle == 'hand' and "The hose doesn't reach that far" or 'The nozzle was pulled out of the vehicle')
                if Why then
                    if Fill then EndFill(false) end
                    Notify(Why)
                    Act('return')
                end
            end
            Wait(S.Nozzle == 'hand' and 0 or 250)
        end
    end)
end

local function Update(Key, S)
    local Old = States[Key]
    if S then S.Start = S.Elapsed and GetGameTimer() - S.Elapsed or nil end
    States[Key] = S
    Refresh(Key)
    if Key ~= Mine then return end
    if not S then
        Mine, Hover = nil, nil
        if Fill and Fill.Key == Key then Fill = nil end
        return
    end
    if Old and Old.Stage ~= S.Stage and Entry ~= '' then Entry = '' DUI:SendSurface(Key, 'entry', '') end
    if S.Stage == 'fueling' and (not Old or Old.Stage ~= 'fueling') then StartFill(S) end
    if S.Nozzle and not (Old and Old.Nozzle) then StartFuelPointLoop(PumpOf(S)) end
end

RegisterNetEvent('fw-vehicles:Client:Pump:Set', Update)
RegisterNetEvent('fw-vehicles:Client:Pump:Sync', function(List)
    for Key, S in pairs(List or {}) do Update(Key, S) end
end)
CreateThread(function() TriggerServerEvent('fw-vehicles:Server:Pump:Sync') end)

-- Panel brightness by time of day (DUI isn't lit by the game): 1 by day, 0.45 at night. The screen stays lit.
local function UpdateLight()
    local H = GetClockHours() + GetClockMinutes() / 60
    local Day = math.max(0.0, math.min(1.0, math.min(H - 5.0, 21.0 - H) / 2.0)) -- 0 from 21 to 5, 1 from 7 to 19
    local New = math.floor((0.45 + 0.55 * Day) * 20 + 0.5) / 20
    if New == Light then return end
    Light = New
    for Key in pairs(Shown) do Refresh(Key) end
    for Model in pairs(Config.Pumps) do DUI:SendIdle(SCREEN, Model, 'content', View()) end
end

CreateThread(function()
    while true do
        if InZone() then UpdateLight() end
        Wait(10000)
    end
end)

-- cl_fuel.lua's gas station zones (several may overlap: inside = inside any of them).
function PumpsZone(Name, Inside)
    Zones[Name] = Inside or nil
    if InZone() then UpdateLight() end
    for Model in pairs(Config.Pumps) do DUI:SetModelIdle(Model, InZone()) end
    for Key in pairs(States) do Refresh(Key) end
    if not InZone() and PumpNozzleOut() then
        if Fill then EndFill(false) end
        Act('return')
    end
end

-- ── Using a pump ───────────────────────────────────────────────────────────

local function Hints(On)
    if On then exports['fw-ui']:ShowKeyHints({ { 'LMB', 'Press' }, { 'ESC', 'Close' } }) else exports['fw-ui']:HideKeyHints() end
end

local function Closed()
    Hints(false)
    Entry = ''
    if Mine then DUI:SendSurface(Mine, 'cursor', { visible = false }) DUI:SendSurface(Mine, 'entry', '') end
    if Mine and States[Mine] and States[Mine].Stage == 'welcome' then Act('return') end -- walked off without the nozzle
end

local function Exit()
    DUI:StopFocus()
    Closed()
end

-- The side the player stands at: the screen face pointing most towards them.
local function SideAt(Entity, Model)
    local C, Best, BestDot = GetEntityCoords(PlayerPedId()), nil, -math.huge
    for _, F in ipairs(DUI:GetFaces(Entity)) do
        local D = C - F.Center
        local Dot = D.x * F.Normal.x + D.y * F.Normal.y + D.z * F.Normal.z
        for i, Side in ipairs(Config.Pumps[Model].Sides) do
            if Side.Screen == F.Name and Dot > BestDot then Best, BestDot = i, Dot end
        end
    end
    return Best
end

local Reasons = { busy = 'Someone else is using this pump', other = 'You are already using another pump', far = 'You are too far away' }

function UsePump(Entity)
    if Busy then return end
    local Model = ByHash[GetEntityModel(Entity)]
    local Side = Model and SideAt(Entity, Model)
    if not Side then return end
    if PumpBroken(Entity) then return Notify('The pump is out of order') end
    local C = GetEntityCoords(Entity)
    local R = FW.SendCallback('fw-vehicles:Server:Pump:Claim', Model, { x = C.x, y = C.y, z = C.z }, Side)
    if not R or not R[1] then return Notify(Reasons[R and R[2]] or 'You cannot use this pump right now') end
    if Mine ~= R[1] then Mine = R[1] OwnerLoop(Mine) end

    local T = GetGameTimer() + 3000 -- the state comes in as an event; its surface follows
    while not Shown[Mine] and GetGameTimer() < T do Wait(50) end
    if Shown[Mine] and DUI:FocusSurface(Mine, { X = 50, Y = 50 }) then Hints(true) end
end

local function TakeNozzle()
    DUI:StopFocus() -- not Exit(): that hands the pump back while it's still on the welcome screen
    Hints(false)
    DUI:SendSurface(Mine, 'cursor', { visible = false })
    TaskTurnPedToFaceCoord(PlayerPedId(), States[Mine].Coords.x, States[Mine].Coords.y, States[Mine].Coords.z, 500)
    Anim('anim@am_hold_up@male', 'shoplift_high', 650)
    if not Act('take') then Notify('The nozzle is stuck') end
end

function ReturnNozzle()
    if not PumpNozzleInHand() or Busy then return end
    Busy = true
    Anim('anim@am_hold_up@male', 'shoplift_high', 650)
    Act('return')
    Busy = false
end

function InsertNozzle(Vehicle)
    if not PumpNozzleInHand() or Busy then return end
    if not NetworkGetEntityIsNetworked(Vehicle) then return Notify('You cannot refuel this vehicle') end
    Busy = true
    TaskTurnPedToFaceEntity(PlayerPedId(), Vehicle, 600)
    Wait(600)
    Anim('timetable@gardener@filling_can', 'gar_ig_5_filling_can', 1200)
    local Pump = PumpOf(States[Mine])
    local O = GetFuelOffset(Vehicle, Pump and GetEntityCoords(Pump) or GetEntityCoords(PlayerPedId()))
    if Act('insert', { Vehicle = VehToNet(Vehicle), Offset = { x = O.x, y = O.y, z = O.z }, Fuel = GetVehicleFuelLevel(Vehicle) }) then
        FW.Functions.Notify('Use the pump to choose an amount', 'success')
    end
    Busy = false
end

function RemoveNozzle(Vehicle)
    if not PumpNozzleIn(Vehicle) or Busy then return end
    if States[Mine].Stage == 'fueling' then return Notify('Stop fueling first') end
    Busy = true
    Anim('anim@am_hold_up@male', 'shoplift_high', 650)
    Act('remove')
    Busy = false
end

-- Screen buttons (only the user's own pump side is focused).
local Do = {
    exit = Exit,
    take = TakeNozzle,
    full = function() Act('amount', 100) end,
    more = function(S) Act('amount', S.Liters + P.Step) end,
    less = function(S) Act('amount', math.max(1, S.Liters - P.Step)) end,
    ['continue'] = function() Act('continue') end,
    back = function() Act('back') end,
    card = function() if not Act('pay') then Notify('Payment failed') end end,
    invoice = function()
        local R = exports['fw-ui']:CreateInput({ { Label = 'BSN', Icon = 'fas fa-user', Name = 'Cid' } })
        if R and R.Cid and not Act('pay', R.Cid) then Notify('Nobody with that BSN is in the city') end
    end,
    stop = function() EndFill(false) end,
}
for i, V in ipairs(P.Steps) do Do['step' .. i] = function() Act('amount', V) end end

local function Entered(Text)
    Entry = Text
    DUI:SendSurface(Mine, 'entry', Entry)
end

-- Keypad: digits / << / CLEAR type litres on the amount screen, ENTER sets them (else = the bottom-right button),
-- red = the bottom-left button, - / + = LESS / MORE.
local function KeyPress(Id, S, V)
    if S.Stage == 'amount' and (Id:match('^%d$') or Id == 'back' or Id == 'clear') then
        return Entered(Id == 'back' and Entry:sub(1, -2) or Id == 'clear' and '' or #Entry < 3 and Entry .. Id or Entry)
    end
    if Id == 'enter' and Entry ~= '' then
        local N = tonumber(Entry)
        Entered('')
        return Act('amount', N)
    end
    local Slot = ({ enter = 'BR', cancel = 'BL' })[Id] or (S.Stage == 'amount' and ({ plus = 'R1', minus = 'R2' })[Id])
    local B = Slot and V.buttons and V.buttons[Slot]
    if B and not B[3] then Do[B[2]](S) end
end

-- What's under the cursor: a screen button or the arrow beside it (when enabled), or a keypad key.
local function HitTest(X, Y)
    local S = Mine and States[Mine]
    if not S then return end
    local Buttons = View(S).buttons or {}
    for _, H in ipairs(Hits) do
        local R, B = H[2], H[3] and Buttons[H[3]]
        if X >= R[1] and X <= R[1] + R[3] and Y >= R[2] and Y <= R[2] + R[4] and (H[4] or (B and not B[3])) then return H end
    end
end

AddEventHandler('fw-dui:Client:Cursor', function(Name, X, Y)
    if Name ~= Mine then return end
    local H = HitTest(X, Y)
    Hover = H and H[1]
    DUI:SendSurface(Name, 'cursor', { x = X, y = Y, hover = Hover, visible = true })
end)

AddEventHandler('fw-dui:Client:Click', function(Name, X, Y)
    if Name ~= Mine or Busy then return end
    local H = HitTest(X, Y)
    if not H then return end
    local S, V = States[Mine], View(States[Mine])
    PlaySoundFrontend(-1, 'SELECT', 'HUD_FRONTEND_DEFAULT_SOUNDSET', true)
    TriggerServerEvent('fw-vehicles:Server:Pump:Press', Mine, H[4] and H[1] or 'A' .. H[3]) -- nearby players see it pressed
    Busy = true
    if H[4] then KeyPress(H[4], S, V) else Do[V.buttons[H[3]][2]](S) end
    Busy = false
end)

RegisterNetEvent('fw-vehicles:Client:Pump:Press', function(Key, Id)
    if Shown[Key] then DUI:SendSurface(Key, 'press', Id) end
end)

AddEventHandler('fw-dui:Client:Closed', function(Name)
    if Name == Mine then Closed() end
end)

-- ── Restarts ───────────────────────────────────────────────────────────────

AddEventHandler('onClientResourceStart', function(Resource)
    if Resource ~= 'fw-dui' then return end
    Shown = {} -- fw-dui lost its surfaces + idle switches
    RegisterScreen()
    for Key in pairs(States) do Refresh(Key) end
end)

CreateThread(function()
    if GetResourceState('fw-dui') == 'started' then RegisterScreen() end
end)

AddEventHandler('onResourceStop', function(Resource)
    if Resource ~= GetCurrentResourceName() then return end
    for Key in pairs(Visuals) do Clear(Key) end
    if Mine then Hints(false) end
end)

-- ── Calibration help ───────────────────────────────────────────────────────
-- /pumpdebug: draws each side's hose anchor on the nearest configured pump and prints, on E, where you aim in that
-- pump's space (paste as Hose = vector3(...)). Screens are calibrated with fw-dui's /duieditor.
local Debug = false
RegisterCommand('pumpdebug', function()
    Debug = not Debug
    while Debug do
        local C, Pump = GetEntityCoords(PlayerPedId()), nil
        for _, Obj in ipairs(GetGamePool('CObject')) do
            if ByHash[GetEntityModel(Obj)] and #(GetEntityCoords(Obj) - C) < 5.0 then Pump = Obj break end
        end
        if Pump then
            for i, Side in ipairs(Config.Pumps[ByHash[GetEntityModel(Pump)]].Sides) do
                local A = Off(Pump, Side.Hose)
                DrawMarker(28, A.x, A.y, A.z, 0, 0, 0, 0, 0, 0, 0.04, 0.04, 0.04, i == 1 and 255 or 60, 80, i == 1 and 60 or 255, 220, false, false, 2, false, nil, nil, false)
            end
            if IsControlJustPressed(0, 38) then
                local Cam, Rot = GetFinalRenderedCamCoord(), GetFinalRenderedCamRot(2)
                local X, Z = math.rad(Rot.x), math.rad(Rot.z)
                local To = Cam + vector3(-math.sin(Z) * math.abs(math.cos(X)), math.cos(Z) * math.abs(math.cos(X)), math.sin(X)) * 6.0
                local _, Hit, Pos = GetShapeTestResult(StartExpensiveSynchronousShapeTestLosProbe(Cam.x, Cam.y, Cam.z, To.x, To.y, To.z, 16, PlayerPedId(), 0))
                if Hit == 1 then
                    local O = GetOffsetFromEntityGivenWorldCoords(Pump, Pos.x, Pos.y, Pos.z)
                    print(('[fw-vehicles] %s: Hose = vector3(%.3f, %.3f, %.3f)'):format(ByHash[GetEntityModel(Pump)], O.x, O.y, O.z))
                end
            end
        end
        Wait(0)
    end
end, false)
