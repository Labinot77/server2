-- Lab machine actions. Begin (validate + lock the point) -> client animation -> Finish (validate again, then
-- items and state). Answers: true, an error string for the player, or false. Nothing from the client is trusted.
local Cfg = Config.Lab
local Locks = {} -- ['Id:Point'] = { Src, Action, At }

local function HasAll(Player, List)
    for _, I in ipairs(List) do if not Player.Functions.HasEnoughOfItem(I.Item, I.Amount) then return false end end
    return true
end

local function TakeAll(Player, List)
    local Taken = {}
    for _, I in ipairs(List) do
        if not Player.Functions.RemoveItemByName(I.Item, I.Amount, true) then
            for _, T in ipairs(Taken) do Player.Functions.AddItem(T.Item, T.Amount, false, nil, true) end -- refund
            return false
        end
        Taken[#Taken + 1] = I
    end
    return true
end

-- A jerry_can counts as full when it has no fuel info (new) or Info.Fuel >= 100.
local function FullCan(Player)
    for _, V in pairs(Player.PlayerData.inventory) do
        if V and V.Item == 'jerry_can' and (not V.Info or not V.Info.Fuel or tonumber(V.Info.Fuel) >= 100) then return V end
    end
end

local function Ready(M)
    if not LabNet.Hub(M) then return false, 'It isn\'t plugged into a control unit.' end
    return LabNet.Powered(M), 'It has no power.'
end

-- [Action] = { Type, Point, Access, MinAge (s), Can(M, Player, Arg) -> ok, err, Do(M, Player, Arg) -> ok, err }
local A = {}

A.refuel = { Type = 'generator', Point = 'fuel', Access = 'Use', MinAge = 4,
    Can = function(M, Player)
        if M.Data.Fuel >= Cfg.Generator.Capacity - 1 then return false, 'The tank is full.' end
        return FullCan(Player) ~= nil, 'You need a full jerry can.'
    end,
    Do = function(M, Player)
        local Can = FullCan(Player)
        if not Player.Functions.RemoveItem('jerry_can', 1, Can.Slot, true) then return false end
        M.Data.Fuel = math.min(Cfg.Generator.Capacity, M.Data.Fuel + Cfg.Generator.PerCan)
        return true
    end }

A.gen_start = { Type = 'generator', Point = 'controls', Access = 'Use', MinAge = 2,
    Can = function(M) if M.Data.Running then return false end return M.Data.Fuel > 0, 'There is no fuel in it.' end,
    Do = function(M) M.Data.Running = true return true end }

A.gen_stop = { Type = 'generator', Point = 'controls', Access = 'Use', MinAge = 0,
    Can = function(M) return M.Data.Running == true end,
    Do = function(M) M.Data.Running = false return true end }

A.main_on = { Type = 'controller', Point = 'controls', Access = 'Use', MinAge = 0,
    Can = function(M) return not M.Data.MainOn end, Do = function(M) M.Data.MainOn = true return true end }
A.main_off = { Type = 'controller', Point = 'controls', Access = 'Use', MinAge = 0,
    Can = function(M) return M.Data.MainOn == true end, Do = function(M) M.Data.MainOn = false return true end }

A.heater_on = { Type = 'heater', Point = 'controls', Access = 'Use', MinAge = 0,
    Can = function(M) return not M.Data.On end, Do = function(M) M.Data.On = true return true end }
A.heater_off = { Type = 'heater', Point = 'controls', Access = 'Use', MinAge = 0,
    Can = function(M) return M.Data.On == true end, Do = function(M) M.Data.On = false return true end }
-- Arg = +/- steps of Config.Lab.Heater.Step
A.setpoint = { Type = 'heater', Point = 'controls', Access = 'Use', MinAge = 0,
    Can = function(M, _, Arg) return type(Arg) == 'number' and math.abs(Arg) <= 5 and Arg ~= 0 end,
    Do = function(M, _, Arg)
        M.Data.Setpoint = math.max(0, math.min(Cfg.Heater.Max, M.Data.Setpoint + math.floor(Arg) * Cfg.Heater.Step))
        return true
    end }

A.load = { Type = 'reactor', Point = 'input', Access = 'Use', MinAge = 6,
    Can = function(M, Player)
        if M.Data.Batch then return false, 'There is already a batch inside.' end
        return HasAll(Player, Cfg.Stages.reactor.Ingredients), 'You are missing ingredients.'
    end,
    Do = function(M, Player)
        if not TakeAll(Player, Cfg.Stages.reactor.Ingredients) then return false end
        M.Data.Batch = { State = 'loaded', Work = 0, Quality = 100, Owner = Player.PlayerData.citizenid }
        return true
    end }

A.start = { Type = 'reactor', Point = 'controls', Access = 'Use', MinAge = 0,
    Can = function(M)
        if not M.Data.Batch or M.Data.Batch.State ~= 'loaded' then return false, 'Load it first.' end
        return Ready(M)
    end,
    Do = function(M) M.Data.Batch.State = 'running' return true end }

A.stop = { Type = 'reactor', Point = 'controls', Access = 'Use', MinAge = 0,
    Can = function(M) return M.Data.Batch ~= nil and M.Data.Batch.State == 'running' end,
    Do = function(M) M.Data.Batch.State = 'loaded' return true end }

A.vent = { Type = 'reactor', Point = 'controls', Access = 'Use', MinAge = 0,
    Can = function(M) return M.Data.Pressure > 2.0, 'There is no pressure to vent.' end,
    Do = function(M) M.Data.Pressure = 1.0 return true end }

-- Control unit: pump a finished reaction into an empty refiner of the same lab.
A.pump = { Type = 'controller', Point = 'controls', Access = 'Use', MinAge = 0,
    Can = function(Hub)
        if not LabNet.Powered(Hub) then return false, 'The control unit has no power.' end
        local R = LabNet.Find(Hub, 'reactor', function(M) return M.Data.Batch and M.Data.Batch.State == 'complete' end)
        if not R then return false, 'No reaction is finished.' end
        if not LabNet.Find(Hub, 'refiner', function(M) return not M.Data.Batch end) then return false, 'No empty secondary unit is plugged in.' end
        return true
    end,
    Do = function(Hub)
        local R = LabNet.Find(Hub, 'reactor', function(M) return M.Data.Batch and M.Data.Batch.State == 'complete' end)
        local F = LabNet.Find(Hub, 'refiner', function(M) return not M.Data.Batch end)
        F.Data.Batch = { State = 'filled', Work = 0, Quality = R.Data.Batch.Quality, Owner = R.Data.Batch.Owner, Settle = 0 }
        R.Data.Batch = nil
        return true
    end }

A.dump = { Type = 'reactor', Point = 'controls', Access = 'Use', MinAge = 0,
    Can = function(M) return M.Data.Batch ~= nil and M.Data.Batch.State ~= 'running', 'Stop it first.' end,
    Do = function(M) M.Data.Batch = nil return true end }

A.reagent = { Type = 'refiner', Point = 'input', Access = 'Use', MinAge = 4,
    Can = function(M, Player)
        if not M.Data.Batch or M.Data.Batch.State ~= 'filled' then return false, 'There is nothing to refine.' end
        local Ok, Err = Ready(M)
        if not Ok then return false, Err end
        return HasAll(Player, Cfg.Stages.refiner.Ingredients), 'You are missing the reagent.'
    end,
    Do = function(M, Player)
        if not TakeAll(Player, Cfg.Stages.refiner.Ingredients) then return false end
        M.Data.Batch.State, M.Data.Batch.Settle = 'running', 0
        return true
    end }

A.stir = { Type = 'refiner', Point = 'controls', Access = 'Use', MinAge = 4,
    Can = function(M) return M.Data.Batch ~= nil and M.Data.Batch.State == 'running', 'Nothing is running.' end,
    Do = function(M) M.Data.Batch.Settle = 0 return true end }

-- Control unit: drain a refined batch into a storage unit of the same lab (it becomes meth paste there).
A.drain = { Type = 'controller', Point = 'controls', Access = 'Use', MinAge = 0,
    Can = function(Hub)
        if not LabNet.Powered(Hub) then return false, 'The control unit has no power.' end
        if not LabNet.Find(Hub, 'refiner', function(M) return M.Data.Batch and M.Data.Batch.State == 'complete' end) then return false, 'Nothing is refined yet.' end
        if not LabNet.Find(Hub, 'collector', function(M) return #M.Data.Stored < Cfg.StorageSlots end) then return false, 'No storage unit with room is plugged in.' end
        return true
    end,
    Do = function(Hub)
        local F = LabNet.Find(Hub, 'refiner', function(M) return M.Data.Batch and M.Data.Batch.State == 'complete' end)
        local S = LabNet.Find(Hub, 'collector', function(M) return #M.Data.Stored < Cfg.StorageSlots end)
        local B, Min, Max = F.Data.Batch, Cfg.Output.Amount[1], Cfg.Output.Amount[2]
        table.insert(S.Data.Stored, { Amount = math.floor(Min + (Max - Min) * B.Quality / 100 + 0.5), Purity = math.floor(B.Quality) })
        F.Data.Batch = nil
        return true
    end }

A.collect = { Type = 'collector', Point = 'collect', Access = 'Use', MinAge = 5,
    Can = function(M) return #M.Data.Stored > 0, 'The storage unit is empty.' end,
    Do = function(M, Player)
        local S = M.Data.Stored[1]
        if not Player.Functions.AddItem(Cfg.Output.Item, S.Amount, false, { Purity = S.Purity }, true) then return false, 'Your pockets are full.' end
        table.remove(M.Data.Stored, 1)
        return true
    end }

local function Resolve(Src, Id, Action)
    local Player, M, Def = FW.Functions.GetPlayer(Src), Placeables.Get(Id), A[Action]
    if not Player or not M or not Def or M.Type ~= Def.Type then return end
    if not Placeables.Near(Src, Lab.PointPos(M, Def.Point), Cfg.ActionRange) then return end
    if not Placeables.CanAccess(Src, M, Cfg.Access[Def.Access]) then return end
    return Player, M, Def
end

local function Key(M, Def) return M.Id .. ':' .. Def.Point end

FW.Functions.CreateCallback('fw-illegal:Server:Lab:Begin', function(Src, Cb, Id, Action, Arg)
    local Player, M, Def = Resolve(Src, Id, Action)
    if not Player then return Cb('You can\'t do that.') end
    local Ok, Err = Def.Can(M, Player, Arg)
    if not Ok then return Cb(Err or false) end
    local L = Locks[Key(M, Def)]
    if L and L.Src ~= Src and os.time() - L.At < 30 then return Cb('Someone is already working on this.') end
    Locks[Key(M, Def)] = { Src = Src, Action = Action, At = os.time() }
    M.Locks = M.Locks or {}
    M.Locks[Def.Point] = { Until = os.time() + 30 } -- no pick up meanwhile
    Cb(true)
end)

FW.Functions.CreateCallback('fw-illegal:Server:Lab:Finish', function(Src, Cb, Id, Action, Arg)
    local Player, M, Def = Resolve(Src, Id, Action)
    if not Player then return Cb(false) end
    local L = Locks[Key(M, Def)]
    if not L or L.Src ~= Src or L.Action ~= Action or os.time() - L.At < Def.MinAge then return Cb(false) end
    Locks[Key(M, Def)], M.Locks[Def.Point] = nil, nil
    local Ok, Err = Def.Can(M, Player, Arg)
    if Ok then Ok, Err = Def.Do(M, Player, Arg) end
    if Ok then LabNet.SyncAll(M) end
    Cb(Ok and true or Err or false)
end)

FW.Functions.CreateCallback('fw-illegal:Server:Lab:Cancel', function(Src, Cb, Id, Action)
    local M, Def = Placeables.Get(Id), A[Action]
    if M and Def and Locks[Key(M, Def)] and Locks[Key(M, Def)].Src == Src then
        Locks[Key(M, Def)] = nil
        if M.Locks then M.Locks[Def.Point] = nil end
    end
    Cb(true)
end)
