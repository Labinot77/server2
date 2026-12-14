-- Industrial lab: player-placed machines (config/sh_placeables.lua) cabled together socket by socket.
-- Model attachment points: config/sh_labmodels.lua. Shared client / server.
Config = Config or {}

Config.Lab = {
    -- Who may do what with someone's machines: 'owner', 'gang' (owner's fw-laptop gang) or 'anyone'.
    Access = { Use = 'gang', Modify = 'gang', Pickup = 'owner' },
    ActionRange = 2.5, -- server check: player to the point they act on

    -- One cable for everything: used up when plugged in, given back when unplugged.
    Cable = { Item = 'lab_cable', Label = 'lab cable', Length = 8.0, Rope = 4 },

    -- The one socket each machine plugs in with. The control unit is the hub: the generator goes into its
    -- 'supply' socket, every other machine into any of its free 'port' sockets.
    Sockets = {
        generator = { power_out_1 = 'source' },
        controller = {
            power_in = 'supply',
            power_out_1 = 'port', power_out_2 = 'port', power_out_3 = 'port', power_out_4 = 'port',
            control_1 = 'port', control_2 = 'port', control_3 = 'port', control_4 = 'port',
        },
        reactor = { power_in = 'machine' },
        refiner = { power_in = 'machine' },
        heater = { power_in = 'machine' },
        collector = { process_in = 'machine' },
    },

    Ambient = 20.0, -- °C, machines without heat cool down to this

    Generator = {
        Capacity = 100.0,                -- fuel %
        PerCan = 100.0,                  -- a full jerry_can (Info.Fuel missing or >= 100) is used up
        Idle = 0.012, PerLoad = 0.014,   -- fuel % per second running, + per powered machine (~25 min at full load)
    },

    Heater = {
        Max = 300, Step = 10,            -- setpoint °C
        Drift = 30, DriftEvery = { 120, 240 }, -- the element wanders up to ±Drift °C from its setpoint now and then
        Response = 40.0,                 -- seconds for a heated machine to close ~63% of the gap to the heat
    },

    -- Fictional processing stages. Work = seconds in band, Band = °C range.
    Stages = {
        reactor = {
            Label = 'Reaction', Work = 600, Band = { 160, 200 }, Exotherm = 25, -- extra °C by the end of the stage
            Ingredients = { { Item = 'meth_chemicals', Amount = 2 }, { Item = 'meth_coolant', Amount = 1 } },
            Pressure = { Rate = 0.035, Warn = 11.0, Burst = 15.0, After = 3.0, Penalty = 20 }, -- bar/s per 100 °C above 100
        },
        refiner = {
            Label = 'Refining', Work = 420, -- no heat: it needs stirring
            Ingredients = { { Item = 'meth_reagent', Amount = 1 } },
            Settle = { After = 120, Penalty = 0.03 }, -- stir every After seconds, quality %/s lost while settled
        },
    },
    OffBand = 0.04,    -- quality %/s lost per 10 °C outside the band (no progress meanwhile)
    Output = { Item = 'meth_paste', Amount = { 6, 14 } }, -- by quality 0..100
    StorageSlots = 3,  -- batches one storage unit holds

    Tick = 5,          -- server simulation step, seconds
}

-- ── Shared helpers ─────────────────────────────────────────────────────────

Lab = Lab or {}

function Lab.Offset(Obj, V)
    local R = math.rad(Obj.Heading)
    local C, S = math.cos(R), math.sin(R)
    return vec3(Obj.Coords.x + V.x * C - V.y * S, Obj.Coords.y + V.x * S + V.y * C, Obj.Coords.z + V.z)
end

function Lab.Dir(Obj, V)
    local R = math.rad(Obj.Heading)
    local C, S = math.cos(R), math.sin(R)
    return vec3(V.x * C - V.y * S, V.x * S + V.y * C, V.z)
end

function Lab.SocketPos(Obj, Socket)
    local S = LabModels[Obj.Type].Sockets[Socket]
    return Lab.Offset(Obj, S.Pos)
end

function Lab.PointPos(Obj, Point) return Lab.Offset(Obj, LabModels[Obj.Type].Points[Point]) end

function Lab.SocketDef(Type, Socket) return Config.Lab.Sockets[Type] and Config.Lab.Sockets[Type][Socket] end

-- Can a cable run from (A, SA) to (B, SB)? Generator source <-> control unit supply, machine <-> control unit port.
function Lab.CanPair(A, SA, B, SB)
    if not A or not B or A.Id == B.Id then return false end
    local RA, RB = Lab.SocketDef(A.Type, SA), Lab.SocketDef(B.Type, SB)
    if not RA or not RB then return false end
    local Pair = RA < RB and RA .. RB or RB .. RA
    if Pair ~= 'sourcesupply' and Pair ~= 'machineport' then return false end
    if (A.Data.Links or {})[SA] or (B.Data.Links or {})[SB] then return false end
    if RA == 'machine' or RA == 'source' then -- a machine plugs into one control unit only
        for _ in pairs(A.Data.Links or {}) do return false end
    end
    if RB == 'machine' or RB == 'source' then
        for _ in pairs(B.Data.Links or {}) do return false end
    end
    return #(Lab.SocketPos(A, SA) - Lab.SocketPos(B, SB)) <= Config.Lab.Cable.Length
end
