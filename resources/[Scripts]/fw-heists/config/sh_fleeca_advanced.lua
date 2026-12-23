Config = Config or {}

-- Staff door of every Fleeca (v_ilev_gb_teldr, Config.Fleeca[x].StaffDoor + DoorIds[1]): pried open with a crowbar once the
-- branch is offline (client/cl_fleeca_door.lua, server/sv_fleeca_door.lua).
Config.FleecaDoor = {
    Item = 'weapon_crowbar',                      -- in hand + in the inventory
    Model = 'v_ilev_gb_teldr',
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
    Trolley = { MarkedBills = { 60, 90 }, Cash = { 2500, 4500 } }, -- vault trolley payout (sv_trolley.lua)

    -- Passwords are Word + 2 digits. The real one and the decoys always start with different letters.
    Words = { 'Biscuit', 'Smokey', 'Harold', 'Legion', 'Pacific', 'Vinewood', 'Marlowe', 'Rockford', 'Zancudo', 'Tongva', 'Grapeseed', 'Elysian' },
}
