Config = Config or {}

-- Staff door of every Fleeca (fw-doors MapProp, Config.Fleeca[x].StaffDoor + DoorIds[1]): pried open with a crowbar once the
-- branch is offline (client/cl_fleeca_door.lua, server/sv_fleeca_door.lua).
Config.FleecaDoor = {
    Item = 'weapon_crowbar',                      -- in hand + in the inventory
    Model = 'fwb_fleeca_staffdoor',               -- prop door from fw-doors
    MaxDistance = 3.0,                            -- server-side distance check (player <-> door)
    PryTime = 4000,                               -- ms of prying after the minigame
    Minigame = { Stages = 3, PressesPerStage = 12, Decay = 0.35, MinInterval = 70, TimeLimit = 20000 }, -- see Config.ATMRobbery.Minigame
    Anim = { Dict = 'veh@break_in@0h@p_m_one@', Name = 'low_force_entry_ds' },
}

-- Advanced Fleeca: power box (cutters: internet down) -> staff door (crowbar) -> lobby terminal (password from sticky notes)
-- -> door codes -> keypads next to the vault + security door. Per bank settings: Config.Fleeca[x].Advanced (sh_fleeca.lua).
Config.FleecaAdvanced = {
    Items = { Cutters = 'heavy-cutters' },
    Models = { Monitor = 'prop_monitor_01a', Panel = 'v_corp_bk_secpanel' }, -- Panel = the bank interior's own keypad

    CutTime = 7500,                               -- ms to cut the internet connection
    -- Sticky notes: config/sh_stickynotes.lua + /stickynotes. ServiceAges below = their "serviced <age> ago".
    -- "Backdoor code, last serviced <age> ago": random per robbery, the most recent one has the real password
    ServiceAges = { { '2 days', 2 }, { '5 days', 5 }, { '1 week', 7 }, { '10 days', 10 }, { '2 weeks', 14 }, { '3 weeks', 21 }, { '1 month', 30 }, { '2 months', 60 } },
    MaxAttempts = 3,                              -- wrong passwords before the terminal locks
    Lockout = 60,                                 -- seconds
    CodeLifetime = 30,                            -- seconds an access code stays valid
    CodeMemorise = 4,                             -- seconds the number shows before the instructions
    User = 'Harold Whitmore',

    -- Loot on the vault table (cl_fleeca_table.lua, sv_fleeca_table.lua). Spots: position inside the
    -- interior + the direction you face while grabbing.
    Table = {
        Hide = { 'v_10_gendepo_box01', 'v_10_gendepo_box01_lid' }, -- map props removed from the table
        Center = vector4(-7.04, 8.11, 0.83, 0.0),
        MaxDistance = 3.0,                        -- server-side distance check
        MinTime = 7,                              -- seconds: a full grab can't be faster than this
        Bag = 'hei_p_m_bag_var22_arm_s',
        Lift = 0.096,                             -- the table in the grab animations is this much higher than this one
        Types = {
            Cash = { Label = 'Grab cash', Model = 'h4_prop_h4_cash_stack_01a', Dict = 'anim@scripted@heist@ig1_table_grab@cash@male@', Clip = 'grab_cash', Items = { markedbills = { 30, 45 } }, Money = { 1250, 2250 } },
            Gold = { Label = 'Grab gold', Model = 'h4_prop_h4_gold_stack_01a', Dict = 'anim@scripted@heist@ig1_table_grab@gold@male@', Clip = 'grab_gold', Items = { goldbar = { 4, 8 } } },
        },
        Spots = {
            { Type = 'Cash', Coords = vector4(-7.235, 8.204, 0.759, 270.0) }, -- from the left end of the table
            { Type = 'Gold', Coords = vector4(-6.635, 8.150, 0.759, 0.0) },   -- from the front
            { Type = 'Cash', Coords = vector4(-6.060, 8.204, 0.759, 90.0) },  -- from the right end
        },
    },

    -- Passwords are Word + 2 digits. The real one and the decoys always start with different letters.
    Words = { 'Biscuit', 'Smokey', 'Harold', 'Legion', 'Pacific', 'Vinewood', 'Marlowe', 'Rockford', 'Zancudo', 'Tongva', 'Grapeseed', 'Elysian' },
}
