Config = Config or {}

Config.Zones = {
    {
        center = vector3(148.08, -1039.14, 29.37),
        heading = 159.8,
        length = 4.1,
        width = 1.1,
        minZ = 28.37,
        maxZ = 30.39
    },
    {
        center = vector3(312.41, -277.50, 54.16),
        heading = 159.9,
        length = 4.1,
        width = 1.1,
        minZ = 53.16,
        maxZ = 55.18
    },
    {
        center = vector3(-352.78, -48.34, 49.04),
        heading = 160.9,
        length = 4.1,
        width = 1.1,
        minZ = 48.04,
        maxZ = 50.06
    },
    {
        center = vector3(-1215.05, -330.96, 37.78),
        heading = 206.9,
        length = 4.1,
        width = 1.1,
        minZ = 36.78,
        maxZ = 38.80
    },
    {
        center = vector3(-2963.54, 480.73, 15.70),
        heading = 267.5,
        length = 4.1,
        width = 1.1,
        minZ = 14.70,
        maxZ = 16.72
    },
    {
        center = vector3(1177.29, 2705.93, 38.09),
        heading = 0.0,
        length = 4.1,
        width = 1.1,
        minZ = 37.09,
        maxZ = 39.11
    },
    {
        center = vector3(-109.8, 6468.95, 31.63),
        length = 1.0,
        width = 1.0,
        heading = 315,
        minZ = 30.63,
        maxZ = 32.63
    },
    {
        center = vector3(-1308.54, -823.69, 17.15),
        heading = 37.0,
        length = 1.0,
        width = 1.8,
        minZ = 16.15,
        maxZ = 18.15
    },
    {
        center = vector3(268.05, 217.65, 106.28),
        length = 3.75,
        width = 1.0,
        heading = 340,
        minZ = 105.28,
        maxZ = 107.88
    }
}

-- ATM screen (DUI on the ATM itself, drawn by fw-dui). Screen textures + cameras: fw-dui/config/sh_config.lua
Config.ATM = {
    BankName = 'FLEECA',
    RenderDistance = 15.0,  -- (unused since fw-dui location pools: idle ATMs keep their normal screen)
    CursorSensitivity = 13.0,
    TestCommand = 'atmtest', -- opens the nearest ATM (false to disable)

    Withdraw = {
        QuickAmounts = { 100, 500, 1000, 5000 },
        MaxPerTransaction = 10000,
        DailyLimit = 50000, -- per character per day (resets at midnight / restart)
        MaxDigits = 6,
    },

    -- Cash = where the cash prop slides out (offsets from the ATM).
    -- Sheet = true: the screen is only a corner of a shared texture (stock prop_fleeca_atm uses prop_fleece_emis),
    -- so the page squeezes its UI into that corner. Leave it off when the model has its own screen texture.
    -- IdleSheet = the same for the idle screen on the original model (fw-dui Idle). Stock prop_fleeca_atm: set its fw-dui
    -- Idle = { Texture = 'prop_fleece_emis' } and IdleSheet = true here (the sign panels on that sheet go dark).
    Models = {
        ['prop_fleeca_atm'] = { Cash = { X = -0.11, StartY = 0.15, EndY = -0.15, Z = 0.95 }, IdleSheet = true }, -- copies: own screen texture; idle: prop_fleece_emis
        ['prop_atm_01'] = { Cash = { X = -0.05, StartY = -0.20, EndY = -0.35, Z = 0.75 } },
        ['prop_atm_02'] = { Cash = { X = -0.11, StartY = 0.15, EndY = -0.15, Z = 0.95 } },
        ['prop_atm_03'] = { Cash = { X = -0.11, StartY = 0.15, EndY = -0.15, Z = 0.95 } },
    },

    Text = {
        invalid_amount = 'Invalid amount',
        insufficient_funds = 'Insufficient funds',
        over_limit = 'Over the single withdrawal limit',
        daily_limit = 'Daily limit reached',
        no_permission = 'No withdraw access on this account',
        error = 'Transaction failed',
        take_cash = 'Please take your cash',
        no_accounts = 'No accounts found',
        no_atm = 'No ATM nearby',
        atm_busy = 'Someone is using this ATM',
        atms_full = 'All ATMs here are busy, try again in a moment',
    },
}
