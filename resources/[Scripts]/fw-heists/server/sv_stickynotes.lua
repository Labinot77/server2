-- Sticky notes: placed by admins with /stickynotes, kept in `heist_sticky_notes` (custom banks in
-- `heist_sticky_banks`), cached here and sent to every client (all of them on join, then only what changed).
-- Every change is checked and cleaned here; clients are never the source of truth.
--   Note = { Id, Bank, Model, Pos, Rot, Raw (content as saved), Content (Raw with {code} / {serviced} filled in), Created, Updated }
-- The advanced Fleeca robbery hands out the password + decoys over a bank's {code} notes (StickyNotesAssign).

local DB = exports['ghmattimysql']
local Cfg = Config.StickyNotes
local Notes = {}    -- [id] = note
local Custom = {}   -- [id] = custom bank { Id, Label, Center, Radius, Custom = true }
local Codes = {}    -- [note id] = { Text, Service } for the robbery running now
local Robbery = {}  -- [bank id] = { Decoy = function, Ages } (to give notes added mid-robbery a decoy too)
local Loaded = false
local LastAction = {}

-- ── Helpers ────────────────────────────────────────────────────────────────

local function IsAdmin(Source)
    return GetResourceState('fw-dui') == 'started' and exports['fw-dui']:IsEditor(Source) == true
end

local function Clean(Content)
    local C = GetResourceState('fw-dui') == 'started' and exports['fw-dui']:CleanText(Content) or Content
    C.text = (C.text or ''):sub(1, Cfg.MaxTextLength)
    return C
end

local function Banks()
    local List = StickyNoteConfigBanks()
    for Id, Bank in pairs(Custom) do List[Id] = Bank end
    return List
end

local function Vec(T, Max)
    if type(T) ~= 'table' then return end
    local X, Y, Z = tonumber(T.x), tonumber(T.y), tonumber(T.z)
    if not (X and Y and Z) or X ~= X or Y ~= Y or Z ~= Z or math.abs(X) > Max or math.abs(Y) > Max or math.abs(Z) > Max then return end
    return vector3(X + 0.0, Y + 0.0, Z + 0.0)
end

-- Raw text with this robbery's {code} / {serviced} filled in.
local function Resolve(N)
    local C, Code = {}, Codes[N.Id]
    for K, V in pairs(N.Raw) do C[K] = V end
    C.text = C.text:gsub('{code}', function() return Code and Code.Text or '????' end)
        :gsub('{serviced}', function() return Code and Code.Service or 'a while' end)
    return C
end

local function Broadcast(N, Id)
    if N then N.Content = Resolve(N) end
    TriggerClientEvent('fw-heists:Client:StickyNotes:Set', -1, Id or N.Id, N)
end

local function Throttled(Source)
    local Now = GetGameTimer()
    if LastAction[Source] and Now - LastAction[Source] < 300 then return true end
    LastAction[Source] = Now
end

local function FromRow(Row)
    local N = {
        Id = Row.id, Bank = Row.bank, Model = Row.model, Pos = vector3(Row.x, Row.y, Row.z), Rot = vector3(Row.rx, Row.ry, Row.rz),
        Raw = Clean(json.decode(Row.content) or {}), Created = Row.created_at, Updated = Row.updated_at,
    }
    N.Content = Resolve(N)
    return N
end

-- ── Robbery ────────────────────────────────────────────────────────────────

-- The bank's {code} notes in random order: the most recently "serviced" one gets Real, the rest Decoy() codes.
-- Ages = { { label, days }, ... }. Returns { { Id, Text, Service }, ... } (Real first). Called on start + reset.
function StickyNotesAssign(BankId, Real, Decoy, Ages)
    while not Loaded do Wait(100) end
    local List = {}
    for _, N in pairs(Notes) do
        if N.Bank == BankId and N.Raw.text:find('{code}', 1, true) then List[#List + 1] = N end
    end
    for i = #List, 2, -1 do local j = math.random(i) List[i], List[j] = List[j], List[i] end

    local Pool, Picked = {}, {}
    for i, A in ipairs(Ages) do Pool[i] = A end
    for i = 1, #List do Picked[i] = #Pool > 0 and table.remove(Pool, math.random(#Pool)) or Ages[math.random(#Ages)] end
    table.sort(Picked, function(A, B) return A[2] < B[2] end)

    Robbery[BankId] = { Decoy = Decoy, Ages = Ages }
    local Out = {}
    for i, N in ipairs(List) do
        Codes[N.Id] = { Text = i == 1 and Real or Decoy(), Service = Picked[i][1] }
        Out[i] = { Id = N.Id, Text = Codes[N.Id].Text, Service = Codes[N.Id].Service }
        Broadcast(N)
    end
    if #List == 0 and Loaded then print(('[fw-heists] %s has no sticky note with {code}: the terminal password can\'t be found (place one with /stickynotes)'):format(BankId)) end
    return Out
end

-- A {code} note created / changed mid-robbery: a decoy for it (the real one is already out).
local function EnsureCode(N)
    local R = Robbery[N.Bank]
    if not R or Codes[N.Id] or not N.Raw.text:find('{code}', 1, true) then return end
    Codes[N.Id] = { Text = R.Decoy(), Service = R.Ages[math.random(#R.Ages)][1] }
end

-- ── Admin: notes ───────────────────────────────────────────────────────────

FW.Functions.CreateCallback('fw-heists:Server:StickyNotes:Open', function(Source, Cb)
    if not IsAdmin(Source) then return Cb(false) end
    Cb({ Notes = Notes, Banks = Banks(), Models = Cfg.Models, Default = Cfg.Default, MaxLength = Cfg.MaxTextLength })
end)

FW.Functions.CreateCallback('fw-heists:Server:StickyNotes:IsAdmin', function(Source, Cb) Cb(IsAdmin(Source)) end)

-- Data = { Id? (nil = new), Bank, Model, Pos, Rot, Content }. Answer: { Ok = true, Note } | { Error }.
FW.Functions.CreateCallback('fw-heists:Server:StickyNotes:Save', function(Source, Cb, Data)
    if not IsAdmin(Source) then return Cb({ Error = 'Not allowed' }) end
    if Throttled(Source) then return Cb({ Error = 'Slow down' }) end
    if type(Data) ~= 'table' then return Cb({ Error = 'Invalid data' }) end

    local Bank, Pos, Rot = Banks()[Data.Bank], Vec(Data.Pos, 20000), Vec(Data.Rot, 1080)
    local Model = nil
    for _, M in ipairs(Cfg.Models) do if M == Data.Model then Model = M end end
    if not Bank then return Cb({ Error = 'Pick a bank' }) end
    if not Model then return Cb({ Error = 'Unknown note model' }) end
    if not Pos or not Rot then return Cb({ Error = 'Invalid position / rotation' }) end
    Rot = vector3(Rot.x % 360, Rot.y % 360, Rot.z % 360)
    local Content = Clean(type(Data.Content) == 'table' and Data.Content or Cfg.Default)

    local Old = Data.Id and Notes[tonumber(Data.Id)]
    if Data.Id and not Old then return Cb({ Error = 'That note was deleted' }) end

    local Count = 0
    for _, N in pairs(Notes) do
        if N.Bank == Bank.Id and N ~= Old then
            Count = Count + 1
            if #(N.Pos - Pos) < 0.01 then return Cb({ Error = ('Note #%d is already at that spot'):format(N.Id) }) end
        end
    end
    if Count >= Cfg.MaxPerBank then return Cb({ Error = ('%s already has %d notes'):format(Bank.Label, Count) }) end

    local Now, Json = os.time(), json.encode(Content)
    local N
    if Old then
        DB:executeSync('UPDATE `heist_sticky_notes` SET `bank` = ?, `model` = ?, `x` = ?, `y` = ?, `z` = ?, `rx` = ?, `ry` = ?, `rz` = ?, `content` = ?, `updated_at` = ? WHERE `id` = ?',
            { Bank.Id, Model, Pos.x, Pos.y, Pos.z, Rot.x, Rot.y, Rot.z, Json, Now, Old.Id })
        if Old.Bank ~= Bank.Id then Codes[Old.Id] = nil end -- moved to another bank: no longer part of that robbery
        Old.Bank, Old.Model, Old.Pos, Old.Rot, Old.Raw, Old.Updated = Bank.Id, Model, Pos, Rot, Content, Now
        N = Old
    else
        local Result = DB:executeSync('INSERT INTO `heist_sticky_notes` (`bank`, `model`, `x`, `y`, `z`, `rx`, `ry`, `rz`, `content`, `created_at`, `updated_at`) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)',
            { Bank.Id, Model, Pos.x, Pos.y, Pos.z, Rot.x, Rot.y, Rot.z, Json, Now, Now })
        local Id = type(Result) == 'table' and (Result.insertId or Result[1] and Result[1].insertId) or Result
        if not tonumber(Id) then return Cb({ Error = 'Database error' }) end
        N = { Id = tonumber(Id), Bank = Bank.Id, Model = Model, Pos = Pos, Rot = Rot, Raw = Content, Created = Now, Updated = Now }
        Notes[N.Id] = N
    end
    EnsureCode(N)
    Broadcast(N)
    print(('[fw-heists] %s %s sticky note #%d (%s)'):format(GetPlayerName(Source), Old and 'changed' or 'created', N.Id, Bank.Id))
    Cb({ Ok = true, Note = N })
end)

FW.Functions.CreateCallback('fw-heists:Server:StickyNotes:Delete', function(Source, Cb, Id)
    local N = IsAdmin(Source) and Notes[tonumber(Id)]
    if not N then return Cb({ Error = 'Not allowed' }) end
    DB:executeSync('DELETE FROM `heist_sticky_notes` WHERE `id` = ?', { N.Id })
    Notes[N.Id], Codes[N.Id] = nil, nil
    Broadcast(nil, N.Id)
    print(('[fw-heists] %s deleted sticky note #%d (%s)'):format(GetPlayerName(Source), N.Id, N.Bank))
    Cb({ Ok = true })
end)

-- ── Admin: custom banks ────────────────────────────────────────────────────

local function SendBanks() TriggerClientEvent('fw-heists:Client:StickyNotes:Banks', -1, Banks()) end

-- A custom bank around the admin: Label (2-40 chars), Radius (5-150 m). Notes there show while players are within it.
FW.Functions.CreateCallback('fw-heists:Server:StickyNotes:AddBank', function(Source, Cb, Label, Radius)
    if not IsAdmin(Source) then return Cb({ Error = 'Not allowed' }) end
    Label = type(Label) == 'string' and Label:gsub('^%s+', ''):gsub('%s+$', '') or ''
    Radius = math.max(5.0, math.min(150.0, tonumber(Radius) or 30.0))
    if #Label < 2 or #Label > 40 then return Cb({ Error = 'Name: 2 to 40 characters' }) end
    for _, B in pairs(Banks()) do
        if B.Label:lower() == Label:lower() then return Cb({ Error = 'There is already a bank with that name' }) end
    end

    local C = GetEntityCoords(GetPlayerPed(Source))
    local Id = ('custom_%d%03d'):format(os.time(), math.random(0, 999))
    DB:executeSync('INSERT INTO `heist_sticky_banks` (`id`, `label`, `x`, `y`, `z`, `radius`, `created_at`) VALUES (?, ?, ?, ?, ?, ?, ?)', { Id, Label, C.x, C.y, C.z, Radius, os.time() })
    Custom[Id] = { Id = Id, Label = Label, Center = C, Radius = Radius, Custom = true }
    SendBanks()
    Cb({ Ok = true, Bank = Custom[Id] })
end)

-- Its notes stay, without a bank (not shown anywhere) until they're given another one.
FW.Functions.CreateCallback('fw-heists:Server:StickyNotes:DeleteBank', function(Source, Cb, Id)
    if not IsAdmin(Source) or not Custom[Id] then return Cb({ Error = 'Only custom banks can be deleted' }) end
    DB:executeSync('DELETE FROM `heist_sticky_banks` WHERE `id` = ?', { Id })
    Custom[Id] = nil
    SendBanks()
    Cb({ Ok = true })
end)

-- ── Clients ────────────────────────────────────────────────────────────────

RegisterNetEvent('fw-heists:Server:StickyNotes:Sync', function()
    local Source = source
    while not Loaded do Wait(100) end
    TriggerClientEvent('fw-heists:Client:StickyNotes:All', Source, Notes, Banks())
end)

AddEventHandler('playerDropped', function() LastAction[source] = nil end)

-- ── Startup ────────────────────────────────────────────────────────────────

CreateThread(function()
    DB:executeSync([[
        CREATE TABLE IF NOT EXISTS `heist_sticky_notes` (
            `id` INT NOT NULL AUTO_INCREMENT,
            `bank` VARCHAR(64) NOT NULL,
            `model` VARCHAR(64) NOT NULL,
            `x` DOUBLE NOT NULL, `y` DOUBLE NOT NULL, `z` DOUBLE NOT NULL,
            `rx` DOUBLE NOT NULL DEFAULT 0, `ry` DOUBLE NOT NULL DEFAULT 0, `rz` DOUBLE NOT NULL DEFAULT 0,
            `content` LONGTEXT NOT NULL,
            `created_at` INT NOT NULL,
            `updated_at` INT NOT NULL,
            PRIMARY KEY (`id`),
            INDEX `bank` (`bank`)
        )
    ]])
    DB:executeSync([[
        CREATE TABLE IF NOT EXISTS `heist_sticky_banks` (
            `id` VARCHAR(32) NOT NULL,
            `label` VARCHAR(64) NOT NULL,
            `x` DOUBLE NOT NULL, `y` DOUBLE NOT NULL, `z` DOUBLE NOT NULL,
            `radius` DOUBLE NOT NULL DEFAULT 30,
            `created_at` INT NOT NULL,
            PRIMARY KEY (`id`)
        )
    ]])

    for _, Row in ipairs(DB:executeSync('SELECT * FROM `heist_sticky_banks`') or {}) do
        Custom[Row.id] = { Id = Row.id, Label = Row.label, Center = vector3(Row.x, Row.y, Row.z), Radius = Row.radius, Custom = true }
    end
    local Rows = DB:executeSync('SELECT * FROM `heist_sticky_notes`') or {}

    -- First start: the note spots that used to be in the config become notes (once, so deleting them all sticks).
    if #Rows == 0 and GetResourceKvpInt('stickynotes_seeded') ~= 1 then
        local Now, Json = os.time(), json.encode(Clean(Cfg.Default))
        for i, Bank in ipairs(Config.Fleeca or {}) do
            for _, P in ipairs(Bank.Advanced and Bank.Advanced.Notes or {}) do
                DB:executeSync('INSERT INTO `heist_sticky_notes` (`bank`, `model`, `x`, `y`, `z`, `rx`, `ry`, `rz`, `content`, `created_at`, `updated_at`) VALUES (?, ?, ?, ?, ?, 0, 0, ?, ?, ?, ?)',
                    { 'fleeca_' .. i, Cfg.Models[1], P.x, P.y, P.z, P.w or 0.0, Json, Now, Now })
            end
        end
        Rows = DB:executeSync('SELECT * FROM `heist_sticky_notes`') or {}
        print(('[fw-heists] sticky notes: moved %d config spots into the database'):format(#Rows))
    end
    SetResourceKvpInt('stickynotes_seeded', 1)

    local Known, Orphans = Banks(), 0
    for _, Row in ipairs(Rows) do
        local N = FromRow(Row)
        Notes[N.Id] = N
        if not Known[N.Bank] then Orphans = Orphans + 1 end
    end
    Loaded = true
    print(('[fw-heists] sticky notes: %d loaded%s'):format(#Rows, Orphans > 0 and (', %d without a known bank (see /stickynotes)'):format(Orphans) or ''))
end)
