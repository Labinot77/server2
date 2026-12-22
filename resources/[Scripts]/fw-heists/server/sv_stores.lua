-- Store registers. The server owns the state: clients only ask, and never see amounts.
local C = Config.Register
local Tills, LastPickup, Cops = {}, {}, 0 -- Tills[Id] = { Owner, Stage = 'prying' | 'open', Time, Drops }

AddEventHandler("fw-police:SetCopCount", function(Amount) Cops = Amount end)

FW.Functions.CreateUsableItem(C.Item, function(Source, Item)
    local Player = FW.Functions.GetPlayer(Source)
    if Player and Player.Functions.GetItemBySlot(Item.Slot) then TriggerClientEvent("fw-heists:Client:ToggleScrewdriver", Source) end
end)

local function GetRobber(Source, Id)
    local Player, Till = FW.Functions.GetPlayer(Source), Config.Registers[Id]
    if not Player or not Till or Player.PlayerData.metadata.isdead then return end
    if #(GetEntityCoords(GetPlayerPed(Source)) - Till.xyz) > C.MaxDistance then return end
    return Player
end

-- Money is split over the packs, the extras each lie under one of them
local function CreateDrops(Source)
    local Cash, Buff = C.Cash, exports['fw-hud']:DoesPlayerHaveBuff(Source, 'Stores') and 2 or 1
    local Total, Count = math.random(table.unpack(Cash.Money[Buff])), math.random(table.unpack(Cash.Packs))
    local Drops = {}
    for i = 1, Count do Drops[i] = { Money = Total // Count } end
    Drops[1].Money = Drops[1].Money + Total % Count
    if math.random(100) <= Cash.Rolls.Chance then
        Drops[1].Item, Drops[1].Amount = Cash.Rolls.Item, math.random(table.unpack(Cash.Rolls.Amount[Buff]))
    end
    if math.random(100) <= Cash.Usb.Chance then Drops[2].Item, Drops[2].Amount = Cash.Usb.Item, 1 end
    return Drops
end

local function GetSlots(T)
    local Slots = {}
    for Slot in pairs(T.Drops) do Slots[#Slots + 1] = Slot end
    return Slots
end

FW.Functions.CreateCallback("fw-heists:Server:Register:GetState", function(Source, Cb)
    local Open = {}
    for Id, T in pairs(Tills) do
        if T.Stage == 'open' then Open[#Open + 1] = { Id = Id, Slots = GetSlots(T) } end
    end
    Cb(Open)
end)

FW.Functions.CreateCallback("fw-heists:Server:Register:Start", function(Source, Cb, Id)
    local Player = GetRobber(Source, Id)
    if not Player or Cops < Config.RequiredCopsStores or DataManager.Get("HeistsDisabled", 0) == 1 then return Cb("You can't do this now..") end
    if not Player.Functions.HasEnoughOfItem(C.Item, 1) then return Cb("You need a screwdriver..") end
    if Tills[Id] then return Cb("Someone is already on this register..") end

    local T = { Owner = Source, Stage = 'prying', Time = GetGameTimer() }
    Tills[Id] = T
    Cb(true)

    SetTimeout(C.MaxTime, function() -- the owner stalled
        if Tills[Id] == T and T.Stage == 'prying' then Tills[Id] = nil end
    end)
end)

FW.RegisterServer("fw-heists:Server:Register:Finish", function(Source, Id, Success)
    local T = Tills[Id]
    if not T or T.Owner ~= Source or T.Stage ~= 'prying' then return end
    if not Success or not GetRobber(Source, Id) or GetGameTimer() - T.Time < C.MinTime then
        Tills[Id] = nil
        return
    end

    T.Stage, T.Drops = 'open', CreateDrops(Source)
    TriggerClientEvent("fw-heists:Client:Register:Open", -1, Id, GetSlots(T))
    SetTimeout(C.Cooldown * 1000, function()
        Tills[Id] = nil
        TriggerClientEvent("fw-heists:Client:Register:Close", -1, Id)
    end)
end)

FW.RegisterServer("fw-heists:Server:Register:Pickup", function(Source, Id, Slot)
    local T = Tills[Id]
    local Drop = T and T.Drops and T.Drops[Slot]
    if not Drop or (LastPickup[Source] or 0) > GetGameTimer() then return end
    local Player = GetRobber(Source, Id)
    if not Player then return end

    -- Removed before paying: a second request for the same pack finds nothing
    T.Drops[Slot], LastPickup[Source] = nil, GetGameTimer() + C.Cash.PickupTime * 0.8
    if Drop.Item and not Player.Functions.AddItem(Drop.Item, Drop.Amount, nil, nil, true) then
        T.Drops[Slot] = Drop -- no room: leave it in the drawer
        return Player.Functions.Notify("You can't carry this..", "error")
    end
    Player.Functions.AddMoney('cash', Drop.Money, 'Store Robbery')
    TriggerClientEvent("fw-heists:Client:Register:RemoveCash", -1, Id, Slot)
end)

AddEventHandler("playerDropped", function()
    local Source = source
    LastPickup[Source] = nil
    for Id, T in pairs(Tills) do
        if T.Owner == Source and T.Stage == 'prying' then Tills[Id] = nil end
    end
end)
