Apartments = {} -- [Id] = unit

for I, A in ipairs(Config.Apartments) do
    A.Label = ('Apartment %s-%d%02d'):format(A.Tower, A.Floor, A.Unit)
    A.DoorInfo = 'APT_' .. A.Id
    A.HouseId = Config.VirtualHouseBase + I
    Apartments[A.Id] = A
end

function GetApartmentByHouseId(HouseId)
    return Config.Apartments[(tonumber(HouseId) or 0) - Config.VirtualHouseBase]
end

-- Point in the frame of Origin (vec4, w = heading) -> world, and back.
function ToWorld(Origin, P)
    local R = math.rad(Origin.w)
    local C, S = math.cos(R), math.sin(R)
    return vec3(Origin.x + P.x * C - P.y * S, Origin.y + P.x * S + P.y * C, Origin.z + P.z)
end

function ToLocal(Origin, P)
    local R = math.rad(Origin.w)
    local C, S = math.cos(R), math.sin(R)
    local Dx, Dy = P.x - Origin.x, P.y - Origin.y
    return vec3(Dx * C + Dy * S, -Dx * S + Dy * C, P.z - Origin.z)
end

-- Rotations (order 2, degrees): units only differ by heading.
local function Wrap(H) return (H + 180.0) % 360.0 - 180.0 end
function RotToWorld(Origin, R) return vec3(R.x, R.y, Wrap(R.z + Origin.w)) end
function RotToLocal(Origin, R) return vec3(R.x, R.y, Wrap(R.z - Origin.w)) end

function GetZonePoints(A)
    local X, Y, List = Config.Room.HalfX, Config.Room.HalfY, {}
    for _, P in ipairs({ { -X, -Y }, { X, -Y }, { X, Y }, { -X, Y } }) do
        local W = ToWorld(A.Origin, vec3(P[1], P[2], 0.0))
        List[#List + 1] = vector2(W.x, W.y)
    end
    return List
end

function IsInApartment(A, P)
    local L = ToLocal(A.Origin, P)
    return math.abs(L.x) <= Config.Room.HalfX and math.abs(L.y) <= Config.Room.HalfY
        and L.z >= Config.Room.Floor - 0.5 and L.z <= Config.Room.Ceiling
end

-- Stairwell point of a tower on a floor (1 = ground). Point = vec3 or vec4 (w = heading in stairwell coordinates).
function GetTowerPoint(Tower, Point, Floor)
    local T = Config.Towers[Tower]
    local P = ToWorld(T.Stairs, vec3(Point.x, Point.y, Point.z + ((Floor or 1) - 1) * Config.FloorHeight))
    return vec4(P.x, P.y, P.z, ((Point.w or 0.0) + T.Stairs.w) % 360.0)
end
