-- Player-placeable objects (client): synced list, local props near the player, placing and picking up.
-- Systems add behaviour per type: Placeables.Hook(Type, { OnSpawn(Obj, Entity), OnDespawn(Obj, Entity) })
-- and Placeables.OnChange(Fn(Id, Obj|nil)).
Placeables = { Objects = {}, Entities = {}, Hooks = {}, Listeners = {}, Offset = 0 }
local Types, Placing = Config.Placeables, false

function Placeables.Now() return GetCloudTimeAsInt() + Placeables.Offset end
function Placeables.Hook(Type, Hooks) Placeables.Hooks[Type] = Hooks end
function Placeables.OnChange(Fn) Placeables.Listeners[#Placeables.Listeners + 1] = Fn end
function Placeables.Get(Id, Type)
    local Obj = Placeables.Objects[Id]
    if Obj and (not Type or Obj.Type == Type) then return Obj end
end

function Placeables.ByEntity(Entity)
    for Id, Ent in pairs(Placeables.Entities) do if Ent == Entity then return Placeables.Objects[Id] end end
end

local function Hook(Obj, Name, ...)
    local H = Placeables.Hooks[Obj.Type]
    if H and H[Name] then H[Name](Obj, ...) end
end

-- ── Props ──────────────────────────────────────────────────────────────────

local function Spawn(Obj)
    local Hash = joaat(Types[Obj.Type].Model)
    exports['fw-assets']:RequestModelHash(Hash)
    local Ent = CreateObjectNoOffset(Hash, Obj.Coords.x, Obj.Coords.y, Obj.Coords.z, false, false, false)
    SetEntityHeading(Ent, Obj.Heading)
    FreezeEntityPosition(Ent, true)
    SetModelAsNoLongerNeeded(Hash)
    Placeables.Entities[Obj.Id] = Ent
    Hook(Obj, 'OnSpawn', Ent)
end

local function Despawn(Id)
    local Ent = Placeables.Entities[Id]
    if not Ent then return end
    local Obj = Placeables.Objects[Id]
    if Obj then Hook(Obj, 'OnDespawn', Ent) end
    exports['interact']:RemoveInteractionByEntity(Ent)
    if DoesEntityExist(Ent) then DeleteEntity(Ent) end
    Placeables.Entities[Id] = nil
end

local function Set(Id, Obj)
    Obj.Coords = vec3(Obj.Coords.x, Obj.Coords.y, Obj.Coords.z)
    Placeables.Objects[Id] = Obj
    for _, Fn in ipairs(Placeables.Listeners) do Fn(Id, Obj) end
end

RegisterNetEvent('fw-illegal:Client:Placeables:Set', function(Id, Obj) Set(Id, Obj) end)
RegisterNetEvent('fw-illegal:Client:Placeables:SetAll', function(All)
    for Id in pairs(Placeables.Objects) do if not All[Id] then Despawn(Id) Placeables.Objects[Id] = nil end end
    for Id, Obj in pairs(All) do Set(Id, Obj) end
end)
RegisterNetEvent('fw-illegal:Client:Placeables:Remove', function(Id)
    Despawn(Id)
    Placeables.Objects[Id] = nil
    for _, Fn in ipairs(Placeables.Listeners) do Fn(Id, nil) end
end)

function InitPlaceables()
    local Data = FW.SendCallback('fw-illegal:Server:Placeables:GetAll')
    if not Data then return end
    Placeables.Offset = Data.Now - GetCloudTimeAsInt()
    TriggerEvent('fw-illegal:Client:Placeables:SetAll', Data.Objects)
end

-- Spawn what's in range, drop what isn't (every 2s).
Citizen.CreateThread(function()
    while true do
        local Coords = GetEntityCoords(PlayerPedId())
        for Id, Obj in pairs(Placeables.Objects) do
            local Near = #(Coords - Obj.Coords) < Config.Placement.StreamRange
            if Near and not Placeables.Entities[Id] then Spawn(Obj) elseif not Near and Placeables.Entities[Id] then Despawn(Id) end
        end
        Citizen.Wait(2000)
    end
end)

local function DespawnAll() for Id in pairs(Placeables.Entities) do Despawn(Id) end end
AddEventHandler('onResourceStop', function(Res) if Res == GetCurrentResourceName() then DespawnAll() end end)
RegisterNetEvent('FW:Client:OnPlayerUnload', DespawnAll)

-- Resource restarted while in game.
Citizen.CreateThread(function()
    Citizen.Wait(2000)
    local Data = FW.Functions.GetPlayerData()
    if Data and Data.citizenid then InitPlaceables() if InitLabCables then InitLabCables() end end
end)

-- ── Place / pick up ────────────────────────────────────────────────────────

local function Kneel(Time, Label)
    return FW.Functions.CompactProgressbar(Time, Label, false, true, { disableMovement = true, disableCarMovement = true, disableMouse = false, disableCombat = true },
        { animDict = 'pickup_object', anim = 'pickup_low', flags = 0 }, {}, {}, false)
end

RegisterNetEvent('fw-illegal:Client:Placeables:Start', function(Type, Slot)
    local T = Types[Type]
    if Placing or not T or IsPedInAnyVehicle(PlayerPedId(), false) then return end
    Placing = true
    local Coords, Heading = RunPlacement(Type) -- client/cl_placer.lua
    if Coords and Kneel(1500, ('Placing %s...'):format(T.Label:lower())) then
        local Result = FW.SendCallback('fw-illegal:Server:Placeables:Place', Type, Slot, { x = Coords.x, y = Coords.y, z = Coords.z }, Heading)
        if Result ~= true then FW.Functions.Notify(type(Result) == 'string' and Result or 'You can\'t place that here.', 'error') end
    end
    Placing = false
end)

function Placeables.Pickup(Obj)
    if not Obj or not Kneel(2500, ('Picking up %s...'):format(Types[Obj.Type].Label:lower())) then return end
    local Result = FW.SendCallback('fw-illegal:Server:Placeables:Pickup', Obj.Id)
    if Result ~= true then FW.Functions.Notify(type(Result) == 'string' and Result or 'You can\'t pick that up.', 'error') end
end

-- Interact actions are called from the interact resource: run ours in our own thread (they yield).
function Placeables.Async(Fn) return function(...) local Args = { ... } Citizen.CreateThread(function() Fn(table.unpack(Args)) end) end end

-- Interact option every placeable gets.
function Placeables.PickupOption(Obj)
    return { name = 'placeable:pickup', label = 'Pick up', action = Placeables.Async(function() Placeables.Pickup(Placeables.Objects[Obj.Id]) end),
        canInteract = function() return Placeables.Objects[Obj.Id] ~= nil end }
end
