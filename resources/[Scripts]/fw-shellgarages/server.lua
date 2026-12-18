local function Key(Id) return 'shellgarage:' .. Id end

-- Access hook: return false to block (job, keys, boosting contract, ...).
function CanToggle(Source, Id)
    return true
end

RegisterNetEvent('fw-shellgarages:Server:Toggle', function(Id)
    local Source, Garage = source, Config.Garages[Id]
    if not Garage then return end
    if #(GetEntityCoords(GetPlayerPed(Source)) - Garage.Coords) > Garage.Range + 6.0 then return end
    if not CanToggle(Source, Id) then return end
    GlobalState[Key(Id)] = not GlobalState[Key(Id)]
end)

exports('SetGarageOpen', function(Id, Open) GlobalState[Key(Id)] = Open == true end)
exports('IsGarageOpen', function(Id) return GlobalState[Key(Id)] == true end)
