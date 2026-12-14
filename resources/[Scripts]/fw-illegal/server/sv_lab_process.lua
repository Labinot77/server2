-- Lab simulation (server, every Config.Lab.Tick s): generator fuel, heater drift, machine temperature,
-- reactor pressure, stage progress and quality. Players keep the temperature in band, vent, stir, refuel.
LabSim = {}
local Cfg = Config.Lab
local Last = os.time()

-- Mail whoever started the batch / owns the machine (only if online).
function LabSim.Notify(Cid, Text)
    local Player = Cid and FW.Functions.GetPlayerByCitizenId(Cid)
    if Player then TriggerEvent('fw-phone:Server:Mails:AddMail', 'Plant Monitor', '#LAB', Text, Player.PlayerData.source) end
end

local function Approach(T, Target, Dt) return T + (Target - T) * (1 - math.exp(-Dt / Cfg.Heater.Response)) end

-- Band check: 0 in band, else how many 10 °C steps outside.
local function OffBand(T, Band)
    if T < Band[1] then return math.ceil((Band[1] - T) / 10) end
    if T > Band[2] then return math.ceil((T - Band[2]) / 10) end
    return 0
end

local function Generator(G, Dt)
    local D = G.Data
    if not D.Running then return end
    D.Fuel = math.max(0, D.Fuel - (Cfg.Generator.Idle + Cfg.Generator.PerLoad * LabNet.Load(G)) * Dt)
    if D.Fuel <= 0 then
        D.Running = false
        LabSim.Notify(G.Owner, 'The generator ran out of fuel. The lab has no power.')
    end
end

local function Heater(H, Now)
    local D = H.Data
    if Now >= (D.DriftNext or 0) then -- the element wanders off its setpoint: players have to correct it
        D.Drift = math.random(-Cfg.Heater.Drift // 5, Cfg.Heater.Drift // 5) * 5
        D.DriftNext = Now + math.random(Cfg.Heater.DriftEvery[1], Cfg.Heater.DriftEvery[2])
    end
    local Active = D.On and LabNet.Powered(H)
    D.Output = Active and math.max(Cfg.Ambient, D.Setpoint + D.Drift) or nil
end

local function Finish(M, Stage)
    local B = M.Data.Batch
    B.State = 'complete'
    LabSim.Notify(B.Owner, ('%s finished (%d%% quality). It is waiting for the next step.'):format(Stage.Label, math.floor(B.Quality)))
end

local function Ruin(M, Why)
    LabSim.Notify(M.Data.Batch.Owner, 'A batch was ruined: ' .. Why)
    M.Data.Batch = nil
end

local function Process(M, Dt)
    local D, Stage = M.Data, Cfg.Stages[M.Type]
    local B = D.Batch
    local Running = B and B.State == 'running' and LabNet.Powered(M)
    local Target = (M.Type == 'reactor' and LabNet.HeatTemp(M)) or Cfg.Ambient
    if Running and Stage.Exotherm then Target = Target + Stage.Exotherm * math.min(1, B.Work / Stage.Work) end -- reaction heats itself up
    D.Temp = Approach(D.Temp, Target, Dt)

    if M.Type == 'reactor' then
        local P = Stage.Pressure
        if Running and D.Temp > 100 then
            D.Pressure = D.Pressure + P.Rate * (D.Temp - 100) / 100 * Dt
        elseif D.Temp < 100 then
            D.Pressure = math.max(1.0, D.Pressure - 0.02 * Dt) -- cools off, pressure settles
        end
        if D.Pressure >= P.Burst then
            D.Pressure = P.After
            if B then B.Quality = B.Quality - P.Penalty end
            LabSim.Notify(B and B.Owner or M.Owner, 'Pressure burst on the main processing unit! Vent it in time.')
        end
    end
    if not Running then return end

    local Off = Stage.Band and OffBand(D.Temp, Stage.Band) or 0
    if M.Type == 'refiner' then
        B.Settle = B.Settle + Dt
        if B.Settle >= Stage.Settle.After then -- settled mixture: no progress until someone stirs it
            B.Quality = B.Quality - Stage.Settle.Penalty * Dt
            if B.Quality <= 0 then Ruin(M, 'the mixture settled and spoiled.') end
            return
        end
    end
    if Off == 0 then
        B.Work = math.min(Stage.Work, B.Work + Dt)
        if B.Work >= Stage.Work then Finish(M, Stage) end
    else
        B.Quality = B.Quality - Cfg.OffBand * Off * Dt
    end
    if B.Quality <= 0 then Ruin(M, 'the quality dropped to nothing.') end
end

Citizen.CreateThread(function()
    while true do
        Citizen.Wait(Cfg.Tick * 1000)
        local Now = os.time()
        local Dt = math.min(30, Now - Last)
        Last = Now
        if Placeables.Loaded and Dt > 0 then
            local Machines = {}
            for _, O in pairs(Placeables.Objects) do if not O.Removing and Cfg.Sockets[O.Type] then Machines[#Machines + 1] = O end end
            -- order matters: fuel decides power, heaters decide heat, then the processing machines
            for _, O in ipairs(Machines) do if O.Type == 'generator' then Generator(O, Dt) end end
            for _, O in ipairs(Machines) do if O.Type == 'heater' then Heater(O, Now) end end
            for _, O in ipairs(Machines) do if Cfg.Stages[O.Type] then Process(O, Dt) end end
            for _, O in ipairs(Machines) do LabNet.Sync(O) end -- only what changed goes out
        end
    end
end)
