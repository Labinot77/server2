local Doors, Offsets = {}, {}

local function Target(Id)
    return GlobalState['shellgarage:' .. Id] and Config.Garages[Id].Lift or 0.0
end

local function Place(Id, Garage)
    SetEntityCoordsNoOffset(Doors[Id], Garage.Coords.x, Garage.Coords.y, Garage.Coords.z + Offsets[Id], false, false, false)
end

local function Spawn(Id, Garage)
    local Model = joaat(Garage.Model)
    RequestModel(Model)
    while not HasModelLoaded(Model) do Wait(10) end
    Offsets[Id] = Target(Id)
    Doors[Id] = CreateObjectNoOffset(Model, Garage.Coords.x, Garage.Coords.y, Garage.Coords.z, false, false, false)
    SetEntityHeading(Doors[Id], Garage.Heading)
    FreezeEntityPosition(Doors[Id], true)
    SetModelAsNoLongerNeeded(Model)
    Place(Id, Garage)
end

local function Despawn(Id)
    DeleteEntity(Doors[Id])
    Doors[Id] = nil
end

-- Stream door props in/out.
CreateThread(function()
    while true do
        local Pos = GetEntityCoords(PlayerPedId())
        for Id, Garage in pairs(Config.Garages) do
            local Near = #(Pos - Garage.Coords) < Config.SpawnRange
            if Near and not Doors[Id] then Spawn(Id, Garage)
            elseif not Near and Doors[Id] then Despawn(Id) end
        end
        Wait(1000)
    end
end)

-- Animate doors and handle the interaction prompt.
CreateThread(function()
    while true do
        local Sleep, Pos = 500, GetEntityCoords(PlayerPedId())
        for Id, Garage in pairs(Config.Garages) do
            if Doors[Id] then
                local Goal = Target(Id)
                if Offsets[Id] ~= Goal then
                    Sleep = 0
                    local Step = Config.Speed * GetFrameTime()
                    Offsets[Id] = Offsets[Id] < Goal and math.min(Offsets[Id] + Step, Goal) or math.max(Offsets[Id] - Step, Goal)
                    Place(Id, Garage)
                end

                if #(Pos - Garage.Coords) < Garage.Range or #(Pos - Garage.Inside) < Garage.Range then
                    Sleep = 0
                    BeginTextCommandDisplayHelp('STRING')
                    AddTextComponentSubstringPlayerName(('~INPUT_DETONATE~ %s garage'):format(Goal > 0 and 'Close' or 'Open'))
                    EndTextCommandDisplayHelp(0, false, false, -1)
                    if IsControlJustReleased(0, 47) then -- G
                        TriggerServerEvent('fw-shellgarages:Server:Toggle', Id)
                    end
                end
            end
        end
        Wait(Sleep)
    end
end)

AddEventHandler('onResourceStop', function(Resource)
    if Resource ~= GetCurrentResourceName() then return end
    for Id in pairs(Doors) do Despawn(Id) end
end)
