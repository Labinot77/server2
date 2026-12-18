FW = FW or exports['fw-core']:GetCoreObject()

Mdw = {}

local ready = false

-- Schema: existing mdw_* tables get the columns the new MDT needs; missing tables are created.
local function column(tbl, name, definition)
    local exists = MySQL.scalar.await('SELECT 1 FROM information_schema.COLUMNS WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = ? AND COLUMN_NAME = ?', { tbl, name })
    if not exists then MySQL.query.await(('ALTER TABLE `%s` ADD COLUMN `%s` %s'):format(tbl, name, definition)) end
end

local TABLES = {
    [[CREATE TABLE IF NOT EXISTS `mdw_announcements` (`id` INT AUTO_INCREMENT PRIMARY KEY, `title` VARCHAR(120), `body` TEXT, `category` VARCHAR(32), `image` VARCHAR(255), `author` VARCHAR(64), `author_cid` VARCHAR(64), `created_at` TIMESTAMP DEFAULT CURRENT_TIMESTAMP)]],
    [[CREATE TABLE IF NOT EXISTS `mdw_bolos` (`id` INT AUTO_INCREMENT PRIMARY KEY, `title` VARCHAR(120), `body` TEXT, `plate` VARCHAR(12), `data` LONGTEXT, `active` TINYINT DEFAULT 1, `author` VARCHAR(64), `created_at` TIMESTAMP DEFAULT CURRENT_TIMESTAMP, KEY (`plate`))]],
    [[CREATE TABLE IF NOT EXISTS `mdw_warrants` (`id` INT AUTO_INCREMENT PRIMARY KEY, `citizenid` VARCHAR(64), `title` VARCHAR(160), `incident_id` INT, `status` VARCHAR(16) DEFAULT 'active', `created_at` TIMESTAMP DEFAULT CURRENT_TIMESTAMP, `expires_at` TIMESTAMP NULL, KEY (`citizenid`), KEY (`incident_id`))]],
    [[CREATE TABLE IF NOT EXISTS `mdw_calendar` (`id` INT AUTO_INCREMENT PRIMARY KEY, `title` VARCHAR(120), `description` TEXT, `category` VARCHAR(32), `author` VARCHAR(64), `starts_at` DATETIME, `ends_at` DATETIME NULL)]],
    [[CREATE TABLE IF NOT EXISTS `mdw_history` (`id` INT AUTO_INCREMENT PRIMARY KEY, `citizenid` VARCHAR(64), `label` VARCHAR(120), `page` VARCHAR(64), `created_at` TIMESTAMP DEFAULT CURRENT_TIMESTAMP, KEY (`citizenid`))]],
    [[CREATE TABLE IF NOT EXISTS `mdw_gallery` (`id` VARCHAR(36) PRIMARY KEY, `url` VARCHAR(255), `caption` VARCHAR(160), `location` VARCHAR(120), `author` VARCHAR(64), `author_cid` VARCHAR(64), `created_at` TIMESTAMP DEFAULT CURRENT_TIMESTAMP)]],
    [[CREATE TABLE IF NOT EXISTS `mdw_vehicles` (`plate` VARCHAR(12) PRIMARY KEY, `notes` TEXT, `image` VARCHAR(255), `flags` TEXT)]],
    [[CREATE TABLE IF NOT EXISTS `mdw_training` (`id` INT AUTO_INCREMENT PRIMARY KEY, `name` VARCHAR(64), `department` VARCHAR(32), `weight` INT DEFAULT 1, `active` TINYINT DEFAULT 1)]],
    [[CREATE TABLE IF NOT EXISTS `mdw_links` (`report_id` INT, `citizenid` VARCHAR(64), `role` VARCHAR(16), PRIMARY KEY (`report_id`, `citizenid`, `role`), KEY (`citizenid`))]],
}

CreateThread(function()
    for _, sql in ipairs(TABLES) do MySQL.query.await(sql) end
    for _, c in ipairs({
        { 'mdw_reports', 'kind', 'VARCHAR(24) NULL' }, { 'mdw_reports', 'data', 'LONGTEXT NULL' }, { 'mdw_reports', 'author_cid', 'VARCHAR(64) NULL' },
        { 'mdw_reports', 'department', 'VARCHAR(32) NULL' }, { 'mdw_reports', 'shared', 'TINYINT DEFAULT 0' },
        { 'mdw_profiles', 'dna', 'VARCHAR(64) NULL' }, { 'mdw_profiles', 'body_type', 'VARCHAR(8) NULL' }, { 'mdw_profiles', 'license_points', 'INT DEFAULT 0' },
        { 'mdw_profiles', 'phones', 'TEXT NULL' }, { 'mdw_profiles', 'shared_notes', 'LONGTEXT NULL' }, { 'mdw_profiles', 'intel', 'LONGTEXT NULL' },
        { 'mdw_roles', 'description', 'VARCHAR(120) NULL' }, { 'mdw_roles', 'department', 'VARCHAR(32) NULL' }, { 'mdw_roles', 'sort', 'INT DEFAULT 1' },
        { 'mdw_roles', 'created', 'TIMESTAMP NULL DEFAULT CURRENT_TIMESTAMP' }, { 'mdw_roles', 'updated', 'TIMESTAMP NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP' },
        { 'mdw_charges', 'life', 'TINYINT DEFAULT 0' },
        { 'mdw_evidence', 'label', 'VARCHAR(120) NULL' }, { 'mdw_evidence', 'location', 'VARCHAR(120) NULL' }, { 'mdw_evidence', 'case_id', 'INT NULL' },
        { 'mdw_evidence', 'collected_by', 'VARCHAR(64) NULL' }, { 'mdw_evidence', 'inspected', 'TINYINT DEFAULT 1' }, { 'mdw_evidence', 'data', 'TEXT NULL' },
        { 'mdw_evidence', 'created', 'TIMESTAMP NULL DEFAULT CURRENT_TIMESTAMP' },
        { 'mdw_staff', 'hired', 'DATE NULL' },
    }) do column(c[1], c[2], c[3]) end

    -- Older reports had no kind; legislation lived in its own table. Both show up in the new record pages.
    MySQL.update.await([[UPDATE mdw_reports SET kind = IF(category LIKE '%edic%' OR category LIKE '%EMS%', 'medical', 'incident') WHERE kind IS NULL]])
    MySQL.insert.await([[
        INSERT INTO mdw_reports (author, category, title, report, tags, kind, data, department, created, updated)
        SELECT 'DOJ', 'Legislation', l.title, l.content, l.tags, 'legislation', JSON_OBJECT('legacy', l.id, 'status', 'Enacted'), 'judge', l.created, l.updated
        FROM mdw_legislation l WHERE NOT EXISTS (SELECT 1 FROM mdw_reports r WHERE r.kind = 'legislation' AND JSON_EXTRACT(r.data, '$.legacy') = l.id)
    ]])
    ready = true
end)

function Mdw.Ready()
    while not ready do Wait(100) end
end

-- Helpers

function Mdw.Trim(value, limit)
    if type(value) ~= 'string' then return nil end
    value = value:gsub('^%s+', ''):gsub('%s+$', '')
    if value == '' then return nil end
    return value:sub(1, limit or 255)
end

function Mdw.Decode(value)
    if type(value) == 'table' then return value end
    if type(value) ~= 'string' or value == '' then return {} end
    local ok, data = pcall(json.decode, value)
    return ok and type(data) == 'table' and data or {}
end

function Mdw.Url(value)
    local url = Mdw.Trim(value, 255)
    return url and url:match('^https?://') and url or nil
end

function Mdw.Clamp(value, min, max, fallback)
    return math.max(min, math.min(max, math.floor(tonumber(value) or fallback or min)))
end

function Mdw.Like(text) return '%' .. text:gsub('[%%_\\]', '\\%0') .. '%' end

local allowedTags = { b = true, strong = true, i = true, em = true, u = true, s = true, strike = true, del = true, h1 = true, h2 = true, h3 = true, p = true, div = true, br = true, ul = true, ol = true, li = true, blockquote = true, a = true, img = true, span = true }

-- Server-side HTML clean-up: drops scripts/handlers and any tag the editor cannot produce.
function Mdw.Html(html, limit)
    if type(html) ~= 'string' then return '' end
    html = html:sub(1, limit or 60000)
    for _, tag in ipairs({ 'script', 'style' }) do
        local p = tag:gsub('%a', function(c) return ('[%s%s]'):format(c:lower(), c:upper()) end)
        html = html:gsub('<%s*' .. p .. '.-<%s*/%s*' .. p .. '%s*>', '')
    end
    return (html:gsub('<(/?)%s*(%w+)([^>]*)>', function(close, tag, attrs)
        tag = tag:lower()
        if not allowedTags[tag] then return '' end
        local keep = ''
        if tag == 'a' then keep = attrs:match('href%s*=%s*"(https?://[^"]*)"') and (' href="%s" target="_blank" rel="noreferrer"'):format(attrs:match('href%s*=%s*"(https?://[^"]*)"')) or '' end
        if tag == 'img' then local src = attrs:match('src%s*=%s*"(https?://[^"]*)"'); keep = src and (' src="%s"'):format(src) or '' end
        return '<' .. close .. tag .. keep .. '>'
    end))
end

-- Citizens (players table)

local function charinfo(row) return Mdw.Decode(row and row.charinfo) end

function Mdw.Name(row)
    local c = charinfo(row)
    return (('%s %s'):format(c.firstname or '', c.lastname or ''):gsub('^%s+', ''):gsub('%s+$', ''))
end

function Mdw.Player(cid)
    if type(cid) ~= 'string' and type(cid) ~= 'number' then return nil end
    return MySQL.single.await('SELECT citizenid, charinfo, job, metadata FROM players WHERE citizenid = ?', { tostring(cid) })
end

function Mdw.Department(job)
    return Config.Departments[job]
end

function Mdw.DeptLabel(job)
    local d = Config.Departments[job]
    return d and d.label or tostring(job or ''):upper()
end

function Mdw.Category(job)
    local d = Config.Departments[job]
    return d and d.category or 'Law Enforcement'
end

local cardCache = {}

-- Small person card used in records (name, photo, callsign, department).
function Mdw.Card(cid)
    if not cid then return nil end
    cid = tostring(cid)
    local cached = cardCache[cid]
    if cached and cached.at > os.time() - 30 then return json.decode(json.encode(cached.card)) end
    local p = Mdw.Player(cid)
    if not p then return { cid = cid, name = 'Unknown' } end
    local profile = MySQL.single.await('SELECT image FROM mdw_profiles WHERE citizenid = ? LIMIT 1', { cid }) or {}
    local staff = MySQL.single.await('SELECT callsign FROM mdw_staff WHERE citizenid = ? AND deleted = 0 LIMIT 1', { cid }) or {}
    local job = Mdw.Decode(p.job).name
    local card = { cid = cid, name = Mdw.Name(p), photo = Mdw.Url(profile.image), callsign = staff.callsign, department = Config.Departments[job] and Mdw.DeptLabel(job) or nil }
    cardCache[cid] = { at = os.time(), card = card }
    return json.decode(json.encode(card))
end

function Mdw.ForgetCard(cid) cardCache[tostring(cid)] = nil end

-- Ranks (mdw_roles) and sessions

local permIds = {}
for _, p in ipairs(Config.Permissions) do permIds[p.id] = true end

-- Roles saved by the old MDT store { ['Reports.Edit'] = true }; new ones store a list of permission ids.
function Mdw.RolePerms(raw)
    local data, out = Mdw.Decode(raw), {}
    if data[1] ~= nil or next(data) == nil then
        for _, id in ipairs(data) do if permIds[id] then out[#out + 1] = id end end
        return out
    end
    local seen = {}
    for key, on in pairs(data) do
        for _, id in ipairs(on and Config.LegacyPermissions[key] or {}) do
            if not seen[id] then seen[id] = true; out[#out + 1] = id end
        end
    end
    return out
end

function Mdw.EnsureStaff(Player)
    local cid = Player.PlayerData.citizenid
    local row = MySQL.single.await('SELECT * FROM mdw_staff WHERE citizenid = ? AND deleted = 0 LIMIT 1', { cid })
    if row then return row end
    local c = Player.PlayerData.charinfo
    MySQL.insert.await("INSERT INTO mdw_staff (citizenid, name, image, callsign, alias, phonenumber, department, `rank`, certs, strikes, roles, deleted, hired) VALUES (?, ?, '', ?, '', ?, ?, 0, '[]', '[]', '[]', 0, CURDATE())", {
        cid, ('%s %s'):format(c.firstname, c.lastname), Player.PlayerData.metadata.callsign or '', c.phone or '', Player.PlayerData.job.name,
    })
    return MySQL.single.await('SELECT * FROM mdw_staff WHERE citizenid = ? AND deleted = 0 LIMIT 1', { cid })
end

local sessions = {}

function Mdw.Session(src)
    local Player = FW.Functions.GetPlayer(src)
    if not Player then return nil end
    local cached = sessions[src]
    if cached and cached.at > GetGameTimer() - 5000 and cached.job == Player.PlayerData.job.name and cached.duty == Player.PlayerData.job.onduty then return cached end

    local job = Player.PlayerData.job
    local admin = FW.Functions.HasPermission(src, 'admin') == true
    local department = Config.Departments[job.name]
    local name = ('%s %s'):format(Player.PlayerData.charinfo.firstname, Player.PlayerData.charinfo.lastname)
    local session = { source = src, cid = Player.PlayerData.citizenid, name = name, job = job.name, duty = job.onduty, at = GetGameTimer(), admin = admin, perms = {} }

    if not department or not job.onduty then
        if not admin then
            session.public = true
            session.department, session.rank = 'public', 'Citizen'
            sessions[src] = session
            return session
        end
    end

    local staff = Mdw.EnsureStaff(Player)
    local roles = MySQL.query.await('SELECT id, name, permissions FROM mdw_roles WHERE id IN (?) ORDER BY sort DESC', { #Mdw.Decode(staff.roles) > 0 and Mdw.Decode(staff.roles) or { -1 } }) or {}
    local perms = {}
    local high = Config.HighCommandGrades[job.grade and job.grade.name] or Player.PlayerData.metadata.ishighcommand
    if admin or high then
        for id in pairs(permIds) do perms[id] = true end
    elseif #roles > 0 then
        for _, r in ipairs(roles) do for _, id in ipairs(Mdw.RolePerms(r.permissions)) do perms[id] = true end end
    else
        for _, id in ipairs(Config.DefaultPermissions[Mdw.Category(job.name)] or {}) do perms[id] = true end
    end

    session.department = department and job.name or 'police'
    session.callsign = staff.callsign ~= '' and staff.callsign or Player.PlayerData.metadata.callsign
    local title = tonumber(staff.rank) and MySQL.scalar.await('SELECT `rank` FROM mdw_ranks WHERE id = ?', { tonumber(staff.rank) })
    session.rank = title or (roles[1] and roles[1].name) or (job.grade and job.grade.name) or 'Officer'
    session.perms = perms
    sessions[src] = session
    return session
end

function Mdw.Can(session, perm) return session.admin or session.perms[perm] == true end

function Mdw.Forget(src) sessions[src] = nil end
AddEventHandler('playerDropped', function() sessions[source] = nil end)

-- Public (non-department) sessions may only read these.
local PUBLIC = { session = true, ['charges:list'] = true, ['records:list'] = true, ['records:get'] = true, ['history:list'] = true, ['history:add'] = true }

-- Registers `fw-mdw:Server:<name>`; every call is checked against the caller's session and optional permission.
function Mdw.Register(name, perm, handler)
    FW.Functions.CreateCallback('fw-mdw:Server:' .. name, function(src, cb, data)
        Mdw.Ready()
        local session = Mdw.Session(src)
        if not session then return cb({ ok = false, error = 'You do not have access to the MDT.' }) end
        if session.public and not PUBLIC[name] then return cb({ ok = false, error = 'You do not have access to that.' }) end
        if perm and not Mdw.Can(session, perm) then return cb({ ok = false, error = 'Your rank cannot do that.' }) end
        local ok, result = pcall(handler, session, type(data) == 'table' and data or {})
        if not ok then
            print(('^1[fw-mdw] %s failed: %s^7'):format(name, tostring(result)))
            return cb({ ok = false, error = 'Something went wrong.' })
        end
        cb(result)
    end)
end

FW.Functions.CreateCallback('fw-mdw:Server:CanOpen', function(src, cb, public)
    Mdw.Ready()
    local session = Mdw.Session(src)
    cb(session ~= nil and (not session.public or public == true))
end)

local function departments()
    local out = {}
    for job, info in pairs(Config.Departments) do out[#out + 1] = { id = job, label = info.label, category = info.category } end
    table.sort(out, function(a, b) return a.label < b.label end)
    return out
end

Mdw.Register('session', nil, function(session)
    local perms = {}
    for perm in pairs(session.perms) do perms[#perms + 1] = perm end
    return {
        ok = true,
        title = Config.Title,
        subtitle = Config.Subtitle,
        me = {
            name = session.name, cid = session.cid, callsign = session.callsign, rank = session.rank, perms = perms, admin = session.admin,
            public = session.public, department = session.public and 'Public' or Mdw.DeptLabel(session.department),
        },
        departments = departments(),
        categories = Config.Categories,
        permissions = Config.Permissions,
    }
end)

Mdw.Register('history:list', nil, function(session)
    return { ok = true, list = MySQL.query.await('SELECT label, page, UNIX_TIMESTAMP(created_at) AS time FROM mdw_history WHERE citizenid = ? ORDER BY id DESC LIMIT 25', { session.cid }) or {} }
end)

Mdw.Register('history:add', nil, function(session, data)
    local label, page = Mdw.Trim(data.label, 120), Mdw.Trim(data.page, 64)
    if not label or not page then return { ok = false } end
    MySQL.insert('INSERT INTO mdw_history (citizenid, label, page) VALUES (?, ?, ?)', { session.cid, label, page })
    return { ok = true }
end)

-- Keep history tables small.
CreateThread(function()
    Mdw.Ready()
    while true do
        MySQL.update('DELETE FROM mdw_history WHERE created_at < NOW() - INTERVAL 14 DAY')
        Wait(3600000)
    end
end)
