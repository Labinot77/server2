-- Player-placeable objects: placed from an inventory item, picked back up, persisted. Shared client/server.
Config = Config or {}

Config.Placeables = {
    -- [Type] = item it comes from, model (LabModels in config/sh_labmodels.lua), footprint radius (no overlaps), max per owner
    reactor = { Item = 'lab_reactor', Model = 'fw_lab_machine_01', Label = 'Main processing unit', Radius = 0.55, Max = 2 },
    refiner = { Item = 'lab_refiner', Model = 'fw_lab_machine_02', Label = 'Secondary processing unit', Radius = 0.38, Max = 2 },
    heater = { Item = 'lab_heater', Model = 'fw_lab_machine_03', Label = 'Heating unit', Radius = 0.3, Max = 4 },
    collector = { Item = 'lab_collector', Model = 'fw_lab_machine_04', Label = 'Storage unit', Radius = 0.38, Max = 2 },
    controller = { Item = 'lab_controller', Model = 'fw_lab_machine_05', Label = 'Control unit', Radius = 0.35, Max = 2 },
    generator = { Item = 'lab_generator', Model = 'fw_lab_generator', Label = 'Generator', Radius = 0.45, Max = 2 },
}

Config.Placement = {
    MaxDistance = 6.0,   -- from the player
    StreamRange = 60.0,  -- clients spawn objects within this range
    MaxHeight = 1.5,     -- height adjustment above the surface aimed at
    -- No placing here: { center, radius }
    Restricted = {
        { vec3(441.0, -982.0, 30.7), 60.0 },   -- Mission Row PD
        { vec3(1853.0, 3686.0, 34.2), 40.0 },  -- Sandy Shores SO
        { vec3(-448.0, 6012.0, 31.7), 40.0 },  -- Paleto Bay SO
        { vec3(311.0, -592.0, 43.3), 70.0 },   -- Pillbox hospital
        { vec3(-544.0, -204.0, 38.2), 50.0 },  -- City hall
    },
}

-- Rules for a spot (both sides check it, the server's answer counts). Objects: { [Id] = { Type, Coords } }.
function Config.Placement.Check(Type, Coords, Objects)
    if Coords.z < -50.0 then return false, 'You can\'t place that here.' end
    for _, R in ipairs(Config.Placement.Restricted) do
        if #(Coords - R[1]) < R[2] then return false, 'You can\'t place that around here.' end
    end
    local R = Config.Placeables[Type].Radius
    for _, O in pairs(Objects) do
        local Min = R + (Config.Placeables[O.Type] and Config.Placeables[O.Type].Radius or 0.4)
        if #(Coords - vec3(O.Coords.x, O.Coords.y, O.Coords.z)) < Min then return false, 'Too close to other equipment.' end
    end
    return true
end
