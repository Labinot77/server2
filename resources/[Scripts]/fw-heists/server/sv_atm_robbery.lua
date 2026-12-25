-- Crowbar ATM robbery. The server owns every state change: clients only ask, and only see drop offsets (never amounts).
local C = Config.ATMRobbery
local Robberies, Cooldowns, PlayerCooldowns, LastPickup = {}, {}, {}, {}
local Cops, CrowbarHash = 0, GetHashKey(C.Item)
local HeaveTime = ATMHeaveTime()
local MinigameTime = C.Minigame.Stages * C.Minigame.PressesPerStage * C.Minigame.MinInterval * 0.9

AddEventHandler("fw-police:SetCopCount", function(Amount) Cops = Amount end)

local function IsATMOnCooldown(Coords)
    return (Cooldowns[ATMKey(Coords)] or 0) > os.time()
end

local function Now() return GetGameTimer() end

local function Validate(Source, Coords, Distance)
    local Player = FW.Functions.GetPlayer(Source)
    if not Player then return false end

    local Ped = GetPlayerPed(Source)
    if Player.PlayerData.metadata.isdead or GetEntityHealth(Ped) <= 0 then return false end
    if #(GetEntityCoords(Ped) - Coords) > (Distance or C.MaxDistance) then return false, "You're too far away.." end
    return Player
end

local function HasCrowbar(Source, Player)
    return GetSelectedPedWeapon(GetPlayerPed(Source)) == CrowbarHash and Player.Functions.HasEnoughOfItem(C.Item, 1)
end

local function Public(R)
    local Drops = {}
    for Id, Drop in pairs(R.Drops or {}) do Drops[Id] = Drop.Offset end
    return { Coords = R.Coords, Heading = R.Heading, Model = R.Model, Drops = Drops }
end

local function Cancel(Key)
    local R = Robberies[Key]
    if not R or R.Stage == 'open' then return end
    Robberies[Key] = nil
    TriggerClientEvent("fw-heists:Client:ATMRobbery:Clear", -1, Key)
end

local function CreateDrops()
    local Total = math.random(C.Reward.Min, C.Reward.Max)
    local Count = math.min(Total, math.random(C.Drops.Min, C.Drops.Max))
    local Drops, Left = {}, Total
    for i = 1, Count do
        local Amount = i == Count and Left or math.floor(Total / Count * (0.6 + math.random() * 0.8))
        Amount = math.max(1, math.min(Amount, Left - (Count - i)))
        Left = Left - Amount

        local Angle = math.rad(math.random(-75, 75))
        local Radius = C.DropRadius[1] + math.random() * (C.DropRadius[2] - C.DropRadius[1])
        Drops[i] = { Amount = Amount, Offset = vector2(math.sin(Angle) * Radius, C.Front * math.cos(Angle) * Radius) }
    end
    return Drops
end

FW.Functions.CreateCallback("fw-heists:Server:ATMRobbery:GetState", function(Source, Cb)
    local State = {}
    for Key, R in pairs(Robberies) do
        if R.Stage == 'open' then State[Key] = Public(R) end
    end
    Cb(State)
end)

FW.Functions.CreateCallback("fw-heists:Server:ATMRobbery:Start", function(Source, Cb, Coords, Heading, Model)
    if type(Coords) ~= 'vector3' or type(Heading) ~= 'number' or not Config.ATMModels[Model] then return Cb({}) end

    local Player, Err = Validate(Source, Coords)
    if not Player then return Cb({ Error = Err }) end
    if not HasCrowbar(Source, Player) then return Cb({ Error = "You need a crowbar in your hands.." }) end
    if Cops < C.RequiredCops or DataManager.Get("HeistsDisabled", 0) == 1 then return Cb({ Error = "You can't do this now.." }) end
    if (PlayerCooldowns[Player.PlayerData.citizenid] or 0) > os.time() then return Cb({ Error = "You can't do this again yet.." }) end

    local Key = ATMKey(Coords)
    if Robberies[Key] or IsATMOnCooldown(Coords) then return Cb({ Error = "This ATM seems to have been broken in already.." }) end

    local R = { Owner = Source, Coords = Coords, Heading = Heading, Model = Model, Stage = 'minigame', Time = Now() }
    Robberies[Key] = R
    TriggerClientEvent("fw-heists:Client:ATMRobbery:Start", -1, Key, Public(R), Source) -- before the answer: the robber needs the state
    Cb({ Key = Key })

    -- Owner stalls or crashes before opening: release the ATM
    SetTimeout(C.Minigame.TimeLimit + HeaveTime + 10000, function()
        if Robberies[Key] == R and R.Stage ~= 'open' then Cancel(Key) end
    end)
end)

FW.RegisterServer("fw-heists:Server:ATMRobbery:Pry", function(Source, Key)
    local R = Robberies[Key]
    if not R or R.Owner ~= Source or R.Stage ~= 'minigame' then return end

    local Player = Validate(Source, R.Coords)
    if not Player or Now() - R.Time < MinigameTime or not HasCrowbar(Source, Player) then return Cancel(Key) end

    R.Stage, R.Time = 'heave', Now()
    TriggerClientEvent("fw-heists:Client:ATMRobbery:Heave", -1, Key)
end)

FW.RegisterServer("fw-heists:Server:ATMRobbery:Open", function(Source, Key)
    local R = Robberies[Key]
    if not R or R.Owner ~= Source or R.Stage ~= 'heave' then return end

    local Player = Validate(Source, R.Coords)
    if not Player or Now() - R.Time < HeaveTime * 0.8 or not HasCrowbar(Source, Player) then return Cancel(Key) end

    R.Stage, R.Drops = 'open', CreateDrops()
    Cooldowns[Key] = os.time() + C.Cooldown
    PlayerCooldowns[Player.PlayerData.citizenid] = os.time() + C.PlayerCooldown
    TriggerClientEvent("fw-heists:Client:ATMRobbery:Open", -1, Key, Public(R))

    SetTimeout(C.DropLifetime * 1000, function()
        if Robberies[Key] ~= R or not next(R.Drops) then return end
        R.Drops = {}
        TriggerClientEvent("fw-heists:Client:ATMRobbery:ClearDrops", -1, Key)
    end)

    SetTimeout(C.Cooldown * 1000, function()
        if Robberies[Key] ~= R then return end
        Robberies[Key], Cooldowns[Key] = nil, nil
        TriggerClientEvent("fw-heists:Client:ATMRobbery:Clear", -1, Key)
    end)
end)

FW.RegisterServer("fw-heists:Server:ATMRobbery:Cancel", function(Source, Key)
    local R = Robberies[Key]
    if R and R.Owner == Source then Cancel(Key) end
end)

FW.RegisterServer("fw-heists:Server:ATMRobbery:Pickup", function(Source, Key, Id)
    local R = Robberies[Key]
    local Drop = R and R.Drops and R.Drops[Id]
    if not Drop or (LastPickup[Source] or 0) > Now() then return end

    local Coords = ATMOffsetToWorld(R.Coords, R.Heading, Drop.Offset)
    local Player = Validate(Source, Coords, C.PickupDistance + 1.5)
    if not Player then return end

    -- Removed before paying: a second request for the same drop finds nothing
    R.Drops[Id], LastPickup[Source] = nil, Now() + C.PickupTime * 0.8
    if not Player.Functions.AddItem(C.Roll.Item, Drop.Amount, nil, nil, true) then
        if Robberies[Key] == R then R.Drops[Id] = Drop end -- no room: leave it on the ground
        return Player.Functions.Notify("You can't carry this..", "error")
    end
    TriggerClientEvent("fw-heists:Client:ATMRobbery:RemoveDrop", -1, Key, Id)
end)

AddEventHandler("playerDropped", function()
    local Source = source
    LastPickup[Source] = nil
    for Key, R in pairs(Robberies) do
        if R.Owner == Source then Cancel(Key) end
    end
end)
