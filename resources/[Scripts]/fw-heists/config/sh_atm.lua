Config = Config or {}

-- Robbable ATMs. Frame + Body are the original model split in two (same pivot), streamed from stream/:
-- the frame stays on the wall, the body falls out. Add more ATMs here once their split models exist.
Config.ATMs = {
    [GetHashKey("prop_fleeca_atm")] = "prop_fleeca_atm",
}

Config.ATMModels = {
    prop_fleeca_atm = { Frame = 'fw_fleeca_atm_frame', Body = 'fw_fleeca_atm_body', PryOffset = vec3(0.52, -0.15, 1.2) }, -- pry point: right side bar
}

-- Crowbar ATM robbery (cl_atm_robbery.lua / sv_atm_robbery.lua)
Config.ATMRobbery = {
    Item = 'weapon_crowbar',      -- must be in hand (selected weapon) and in the inventory
    RequiredCops = 0,
    InteractDistance = 1.2,       -- "Pry open" prompt range
    MaxDistance = 3.0,            -- server-side distance check (player <-> ATM)
    Cooldown = 60 * 60,           -- seconds per ATM (stays broken and unusable until then)
    PlayerCooldown = 5 * 60,      -- seconds between robberies per player
    PryTime = 8000,               -- ms of prying after the minigame
    Minigame = {
        Stages = 3,               -- bars under the ring
        PressesPerStage = 12,     -- E presses to fill the ring once
        Decay = 0.35,             -- ring lost per second when not pressing
        MinInterval = 70,         -- ms between counted presses (anti macro, also the server's minimum time)
        TimeLimit = 20000,        -- ms to finish
    },
    Reward = { Min = 1500, Max = 4000 }, -- total cash, split over the drops
    Drops = { Min = 6, Max = 10 },
    DropRadius = { 0.7, 1.8 },    -- metres in front of the ATM
    DropLifetime = 10 * 60,       -- seconds before uncollected cash disappears
    PickupDistance = 1.5,
    PickupTime = 1000,
    CashModel = 'prop_cash_pile_01',
    BodyPopOut = 0.45,            -- metres the ATM unit slides out of its frame (collision off) before it drops
    BodyPopTime = 300,            -- ms for that slide
    BodyPush = 2.0,               -- small forward impulse once it drops, so it tips over
    Front = -1,                   -- side the ATM screen faces on the model's Y axis
    Anim = { Dict = 'veh@break_in@0h@p_m_one@', Name = 'low_force_entry_ds' },
}

function ATMKey(Coords)
    return ('%.1f:%.1f:%.1f'):format(Coords.x, Coords.y, Coords.z)
end

-- Local ATM offset (x = right, y = forward) to world coords, the same on server and client
function ATMOffsetToWorld(Coords, Heading, Offset)
    local H = math.rad(Heading)
    local S, C = math.sin(H), math.cos(H)
    return vector3(Coords.x + Offset.x * C - Offset.y * S, Coords.y + Offset.x * S + Offset.y * C, Coords.z)
end
