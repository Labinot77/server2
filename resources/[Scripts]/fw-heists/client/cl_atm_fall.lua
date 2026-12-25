-- How things leave a pried open ATM (cl_atm_robbery.lua): the inner body tips out of its frame and tumbles to the
-- ground, money rolls drop out after it. Calculated here instead of by the game's physics, which jams the body in the
-- frame and the wall. It also ends the same way for every player.
local Step, Gravity = 1 / 120, 9.81

-- Side view of the fall: y = towards the wall, z = up, Tilt in radians (forward).
-- B = the body in ATM space: Front, Back (y), Bottom, Top (z). Ground = z of the ground in ATM space.
-- Returns the model's { y, z, tilt } for every Step.
function ATMFallPath(B, Ground, Slide)
    local Path = {}
    local HalfY, HalfZ = (B.Back - B.Front) / 2, (B.Top - B.Bottom) / 2
    local CenterY, CenterZ = B.Front + HalfY, B.Bottom + HalfZ
    local Inertia = (HalfY ^ 2 + HalfZ ^ 2) / 3 -- of a box, per kg
    local Y, Z, Tilt = CenterY, CenterZ, 0.0
    local VelY, VelZ, Spin = 0.0, 0.0, 0.0

    local function Save()
        local S, C = math.sin(Tilt), math.cos(Tilt)
        Path[#Path + 1] = { Y - CenterY * C + CenterZ * S, Z - CenterY * S - CenterZ * C, Tilt }
    end

    -- Dragged out until its weight hangs over the edge
    local Frames = math.floor(0.3 / Step)
    for i = 1, Frames do
        Y = CenterY - Slide * (i / Frames) ^ 2
        Save()
    end

    -- Tips over the edge of the frame
    local ArmY, ArmZ = Y - B.Front, HalfZ
    local Turn = Inertia + ArmY ^ 2 + ArmZ ^ 2
    while Tilt < 0.75 do
        local S, C = math.sin(Tilt), math.cos(Tilt)
        local OffY, OffZ = ArmY * C - ArmZ * S, ArmY * S + ArmZ * C
        Spin = Spin + math.max(-Gravity * OffY / Turn, 0.5) * Step
        Tilt = Tilt + Spin * Step
        Y, Z, VelY, VelZ = B.Front + OffY, B.Bottom + OffZ, -Spin * OffZ, Spin * OffY
        Save()
    end

    -- Falls and tumbles until it lies still
    for _ = 1, 4 / Step do
        VelZ = VelZ - Gravity * Step
        for _, Corner in ipairs({ { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 } }) do
            local S, C = math.sin(Tilt), math.cos(Tilt)
            local OffY = Corner[1] * HalfY * C - Corner[2] * HalfZ * S
            local OffZ = Corner[1] * HalfY * S + Corner[2] * HalfZ * C
            local Into = VelZ + Spin * OffY
            if Z + OffZ <= Ground and Into < 0 then
                local Push = -Into * (Into < -1.0 and 1.2 or 1.0) / (1 + OffY ^ 2 / Inertia)
                VelZ, Spin = VelZ + Push, Spin + OffY * Push / Inertia
                local Along = VelY - Spin * OffZ
                local Grip = math.max(-0.5 * Push, math.min(0.5 * Push, -Along / (1 + OffZ ^ 2 / Inertia)))
                VelY, Spin = VelY + Grip, Spin - OffZ * Grip / Inertia
            end
        end
        Y, Z, Tilt = Y + VelY * Step, Z + VelZ * Step, Tilt + Spin * Step

        -- never below the ground
        local S, C = math.abs(math.sin(Tilt)), math.abs(math.cos(Tilt))
        Z = math.max(Z, Ground + HalfY * S + HalfZ * C)
        Save()
        local Now, Before = Path[#Path], Path[#Path - 12]
        if math.abs(Now[1] - Before[1]) + math.abs(Now[2] - Before[2]) + math.abs(Now[3] - Before[3]) < 0.01 then break end
    end

    -- Flat on the side it landed on
    local Side = math.floor(Tilt / (math.pi / 2) + 0.5)
    Tilt, Z = Side * math.pi / 2, Ground + (Side % 2 == 0 and HalfZ or HalfY)
    Save()
    return Path
end

-- The part of the ground the landed body covers, in ATM space, and how high its top is
function ATMLandedBox(B, Last, Ground)
    local S, C = math.sin(Last[3]), math.cos(Last[3])
    local MinY, MaxY, Top = math.huge, -math.huge, -math.huge
    for _, Y in ipairs({ B.Front, B.Back }) do
        for _, Z in ipairs({ B.Bottom, B.Top }) do
            local AtY = Last[1] + Y * C - Z * S
            MinY, MaxY, Top = math.min(MinY, AtY), math.max(MaxY, AtY), math.max(Top, Last[2] + Y * S + Z * C)
        end
    end
    return { MinY = MinY, MaxY = MaxY, Side = B.Side, Top = math.max(Top, Ground) }
end

-- A money roll falls over the edge of the frame and hops to Offset (x, y in ATM space), on the ground or on the body
function ATMRollPath(Offset, Landed, Ground, Radius, Front)
    local From = vector3(math.max(-0.35, math.min(0.35, Offset.x * 0.4)), Front * 0.15, 0.72)
    local Start, Path = From, {}
    for _, Hop in ipairs({ { 0.6, 1.0 }, { 0.88, 0.9 }, { 1.0, 0.45 } }) do -- { part of the way, speed upwards }
        local X, Y = Start.x + (Offset.x - Start.x) * Hop[1], Start.y + (Offset.y - Start.y) * Hop[1]
        local OnBody = math.abs(X) < Landed.Side and Y > Landed.MinY and Y < Landed.MaxY
        local To = vector3(X, Y, (OnBody and Landed.Top or Ground) + Radius)
        local Up = math.max(Hop[2], math.sqrt(2 * Gravity * math.max(To.z - From.z + 0.05, 0.0))) -- enough to get up there
        Path[#Path + 1] = { From = From, To = To, Up = Up, Time = (Up + math.sqrt(Up ^ 2 + 2 * Gravity * (From.z - To.z))) / Gravity }
        From = To
    end
    return Path
end

function ATMRollAt(Hop, T)
    local Time = Hop.Time * T
    return vector3(Hop.From.x + (Hop.To.x - Hop.From.x) * T, Hop.From.y + (Hop.To.y - Hop.From.y) * T, Hop.From.z + Hop.Up * Time - Gravity / 2 * Time ^ 2)
end
