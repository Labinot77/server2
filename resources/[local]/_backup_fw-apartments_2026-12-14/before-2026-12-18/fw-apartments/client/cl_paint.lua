-- Apartment colours. Walls, floor and ceiling share one concrete texture with the hallways, so nothing is swapped:
-- each coloured surface of the unit you stand in is covered with tinted fw-walls plaster panels (local props, flush
-- with the shell, no collision). Other units and the hallways never change. Colours come from the fw-housing tablet.
local Cfg, Sh = Config.Paint, Config.Shell
local Pieces = nil  -- { { Hash, D = size, C = model centre } }
local Fits = {}     -- [hash:axes:width] = { p, r, y } rotation relative to the unit's heading
local Current = nil -- { Key, Entities }

-- // Surfaces as rectangles: N = normal axis, At = plane, In = +1 / -1 into the room, A / B = the two other axes \\ --

local F, C, W = Sh.Floor, Sh.Ceiling, Sh.Windows
local RECTS = {
    -- door wall (x = MinX): beside and above the door
    { 'Walls', 'x', Sh.MinX, 1, 'y', 'z', Sh.MinY, Sh.Door.Y0, F, C },
    { 'Walls', 'x', Sh.MinX, 1, 'y', 'z', Sh.Door.Y1, Sh.MaxY, F, C },
    { 'Walls', 'x', Sh.MinX, 1, 'y', 'z', Sh.Door.Y0, Sh.Door.Y1, Sh.Door.Top, C },
    -- window wall (x = MaxX): below, above, and between the windows
    { 'Walls', 'x', Sh.MaxX, -1, 'y', 'z', Sh.MinY, Sh.MaxY, F, W.Bottom },
    { 'Walls', 'x', Sh.MaxX, -1, 'y', 'z', Sh.MinY, Sh.MaxY, W.Top, C },
    { 'Walls', 'x', Sh.MaxX, -1, 'y', 'z', Sh.MinY, W[1][1], W.Bottom, W.Top },
    { 'Walls', 'x', Sh.MaxX, -1, 'y', 'z', W[1][2], W[2][1], W.Bottom, W.Top },
    { 'Walls', 'x', Sh.MaxX, -1, 'y', 'z', W[2][2], Sh.MaxY, W.Bottom, W.Top },
    -- side walls
    { 'Walls', 'y', Sh.MinY, 1, 'x', 'z', Sh.MinX, Sh.MaxX, F, C },
    { 'Walls', 'y', Sh.MaxY, -1, 'x', 'z', Sh.MinX, Sh.MaxX, F, C },
    { 'Floor', 'z', F, 1, 'x', 'y', Sh.MinX, Sh.MaxX, Sh.MinY, Sh.MaxY },
    { 'Ceiling', 'z', C, -1, 'x', 'y', Sh.MinX, Sh.MaxX, Sh.MinY, Sh.MaxY },
}

local function Nearest(Hex)
    local R, G, B = tonumber(Hex:sub(2, 3), 16), tonumber(Hex:sub(4, 5), 16), tonumber(Hex:sub(6, 7), 16)
    local Best, BestD = 0, math.huge
    for I, T in ipairs(Cfg.Tints) do
        local D = (R - tonumber(T:sub(2, 3), 16)) ^ 2 + (G - tonumber(T:sub(4, 5), 16)) ^ 2 + (B - tonumber(T:sub(6, 7), 16)) ^ 2
        if D < BestD then Best, BestD = I - 1, D end
    end
    return Best
end

local function LoadPieces()
    if Pieces then return Pieces end
    Pieces = {}
    for _, Size in ipairs(Cfg.Sizes) do
        local Hash = GetHashKey(Cfg.Model:format(Size))
        if IsModelInCdimage(Hash) then
            RequestModel(Hash)
            local Timeout = GetGameTimer() + 5000
            while not HasModelLoaded(Hash) and GetGameTimer() < Timeout do Citizen.Wait(10) end
            local Min, Max = GetModelDimensions(Hash)
            Pieces[#Pieces + 1] = { Hash = Hash, D = Max - Min, C = (Min + Max) / 2 }
        end
    end
    if #Pieces == 0 then print('^1[fw-apartments]^7 colours: fw_cw_plaster_* models missing (ensure fw-walls)') end
    return Pieces
end

-- The piece's face (its two largest sides) as width x height, both ways round.
local function Faces(P)
    local L = { P.D.x, P.D.y, P.D.z }
    table.sort(L)
    return L[3], L[2], L[1]
end

-- Fewest pieces for a rectangle: the last row / column overlaps the one before instead of sticking out.
local function Tile(A, B)
    local Best
    for _, P in ipairs(LoadPieces()) do
        local Big, Mid = Faces(P)
        for _, S in ipairs({ { Big, Mid }, { Mid, Big } }) do
            if S[1] <= A + 0.001 and S[2] <= B + 0.001 then
                local N = math.ceil(A / S[1] - 0.001) * math.ceil(B / S[2] - 0.001)
                if not Best or N < Best.N then Best = { N = N, P = P, W = S[1], H = S[2] } end
            end
        end
    end
    return Best
end

local function ToLocalDir(O, V)
    local R = math.rad(O.w)
    local Co, Si = math.cos(R), math.sin(R)
    return { x = V.x * Co + V.y * Si, y = -V.x * Si + V.y * Co, z = V.z }
end

-- Which rotation lays the piece flat on the surface with its width along A: tried on the real model, then cached
-- (no assumptions about GTA's rotation order or the model's axes).
local function Rotation(E, O, P, N, A, Width)
    local Key = ('%d:%s%s:%.2f'):format(P.Hash, N, A, Width)
    if Fits[Key] then return Fits[Key] end
    local Thin = select(3, Faces(P))
    for _, Pitch in ipairs({ 0.0, 90.0 }) do
        for _, Roll in ipairs({ 0.0, 90.0 }) do
            for _, Yaw in ipairs({ 0.0, 90.0 }) do
                SetEntityRotation(E, Pitch, Roll, O.w + Yaw, 2, true)
                local Pos = GetEntityCoords(E)
                local Ax = {
                    ToLocalDir(O, GetOffsetFromEntityInWorldCoords(E, 1.0, 0.0, 0.0) - Pos),
                    ToLocalDir(O, GetOffsetFromEntityInWorldCoords(E, 0.0, 1.0, 0.0) - Pos),
                    ToLocalDir(O, GetOffsetFromEntityInWorldCoords(E, 0.0, 0.0, 1.0) - Pos),
                }
                local function Extent(U) return math.abs(Ax[1][U]) * P.D.x + math.abs(Ax[2][U]) * P.D.y + math.abs(Ax[3][U]) * P.D.z end
                if math.abs(Extent(N) - Thin) < 0.02 and math.abs(Extent(A) - Width) < 0.02 then
                    Fits[Key] = { Pitch, Roll, Yaw }
                    return Fits[Key]
                end
            end
        end
    end
end

local function Clear()
    for _, E in ipairs(Current and Current.Entities or {}) do if DoesEntityExist(E) then DeleteEntity(E) end end
    Current = nil
end

local function Build(A, Colours, List)
    local O = A.Origin
    local Int, Room = GetInteriorAtCoords(O.x, O.y, O.z), GetHashKey(A.Room)
    for _, R in ipairs(RECTS) do
        local Hex = Colours[R[1]]
        if Hex then
            local Surface, N, At, In, Ax, Bx, A0, A1, B0, B1 = table.unpack(R)
            local T = Tile(A1 - A0, B1 - B0)
            if T then
                local Na, Nb, Tint, Thin = math.ceil((A1 - A0) / T.W - 0.001), math.ceil((B1 - B0) / T.H - 0.001), Nearest(Hex), select(3, Faces(T.P))
                for I = 0, Na - 1 do
                    for J = 0, Nb - 1 do
                        local Ca = math.min(A0 + I * T.W, A1 - T.W) + T.W / 2
                        local Cb = math.min(B0 + J * T.H, B1 - T.H) + T.H / 2
                        local Face = At + In * (0.004 + ((I % 2) + 2 * (J % 2)) * 0.0015) -- overlaps sit a hair apart: no flicker
                        local L = { [N] = Face - In * Thin / 2, [Ax] = Ca, [Bx] = Cb }
                        local E = CreateObjectNoOffset(T.P.Hash, O.x, O.y, O.z, false, false, false)
                        local Rot = Rotation(E, O, T.P, N, Ax, T.W)
                        if not Rot then DeleteEntity(E) break end
                        SetEntityRotation(E, Rot[1], Rot[2], O.w + Rot[3], 2, true)
                        local Off = GetOffsetFromEntityInWorldCoords(E, T.P.C.x, T.P.C.y, T.P.C.z) - GetEntityCoords(E)
                        local Wc = ToWorld(O, vec3(L.x, L.y, L.z))
                        SetEntityCoordsNoOffset(E, Wc.x - Off.x, Wc.y - Off.y, Wc.z - Off.z, false, false, false)
                        SetEntityCollision(E, false, false)
                        FreezeEntityPosition(E, true)
                        SetObjectTextureVariation(E, Tint)
                        if Int ~= 0 then ForceRoomForEntity(E, Int, Room) end
                        List[#List + 1] = E
                    end
                end
                Citizen.Wait(0)
            end
        end
    end
end

-- Every second: the unit you're in and its colours (fw-housing tablet). Rebuilt only when that changes.
Citizen.CreateThread(function()
    while true do
        local P, Unit = GetEntityCoords(PlayerPedId()), nil
        for _, A in ipairs(Config.Apartments) do
            if math.abs(P.z - A.Origin.z) < 2.5 and IsInApartment(A, P) then Unit = A break end
        end
        local House = Unit and exports['fw-housing']:GetCurrentHouse()
        local S = House and House.Mlo == Unit.Id and House.MloData and House.MloData.Surfaces or {}
        local Key = Unit and (S.Walls or S.Floor or S.Ceiling) and ('%s:%s:%s:%s'):format(Unit.Id, S.Walls, S.Floor, S.Ceiling) or nil
        if (Current and Current.Key) ~= Key then
            Clear()
            if Key then
                Current = { Key = Key, Entities = {} }
                Build(Unit, S, Current.Entities)
            end
        end
        Citizen.Wait(1000)
    end
end)

AddEventHandler('onResourceStop', function(Res) if Res == GetCurrentResourceName() then Clear() end end)
