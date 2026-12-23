-- /fleecatest <action> [arg] (admin): walk through the advanced Fleeca robbery. Works on the advanced bank you're in
-- (or the first one). Output: notification + F8 console.
local Cfg = Config.FleecaAdvanced

local function BankOf(Source)
    local C, First = GetEntityCoords(GetPlayerPed(Source)), nil
    for Id, Bank in pairs(Config.Fleeca) do
        if Bank.Advanced then
            First = First or Id
            if #(C - Bank.Center) < 80.0 then return Id end
        end
    end
    return First
end

local function Say(Source, ...) TriggerClientEvent('fw-heists:Client:FleecaTest:Print', Source, { ... }) end
local function Get(Id, Name) return DataManager.Get(GetFleecaPrefix(Id) .. Name, 0) end
local function Set(Id, Name, Value) DataManager.Set(GetFleecaPrefix(Id) .. Name, Value) end
local function V3(P) return vector3(P.x, P.y, P.z) end
local function Front(P) return vector3(P.x + math.sin(math.rad(P.w)) * 0.7, P.y - math.cos(math.rad(P.w)) * 0.7, P.z - 0.2) end -- in front of a keypad

local function Teleport(Source, C)
    local Ped = GetPlayerPed(Source)
    SetEntityCoords(Ped, C.x, C.y, C.z, false, false, false, false)
end

local Actions
Actions = {
    help = function(Source)
        local List = {}
        for Name in pairs(Actions) do List[#List + 1] = Name end
        table.sort(List)
        Say(Source, 'Actions: ' .. table.concat(List, ', '),
            'start: test mode + clean bank + items + teleport to the power box',
            'on/off: test mode (no cops, cooldown or disabled heists needed)',
            'tp box|terminal|panel1|panel2|staff|vault|trolley: teleport to a step',
            'cut, staff, vault, door 1|2: skip that step',
            'password / code: show the answers',
            'boxes: open every deposit box',
            'panels: checks the keypads next to the doors (F8)')
    end,

    on = function(Source)
        GlobalState.FleecaTest = true
        DataManager.Set('GlobalCooldown', false)
        Say(Source, 'Test mode ON: no cops, cooldown or disabled heists needed')
    end,
    off = function(Source)
        GlobalState.FleecaTest = false
        Say(Source, 'Test mode OFF')
    end,

    items = function(Source)
        local Player = FW.Functions.GetPlayer(Source)
        for _, Item in ipairs({ Cfg.Items.Cutters, Config.FleecaDoor.Item, Config.DepositBoxes.Item }) do
            Player.Functions.AddItem(Item, 1, false, nil, true)
        end
        Say(Source, 'Gave cutters, crowbar and drill')
    end,

    -- Everything ready for a full run: test mode, clean bank, items, at the power box
    start = function(Source, Id)
        Actions.on(Source)
        Actions.reset(Source, Id)
        Actions.items(Source)
        Actions.tp(Source, Id, 'box')
        Say(Source, 'Ready: cut the internet, then /fleecatest tp staff and pry the door')
    end,

    -- Skip steps
    cut = function(Source, Id)
        Set(Id, 'powerbox', 1)
        Say(Source, 'Internet cut (no reset timer). Next: pry the staff door')
    end,
    staff = function(Source, Id)
        OpenFleecaStaffDoor(Id)
        Say(Source, 'Staff door open, the terminal can be used')
    end,
    door = function(Source, Id, Arg)
        local Door = tonumber(Arg)
        local Data = Door and Config.Fleeca[Id].Advanced.Doors[Door]
        if not Data then return Say(Source, 'Usage: /fleecatest door 1|2') end
        FleecaAdvOpenDoor(Id, Door, Source)
        Say(Source, ('Opened %s (%s)'):format(Data.Label, Data.Door))
    end,
    vault = function(Source, Id)
        Set(Id, 'vault', 2)
        TriggerClientEvent('fw-heists:Client:FleecaAdv:VaultOpened', -1, Id, Source)
        Say(Source, 'Vault door open (+ trolley spawned by you)')
    end,

    boxes = function(Source, Id)
        OpenDepositBoxes(Id)
        Say(Source, 'All deposit boxes open')
    end,

    panels = function(Source, Id)
        TriggerClientEvent('fw-heists:Client:FleecaTest:Panels', Source, Id)
    end,

    -- Answers
    password = function(Source, Id)
        local Bank = FleecaAdvState(Id)
        for i, N in ipairs(Bank.Notes) do
            if N.Text == Bank.Password then
                return Say(Source, ('Password: %s (note %d of %d)'):format(Bank.Password, i, #Bank.Notes), 'Hint: ' .. Bank.Hint)
            end
        end
    end,
    code = function(Source, Id)
        local Live = FleecaAdvState(Id).Code
        if not Live then return Say(Source, 'No live code, generate one on the terminal') end
        Say(Source, ('Door code: %s for %s (%ds left)'):format(Live.Code, Config.Fleeca[Id].Advanced.Doors[Live.Door].Label, Live.Expires - os.time()))
    end,

    status = function(Source, Id)
        local Bank, Doors = FleecaAdvState(Id), {}
        for i, D in ipairs(Config.Fleeca[Id].Advanced.Doors) do Doors[i] = ('%s=%s'):format(D.Label, Bank.Doors[i] and 'open' or 'locked') end
        Say(Source, ('Fleeca %d (%s) | test mode %s'):format(Id, Config.Fleeca[Id].Advanced.Name, tostring(GlobalState.FleecaTest == true)),
            ('powerbox=%s door-lockpicked=%s vault=%s vault-gate=%s'):format(Get(Id, 'powerbox'), Get(Id, 'door-lockpicked'), Get(Id, 'vault'), Get(Id, 'vault-gate')),
            'Doors: ' .. table.concat(Doors, ', '),
            ('Password: %s | live code: %s | global cooldown: %s'):format(Bank.Password, Bank.Code and Bank.Code.Code or 'none', tostring(DataManager.Get('GlobalCooldown', false))))
    end,

    reset = function(Source, Id)
        ResetFleeca(Id) -- relocks doors, clears states, new password + notes (OnReset)
        DataManager.Set('GlobalCooldown', false)
        Config.Fleeca[Id].Robber = nil
        Say(Source, ('Fleeca %d reset: doors locked, new password + notes'):format(Id))
    end,

    tp = function(Source, Id, Arg)
        local Bank, Adv = Config.Fleeca[Id], Config.Fleeca[Id].Advanced
        local Spots = {
            box = Bank.PowerBox[1], terminal = Adv.Terminal, staff = Adv.Lobby, vault = Bank.Vault, trolley = V3(Adv.Trolley),
            panel1 = Adv.Doors[1] and Front(Adv.Doors[1].Panel), panel2 = Adv.Doors[2] and Front(Adv.Doors[2].Panel),
        }
        local C = Spots[Arg or '']
        if not C then return Say(Source, 'Usage: /fleecatest tp box|terminal|panel1|panel2|staff|vault|trolley') end
        Teleport(Source, C)
        Say(Source, 'Teleported to ' .. Arg)
    end,
}

FW.Commands.Add('fleecatest', 'Advanced Fleeca test tools (/fleecatest help)', { { name = 'action', help = 'help, start, on, off, items, cut, staff, door, vault, boxes, password, code, status, reset, tp' }, { name = 'arg', help = 'door number / tp spot' } }, false, function(Source, Args)
    local Action = Actions[(Args[1] or 'help'):lower()]
    if not Action then return Say(Source, 'Unknown action, try /fleecatest help') end
    local Id = BankOf(Source)
    if not Id or not FleecaAdvState(Id) then return Say(Source, 'No advanced Fleeca configured') end
    Action(Source, Id, Args[2])
end, 'admin')
