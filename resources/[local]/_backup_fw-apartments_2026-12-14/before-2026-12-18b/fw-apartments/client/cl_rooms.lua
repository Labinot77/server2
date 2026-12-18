-- Furnished interior: the MLO's units are empty rooms; the map's furnished room prop (3dp_apt_room_default: kitchen,
-- bathroom, carpet) is placed on every unit of your floor near you. Local props, the same in every unit.
local Rooms = {} -- [AptId] = entity

local function SpawnRoom(A)
    local O = A.Origin
    local Int = GetInteriorAtCoords(O.x, O.y, O.z)
    if Int == 0 or not IsInteriorReady(Int) then return end -- floor not streamed yet: next second
    local Hash = GetHashKey(Config.RoomModel)
    if not IsModelInCdimage(Hash) then return end
    RequestModel(Hash)
    local Timeout = GetGameTimer() + 5000
    while not HasModelLoaded(Hash) and GetGameTimer() < Timeout do Citizen.Wait(10) end
    if not HasModelLoaded(Hash) then return end
    local Obj = CreateObjectNoOffset(Hash, O.x, O.y, O.z, false, false, false)
    SetEntityHeading(Obj, O.w)
    FreezeEntityPosition(Obj, true)
    ForceRoomForEntity(Obj, Int, GetHashKey(A.Room)) -- props in an MLO need their room, or the portals cull them
    Rooms[A.Id] = Obj
end

local function DeleteRoom(Id)
    if DoesEntityExist(Rooms[Id]) then DeleteEntity(Rooms[Id]) end
    Rooms[Id] = nil
end

Citizen.CreateThread(function()
    while true do
        local P = GetEntityCoords(PlayerPedId())
        for _, A in ipairs(Config.Apartments) do
            local O = A.Origin
            local Near = math.abs(P.z - O.z) < 3.0 and #(vector2(P.x - O.x, P.y - O.y)) < Config.RoomStreamDistance
            if Near and not Rooms[A.Id] then SpawnRoom(A)
            elseif Rooms[A.Id] and (not Near or not DoesEntityExist(Rooms[A.Id])) then DeleteRoom(A.Id) end
        end
        Citizen.Wait(1000)
    end
end)

AddEventHandler('onResourceStop', function(Res)
    if Res ~= GetCurrentResourceName() then return end
    for Id in pairs(Rooms) do DeleteRoom(Id) end
end)
