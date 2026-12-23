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

Config.Fleeca = {
    -- Legion Square
    {
        Center = vector3(149.46, -1040.57, 29.37),
        Vault = vector3(147.41, -1044.96, 29.37),
        PowerBox = { vector3(138.72, -1056.53, 29.19), 1.8, 1.6, 340, 28.19, 32.19 },
        StaffDoor = vector3(144.36, -1043.19, 29.53),
        VaultDoor = {
            Open = 160.0,
            Closed = 250.0,
        },
        DoorIds = {
            "FLEECA_LEGIONSQUARE_SERVICE",
            "FLEECA_LEGIONSQUARE_TO_VAULT",
            "FLEECA_LEGIONSQUARE_VAULT_GATE"
        },
        -- Advanced robbery (config/sh_fleeca_advanced.lua). Replaces thermite + lockpick for this bank.
        Advanced = {
            Name = 'Legion Square',
            Wifi = 'Fleeca_LegionSquare', -- network name in Bugger
            Trolley = vector4(150.20, -1046.00, 29.37, 70.0), -- cash trolley in the vault, spawned when the vault door opens
            Terminal = vector3(147.22, -1041.10, 29.15), -- the monitor closest to this point is the terminal (/duiprop prop_monitor_01a)
            Notes = { -- only read on the very first start (moved into the database): place notes with /stickynotes
                vector4(146.68, -1038.38, 29.37, 276.23),
                vector4(146.68, -1039.38, 29.37, 276.23),
                vector4(145.68, -1038.38, 29.37, 276.23),
                vector4(147.68, -1038.38, 29.37, 276.23), -- estimates, move to the desks you want
                vector4(145.68, -1039.38, 29.37, 276.23),
            },
            -- Terminal doors, in order (the 2nd code can only be generated once the 1st door is open).
            -- Door = fw-doors name, Panel = position + heading of its security panel (Config.FleecaAdvanced.Models.Panel).
            -- The panels are static map props: take the position from the ymap (CodeWalker) or look at it + /duiprop <model>,
            -- PanelModel = this door's own copy of the panel, so both panels can show a page at once (like the ATMs).
            -- Rules = how many instructions the code gets. Vault = true: also swings the vault door (v_ilev_gb_vauldr) open.
            -- Deposit boxes: config/sh_depobox.lua
            Doors = {
                { Label = 'Vault door', Desc = 'Vault corridor to vault keypad.', Door = 'FLEECA_LEGIONSQUARE_VAULT_DOOR', Panel = vector4(147.18, -1046.25, 29.56, 249.8), Rules = 1, Vault = true },
                { Label = 'Security door', Desc = 'Security door inside the vault.', Door = 'FLEECA_LEGIONSQUARE_VAULT_GATE', Panel = vector4(148.45, -1046.66, 29.60, 160.0), Rules = 2,
                  PanelModel = 'v_corp_bk_secpanel_dui_02' }, -- own panel copy (falls back to the shared one until it's streamed)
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
        Vault = vector3(311.54, -283.4, 54.16),
        PowerBox = { vector3(320.04, -316.0, 51.13), 1.8, 1.6, 252, 50.13, 54.13 },
        StaffDoor = vector3(308.69, -281.56, 54.33),
        VaultDoor = {
            Open = 160.0,
            Closed = 250.0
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
        Vault = vector3(-353.3, -54.12, 49.04),
        PowerBox = { vector3(-352.33, -45.49, 54.42), 1.8, 1.6, 341, 53.42, 57.42 },
        StaffDoor = vector3(-356.42, -52.46, 49.20),
        VaultDoor = {
            Open = 160.0,
            Closed = 250.0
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
        Vault = vector3(-1211.24, -335.39, 37.78),
        PowerBox = { vector3(-1217.13, -333.02, 42.12), 1.8, 1.6, 297, 41.12, 45.12 },
        StaffDoor = vector3(-1214.62, -336.44, 37.94),
        VaultDoor = {
            Open = 205.0,
            Closed = 295.0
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
        Vault = vector3(1175.95, 2711.74, 38.09),
        PowerBox = { vector3(1173.85, 2722.68, 38.0), 1.8, 1.6, 0, 37.0, 41.0 },
        StaffDoor = vector3(1179.72, 2711.7, 38.09),
        VaultDoor = {
            Open = 356.0,
            Closed = 90.0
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
        Vault = vector3(-2957.63, 481.65, 15.7),
        PowerBox = { vector3(-2949.69, 487.69, 15.3), 1.8, 1.6, 357, 14.3, 18.3 },
        StaffDoor = vector3(-2958.00, 478.00, 15.85),
        VaultDoor = {
            Open = -92.0,
            Closed = -2.0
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