Config = Config or {}

-- Store registers (cl_stores.lua / sv_stores.lua). Offsets are local to the till: x = right, y = back, z = up.
Config.Register = {
    Item = 'screwdriver',
    MapModel = 'prop_till_01',     -- the fixed till in the map, hidden while ours stands there
    Model = 'p_till_01_s',         -- same till with a drawer that opens
    MaxDistance = 2.5,             -- server-side distance check (player <-> till)
    InteractDistance = 1.3,
    Cooldown = 30 * 60,            -- seconds the drawer stays open before it can be robbed again
    MinTime = 2000,                -- ms, faster than this is refused by the server
    MaxTime = 60000,               -- ms, a robbery that takes longer is cancelled
    Minigame = { Difficulty = 'Easy', Stages = 3, Label = 'Press repeatedly to pry' }, -- options of fw-ui's StartPryMinigame
    -- Stand = where the player stands at the till: x, y, heading
    Pry = { Dict = 'missfbi3_toothpull', Intro = 'pull_tooth_intro_player', IntroTime = 850, Loop = 'pull_tooth_loop_player', Stand = vector3(-0.32, -0.93, 30.0) },
    -- Pulls the drawer out: a part of the clip, from Start (0 to 1). DrawerAt = ms until the drawer moves with the hands
    Pull = { Dict = 'anim@amb@business@cfm@cfm_cut_sheets@', Name = 'load_and_tune_guilotine_v1_billcutter', Start = 0.302, Duration = 1500, DrawerAt = 550, Stand = vector3(-0.02, -0.75, 0.0) },
    Drawer = { Dict = 'mp_am_hold_up', Open = 'holdup_victim_20s_till', Start = 0.452, Speed = 0.4, Opened = 'till_end_loop_till', Bone = 'P_Till_01_S_Drawer' },
    -- The screwdriver in the hand. Change the model here for another prop.
    Hand = { Model = 'prop_tool_screwdvr01', Bone = 28422, Offset = vector3(0.092, 0.064, -0.001), Rotation = vector3(105.0, 0.0, -17.5) },
    Cash = {
        Model = 'fwb_till_cash_01',
        Packs = { 2, 4 },         -- at least 2, at most 8
        Stand = vector3(0.0, -0.67, 0.0),
        PickupTime = 1200,         -- ms per stack
        Anim = { Dict = 'oddjobs@shop_robbery@rob_till', Name = 'loop' },
        Slots = {                  -- on the drawer, one per compartment: front row first
            vector3(-0.0379, 0.0797, -0.0268), vector3(0.0416, 0.0797, -0.0268), vector3(-0.1218, 0.0797, -0.0268), vector3(0.1224, 0.0797, -0.0268),
            vector3(-0.0379, 0.2258, -0.0268), vector3(0.0416, 0.2258, -0.0268), vector3(-0.1218, 0.2258, -0.0268), vector3(0.1224, 0.2258, -0.0268),
        },
        -- Totals, split over the packs. The second values are with the 'Stores' buff.
        Money = { { 80, 170 }, { 100, 210 } },
        Rolls = { Item = 'money-roll', Chance = 43, Amount = { { 1, 4 }, { 2, 6 } } },
        Usb = { Item = 'heist-loot-usb', Chance = 15 },
    },
}

-- Exact position and heading of the tills in the map
Config.Registers = {
    vector4(24.946, -1344.955, 29.612, 270.0),
    vector4(24.946, -1347.288, 29.612, 270.0),
    vector4(-48.507, -1759.229, 29.535, 50.0),
    vector4(-47.198, -1757.670, 29.535, 50.0),
    vector4(1134.812, -982.362, 46.520, 276.7),
    vector4(-706.638, -915.724, 19.330, 90.0),
    vector4(-706.638, -913.689, 19.330, 90.0),
    vector4(-1222.330, -907.823, 12.431, 32.7),
    vector4(373.595, 328.589, 103.681, 255.9),
    vector4(373.026, 326.326, 103.681, 255.9),
    vector4(1164.559, -324.894, 69.319, 100.0),
    vector4(1164.206, -322.889, 69.319, 100.0),
    vector4(-1486.672, -378.464, 40.268, 133.8),
    vector4(-2967.027, 390.904, 15.148, 85.2),
    vector4(-3041.357, 584.267, 8.024, 17.8),
    vector4(-3039.134, 584.979, 8.024, 17.8),
    vector4(-3244.573, 1000.658, 12.945, 355.1),
    vector4(-3242.248, 1000.458, 12.945, 355.1),
    vector4(548.597, 2671.256, 42.271, 97.5),
    vector4(548.902, 2668.941, 42.271, 97.5),
    vector4(1165.958, 2710.201, 38.262, 178.8),
    vector4(2678.251, 3279.834, 55.356, 330.9),
    vector4(2676.212, 3280.969, 55.356, 330.9),
    vector4(1959.323, 3742.289, 32.458, 300.0),
    vector4(1960.490, 3740.268, 32.458, 300.0),
    vector4(1696.640, 4924.538, 42.178, 325.0),
    vector4(1698.307, 4923.371, 42.178, 325.0),
    vector4(1729.329, 6417.124, 35.152, 243.6),
    vector4(1728.293, 6415.033, 35.152, 243.6),
    vector4(2554.875, 381.386, 108.738, 357.7),
    vector4(2557.207, 381.293, 108.738, 357.7),
    vector4(-160.677, 6321.802, 31.691, 313.8),
    vector4(160.874, 6641.294, 31.814, 225.0),
    vector4(162.524, 6642.944, 31.814, 225.0),
    vector4(-1820.465, 793.817, 138.213, 132.5),
    vector4(-1819.091, 792.316, 138.206, 132.5),
}
