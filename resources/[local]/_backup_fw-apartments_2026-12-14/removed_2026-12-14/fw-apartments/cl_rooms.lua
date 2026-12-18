-- Client: the furnished room prop of every unit near you (the MLO rooms are empty without it), the ceiling colour
-- overlay of the unit you are in, and /aptverify (checks this config against the MLO that is actually loaded).
local Rooms = {}   -- [AptId] = entity
local Overlay = nil -- { Key, Entities }

local function LoadModel(Hash)
    if not IsModelInCdimage(Hash) then return false end
    RequestModel(Hash)
    local Timeout = GetGameTimer() + 5000
    while not HasModelLoaded(Hash) and GetGameTimer() < Timeout do Citizen.Wait(10) end
    return HasModelLoaded(Hash)
end

-- Script props in an MLO need their room, or the portals cull them.
local function PutInRoom(Entity, A)
    local Int = GetInteriorAtCoords(A.Origin.x, A.Origin.y, A.Origin.z)
    if Int ~= 0 then ForceRoomForEntity(Entity, Int, GetHashKey(A.Room)) end
end

local function SpawnRoom(A)
    local Int = GetInteriorAtCoords(A.Origin.x, A.Origin.y, A.Origin.z)
    if Int == 0 or not IsInteriorReady(Int) then return end -- floor not streamed yet, next tick
    local Hash = GetHashKey(Config.RoomModel)
    if not LoadModel(Hash) then return end
    local O = A.Origin
    local Obj = CreateObjectNoOffset(Hash, O.x, O.y, O.z, false, false, false)
    SetEntityHeading(Obj, O.w)
    FreezeEntityPosition(Obj, true)
    PutInRoom(Obj, A)
    Rooms[A.Id] = Obj
end

local function DeleteRoom(Id)
    if DoesEntityExist(Rooms[Id]) then DeleteEntity(Rooms[Id]) end
    Rooms[Id] = nil
end

-- // Ceiling overlay \\ --

local function ClearOverlay()
    for _, E in ipairs(Overlay and Overlay.Entities or {}) do if DoesEntityExist(E) then DeleteEntity(E) end end
    Overlay = nil
end

local function Nearest(Hex)
    local R, G, B = tonumber(Hex:sub(2, 3), 16), tonumber(Hex:sub(4, 5), 16), tonumber(Hex:sub(6, 7), 16)
    local Best, BestD = 0, math.huge
    for I, T in ipairs(Config.CeilingOverlay.Tints) do
        local D = (R - tonumber(T:sub(2, 3), 16)) ^ 2 + (G - tonumber(T:sub(4, 5), 16)) ^ 2 + (B - tonumber(T:sub(6, 7), 16)) ^ 2
        if D < BestD then Best, BestD = I - 1, D end
    end
    return Best
end

-- Flat panels: model X = unit X, model height (Z) along the unit's Y, thickness (Y) vertical. Placed by the model's own bounds.
local function BuildOverlay(A, Tint)
    local Cfg, O, List = Config.CeilingOverlay, A.Origin, {}
    for _, P in ipairs(Cfg.Pieces) do
        local Hash = GetHashKey(Cfg.Model:format(P.Size))
        if not LoadModel(Hash) then
            print(('^3[fw-apartments]^7 Ceiling overlay: model %s is missing (ensure fw-walls).'):format(Cfg.Model:format(P.Size)))
            break
        end
        local Min, Max = GetModelDimensions(Hash)
        local E = CreateObjectNoOffset(Hash, O.x, O.y, O.z, false, false, false)
        SetEntityRotation(E, 90.0, 0.0, O.w, 2, true)
        local Centre = GetOffsetFromEntityInWorldCoords(E, (Min.x + Max.x) / 2, (Min.y + Max.y) / 2, (Min.z + Max.z) / 2) - GetEntityCoords(E)
        local Target = ToWorld(O, vec3(P.X, P.Y, Cfg.Height - (Max.y - Min.y) / 2))
        SetEntityCoordsNoOffset(E, Target.x - Centre.x, Target.y - Centre.y, Target.z - Centre.z, false, false, false)
        SetEntityCollision(E, false, false)
        FreezeEntityPosition(E, true)
        SetObjectTextureVariation(E, Tint)
        SetModelAsNoLongerNeeded(Hash)
        PutInRoom(E, A)
        List[#List + 1] = E
    end
    return List
end

-- Ceiling colour if one is set; white panels if only the walls are coloured (the walls texture is also the ceiling's).
local function UpdateOverlay(Inside)
    if not Config.CeilingOverlay.Enabled then return end
    local House = Inside and exports['fw-housing']:GetCurrentHouse() -- only asked while standing in a unit
    local A = House and House.Mlo == Inside.Id and Inside
    local S = A and House.MloData and House.MloData.Surfaces or {}
    local Tint = S.Ceiling and Nearest(S.Ceiling) or (S.Walls and 0) or nil
    local Key = A and Tint and (A.Id .. ':' .. Tint) or nil
    if (Overlay and Overlay.Key) == Key then return end
    ClearOverlay()
    if Key then Overlay = { Key = Key, Entities = BuildOverlay(A, Tint) } end
end

-- // Streaming loop: 264 distance checks per second, props only on your own floor \\ --

Citizen.CreateThread(function()
    while true do
        local P, Inside = GetEntityCoords(PlayerPedId()), nil
        for _, A in ipairs(Config.Apartments) do
            local O = A.Origin
            local Near = math.abs(P.z - O.z) < 3.0 and #(vector2(P.x - O.x, P.y - O.y)) < Config.RoomStreamDistance
            if Near and not Inside and IsInApartment(A, P) then Inside = A end
            if Near and not Rooms[A.Id] then SpawnRoom(A)
            elseif Rooms[A.Id] and (not Near or not DoesEntityExist(Rooms[A.Id])) then DeleteRoom(A.Id) end
        end
        UpdateOverlay(Inside)
        Citizen.Wait(1000)
    end
end)

AddEventHandler('onResourceStop', function(Res)
    if Res ~= GetCurrentResourceName() then return end
    for Id in pairs(Rooms) do DeleteRoom(Id) end
    ClearOverlay()
end)

-- // /aptverify: compares the generated config with the MLO loaded around you (run it on a floor) \\ --

RegisterCommand('aptverify', function()
    local P, Door, Checked, Bad = GetEntityCoords(PlayerPedId()), GetHashKey('3dp_apt_door_01'), 0, 0
    for _, A in ipairs(Config.Apartments) do
        if #(P - A.Door) < 30.0 then
            Checked = Checked + 1
            local Int = GetInteriorAtCoords(A.Origin.x, A.Origin.y, A.Origin.z)
            local RoomOk = Int ~= 0 and GetInteriorRoomIndexByHash(Int, GetHashKey(A.Room)) ~= -1
            local Obj = GetClosestObjectOfType(A.Door.x, A.Door.y, A.Door.z, 1.0, Door, false, false, false)
            local Off = Obj ~= 0 and #(GetEntityCoords(Obj) - A.Door) or -1
            local Ok = RoomOk and Off >= 0 and Off < 0.05
            if not Ok then Bad = Bad + 1 end
            print(('%s %s  room:%s  door offset:%.3f'):format(Ok and '^2OK ^7' or '^1BAD^7', A.Id, tostring(RoomOk), Off))
        end
    end
    print(('[fw-apartments] %d units checked near you, %d problems.'):format(Checked, Bad))
    local Until = GetGameTimer() + 15000
    Citizen.CreateThread(function()
        while GetGameTimer() < Until do
            for _, A in ipairs(Config.Apartments) do
                if #(P - A.Door) < 30.0 then
                    DrawMarker(28, A.Door.x, A.Door.y, A.Door.z, 0, 0, 0, 0, 0, 0, 0.08, 0.08, 0.08, 255, 60, 60, 200, false, false, 2, false)
                    DrawMarker(1, A.Entry.x, A.Entry.y, A.Entry.z - 0.95, 0, 0, 0, 0, 0, 0, 0.4, 0.4, 0.2, 60, 200, 60, 150, false, false, 2, false)
                    local Pts = GetZonePoints(A)
                    for I = 1, 4 do
                        local P1, P2 = Pts[I], Pts[I % 4 + 1]
                        local Z = A.Origin.z + Config.Room.Floor + 0.05
                        DrawLine(P1.x, P1.y, Z, P2.x, P2.y, Z, 60, 160, 255, 255)
                    end
                end
            end
            Citizen.Wait(0)
        end
    end)
end, false)
