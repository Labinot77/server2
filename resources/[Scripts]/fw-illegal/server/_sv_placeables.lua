-- Player-placeable objects: placed from an item, picked back up, persisted in `illegal_placeables`, synced to
-- every client. Systems (meth lab, laptop) add behaviour per type with Placeables.Hook.
Placeables = { Objects = {}, Hooks = {} }
local Types, Placing = Config.Placeables, {}

-- Hooks: Public(Obj) -> client data, OnPlace(Obj, ItemInfo), OnLoad(Obj), BeforeSave(Obj),
-- CanPickup(Obj, Src) -> ok, err, ItemInfo(Obj) -> info of the returned item, OnPickup(Obj) (unlink etc.).
function Placeables.Hook(Type, Hooks)
    local H = Placeables.Hooks[Type] or {}
    for K, Fn in pairs(Hooks) do H[K] = Fn end
    Placeables.Hooks[Type] = H
end

local function Hook(Obj, Name, ...)
    local H = Placeables.Hooks[Obj.Type]
    if H and H[Name] then return H[Name](Obj, ...) end
end

function Placeables.Public(Obj)
    return { Id = Obj.Id, Type = Obj.Type, Coords = Obj.Coords, Heading = Obj.Heading, Owner = Obj.Owner, Data = Hook(Obj, 'Public') or Obj.Data }
end

-- Data changed: save later, tell everyone now.
function Placeables.Sync(Obj)
    if not Placeables.Objects[Obj.Id] then return end
    Obj.Dirty = true
    TriggerClientEvent('fw-illegal:Client:Placeables:Set', -1, Obj.Id, Placeables.Public(Obj))
end

function Placeables.Get(Id, Type)
    local Obj = Placeables.Objects[tonumber(Id) or -1]
    if Obj and not Obj.Removing and (not Type or Obj.Type == Type) then return Obj end
end

-- Set by an action in progress (MethLab.Lock): no pick up meanwhile.
function Placeables.IsLocked(Obj)
    for _, L in pairs(Obj.Locks or {}) do if L.Until > os.time() then return true end end
    return false
end

function Placeables.Near(Src, Coords, Range)
    local P = GetEntityCoords(GetPlayerPed(Src))
    return #(P - vec3(Coords.x, Coords.y, Coords.z)) <= Range
end

-- ── Access (owner / fw-laptop gang / anyone) ───────────────────────────────

local function GangOf(Cid)
    local Gang = exports['fw-laptop']:GetGangByPlayer(Cid)
    return Gang and Gang.Id or false
end

function Placeables.CanAccess(Src, Obj, Rule)
    if Rule == 'anyone' then return true end
    local Player = FW.Functions.GetPlayer(Src)
    if not Player then return false end
    local Cid = Player.PlayerData.citizenid
    if Cid == Obj.Owner then return true end
    if Rule ~= 'gang' then return false end
    local Gang = GangOf(Obj.Owner)
    return Gang ~= false and Gang == GangOf(Cid)
end

-- ── Persistence ────────────────────────────────────────────────────────────

local function Save(Obj)
    Obj.Dirty = false
    exports['ghmattimysql']:executeSync('UPDATE `illegal_placeables` SET `data` = @Data WHERE `id` = @Id', { ['@Id'] = Obj.Id, ['@Data'] = json.encode(Obj.Data) })
end

function Placeables.SaveAll()
    for _, Obj in pairs(Placeables.Objects) do
        Hook(Obj, 'BeforeSave')
        if Obj.Dirty then Save(Obj) end
    end
end

Citizen.CreateThread(function()
    exports['ghmattimysql']:executeSync([[CREATE TABLE IF NOT EXISTS `illegal_placeables` (
        `id` INT NOT NULL AUTO_INCREMENT PRIMARY KEY, `type` VARCHAR(50) NOT NULL, `owner` VARCHAR(50) NOT NULL,
        `coords` VARCHAR(255) NOT NULL, `data` LONGTEXT NOT NULL)]])

    for _, Row in pairs(exports['ghmattimysql']:executeSync('SELECT * FROM `illegal_placeables`') or {}) do
        if Types[Row.type] then
            local C = json.decode(Row.coords)
            local Obj = { Id = Row.id, Type = Row.type, Owner = Row.owner, Coords = vec3(C.x, C.y, C.z), Heading = C.h, Data = json.decode(Row.data) or {} }
            Placeables.Objects[Obj.Id] = Obj
        end
    end
    for _, Obj in pairs(Placeables.Objects) do Hook(Obj, 'OnLoad') end -- after all are in, so links resolve

    Placeables.Loaded = true
    TriggerClientEvent('fw-illegal:Client:Placeables:SetAll', -1, Placeables.GetAll())

    while true do
        Citizen.Wait(30 * 1000)
        Placeables.SaveAll()
    end
end)

AddEventHandler('onResourceStop', function(Res) if Res == GetCurrentResourceName() then Placeables.SaveAll() end end)

function Placeables.GetAll()
    local All = {}
    for Id, Obj in pairs(Placeables.Objects) do if not Obj.Removing then All[Id] = Placeables.Public(Obj) end end
    return All
end

FW.Functions.CreateCallback('fw-illegal:Server:Placeables:GetAll', function(Src, Cb)
    Cb({ Objects = Placeables.Loaded and Placeables.GetAll() or {}, Now = os.time() })
end)

-- ── Place / pick up ────────────────────────────────────────────────────────

for Type, T in pairs(Types) do
    FW.Functions.CreateUsableItem(T.Item, function(Src, Item)
        local Player = FW.Functions.GetPlayer(Src)
        if Player and Player.Functions.GetItemBySlot(Item.Slot) then TriggerClientEvent('fw-illegal:Client:Placeables:Start', Src, Type, Item.Slot) end
    end)
end

local function CountOwned(Cid, Type)
    local N = 0
    for _, Obj in pairs(Placeables.Objects) do if Obj.Owner == Cid and Obj.Type == Type then N = N + 1 end end
    return N
end

-- Answers true or an error string. The item is only taken once the spot passed every check.
FW.Functions.CreateCallback('fw-illegal:Server:Placeables:Place', function(Src, Cb, Type, Slot, Pos, Heading)
    local T, Player = Types[Type], FW.Functions.GetPlayer(Src)
    if not T or not Player or not Placeables.Loaded or Placing[Src] or type(Pos) ~= 'table' or type(Heading) ~= 'number' then return Cb(false) end
    local Coords = vec3(tonumber(Pos.x) or 0.0, tonumber(Pos.y) or 0.0, tonumber(Pos.z) or 0.0)

    local Item = Player.Functions.GetItemBySlot(tonumber(Slot) or -1)
    if not Item or Item.Item ~= T.Item then return Cb('You no longer have this item.') end
    if not Placeables.Near(Src, Coords, Config.Placement.MaxDistance + 2.0) then return Cb('Too far away.') end
    local Ok, Err = Config.Placement.Check(Type, Coords, Placeables.Objects)
    if not Ok then return Cb(Err) end
    local Cid = Player.PlayerData.citizenid
    if CountOwned(Cid, Type) >= T.Max then return Cb(('You can\'t place more than %d of these.'):format(T.Max)) end

    Placing[Src] = true -- the DB insert yields: no second placement in the meantime
    if not Player.Functions.RemoveItem(T.Item, 1, Item.Slot, true) then Placing[Src] = nil return Cb(false) end

    local Obj = { Type = Type, Owner = Cid, Coords = Coords, Heading = Heading % 360.0, Data = {} }
    Hook(Obj, 'OnPlace', Item.Info or {})
    local Result = exports['ghmattimysql']:executeSync('INSERT INTO `illegal_placeables` (`type`, `owner`, `coords`, `data`) VALUES (@Type, @Owner, @Coords, @Data)', {
        ['@Type'] = Type, ['@Owner'] = Cid, ['@Data'] = json.encode(Obj.Data),
        ['@Coords'] = json.encode({ x = Coords.x, y = Coords.y, z = Coords.z, h = Obj.Heading }),
    })
    Placing[Src] = nil
    Obj.Id = type(Result) == 'table' and (Result.insertId or Result[1] and Result[1].insertId) or Result
    if not Obj.Id then
        Player.Functions.AddItem(T.Item, 1, false, Item.Info, true) -- give it back
        return Cb('Something went wrong.')
    end

    Placeables.Objects[Obj.Id] = Obj
    TriggerClientEvent('fw-illegal:Client:Placeables:Set', -1, Obj.Id, Placeables.Public(Obj))
    Cb(true)
end)

-- Locked against other players first, the item is given, then the object leaves the world.
FW.Functions.CreateCallback('fw-illegal:Server:Placeables:Pickup', function(Src, Cb, Id)
    local Obj, Player = Placeables.Get(Id), FW.Functions.GetPlayer(Src)
    if not Obj or not Player or not Placeables.Near(Src, Obj.Coords, 4.0) then return Cb(false) end
    if not Placeables.CanAccess(Src, Obj, Config.Lab.Access.Pickup) then return Cb('This isn\'t yours.') end
    if Placeables.IsLocked(Obj) then return Cb('Someone is using this.') end
    local Ok, Err = true, nil
    if Placeables.Hooks[Obj.Type] and Placeables.Hooks[Obj.Type].CanPickup then Ok, Err = Hook(Obj, 'CanPickup', Src) end
    if not Ok then return Cb(Err or false) end

    Obj.Removing = true
    if not Player.Functions.AddItem(Types[Obj.Type].Item, 1, false, Hook(Obj, 'ItemInfo') or {}, true) then
        Obj.Removing = false
        return Cb('Your pockets are full.')
    end
    Hook(Obj, 'OnPickup')
    Placeables.Objects[Obj.Id] = nil
    TriggerClientEvent('fw-illegal:Client:Placeables:Remove', -1, Obj.Id)
    exports['ghmattimysql']:executeSync('DELETE FROM `illegal_placeables` WHERE `id` = @Id', { ['@Id'] = Obj.Id })
    Cb(true)
end)

AddEventHandler('playerDropped', function() Placing[source] = nil end)
