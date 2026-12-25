Config = Config or {}

-- Robbable ATMs. Frame + Body are the original model split in two (same pivot), streamed from stream/:
-- the frame stays on the wall, the body falls out. Add more ATMs here once their split models exist.
Config.ATMs = {
    [GetHashKey("prop_fleeca_atm")] = "prop_fleeca_atm",
}

Config.ATMModels = {
    prop_fleeca_atm = {
        Frame = 'fw_fleeca_atm_frame', Body = 'fw_fleeca_atm_body',
        PryOffset = vec3(0.52, -0.15, 1.2),          -- pry point: right side bar
        Stand = vector3(0.574, -0.585, 25.0),        -- where the player pries: x, y, heading. Puts the crowbar in the seam
        StepBack = vector3(1.15, -0.95, 45.0),       -- where he goes when the body comes down
        Box = { Front = -0.166, Back = 0.14, Bottom = 0.659, Top = 1.762, Side = 0.443 }, -- size of Body, for the fall
    },
}

-- Crowbar ATM robbery (cl_atm_robbery.lua / sv_atm_robbery.lua)
Config.ATMRobbery = {
    Item = 'weapon_crowbar',      -- must be in hand (selected weapon) and in the inventory
    RequiredCops = 0,
    InteractDistance = 1.2,       -- "Pry open" prompt range
    MaxDistance = 3.0,            -- server-side distance check (player <-> ATM)
    Cooldown = 60 * 60,           -- seconds per ATM (stays broken and unusable until then)
    PlayerCooldown = 5 * 60,      -- seconds between robberies per player
    Minigame = {                  -- options of fw-ui's StartPryMinigame (fw-ui/client/cl_pry.lua)
        Stages = 3,               -- bars under the ring
        PressesPerStage = 12,     -- E presses to fill the ring once
        Decay = 0.35,             -- ring lost per second when not pressing
        MinInterval = 70,         -- ms between counted presses (anti macro, also the server's minimum time)
        TimeLimit = 20000,        -- ms to finish
    },
    -- GTA's own clip of breaking a crate open with a crowbar. All times are a part of the clip (0 to 1).
    Pry = {
        Dict = 'anim@scripted@player@mission@trn_ig1_loot@male@', Name = 'loot', Length = 7433, -- ms
        Crowbar = 'w_me_crowbar', Bone = 28422,
        Start = 0.121,            -- swings the crowbar into the seam
        Stroke = { 0.323, 0.386 }, -- every E press pushes the crowbar from the first towards the second
        Finish = 0.433,           -- end of the last heave (the hand lets go right after)
        Back = 300,               -- ms to pull back before the last heave
        Speed = 0.5,              -- of the last heave
    },
    Roll = { Item = 'money-roll', Model = 'sf_prop_sf_cash_roll_01a', Radius = 0.036 },
    Reward = { Min = 6, Max = 16 }, -- total money rolls, split over the drops
    Drops = { Min = 6, Max = 10 },
    DropRadius = { 0.6, 1.8 },    -- metres in front of the ATM
    DropInterval = 700,           -- ms between two drops falling out
    DropLifetime = 10 * 60,       -- seconds before uncollected cash disappears
    PickupDistance = 1.5,
    PickupTime = 1000,
    BodySlide = 0.25,             -- metres the last heave pulls the body out, then it tips over by its own weight
    Front = -1,                   -- side the ATM screen faces on the model's Y axis
}

-- ms from the start of the last heave until the body comes loose
function ATMHeaveTime()
    local P = Config.ATMRobbery.Pry
    return P.Back + math.floor((P.Stroke[2] - P.Stroke[1]) * P.Length / P.Speed)
end

function ATMKey(Coords)
    return ('%.1f:%.1f:%.1f'):format(Coords.x, Coords.y, Coords.z)
end

-- Local ATM offset (x = right, y = forward) to world coords, the same on server and client
function ATMOffsetToWorld(Coords, Heading, Offset)
    local H = math.rad(Heading)
    local S, C = math.sin(H), math.cos(H)
    return vector3(Coords.x + Offset.x * C - Offset.y * S, Coords.y + Offset.x * S + Offset.y * C, Coords.z)
end
