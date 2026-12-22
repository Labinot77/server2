-- Store safes. The server owns the state: clients only ask, and never see amounts.
local C = Config.StoreSafe
local Safes, LastPickup, Cops = {}, {}, 0 -- Safes[Id] = { Owner, Stage = 'cracking' | 'open' | 'secured', Time, Drops }

AddEventHandler("fw-police:SetCopCount", function(Amount) Cops = Amount end)

local function GetRobber(Source, Id)
    local Player, Safe = FW.Functions.GetPlayer(Source), Config.Safes[Id]
    if not Player or not Safe or Player.PlayerData.metadata.isdead then return end
    if #(GetEntityCoords(GetPlayerPed(Source)) - Safe.Coords.xyz) > C.MaxDistance then return end
    return Player
end

local function CreateDrops()
    local Total, Count = math.random(table.unpack(C.Cash.Reward)), math.random(table.unpack(C.Cash.Packs))
    local Drops, Share = {}, Total // Count
    for i = 1, Count do Drops[i] = { Amount = Share } end
    Drops[1].Amount = Share + Total % Count
    if math.random(100) <= C.Cash.BonusChance then Drops[math.random(Count)].Bonus = C.Cash.Bonus end
    return Drops
end

local function GetSlots(S)
    local Slots = {}
    for Slot in pairs(S.Drops) do Slots[#Slots + 1] = Slot end
    return Slots
end

local function Cancel(Id)
    Safes[Id] = nil
    TriggerClientEvent("fw-heists:Client:Safe:Close", -1, Id)
end

FW.Functions.CreateCallback("fw-heists:Server:Safe:GetState", function(Source, Cb)
    local Open = {}
    for Id, S in pairs(Safes) do
        if S.Stage == 'open' then Open[#Open + 1] = { Id = Id, Slots = GetSlots(S) } end
    end
    Cb(Open)
end)

FW.Functions.CreateCallback("fw-heists:Server:Safe:Start", function(Source, Cb, Id)
    local Player = GetRobber(Source, Id)
    if not Player then return Cb("You can't do this now..") end
    if Cops < Config.RequiredCopsStores or DataManager.Get("HeistsDisabled", 0) == 1 then return Cb("You can't do this now..") end
    if not Player.Functions.HasEnoughOfItem(C.Item, 1) then return Cb("You need a safe cracking tool..") end
    if Safes[Id] then return Cb("This safe can't be cracked right now..") end

    local S = { Owner = Source, Stage = 'cracking', Time = GetGameTimer() }
    Safes[Id] = S
    Cb(true)

    SetTimeout(C.Minigame.TimeLimit + 10000, function() -- the owner stalled
        if Safes[Id] == S and S.Stage == 'cracking' then Cancel(Id) end
    end)
end)

-- Dial direction changes, so everyone nearby sees it turn
FW.RegisterServer("fw-heists:Server:Safe:Dial", function(Source, Id, Dir, Angle, Slow)
    local S = Safes[Id]
    if not S or S.Owner ~= Source or S.Stage ~= 'cracking' or type(Dir) ~= 'number' or type(Angle) ~= 'number' then return end
    TriggerClientEvent("fw-heists:Client:Safe:Dial", -1, Id, Source, Dir, Angle, Slow == true)
end)

FW.RegisterServer("fw-heists:Server:Safe:Cancel", function(Source, Id)
    local S = Safes[Id]
    if S and S.Owner == Source and S.Stage == 'cracking' then Cancel(Id) end
end)

FW.RegisterServer("fw-heists:Server:Safe:Open", function(Source, Id)
    local S = Safes[Id]
    if not S or S.Owner ~= Source or S.Stage ~= 'cracking' then return end
    if not GetRobber(Source, Id) or GetGameTimer() - S.Time < C.Minigame.MinTime then return Cancel(Id) end

    S.Stage, S.Drops = 'open', CreateDrops()
    TriggerClientEvent("fw-heists:Client:Safe:Open", -1, Id, Source, GetSlots(S))
    SetTimeout(C.Cooldown * 1000, function() Cancel(Id) end)
end)

FW.RegisterServer("fw-heists:Server:Safe:Pickup", function(Source, Id, Slot)
    local S = Safes[Id]
    local Drop = S and S.Drops and S.Drops[Slot]
    if not Drop or (LastPickup[Source] or 0) > GetGameTimer() then return end
    local Player = GetRobber(Source, Id)
    if not Player then return end

    -- Removed before paying: a second request for the same pack finds nothing
    S.Drops[Slot], LastPickup[Source] = nil, GetGameTimer() + C.Cash.PickupTime * 0.8
    if not Player.Functions.AddItem(C.Cash.Item, Drop.Amount, nil, nil, true) then
        if S.Drops then S.Drops[Slot] = Drop end -- no room: leave it in the safe
        return Player.Functions.Notify("You can't carry this..", "error")
    end
    if Drop.Bonus then Player.Functions.AddItem(Drop.Bonus, 1, nil, nil, true) end
    TriggerClientEvent("fw-heists:Client:Safe:RemoveCash", -1, Id, Slot)
end)

-- Police secure an open safe: the leftover cash is gone and the door shuts, the cooldown keeps running
FW.RegisterServer("fw-heists:Server:Safe:Secure", function(Source, Id)
    local S, Player = Safes[Id], GetRobber(Source, Id)
    if not Player or not S or S.Stage ~= 'open' then return end
    local Job = Player.PlayerData.job
    if not Job.onduty or (Job.name ~= 'police' and Job.name ~= 'storesecurity') then return end

    S.Stage, S.Drops = 'secured', nil
    TriggerClientEvent("fw-heists:Client:Safe:Close", -1, Id)
end)

AddEventHandler("playerDropped", function()
    local Source = source
    LastPickup[Source] = nil
    for Id, S in pairs(Safes) do
        if S.Owner == Source and S.Stage == 'cracking' then Cancel(Id) end
    end
end)

-- Shows the numbers while you crack a safe
FW.Commands.Add('safetest', 'Toggle showing the store safe numbers', {}, false, function(Source)
    TriggerClientEvent("fw-heists:Client:Safe:Test", Source)
end, 'admin')
