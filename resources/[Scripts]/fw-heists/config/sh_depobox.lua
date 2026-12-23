Config = Config or {}

-- Openable deposit boxes in the vault of every Fleeca (cl_depobox.lua / sv_depobox.lua).
-- The holes for these boxes are part of the vault model (v_10_gen_country_bank, streamed from this resource).
Config.DepositBoxes = {
    Item = 'heist-drill-basic',
    Models = { Door = 'fwb_depobox_door_%02d', Hole = 'fwb_depobox_drilled', Tin = 'hei_prop_heist_deposit_box' },
    Room = 'bankvault',           -- interior room the props are drawn in
    OpenAngle = 105.0,
    OpenTime = 450,               -- ms
    MaxDistance = 2.5,            -- server-side distance check (player <-> box)
    InteractDistance = 1.3,
    DrillTimeout = 300,           -- seconds before a stalled drill attempt frees the box
    MinDrillTime = 25000,         -- ms (taking the drill out + the fastest possible drilling), faster than this is refused by the server
    -- The vault table inside the interior: robbers walk around it
    Table = { Min = vector2(-7.52, 7.79), Max = vector2(-5.78, 8.62) },
    -- The robber takes the drill out of a bag, drills the lock and opens the door. The box is taken separately (TakeTime, TakeAnim).
    Drill = {
        Dict = 'anim@heists@fleeca_bank@drilling',
        Bag = 'hei_p_m_bag_var22_arm_s', Model = 'hei_prop_heist_drill',
        SceneZ = 1.145,                       -- height of the animations inside the interior
        Tip = vector3(0.241, 0.013, 0.012),   -- tip of the drill in the animations
        Length = 0.603,                       -- hand to tip
        MaxLift = 0.05,                       -- the animation fits one height: lift the robber this much, then point the drill up
        -- ms into an animation
        Grab = 3500,                          -- intro: the drill leaves the bag
        Away = { exit = 1650, outro = 1800 }, -- the drill is back in the bag (stopped / drilled out)
        Open = 2400, Opened = 2850, PickUp = 3900, -- outro: door opens, is open, robber picks up the bag
    },
    TakeTime = 2500,              -- ms
    TakeAnim = { Dict = 'oddjobs@shop_robbery@rob_till', Name = 'loop' },
    UsbChance = 30,               -- % chance of an extra heist-loot-usb per box
    -- Position of the bank interior, same order as Config.Fleeca
    Interiors = {
        vector4(145.4168, -1039.2770, 28.4379, 159.846), -- Legion Square
        vector4(309.7465, -277.6442, 53.2346, 159.866), -- Pink Cage
        vector4(-355.4359, -48.5326, 48.1064, 160.860), -- Burton
        vector4(-1216.7616, -333.0008, 36.8508, 206.864), -- Life Invader
        vector4(1179.7448, 2706.9850, 37.1578, 0.000), -- Harmony
        vector4(-2962.5913, 478.2380, 14.7669, 267.542), -- Great Ocean Hwy
    },
    -- Hinge position inside the interior. Gate = behind the security door.
    Boxes = {
        { Number = 132, Coords = vector4(-5.8369, 3.4838, 1.3574, 180.0), Width = 0.3967 },
        { Number = 204, Coords = vector4(-8.2147, 4.2969, 1.1634, 90.0), Width = 0.3822 },
        { Number = 266, Coords = vector4(-4.2148, 7.5431, 1.3574, -90.0), Width = 0.4070, Gate = true },
        { Number = 270, Coords = vector4(-4.2148, 8.8420, 1.1634, -90.0), Width = 0.4070, Gate = true },
        { Number = 353, Coords = vector4(-7.2678, 10.1186, 1.3574, 0.0), Width = 0.3643, Gate = true },
        { Number = 366, Coords = vector4(-6.0969, 10.1186, 1.1634, 0.0), Width = 0.3643, Gate = true },
        { Number = 449, Coords = vector4(-8.7837, 7.1341, 1.3574, 90.0), Width = 0.4070, Gate = true },
        { Number = 459, Coords = vector4(-8.7837, 8.4330, 1.1634, 90.0), Width = 0.4070, Gate = true },
    },
}

-- Position + heading inside the bank interior -> world.
function FleecaToWorld(FleecaId, B)
    local I = Config.DepositBoxes.Interiors[FleecaId]
    local A = math.rad(I.w)
    local Cos, Sin = math.cos(A), math.sin(A)
    return vector4(I.x + B.x * Cos - B.y * Sin, I.y + B.x * Sin + B.y * Cos, I.z + B.z, (I.w + B.w) % 360.0)
end

function WorldToFleeca(FleecaId, C)
    local I = Config.DepositBoxes.Interiors[FleecaId]
    local A, X, Y = math.rad(-I.w), C.x - I.x, C.y - I.y
    return vector3(X * math.cos(A) - Y * math.sin(A), X * math.sin(A) + Y * math.cos(A), C.z - I.z)
end

-- Hinge of a box. Local axes of a door: x = towards the lock, y = into the wall.
function GetDepositBoxCoords(FleecaId, BoxId) return FleecaToWorld(FleecaId, Config.DepositBoxes.Boxes[BoxId].Coords) end

-- Does the line A -> B cross the vault table (+ Margin)? Points inside the interior.
local function CrossesTable(A, B, Margin)
    local T, From, To = Config.DepositBoxes.Table, 0.0, 1.0
    for _, Axis in ipairs({ 'x', 'y' }) do
        local Low, High, Delta = T.Min[Axis] - Margin, T.Max[Axis] + Margin, B[Axis] - A[Axis]
        if math.abs(Delta) < 0.001 then
            if A[Axis] < Low or A[Axis] > High then return false end
        else
            local In, Out = (Low - A[Axis]) / Delta, (High - A[Axis]) / Delta
            From, To = math.max(From, math.min(In, Out)), math.min(To, math.max(In, Out))
        end
    end
    return From < To
end

-- Shortest way From -> To (world) around the vault table: { corner, corner, To }
function FleecaWalkPath(FleecaId, From, To)
    local T, Out = Config.DepositBoxes.Table, 0.45
    local A, B = WorldToFleeca(FleecaId, From), WorldToFleeca(FleecaId, To)
    if not CrossesTable(A, B, 0.2) then return { To } end

    local Corners = { -- in order around the table
        vector3(T.Min.x - Out, T.Min.y - Out, A.z), vector3(T.Max.x + Out, T.Min.y - Out, A.z),
        vector3(T.Max.x + Out, T.Max.y + Out, A.z), vector3(T.Min.x - Out, T.Max.y + Out, A.z),
    }
    local Best, Length = {}, math.huge
    local function Try(First, Last, Margin)
        local Dist = #(A - First) + #(First - Last) + #(Last - B)
        if Dist < Length and not CrossesTable(A, First, Margin) and not CrossesTable(Last, B, 0.2) then
            Best, Length = First == Last and { First } or { First, Last }, Dist
        end
    end
    for _, Margin in ipairs({ 0.2, 0.0 }) do -- 0.0: already standing against the table
        for i, Corner in ipairs(Corners) do
            Try(Corner, Corner, Margin)
            Try(Corner, Corners[i % 4 + 1], Margin)
            Try(Corners[i % 4 + 1], Corner, Margin)
        end
        if Best[1] then break end
    end

    local Path = {}
    for i, P in ipairs(Best) do Path[i] = FleecaToWorld(FleecaId, vector4(P.x, P.y, P.z, 0.0)).xyz end
    Path[#Path + 1] = To
    return Path
end
