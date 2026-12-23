-- Advanced Fleeca (see config/sh_fleeca_advanced.lua). The server owns every step: box, password, codes, doors.
local Cfg = Config.FleecaAdvanced
local Banks = {}    -- [FleecaId] = { Password, Hint, Notes (codes per note, sv_stickynotes.lua), Fails, LockedUntil, Code, Opens / Closes (os.time the vault opens / closes again), Doors = { [i] = true } }
local Sessions = {} -- [Source] = FleecaId (logged in on a terminal)

local function Key(Id, Name) return GetFleecaPrefix(Id) .. Name end

local function Near(Source, Coords, Max)
    return #(GetEntityCoords(GetPlayerPed(Source)) - vector3(Coords.x, Coords.y, Coords.z)) <= Max
end

local function HasItem(Source, Item)
    local Player = FW.Functions.GetPlayer(Source)
    return Player and Player.Functions.GetItemByName(Item) ~= nil
end

-- New password for a bank: one note has the password, the others decoys with another first letter.
local function Generate(Id)
    local Words, Letters = {}, {}
    for _, W in ipairs(Cfg.Words) do Words[#Words + 1] = W end

    local function Password()
        for _ = 1, #Words do
            local W = table.remove(Words, math.random(#Words))
            if not Letters[W:sub(1, 1)] then
                Letters[W:sub(1, 1)] = true
                return W .. math.random(10, 99)
            end
        end
        return 'Fleeca' .. math.random(10, 99)
    end

    -- One of the bank's {code} sticky notes (placed with /stickynotes) gets the password, the others decoys.
    local Bank = { Password = Password(), Fails = 0, LockedUntil = 0, Doors = {} }
    Bank.Notes = StickyNotesAssign('fleeca_' .. Id, Bank.Password, Password, Cfg.ServiceAges)
    Bank.Hint = ('Starts with "%s" and has %d characters.'):format(Bank.Password:sub(1, 1), #Bank.Password)

    Banks[Id] = Bank
end

local function DoorStates(Id)
    local List = {}
    for i in ipairs(Config.Fleeca[Id].Advanced.Doors) do List[i] = Banks[Id].Doors[i] == true end
    return List
end

-- Live dashboard update for everyone logged in on this bank's terminal.
local function PushState(Id)
    local State = { Doors = DoorStates(Id), Code = Banks[Id].Code and { Door = Banks[Id].Code.Door } or false }
    for Src, BankId in pairs(Sessions) do
        if BankId == Id then TriggerClientEvent('fw-heists:Client:FleecaAdv:State', Src, Id, State) end
    end
end

local function Valid(Id) return Config.Fleeca[Id] and Config.Fleeca[Id].Advanced and Banks[Id] end

CreateThread(function()
    for Id, Bank in pairs(Config.Fleeca) do
        if Bank.Advanced then Generate(Id) end
    end
end)

AddEventHandler('fw-heists:Server:Fleeca:OnReset', function(Id)
    if not Config.Fleeca[Id].Advanced then return end
    for _, D in ipairs(Config.Fleeca[Id].Advanced.Doors) do -- doors that aren't in DoorIds (those are relocked by sv_fleeca.lua)
        TriggerEvent('fw-doors:Server:SetLockStateById', D.Door, 1)
    end
    for Src, BankId in pairs(Sessions) do
        if BankId == Id then Sessions[Src] = nil end
    end
    Generate(Id)
end)

AddEventHandler('playerDropped', function()
    Sessions[source] = nil
end)


-- ── Power box ──────────────────────────────────────────────────────────────

local function Allowed()
    local Blocked = DataManager.Get('HeistsDisabled', 0) == 1 or DataManager.Get('GlobalCooldown', false) == true
    return not Blocked or GlobalState.FleecaTest -- /fleecatest mode skips cooldown / disabled
end

local function CanStart(Source, Id)
    if not Valid(Id) or not Near(Source, Config.Fleeca[Id].PowerBox[1], 4.0) then return false end
    return Allowed() and DataManager.Get(Key(Id, 'powerbox'), 0) == 0
end

FW.Functions.CreateCallback('fw-heists:Server:FleecaAdv:Access', function(Source, Cb, Id)
    if not CanStart(Source, Id) or not HasItem(Source, Cfg.Items.Cutters) then return Cb(false) end
    DataManager.Set(Key(Id, 'powerbox'), 1) -- internet down: staff door / terminal / vault / loot check this
    StartFleecaRobbery(Source, Id)
    Cb(true)
end)

-- ── Terminal ───────────────────────────────────────────────────────────────

FW.Functions.CreateCallback('fw-heists:Server:FleecaAdv:Login', function(Source, Cb, Id, Password)
    local Bank = Valid(Id)
    if not Bank or not Near(Source, Config.Fleeca[Id].Center, 25.0) then return Cb({ Error = 'Workstation unavailable.' }) end
    if DataManager.Get(Key(Id, 'powerbox'), 0) == 0 then return Cb({ Error = 'Locked by branch security. Remote sign-in disabled.' }) end
    if DataManager.Get(Key(Id, 'door-lockpicked'), 0) ~= 1 then return Cb({ Error = 'Workstation locked.' }) end -- staff door first
    if os.time() < Bank.LockedUntil then return Cb({ Error = ('Too many attempts. Try again in %ds.'):format(Bank.LockedUntil - os.time()) }) end

    if type(Password) ~= 'string' or Password:lower() ~= Bank.Password:lower() then
        Bank.Fails = Bank.Fails + 1
        if Bank.Fails >= Cfg.MaxAttempts then
            Bank.Fails, Bank.LockedUntil = 0, os.time() + Cfg.Lockout
            return Cb({ Error = ('Account locked for %ds.'):format(Cfg.Lockout), Alert = true })
        end
        return Cb({ Error = ('Incorrect password. %d attempt(s) left.'):format(Cfg.MaxAttempts - Bank.Fails) })
    end

    Bank.Fails, Sessions[Source] = 0, Id
    Cb({ Ok = true, User = Cfg.User, Doors = DoorStates(Id) })
end)

FW.Functions.CreateCallback('fw-heists:Server:FleecaAdv:Hint', function(Source, Cb, Id)
    Cb(Valid(Id) and Banks[Id].Hint or '')
end)

FW.Functions.CreateCallback('fw-heists:Server:FleecaAdv:Session', function(Source, Cb, Id)
    Cb(Sessions[Source] == Id and Valid(Id) and { User = Cfg.User, Doors = DoorStates(Id) } or false)
end)

RegisterNetEvent('fw-heists:Server:FleecaAdv:SignOut', function() Sessions[source] = nil end)

-- Codes: the terminal shows a number + instructions, the door code is the number after them (in order).
local Rules = {
    { Label = 'Enter it backwards', Fn = function(S) return S:reverse() end },
    { Label = 'Increase every digit by one', Fn = function(S) return (S:gsub('%d', function(D) return tostring((D + 1) % 10) end)) end },
    { Label = 'Decrease every digit by one', Fn = function(S) return (S:gsub('%d', function(D) return tostring((D - 1) % 10) end)) end, Not = 2 },
    { Label = 'Swap the first and last digit', Fn = function(S) return S:sub(-1) .. S:sub(2, -2) .. S:sub(1, 1) end },
}

local function PickRules(Count)
    local Pool, Picked, Used = {}, {}, {}
    for i = 1, #Rules do Pool[i] = i end
    while #Picked < Count and #Pool > 0 do
        local i = table.remove(Pool, math.random(#Pool))
        if not Used[Rules[i].Not] and not (i == 2 and Used[3]) then
            Used[i], Picked[#Picked + 1] = true, Rules[i]
        end
    end
    return Picked
end

FW.Functions.CreateCallback('fw-heists:Server:FleecaAdv:GenerateCode', function(Source, Cb, Id, Door)
    local Bank = Valid(Id)
    local Doors = Bank and Config.Fleeca[Id].Advanced.Doors
    if not Bank or Sessions[Source] ~= Id or not Doors[Door] or Bank.Doors[Door] or Bank.Opens then return Cb(false) end
    if Door > 1 and not Bank.Doors[Door - 1] then return Cb(false) end

    local Shown, Labels = tostring(math.random(100000, 999999)), {}
    local Code = Shown
    for i, R in ipairs(PickRules(Doors[Door].Rules or Door)) do
        Code, Labels[i] = R.Fn(Code), R.Label
    end

    Bank.Code = { Door = Door, Code = Code, Expires = os.time() + Cfg.CodeLifetime } -- replaces the previous one
    PushState(Id)
    Cb({ Shown = Shown, Rules = Labels, Memorise = Cfg.CodeMemorise, Lifetime = Cfg.CodeLifetime })
end)

-- ── Keypads next to the doors (cl_fleeca_keypad.lua) ───────────────────────

-- The door closes and locks again: it needs a new code
local function CloseDoor(Id, Door)
    local Data = Config.Fleeca[Id].Advanced.Doors[Door]
    Banks[Id].Doors[Door], Banks[Id].Closes = nil, nil
    TriggerEvent('fw-doors:Server:SetLockStateById', Data.Door, 1)
    if Data.Vault then DataManager.Set(Key(Id, 'vault'), 0) end
    TriggerClientEvent('fw-heists:Client:FleecaAdv:VaultChanged', -1, Id)
    PushState(Id)
end

-- Opens terminal door Door of bank Id. Also used by /fleecatest.
function FleecaAdvOpenDoor(Id, Door)
    local Data = Config.Fleeca[Id].Advanced.Doors[Door]
    Banks[Id].Doors[Door], Banks[Id].Opens = true, nil
    TriggerEvent('fw-doors:Server:SetLockStateById', Data.Door, 0)
    if Data.Door == Config.Fleeca[Id].DoorIds[3] then DataManager.Set(Key(Id, 'vault-gate'), 2) end -- loot 3-5 (cl_fleeca.lua)
    if Data.Vault then DataManager.Set(Key(Id, 'vault'), 2) end -- swings the vault door (cl_fleeca.lua)
    if Data.Close then
        local Bank, Closes = Banks[Id], os.time() + Data.Close
        Bank.Closes = Closes
        SetTimeout(Data.Close * 1000, function()
            if Banks[Id] == Bank and Bank.Closes == Closes then CloseDoor(Id, Door) end -- not reset or opened again meanwhile
        end)
    end
    TriggerClientEvent('fw-heists:Client:FleecaAdv:VaultChanged', -1, Id)
    PushState(Id)
end

-- Right code on a door with a time lock (Delay): it opens when the countdown on its keypad ends.
local function StartTimeLock(Id, Door, Delay)
    local Bank = Banks[Id]
    Bank.Opens = os.time() + Delay
    TriggerClientEvent('fw-heists:Client:FleecaAdv:VaultChanged', -1, Id)
    SetTimeout(Delay * 1000, function()
        if Banks[Id] == Bank and Bank.Opens then FleecaAdvOpenDoor(Id, Door) end -- not reset or opened meanwhile
    end)
end

function FleecaAdvState(Id) return Banks[Id] end -- for /fleecatest

-- Everything the vault prompts need, in one call (polled by cl_fleeca_advanced.lua while you're near the vault).
FW.Functions.CreateCallback('fw-heists:Server:FleecaAdv:VaultState', function(Source, Cb, Id)
    if not Valid(Id) then return Cb(false) end
    Cb({
        Vault = DataManager.Get(Key(Id, 'vault'), 0), Gate = DataManager.Get(Key(Id, 'vault-gate'), 0),
        Staff = DataManager.Get(Key(Id, 'door-lockpicked'), 0), Doors = DoorStates(Id),
        Opens = Banks[Id].Opens and math.max(0, Banks[Id].Opens - os.time()), -- seconds left on the time lock
        Closes = Banks[Id].Closes and math.max(0, Banks[Id].Closes - os.time()), -- seconds until the vault closes again
        Offline = DataManager.Get(Key(Id, 'powerbox'), 0) ~= 0,
    })
end)

FW.Functions.CreateCallback('fw-heists:Server:FleecaAdv:Panel', function(Source, Cb, Id, Door, Code)
    local Bank = Valid(Id)
    local Data = Bank and Config.Fleeca[Id].Advanced.Doors[Door]
    if not Data or Bank.Opens or not Near(Source, Data.Panel, 4.0) then return Cb(false) end

    local Live = Bank.Code
    if not Live or Live.Door ~= Door or os.time() > Live.Expires or tostring(Code) ~= Live.Code then return Cb(false) end

    Bank.Code = nil -- single use
    if Data.Delay then StartTimeLock(Id, Door, Data.Delay) else FleecaAdvOpenDoor(Id, Door) end
    Cb(true)
end)
