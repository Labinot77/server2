-- Lab machines (client). Machines with a screen (reactor, heater, control unit) are run from it: the screen always
-- shows the machine's state (fw-dui surface) and "Use control panel" opens it with buttons (fw-dui screen, mouse).
-- Physical jobs (fuel, ingredients, stirring, collecting) are Interact options. Cables: cl_lab_cables.lua.
LabClient = { Spawn = {}, Despawn = {}, Points = {} }
local Cfg = Config.Lab
local DUI = exports['fw-dui']
local URL = ('nui://%s/html/lab/display.html'):format(GetCurrentResourceName())
local PANEL = 'fw-illegal:labpanel'
local Busy = false

for Type in pairs(Cfg.Sockets) do
    Placeables.Hook(Type, {
        OnSpawn = function(Obj, Ent) for _, Fn in ipairs(LabClient.Spawn) do Fn(Obj, Ent) end end,
        OnDespawn = function(Obj, Ent)
            for _, Fn in ipairs(LabClient.Despawn) do Fn(Obj, Ent) end
            for _, Id in ipairs(LabClient.Points[Obj.Id] or {}) do exports['interact']:RemoveInteraction(Id) end
            LabClient.Points[Obj.Id] = nil
        end,
    })
end

function LabClient.AddPoint(Obj, Pos, Name, Options)
    LabClient.Points[Obj.Id] = LabClient.Points[Obj.Id] or {}
    local Id = exports['interact']:AddInteraction({ coords = Pos, name = Name, distance = 3.5, interactDst = 1.3, options = Options })
    table.insert(LabClient.Points[Obj.Id], Id)
end

function LabClient.Get(Id) return Placeables.Objects[Id] end

-- ── Action runner: server Begin -> (animation) -> server Finish ────────────

local Anims = {
    repair = { 'mini@repair', 'fixing_a_ped' },
    pour = { 'weapon@w_sp_jerrycan', 'fire' },
    load = { 'anim@heists@prison_heiststation@', 'pickup_bus_schedule' },
    low = { 'pickup_object', 'pickup_low' },
}
-- Physical jobs take a moment (a little over the server's MinAge); panel buttons are instant.
local Timed = {
    refuel = { 'Refuelling the generator...', 5200, Anims.pour },
    gen_start = { 'Pulling the starter...', 3200, Anims.repair },
    load = { 'Loading ingredients...', 7200, Anims.load },
    reagent = { 'Adding reagent...', 5200, Anims.load },
    stir = { 'Stirring the mixture...', 5200, Anims.pour },
    collect = { 'Collecting meth paste...', 6200, Anims.low },
}

function LabClient.Run(Obj, Action, Arg, Face)
    if Busy or not Obj then return end
    Busy = true
    local Ok = FW.SendCallback('fw-illegal:Server:Lab:Begin', Obj.Id, Action, Arg)
    if Ok ~= true then
        Busy = false
        return FW.Functions.Notify(type(Ok) == 'string' and Ok or 'You can\'t do that right now.', 'error')
    end
    local A, Finished = Timed[Action], true
    if A then
        if Face then TaskTurnPedToFaceCoord(PlayerPedId(), Face.x, Face.y, Face.z, 500) Citizen.Wait(500) end
        Finished = FW.Functions.CompactProgressbar(A[2], A[1], false, true, { disableMovement = true, disableCarMovement = true, disableMouse = false, disableCombat = true },
            { animDict = A[3][1], anim = A[3][2], flags = 1 }, {}, {}, false)
        StopAnimTask(PlayerPedId(), A[3][1], A[3][2], 1.0)
    end
    if not Finished then
        FW.SendCallback('fw-illegal:Server:Lab:Cancel', Obj.Id, Action)
    else
        local Result = FW.SendCallback('fw-illegal:Server:Lab:Finish', Obj.Id, Action, Arg)
        if type(Result) == 'string' then FW.Functions.Notify(Result, 'error') end
    end
    Busy = false
end

-- ── State text ─────────────────────────────────────────────────────────────

local function St(M) return M.Data.Batch and M.Data.Batch.State end
local function Floor(V) return math.floor((V or 0) + 0.5) end

-- Status word, level (ok / warn / bad / done) and what to do next, for the reactor / refiner.
function LabClient.Status(M)
    local D, Stage = M.Data, Cfg.Stages[M.Type]
    local B = D.Batch
    if not D.Hub then return 'NOT PLUGGED IN', 'bad', 'Cable it to a control unit' end
    if not D.Powered then return 'NO POWER', 'bad', 'Start the generator, main power on' end
    if not B then return 'IDLE', 'ok', M.Type == 'reactor' and 'Load ingredients at the hatch' or 'Waiting for a batch' end
    if B.State == 'loaded' then return 'LOADED', 'ok', 'Press START' end
    if B.State == 'filled' then return 'FILLED', 'ok', 'Add the reagent at the funnel' end
    if B.State == 'complete' then return 'COMPLETE', 'done', M.Type == 'reactor' and 'Pump to the secondary unit (control unit)' or 'Drain to storage (control unit)' end
    if M.Type == 'refiner' then
        if B.Settle >= Stage.Settle.After then return 'SETTLED', 'bad', 'Stir the mixture now' end
        return 'REFINING', 'ok', ('Stir within %ds'):format(Floor(Stage.Settle.After - B.Settle))
    end
    if not D.HeatTemp then return 'NO HEAT', 'bad', 'Switch on a heating unit' end
    if D.Pressure >= Stage.Pressure.Warn then return 'PRESSURE HIGH', 'bad', 'Press VENT now' end
    if D.Temp < Stage.Band[1] then return 'TEMP LOW', 'warn', 'Raise the heater setpoint' end
    if D.Temp > Stage.Band[2] then return 'TEMP HIGH', 'warn', 'Lower the heater setpoint' end
    return 'RUNNING', 'ok', 'In band, watch temperature and pressure'
end

local function Label(O) return Config.Placeables[O.Type].Label:upper() end

local function Short(M)
    local D = M.Data
    if M.Type == 'generator' then return D.Running and ('RUN %d%%'):format(Floor(D.Fuel)) or (D.Fuel <= 0 and 'NO FUEL' or ('OFF %d%%'):format(Floor(D.Fuel))), D.Running and 'ok' or 'bad' end
    if M.Type == 'heater' then
        if not D.Powered then return 'NO POWER', 'bad' end
        return D.Output and ('%d°C'):format(Floor(D.Output)) or 'OFF', D.Output and 'ok' or 'warn'
    end
    if M.Type == 'collector' then return ('%d/%d'):format(#D.Stored, Cfg.StorageSlots), #D.Stored >= Cfg.StorageSlots and 'warn' or 'ok' end
    if M.Type == 'controller' then return D.MainOn and 'ON' or 'OFF', D.Powered and 'ok' or 'bad' end
    local S, Lvl = LabClient.Status(M)
    return S, Lvl
end

-- The lab an object belongs to: its control unit first, then everything plugged into it.
function LabClient.Component(M)
    local Hub = M.Type == 'controller' and M or (M.Data.Hub and Placeables.Objects[M.Data.Hub])
    if not Hub then return { M } end
    local List = { Hub }
    for _, L in pairs(Hub.Data.Links or {}) do
        local O = Placeables.Objects[L.Id]
        if O then List[#List + 1] = O end
    end
    return List
end

local function Find(Hub, Type, Filter)
    for I, O in ipairs(LabClient.Component(Hub)) do
        if I > 1 and O.Type == Type and Filter(O) then return O end
    end
end

-- Panel buttons: { id, label, enabled, arg }
local function Btn(Id, Text, On, Arg) return { id = Id, label = Text, enabled = On == true, arg = Arg } end

local Content = {
    reactor = function(M)
        local D, Stage = M.Data, Cfg.Stages.reactor
        local S, Lvl, Prompt = LabClient.Status(M)
        return { type = 'reactor', title = 'MAIN PROCESS UNIT 01', status = S, level = Lvl, prompt = Prompt, temp = D.Temp, band = Stage.Band,
            heat = D.HeatTemp, pressure = D.Pressure, warn = Stage.Pressure.Warn, burst = Stage.Pressure.Burst,
            progress = D.Batch and D.Batch.Work / Stage.Work or 0, quality = D.Batch and D.Batch.Quality, power = D.Powered,
            buttons = {
                Btn('start', 'START', St(M) == 'loaded' and D.Powered),
                Btn('stop', 'STOP', St(M) == 'running'),
                Btn('vent', 'VENT', D.Pressure > 2.0),
                Btn('dump', 'DUMP', D.Batch ~= nil and St(M) ~= 'running'),
            } }
    end,
    heater = function(M)
        local D = M.Data
        local S, Lvl = Short(M)
        local Target
        for _, O in ipairs(LabClient.Component(M)) do if O.Type == 'reactor' then Target = O break end end
        local Up, Down = D.Setpoint < Cfg.Heater.Max, D.Setpoint > 0
        return { type = 'heater', title = 'HEATER UNIT 03', status = S, level = Lvl, on = D.On, setpoint = D.Setpoint, output = D.Output, power = D.Powered,
            target = Target and { name = Label(Target), temp = Target.Data.Temp, band = Cfg.Stages.reactor.Band } or nil,
            buttons = {
                Btn(D.On and 'heater_off' or 'heater_on', D.On and 'OFF' or 'ON', true),
                Btn('setpoint', '-50', Down, -5), Btn('setpoint', '-10', Down, -1), Btn('setpoint', '+10', Up, 1), Btn('setpoint', '+50', Up, 5),
            } }
    end,
    controller = function(M)
        local List, Alerts = {}, {}
        local Gen = M.Data.Links and M.Data.Links.power_in and Placeables.Objects[M.Data.Links.power_in.Id]
        for I, O in ipairs(LabClient.Component(M)) do
            if I > 1 then
                local S, Lvl = Short(O)
                List[#List + 1] = { name = Label(O), id = O.Id, status = S, level = Lvl }
                if Lvl == 'bad' then Alerts[#Alerts + 1] = ('%s #%d: %s'):format(Label(O), O.Id, S) end
            end
        end
        local CanPump = M.Data.Powered and Find(M, 'reactor', function(O) return St(O) == 'complete' end) ~= nil and Find(M, 'refiner', function(O) return not O.Data.Batch end) ~= nil
        local CanDrain = M.Data.Powered and Find(M, 'refiner', function(O) return St(O) == 'complete' end) ~= nil and Find(M, 'collector', function(O) return #O.Data.Stored < Cfg.StorageSlots end) ~= nil
        return { type = 'controller', title = 'CONTROL / DISTRIBUTION', main = M.Data.MainOn, power = M.Data.Powered,
            fuel = Gen and Gen.Data.Fuel, running = Gen and Gen.Data.Running, load = Gen and Gen.Data.Load, machines = List, alerts = Alerts,
            buttons = {
                Btn(M.Data.MainOn and 'main_off' or 'main_on', M.Data.MainOn and 'MAIN OFF' or 'MAIN ON', true),
                Btn('pump', 'PUMP > REFINER', CanPump),
                Btn('drain', 'DRAIN > STORAGE', CanDrain),
            } }
    end,
}

-- ── Screens: always-on display (surface) + control panel (screen session with mouse) ──

local Surfaces, Panel = {}, nil -- Panel = { Id } while I'm using a machine's panel

local function AddSurface(Obj, Ent)
    if Surfaces[Obj.Id] or (Panel and Panel.Id == Obj.Id) then return end
    local Id = 'fw-illegal:lab:' .. Obj.Id
    if DUI:AddSurface(Id, { Entity = Ent, Url = URL, Resolution = LabModels[Obj.Type].Screen.Resolution, Content = Content[Obj.Type](Obj) }) then Surfaces[Obj.Id] = Id end
end

local function RemoveSurface(Id)
    if Surfaces[Id] then DUI:RemoveSurface(Surfaces[Id]) Surfaces[Id] = nil end
end

Citizen.CreateThread(function()
    local Models = {}
    for Type in pairs(Content) do Models[#Models + 1] = Config.Placeables[Type].Model end
    DUI:RegisterScreen(PANEL, { Url = URL .. '?panel', Models = Models, Mirror = false })
end)

local function ClosePanel()
    if not Panel then return end
    local Id = Panel.Id
    Panel = nil
    DUI:StopFocus()
    DUI:Release(PANEL)
    local Obj, Ent = Placeables.Objects[Id], Placeables.Entities[Id]
    if Obj and Ent then AddSurface(Obj, Ent) end
end

function LabClient.OpenPanel(Obj)
    local Ent = Placeables.Entities[Obj.Id]
    if Panel or not Ent then return end
    Panel = { Id = Obj.Id }
    RemoveSurface(Obj.Id) -- my copy of the display makes room for the panel (others keep seeing it)
    if not DUI:Show(PANEL, Ent) then
        FW.Functions.Notify('The panel doesn\'t respond.', 'error')
        Panel = nil
        return AddSurface(Obj, Ent)
    end
    TaskTurnPedToFaceEntity(PlayerPedId(), Ent, 600)
    DUI:Focus(PANEL, { Mouse = true })
end

local function PushPanel()
    local M = Panel and Placeables.Objects[Panel.Id]
    if M then DUI:Send(PANEL, 'content', Content[M.Type](M)) end
end

AddEventHandler('fw-dui:Client:Shown', function(Name) if Name == PANEL then PushPanel() end end)
AddEventHandler('fw-dui:Client:Closed', function(Name) if Name == PANEL then ClosePanel() end end)

-- Panel buttons: only a button the panel offers right now goes through, and the server checks it again.
RegisterNUICallback('labPanel', function(Data, Cb)
    Cb({})
    local M = Panel and Placeables.Objects[Panel.Id]
    if not M or type(Data) ~= 'table' then return end
    for _, B in ipairs(Content[M.Type](M).buttons) do
        if B.id == Data.action and B.enabled and B.arg == Data.arg then
            return Citizen.CreateThread(function() LabClient.Run(M, B.id, B.arg) end)
        end
    end
end)

table.insert(LabClient.Spawn, function(Obj, Ent) if Content[Obj.Type] then AddSurface(Obj, Ent) end end)
table.insert(LabClient.Despawn, function(Obj)
    if Panel and Panel.Id == Obj.Id then ClosePanel() end
    RemoveSurface(Obj.Id)
end)

-- A change can show on several screens (the control unit lists its whole lab): refresh the lab's screens.
Placeables.OnChange(function(Id, Obj)
    if Panel and Panel.Id == Id and not Obj then return ClosePanel() end
    if not Obj or not Cfg.Sockets[Obj.Type] then return end
    for _, M in ipairs(LabClient.Component(Obj)) do
        if Surfaces[M.Id] then DUI:SetSurfaceContent(Surfaces[M.Id], Content[M.Type](M)) end
        if Panel and Panel.Id == M.Id then PushPanel() end
    end
end)

AddEventHandler('onResourceStop', function(Res)
    if Res ~= GetCurrentResourceName() then return end
    if Panel then DUI:Release(PANEL) end
    for _, Sid in pairs(Surfaces) do DUI:RemoveSurface(Sid) end
end)

-- ── Interact: physical jobs + opening the panels ───────────────────────────

local function Inspect(M)
    local D, Text = M.Data, nil
    if M.Type == 'generator' then Text = ('Fuel: %d%% | %s'):format(Floor(D.Fuel), D.Running and 'running' or 'stopped')
    elseif M.Type == 'collector' then
        local Sum = 0
        for _, S in ipairs(D.Stored) do Sum = Sum + S.Amount end
        Text = ('Storage: %d/%d batches | %d meth paste'):format(#D.Stored, Cfg.StorageSlots, Sum)
    else
        local S, _, Prompt = LabClient.Status(M)
        Text = S .. ' | ' .. Prompt
        if D.Batch then Text = Text .. (' | %d%% done | %d%% quality'):format(Floor(D.Batch.Work / Cfg.Stages[M.Type].Work * 100), Floor(D.Batch.Quality)) end
    end
    FW.Functions.Notify(Text, 'primary', 8000)
end

-- [type][point] = { { action, label, show(M) } }; 'panel' opens the screen, 'inspect' a notification, 'pickup'.
local Menus = {
    generator = {
        fuel = { { 'refuel', 'Refuel (full jerry can)', function(M) return M.Data.Fuel < Cfg.Generator.Capacity - 1 end } },
        controls = {
            { 'gen_start', 'Start the generator', function(M) return not M.Data.Running and M.Data.Fuel > 0 end },
            { 'gen_stop', 'Stop the generator', function(M) return M.Data.Running end },
            { 'inspect', 'Check fuel' }, { 'pickup' },
        },
    },
    controller = { controls = { { 'panel', 'Use control panel' }, { 'pickup' } } },
    heater = { controls = { { 'panel', 'Use control panel' }, { 'pickup' } } },
    reactor = {
        input = { { 'load', 'Load ingredients', function(M) return not M.Data.Batch end } },
        controls = { { 'panel', 'Use control panel' }, { 'pickup' } },
    },
    refiner = {
        input = { { 'reagent', 'Add reagent', function(M) return St(M) == 'filled' end } },
        controls = {
            { 'stir', 'Stir the mixture', function(M) return St(M) == 'running' end },
            { 'inspect', 'Check status' }, { 'pickup' },
        },
    },
    collector = { collect = { { 'collect', 'Collect meth paste', function(M) return #M.Data.Stored > 0 end }, { 'inspect', 'Check level' }, { 'pickup' } } },
}

table.insert(LabClient.Spawn, function(Obj)
    local Id = Obj.Id
    for Point, List in pairs(Menus[Obj.Type] or {}) do
        local Pos = Lab.PointPos(Obj, Point)
        local Options = {}
        for I, E in ipairs(List) do
            local Action, Text, Show = E[1], E[2], E[3]
            if Action == 'pickup' then
                Options[#Options + 1] = Placeables.PickupOption(Obj)
            else
                Options[#Options + 1] = { name = ('lab:%s:%d'):format(Action, I), label = Text,
                    canInteract = function() local M = LabClient.Get(Id) return M ~= nil and not Panel and (not Show or Show(M) == true) end,
                    action = Placeables.Async(function()
                        local M = LabClient.Get(Id)
                        if not M then return end
                        if Action == 'inspect' then return Inspect(M) end
                        if Action == 'panel' then return LabClient.OpenPanel(M) end
                        LabClient.Run(M, Action, nil, Pos)
                    end) }
            end
        end
        LabClient.AddPoint(Obj, Pos, ('lab:%d:%s'):format(Id, Point), Options)
    end
end)
