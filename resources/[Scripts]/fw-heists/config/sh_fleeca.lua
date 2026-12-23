Config = Config or {}

function GetFleecaPrefix(FleecaId)
    return "fleeca-" .. FleecaId .. "-"
end

Config.FleecaOptions = {
    Gate = {
        {
            Name = 'open',
            Icon = 'fas fa-project-diagram',
            Label = 'Open',
            EventType = 'Client',
            EventName = 'fw-heists:Client:Fleeca:HackGate',
            EventParams = {},
            Enabled = function(Entity)
                return true
            end,
        }
    }
}

Config.FleecaReset = 120 -- minutes: every bank goes back to normal with new codes (waits until robbers left)

Config.Fleeca = {
    -- Legion Square
    {
        Center = vector3(149.46, -1040.57, 29.37),
        Vault = vector3(149.71, -1043.46, 29.37),
        PowerBox = { vector3(138.72, -1056.53, 29.19), 1.8, 1.6, 340, 28.19, 32.19 },
        StaffDoor = vector3(146.96, -1041.20, 29.64),
        VaultDoor = {
            Open = 69.85,
            Closed = 159.85,
        },
        DoorIds = {
            "FLEECA_LEGIONSQUARE_SERVICE",
            "FLEECA_LEGIONSQUARE_TO_VAULT",
            "FLEECA_LEGIONSQUARE_VAULT_GATE"
        },
        -- Advanced robbery (config/sh_fleeca_advanced.lua). Replaces thermite + lockpick for this bank.
        Advanced = {
            Name = 'Legion Square',
            Lobby = vector3(147.70, -1040.70, 29.37), -- in front of the staff door (/fleecatest tp staff)
            Terminal = vector3(146.01, -1039.98, 29.37), -- the monitor closest to this point is the terminal (/duiprop prop_monitor_01a)
            Notes = { -- only read on the very first start (moved into the database): place notes with /stickynotes
                vector4(146.694, -1039.426, 29.383, 159.8),
                vector4(144.323, -1037.555, 29.263, 159.8),
                vector4(145.401, -1045.183, 29.178, 159.8),
                vector4(143.486, -1044.480, 29.178, 159.8), -- counter, filing cabinet, two office desks and the loans desk
                vector4(153.492, -1039.450, 29.178, 159.8),
            },
            -- Terminal doors, in order (the 2nd code can only be generated once the 1st door is open).
            -- Door = fw-doors name, Panel = position + heading of its keypad in the bank interior (Config.FleecaAdvanced.Models.Panel).
            -- Rules = how many instructions the code gets. Vault = true: also swings the vault door (v_ilev_gb_vauldr) open.
            -- Delay = seconds between the right code and the door opening, Close = seconds until it closes again (countdowns on the keypad).
            -- Deposit boxes: config/sh_depobox.lua
            Doors = {
                { Label = 'Vault door', Desc = 'Vault corridor to vault keypad.', Door = 'FLEECA_LEGIONSQUARE_VAULT_DOOR', Panel = vector4(149.503, -1044.020, 29.568, 159.8), Rules = 1, Vault = true, Delay = 300, Close = 900 },
                { Label = 'Security door', Desc = 'Security door inside the vault.', Door = 'FLEECA_LEGIONSQUARE_VAULT_GATE', Panel = vector4(148.465, -1046.618, 29.568, 159.8), Rules = 2 },
            },
        },
        Zones = {
            -- Gate Hack
            {
                Center = vector3(148.45, -1046.66, 29.37),
                Length = 0.15,
                Width = 0.45,
                Heading = 340,
                MinZ = 29.27,
                MaxZ = 29.87,
                Options = Config.FleecaOptions.Gate
            },
        }
    },

    -- Pink Cage
    {
        Center = vector3(313.47, -278.82, 54.17),
        Vault = vector3(314.04, -281.83, 54.16),
        PowerBox = { vector3(320.04, -316.0, 51.13), 1.8, 1.6, 252, 50.13, 54.13 },
        StaffDoor = vector3(311.29, -279.57, 54.44),
        VaultDoor = {
            Open = 69.87,
            Closed = 159.87
        },
        DoorIds = {
            "FLEECA_PINKCAGE_SERVICE",
            "FLEECA_PINKCAGE_TO_VAULT",
            "FLEECA_PINKCAGE_VAULT_GATE"
        },
        Zones = {
            -- Gate Hack
            {
                Center = vector3(312.8, -285.01, 54.16),
                Length = 0.15,
                Width = 0.45,
                Heading = 340,
                MinZ = 54.06,
                MaxZ = 54.66,
                Options = Config.FleecaOptions.Gate
            },
        }
    },

    -- Burton (Hawick Ave. / Gallery Bank)
    {
        Center = vector3(-351.25, -49.79, 49.04),
        Vault = vector3(-351.07, -52.64, 49.04),
        PowerBox = { vector3(-352.33, -45.49, 54.42), 1.8, 1.6, 341, 53.42, 57.42 },
        StaffDoor = vector3(-353.86, -50.43, 49.31),
        VaultDoor = {
            Open = 70.86,
            Closed = 160.86
        },
        DoorIds = {
            "FLEECA_BURTON_SERVICE",
            "FLEECA_BURTON_TO_VAULT",
            "FLEECA_BURTON_VAULT_GATE"
        },
        Zones = {
            -- Gate Hack
            {
                Center = vector3(-352.26, -55.83, 49.03),
                Length = 0.15,
                Width = 0.45,
                Heading = 341,
                MinZ = 48.98,
                MaxZ = 49.53,
                Options = Config.FleecaOptions.Gate
            },
        }
    },

    -- Life Invader
    {
        Center = vector3(-1212.39, -330.39, 37.78),
        Vault = vector3(-1210.77, -332.71, 37.78),
        PowerBox = { vector3(-1217.13, -333.02, 42.12), 1.8, 1.6, 297, 41.12, 45.12 },
        StaffDoor = vector3(-1214.30, -333.18, 38.06),
        VaultDoor = {
            Open = 116.86,
            Closed = 206.86
        },
        DoorIds = {
            "FLEECA_LIFEINVADER_SERVICE",
            "FLEECA_LIFEINVADER_TO_VAULT",
            "FLEECA_LIFEINVADER_VAULT_GATE"
        },
        Zones = {
            -- Gate Hack
            {
                Center = vector3(-1209.29, -335.8, 37.79),
                Length = 0.15,
                Width = 0.45,
                Heading = 27,
                MinZ = 37.69,
                MaxZ = 38.29,
                Options = Config.FleecaOptions.Gate
            },
        }
    },

    -- Harmony
    {
        Center = vector3(1176.26, 2706.8, 38.09),
        Vault = vector3(1174.27, 2709.43, 38.09),
        PowerBox = { vector3(1173.85, 2722.68, 38.0), 1.8, 1.6, 0, 37.0, 41.0 },
        StaffDoor = vector3(1177.63, 2708.26, 38.36),
        VaultDoor = {
            Open = 270.00,
            Closed = 0.00
        },
        DoorIds = {
            "FLEECA_HARMONY_SERVICE",
            "FLEECA_HARMONY_TO_VAULT",
            "FLEECA_HARMONY_VAULT_GATE"
        },
        Zones = {
            -- Gate Hack
            {
                Center = vector3(1174.35, 2712.85, 38.09),
                Length = 0.15,
                Width = 0.45,
                Heading = 0,
                MinZ = 37.99,
                MaxZ = 38.59,
                Options = Config.FleecaOptions.Gate
            },
        }
    },

    -- Great Ocean Hwy
    {
        Center = vector3(-2962.67, 482.96, 15.7),
        Vault = vector3(-2959.91, 483.60, 15.70),
        PowerBox = { vector3(-2949.69, 487.69, 15.3), 1.8, 1.6, 357, 14.3, 18.3 },
        StaffDoor = vector3(-2961.23, 480.29, 15.97),
        VaultDoor = {
            Open = 177.54,
            Closed = 267.54
        },
        DoorIds = {
            "FLEECA_GREATOCEANHWY_SERVICE",
            "FLEECA_GREATOCEANHWY_TO_VAULT",
            "FLEECA_GREATOCEANHWY_VAULT_GATE"
        },
        Zones = {
            -- Gate Hack
            {
                Center = vector3(-2956.48, 483.36, 15.7),
                Length = 0.15,
                Width = 0.45,
                Heading = 267,
                MinZ = 15.6,
                MaxZ = 16.2,
                Options = Config.FleecaOptions.Gate
            },
        }
    },
}