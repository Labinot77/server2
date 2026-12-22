Config = Config or {}

-- Crackable store safes (cl_safes.lua / sv_safes.lua). Offsets are local to the safe: x = right, y = back, z = up.
-- Z values named "floor" are metres above the store floor instead.
Config.StoreSafe = {
    Item = 'heist-safecracking',  -- required in the inventory
    Models = { Body = 'ch_prop_ch_arcade_safe_body', Door = 'fwb_safe_door_01', Dial = 'fwb_safe_dial_01', Cash = 'v_corp_cashpack' },
    DialOffset = vector3(-0.3493185, -0.0205078, 0.4159657), -- dial centre on the door, spins on its Y axis
    OpenAngle = 100.0,
    MaxDistance = 2.5,            -- server-side distance check (player <-> safe)
    InteractDistance = 1.5,
    Cooldown = 30 * 60,           -- seconds the safe stays open before it locks again
    Minigame = {
        Locks = 3,                -- directions alternate: right, left, right
        Ticks = 100,              -- clicks in a full turn
        Travel = { 30, 95 },      -- clicks to the next number
        Tolerance = 1,            -- clicks you may be off
        Speed = { 50.0, 200.0 },  -- degrees per second, from tapping to holding
        SlowSpeed = 15.0,         -- degrees per second with SHIFT held
        RampTime = 1.5,           -- seconds of holding to reach full speed
        MaxMistakes = 3,
        TimeLimit = 90000,        -- ms
        MinTime = 2500,           -- ms, faster than this is refused by the server
    },
    Player = { Offset = vector2(-0.629, -0.47), Dict = 'mini@safe_cracking' }, -- where the player stands while cracking
    Camera = { From = vector3(0.05, -0.8, 0.65), Fov = 40.0 },                 -- looks at the dial
    -- Handle turn + door pull. The scene has its own origin, measured from the clip. Start skips its dial turning.
    Open = { Dict = 'anim_heist@arcade_property@arcade_safe_open@%s@', Clip = 'safe_open', Length = 6500, Start = 3000,
        Origin = vector2(-1.205, 6.154), Floor = -1.603, Yaw = 90.0,
        Door = { { 4150, 0.0 }, { 4400, 26.0 }, { 4600, 55.0 }, { 4800, 90.0 }, { 4900, 100.0 } } }, -- clip ms, door angle
    Cash = {
        Item = 'money-roll', Reward = { 8, 17 }, -- total rolls, split over the packs
        Packs = { 4, 6 },
        BonusChance = 3, Bonus = 'gruppe6', -- % chance that one pack also holds this item
        PickupTime = 1200, PickupDistance = 1.5,
        Anim = { Dict = 'oddjobs@shop_robbery@rob_till', Name = 'loop' },
        Slots = {                 -- front row first
            vector3(-0.2195, 0.17, 0.02), vector3(-0.3695, 0.17, 0.02), vector3(-0.0695, 0.17, 0.02),
            vector3(-0.2195, 0.39, 0.02), vector3(-0.3695, 0.39, 0.02), vector3(-0.0695, 0.39, 0.02),
        },
    },
}

-- Height = safe base above the floor. Hide = map props standing in the way: { model, x, y, floor z }
local Stand = { Model = 'v_res_tre_bedsidetable', Offset = vector2(-0.225, 0.275) }
Config.SafeStores = {
    ['247'] = { Height = 0.805, Stand = Stand, Hide = { { 'prop_crate_11d', -0.078, 0.252, 0.0 } } },
    gas = { Height = 0.819, Hide = { { 'prop_inout_tray_02', -0.166, 0.317, 0.78 }, { 'v_res_mousemat', -0.368, -0.05, 0.8 } } },
    liquor = { Height = 0.801, Stand = Stand, Hide = { { 'prop_rub_stool', 0.139, -0.304, 0.23 }, { 'prop_hobo_seat_01', -0.507, -0.232, 0.18 }, { 'prop_hobo_seat_01', -0.507, -1.312, 0.18 } } },
}

Config.Safes = {
    { Store = '247',    Coords = vector4(30.949, -1339.309, 29.302, 0.0) },
    { Store = 'gas',    Coords = vector4(-44.113, -1748.458, 29.240, 49.99) },
    { Store = 'liquor', Coords = vector4(1125.340, -979.831, 45.216, 7.84) },
    { Store = 'gas',    Coords = vector4(-710.198, -904.649, 19.035, 90.0) },
    { Store = 'liquor', Coords = vector4(-1220.450, -917.445, 11.127, 123.86) },
    { Store = '247',    Coords = vector4(380.794, 332.600, 103.371, 345.88) },
    { Store = 'gas',    Coords = vector4(1159.130, -314.606, 69.025, 100.0) },
    { Store = 'liquor', Coords = vector4(-1477.590, -374.771, 38.964, 224.93) },
    { Store = 'liquor', Coords = vector4(-2958.246, 386.544, 13.843, 176.39) },
    { Store = '247',    Coords = vector4(-3048.564, 588.261, 7.714, 107.76) },
    { Store = '247',    Coords = vector4(-3249.682, 1007.124, 12.635, 85.07) },
    { Store = '247',    Coords = vector4(543.687, 2662.560, 41.961, 187.5) },
    { Store = 'liquor', Coords = vector4(1169.757, 2719.239, 36.958, 270.0) },
    { Store = '247',    Coords = vector4(2674.203, 3288.961, 55.046, 60.87) },
    { Store = '247',    Coords = vector4(1961.699, 3750.180, 32.148, 30.0) },
    { Store = 'gas',    Coords = vector4(1707.753, 4921.102, 41.883, 325.0) },
    { Store = '247',    Coords = vector4(1737.215, 6419.517, 34.842, 333.64) },
    { Store = '247',    Coords = vector4(2549.473, 387.609, 108.428, 87.72) },
    { Store = 'liquor', Coords = vector4(-169.754, 6318.098, 30.387, 45.0) },
    { Store = '247',    Coords = vector4(170.761, 6642.691, 31.504, 315.0) },
    { Store = 'gas',    Coords = vector4(-1829.198, 798.078, 138.018, 132.47) },
}

-- Safe-local offset to world coords. A vector2 lands on the store floor, plus FloorZ.
function SafeToWorld(Safe, Offset, FloorZ)
    local Pos = ATMOffsetToWorld(Safe.Coords.xyz, Safe.Coords.w, Offset)
    return Pos + vector3(0.0, 0.0, type(Offset) == 'vector3' and Offset.z or (FloorZ or 0.0) - Config.SafeStores[Safe.Store].Height)
end
