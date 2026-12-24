-- Cash + gold on the vault table (Config.FleecaAdvanced.Table, client/cl_fleeca_table.lua). The server owns the state.
local C = Config.FleecaAdvanced.Table
local Spots = {} -- [FleecaId][Spot] = { Stage = 'taking' | 'taken', Owner, Time }
for Id, Bank in ipairs(Config.Fleeca) do
    if Bank.Advanced then Spots[Id] = {} end
end

local function GetRobber(Source, Id, Spot)
    local Player = FW.Functions.GetPlayer(Source)
    if not Player or not Spots[Id] or not C.Spots[Spot] or Player.PlayerData.metadata.isdead then return end
    if #(GetEntityCoords(GetPlayerPed(Source)) - FleecaToWorld(Id, C.Spots[Spot].Coords).xyz) > C.MaxDistance then return end
    return Player
end

local function Set(Id, Spot, Data)
    Spots[Id][Spot] = Data
    TriggerClientEvent('fw-heists:Client:FleecaTable:Set', -1, Id, Spot, Data and Data.Stage)
end

local function Cancel(Id, Spot, Data)
    if Spots[Id][Spot] == Data and Data.Stage == 'taking' then Set(Id, Spot, nil) end
end

FW.Functions.CreateCallback('fw-heists:Server:FleecaTable:GetState', function(Source, Cb, Id)
    local List = {}
    for Spot in ipairs(C.Spots) do List[Spot] = Spots[Id] and Spots[Id][Spot] and Spots[Id][Spot].Stage or false end
    Cb(List)
end)

FW.Functions.CreateCallback('fw-heists:Server:FleecaTable:Start', function(Source, Cb, Id, Spot)
    local Player = GetRobber(Source, Id, Spot)
    if not Player or Spots[Id][Spot] or DataManager.Get(GetFleecaPrefix(Id) .. 'vault-gate', 0) ~= 2 then return Cb(false) end
    local Data = { Stage = 'taking', Owner = Source, Time = GetGameTimer() }
    Set(Id, Spot, Data)
    SetTimeout(90000, function() Cancel(Id, Spot, Data) end)
    Cb(true)
end)

-- Part = how much was grabbed (0-1, stopped early with X): the payout scales with it, never more than the time allows.
FW.RegisterServer('fw-heists:Server:FleecaTable:Finish', function(Source, Id, Spot, Part)
    local Data = Spots[Id] and Spots[Id][Spot]
    if not Data or Data.Stage ~= 'taking' or Data.Owner ~= Source then return end
    local Player = GetRobber(Source, Id, Spot)
    Part = math.min(tonumber(Part) or 0.0, 1.0, (GetGameTimer() - Data.Time) / (C.MinTime * 1000))
    if not Player or not (Part >= 0.05) then return Cancel(Id, Spot, Data) end

    Set(Id, Spot, { Stage = 'taken' }) -- before paying: a second request finds nothing
    local Type = C.Types[C.Spots[Spot].Type]
    local function Roll(Range) return math.floor(math.random(Range[1], Range[2]) * Part) end
    for Item, Range in pairs(Type.Items) do
        local Amount = Roll(Range)
        if Amount > 0 then Player.Functions.AddItem(Item, Amount, false, nil, true) end
    end
    if Type.Money then Player.Functions.AddMoney('cash', Roll(Type.Money), 'Fleeca Vault') end
end)

AddEventHandler('fw-heists:Server:Fleeca:OnReset', function(Id)
    for Spot in pairs(Spots[Id] or {}) do Set(Id, Spot, nil) end
end)

AddEventHandler('playerDropped', function()
    local Source = source
    for Id, Bank in pairs(Spots) do
        for Spot, Data in pairs(Bank) do
            if Data.Owner == Source then Cancel(Id, Spot, Data) end
        end
    end
end)
