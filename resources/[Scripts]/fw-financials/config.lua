Config = Config or {}

-- Counters where the bank menu opens (interact points, one per teller window)
Config.BankPoints = {
    -- Fleeca
    vec3(147.00, -1040.35, 29.74), vec3(147.52, -1038.93, 29.74), vec3(148.04, -1037.52, 29.74), -- Legion Square
    vec3(311.33, -278.71, 54.53), vec3(311.85, -277.29, 54.53), vec3(312.37, -275.88, 54.53), -- Pink Cage
    vec3(-353.84, -49.57, 49.41), vec3(-353.35, -48.14, 49.41), vec3(-352.85, -46.72, 49.41), -- Burton
    vec3(-1214.90, -332.58, 38.15), vec3(-1215.59, -331.23, 38.15), vec3(-1216.27, -329.88, 38.15), -- Lifeinvader
    vec3(-2962.06, 480.06, 16.07), vec3(-2963.57, 480.13, 16.07), vec3(-2965.07, 480.20, 16.07), -- Great Ocean Highway
    vec3(1177.89, 2707.44, 38.46), vec3(1177.89, 2705.93, 38.46), vec3(1177.89, 2704.42, 38.46), -- Harmony
    -- Blaine County Savings
    vec3(-110.74, 6468.32, 31.99), vec3(-111.80, 6469.38, 31.99), vec3(-112.86, 6470.44, 31.99),
    -- Bay City Bank, Pacific Standard
    vec3(-1308.54, -823.69, 17.15),
    vec3(268.05, 217.65, 106.28),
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
