-- Deposit boxes in the Fleeca and Paleto vaults (config/sh_depobox.lua). The server owns the state: clients only ask.
local C = Config.DepositBoxes
local Boxes = {} -- Boxes[BankId][BoxId] = { Stage = 'drilling' | 'open' | 'empty' | 'locked', Owner, Time }
for Id in pairs(C.Interiors) do Boxes[Id] = {} end

local function State(Id, Name) return DataManager.Get(GetFleecaPrefix(Id) .. Name, 0) end

local function GetRobber(Source, Id, BoxId)
    local Player = FW.Functions.GetPlayer(Source)
    if not Player or not Boxes[Id] or not GetDepositLayout(Id).Boxes[BoxId] or Player.PlayerData.metadata.isdead then return end
    if #(GetEntityCoords(GetPlayerPed(Source)) - GetDepositBoxCoords(Id, BoxId).xyz) > C.MaxDistance then return end
    return Player
end

local function SetStage(Id, BoxId, Stage)
    Boxes[Id][BoxId] = Stage and { Stage = Stage } or nil
    TriggerClientEvent('fw-heists:Client:DepositBox:Set', -1, Id, BoxId, Stage)
end

local function Cancel(Id, BoxId, Box)
    if Boxes[Id][BoxId] == Box and Box.Stage == 'drilling' then SetStage(Id, BoxId, nil) end
end

-- The robbers left the area: boxes that are still closed can't be drilled until the bank resets
function LockDepositBoxes(Id)
    for BoxId in ipairs(GetDepositLayout(Id).Boxes) do
        if not Boxes[Id][BoxId] then SetStage(Id, BoxId, 'locked') end
    end
end

function OpenDepositBoxes(Id) -- /fleecatest boxes, /paletotest boxes
    for BoxId in ipairs(GetDepositLayout(Id).Boxes) do SetStage(Id, BoxId, 'open') end
end

function ResetDepositBoxes(Id)
    for BoxId in pairs(Boxes[Id]) do SetStage(Id, BoxId, nil) end
end
AddEventHandler('fw-heists:Server:Fleeca:OnReset', ResetDepositBoxes)

-- Why this box can't be reached yet, nil = it can
local function GetBlocker(Id, Box)
    if Id == 'paleto' then return Config.Paleto.State ~= 4 and 'The vault is still secured..' or nil end
    if State(Id, 'powerbox') == 0 or State(Id, 'vault') ~= 2 then return 'The vault is still secured..' end
    if Box.Gate and State(Id, 'vault-gate') ~= 2 then return 'The security door is still closed..' end
end

FW.Functions.CreateCallback('fw-heists:Server:DepositBox:GetState', function(Source, Cb)
    local List = {}
    for Id, Bank in pairs(Boxes) do
        for BoxId, Box in pairs(Bank) do List[#List + 1] = { Id, BoxId, Box.Stage } end
    end
    Cb(List)
end)

FW.Functions.CreateCallback('fw-heists:Server:DepositBox:Start', function(Source, Cb, Id, BoxId)
    local Player = GetRobber(Source, Id, BoxId)
    if not Player then return Cb("You can't do this now..") end
    local L = GetDepositLayout(Id)
    local Blocker = GetBlocker(Id, L.Boxes[BoxId])
    if Blocker then return Cb(Blocker) end
    if not Player.Functions.GetItemByName(L.Item) then return Cb('You need a drill..') end
    if Boxes[Id][BoxId] then return Cb("This box can't be drilled right now..") end

    SetStage(Id, BoxId, 'drilling')
    local Box = Boxes[Id][BoxId]
    Box.Owner, Box.Time = Source, GetGameTimer()
    SetTimeout(C.DrillTimeout * 1000, function() Cancel(Id, BoxId, Box) end)
    Cb(true)
end)

FW.RegisterServer('fw-heists:Server:DepositBox:Finish', function(Source, Id, BoxId, Success)
    local Box = Boxes[Id] and Boxes[Id][BoxId]
    if not Box or Box.Stage ~= 'drilling' or Box.Owner ~= Source then return end
    if Success ~= true or not GetRobber(Source, Id, BoxId) or GetGameTimer() - Box.Time < C.MinDrillTime then return Cancel(Id, BoxId, Box) end
    SetStage(Id, BoxId, 'open')
end)

FW.RegisterServer('fw-heists:Server:DepositBox:Take', function(Source, Id, BoxId)
    local Player = GetRobber(Source, Id, BoxId)
    local Box = Player and Boxes[Id][BoxId]
    if not Box or Box.Stage ~= 'open' then return end

    Box.Stage = 'empty' -- before paying: a second request finds nothing
    local Tracked = math.random(100) > 6 and 'tracked' or ''
    local Info = {
        Serial = FW.Shared.RandomInt(3) .. '-' .. FW.Shared.RandomStr(3) .. '-' .. FW.Shared.RandomInt(6) .. '-' .. FW.Shared.RandomStr(2) .. FW.Shared.RandomInt(1),
        Encryption = Config.LootHacks[math.random(#Config.LootHacks)],
    }
    if not Player.Functions.AddItem('heist-loot', 1, nil, Info, true, Tracked) then
        if Boxes[Id][BoxId] == Box then Box.Stage = 'open' end
        return Player.Functions.Notify("You can't carry this..", 'error')
    end
    local L = GetDepositLayout(Id)
    if L.Bills then Player.Functions.AddItem('markedbills', math.random(L.Bills[1], L.Bills[2]), false, nil, true) end
    if math.random(100) <= (L.UsbChance or 0) then Player.Functions.AddItem('heist-loot-usb', 1, nil, nil, true) end
    if math.random(100) <= (L.CryptoChance or 0) then Player.Functions.AddItem('cryptostick', 1, nil, nil, true, math.random(100) > 75 and 'GNE25' or 'GNE10') end
    if Boxes[Id][BoxId] == Box then SetStage(Id, BoxId, 'empty') end
end)

AddEventHandler('playerDropped', function()
    local Source = source
    for Id, Bank in pairs(Boxes) do
        for BoxId, Box in pairs(Bank) do
            if Box.Owner == Source then Cancel(Id, BoxId, Box) end
        end
    end
end)
