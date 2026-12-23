-- Doors the map pins in place (interior entities flagged as fixed) can't be opened by the door system. For doors with
-- MapProp = { Model, Heading } the map's door is hidden and Door.Model, a copy under its own name (stream/), is created
-- as a real door in the same spot. The door system then treats it like any other door.
local Doors = {} -- { Coords, Model, Heading, MapModel, Entity }

for _, Door in ipairs(Config.Doors) do
    if Door.MapProp then
        Doors[#Doors + 1] = { Coords = Door.Coords, Model = joaat(Door.Model), Heading = Door.MapProp.Heading, MapModel = joaat(Door.MapProp.Model) }
    end
end

local function Spawn(D)
    local C = D.Coords
    RequestModel(D.Model)
    local Timeout = GetGameTimer() + 5000
    while not HasModelLoaded(D.Model) do
        if GetGameTimer() > Timeout then return print('[fw-doors] Prop door model did not load') end
        Wait(10)
    end
    CreateModelHide(C.x, C.y, C.z, 0.5, D.MapModel, true)
    D.Entity = CreateObjectNoOffset(D.Model, C.x, C.y, C.z, false, false, false) -- last false = as a door
    SetEntityHeading(D.Entity, D.Heading)
    SetModelAsNoLongerNeeded(D.Model)
end

local function Despawn(D)
    DeleteEntity(D.Entity)
    D.Entity = nil
end

CreateThread(function()
    while true do
        local Pos = GetEntityCoords(PlayerPedId())
        for _, D in ipairs(Doors) do
            local Near = #(Pos - D.Coords) < 60.0
            if D.Entity and (not Near or not DoesEntityExist(D.Entity)) then
                Despawn(D)
            elseif Near and not D.Entity and IsInteriorReady(GetInteriorAtCoords(D.Coords.x, D.Coords.y, D.Coords.z)) then
                Spawn(D)
            end
        end
        Wait(1500)
    end
end)

AddEventHandler('onResourceStop', function(Resource)
    if Resource ~= GetCurrentResourceName() then return end
    for _, D in ipairs(Doors) do
        if D.Entity then Despawn(D) end
        RemoveModelHide(D.Coords.x, D.Coords.y, D.Coords.z, 0.5, D.MapModel, false)
    end
end)
