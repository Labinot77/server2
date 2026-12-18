-- Virtual houses: MLO houses that only live in memory (no `player_houses` row), owned by another resource (fw-apartments).
-- The decorate editor, tablet, keyholders and crates work on them like on any MLO house. SaveHouse() hands them to the
-- owning resource with 'fw-housing:Server:VirtualSaved' (HouseId, House) instead of writing the database.
-- Other players only get the decorations of a virtual house while they stand inside it (see SyncHouseToClients).

local function OwnerStopped(Res)
    local Changed = false
    for Key, Def in pairs(Config.MLOHouses) do
        if Def.Virtual and Def.VirtualOwner == Res then RegisterMloDef(Key, nil) Changed = true end
    end
    for Id, House in pairs(Config.Houses or {}) do
        if House.Virtual and House.VirtualOwner == Res then
            Config.Houses[Id] = nil
            TriggerClientEvent("fw-housing:Client:SyncHouse", -1, Id, nil)
        end
    end
    return Changed
end

-- Copy without decorations, for players that aren't inside.
local function Stripped(House)
    local Copy = {}
    for K, V in pairs(House) do Copy[K] = V end
    Copy.Decorations, Copy.Stripped = {}, true
    return Copy
end

-- Every house as the client list: virtual houses without their decorations.
function PublicHouses()
    local List = {}
    for Id, House in pairs(Config.Houses or {}) do List[Id] = House.Virtual and Stripped(House) or House end
    return List
end

local function CanSeeVirtual(Source, House)
    local Player = FW.Functions.GetPlayer(Source)
    if Player and HasKeyToHouse(House.Id, Player.PlayerData.citizenid) then return true end
    return IsPointInMloZone(House.Mlo, GetEntityCoords(GetPlayerPed(Source)))
end

-- Full data to the people inside / with keys, stripped to everyone else.
function SyncHouseToClients(HouseId)
    local House = Config.Houses[HouseId]
    if not House or not House.Virtual then
        return TriggerClientEvent("fw-housing:Client:SyncHouse", -1, HouseId, House)
    end
    local Light = Stripped(House)
    for _, Src in ipairs(GetPlayers()) do
        Src = tonumber(Src)
        TriggerClientEvent("fw-housing:Client:SyncHouse", Src, HouseId, CanSeeVirtual(Src, House) and House or Light)
    end
end

local function BroadcastDefs()
    local Defs = {}
    for Key, Mlo in pairs(Config.MLOHouses) do Defs[Key] = MloDefToData(Mlo) end
    TriggerClientEvent("fw-housing:Client:Mlo:Reload", -1, Defs, PublicHouses())
end

-- Defs = { [Key] = MLO definition (Label, Zone, Spawn, Surfaces, Overlay, Stash, MaxDecorations, Tablet) }. No doors: the owner registers those.
exports('RegisterVirtualMlos', function(Defs)
    local Owner = GetInvokingResource()
    for Key, Def in pairs(Defs) do
        Def.Virtual, Def.VirtualOwner, Def.FrontDoor, Def.BackDoor = true, Owner, nil, nil
        RegisterMloDef(Key, Def)
    end
    BroadcastDefs()
end)

-- Data = { Mlo, Owner, Keyholders, Name, Label, Coords, Decorations, MloData }, or nil to remove the house.
exports('SetVirtualHouse', function(HouseId, Data)
    if not Data then
        Config.Houses[HouseId] = nil
        TriggerClientEvent("fw-housing:Client:SyncHouse", -1, HouseId, nil)
        return true
    end
    if not Config.MLOHouses[Data.Mlo] or not Config.MLOHouses[Data.Mlo].Virtual then return false end
    local Old = Config.Houses[HouseId]
    if Old and not Old.Virtual then return false end -- never replace a real house

    Config.Houses[HouseId] = {
        Id = HouseId, DbId = 0, Virtual = true, VirtualOwner = GetInvokingResource(), -- DbId 0: no player_houses row matches
        Owner = Data.Owner, Owned = true, Keyholders = Data.Keyholders or { Data.Owner }, Business = {},
        Selling = false, Locked = true, Name = Data.Name, Adress = Data.Label, Label = Data.Label,
        Class = 0, Tier = 1, Category = 'housing', Price = 0,
        Coords = Data.Coords, Garage = false,
        Locations = { Stash = false, Wardrobe = false, BackdoorIn = false, BackdoorOut = false },
        Decorations = EnsureDecorIds(Data.Decorations or {}),
        Mlo = Data.Mlo, MloData = Data.MloData or {},
    }
    SyncHouseToClients(HouseId)
    return true
end)

exports('GetVirtualHouse', function(HouseId)
    local House = Config.Houses[HouseId]
    return House and House.Virtual and House or nil
end)

-- Entering a virtual house: the client asks for the decorations it didn't get.
FW.Functions.CreateCallback("fw-housing:Server:GetVirtualHouse", function(Source, Cb, HouseId)
    local House = Config.Houses[HouseId]
    if not House or not House.Virtual or not CanSeeVirtual(Source, House) then return Cb(nil) end
    Cb(House)
end)

AddEventHandler('onResourceStop', function(Res)
    if Res ~= GetCurrentResourceName() and OwnerStopped(Res) then BroadcastDefs() end
end)
