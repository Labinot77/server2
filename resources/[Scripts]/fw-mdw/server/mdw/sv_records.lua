Records = {}

local trim, decode = Mdw.Trim, Mdw.Decode
local MAX_LIST = 60

local function push(t, ...)
    for i = 1, select('#', ...) do t[#t + 1] = select(i, ...) end
end

-- Record kinds, the permission to create them and to delete them. Public kinds are readable by everyone.
local KINDS = {
    incident = { label = 'Incident', create = 'incidents.create', delete = 'incidents.delete' },
    report = { label = 'Report', create = 'reports.create', delete = 'reports.delete' },
    medical = { label = 'Medical Report', create = 'medical.create', delete = 'reports.delete' },
    document = { label = 'Document', create = 'documents.create', delete = 'reports.delete' },
    legislation = { label = 'Legislation', create = 'legislation.manage', delete = 'legislation.manage', public = true },
    docket = { label = 'Court Case', create = 'docket.manage', delete = 'docket.manage', public = true },
    training = { label = 'Training Report', create = 'training.reports', delete = 'training.reports' },
    board = { label = 'Connection Board', create = 'boards.create', delete = 'boards.create' },
}
Records.Kinds = KINDS

-- Penal code (mdw_charges), cached until changed.

local chargeCache
-- The old MDT graded charges normal/major/extreme; those map onto the three classes.
local CLASSES = { felony = 'Felony', misdemeanor = 'Misdemeanor', infraction = 'Infraction', extreme = 'Felony', major = 'Felony', normal = 'Misdemeanor' }

function Records.Charges()
    if chargeCache then return chargeCache end
    local rows = MySQL.query.await("SELECT id, category, name, type, description, jail, fine, points, life FROM mdw_charges WHERE deleted = 0 AND (gov_type IS NULL OR gov_type = '' OR gov_type = 'pd') ORDER BY category, id") or {}
    local list, byId = {}, {}
    for _, r in ipairs(rows) do
        local c = {
            id = r.id, category = r.category or 'Other', title = r.name, class = CLASSES[tostring(r.type or ''):lower()] or 'Misdemeanor',
            description = r.description or '', months = tonumber(r.jail) or 0, fine = tonumber(r.fine) or 0, points = tonumber(r.points) or 0,
            life = r.life == 1 or r.life == true,
        }
        list[#list + 1], byId[c.id] = c, c
    end
    chargeCache = { list = list, byId = byId }
    return chargeCache
end

function Records.ClearCharges() chargeCache = nil end

function Records.Sentence(charges)
    local months, fine, points, life = 0, 0, 0, false
    local byId = Records.Charges().byId
    for _, c in ipairs(charges or {}) do
        local charge = byId[tonumber(c.id)]
        local count = Mdw.Clamp(c.count, 1, 20, 1)
        if charge then
            months, fine, points = months + charge.months * count, fine + charge.fine * count, points + charge.points * count
            life = life or charge.life
        end
    end
    return { months = math.min(months, Config.MaxJailMonths), fine = fine, points = points, life = life }
end

-- Data cleaning

local function list(value, limit)
    local out = {}
    if type(value) ~= 'table' then return out end
    for i, v in ipairs(value) do if i > limit then break end out[#out + 1] = v end
    return out
end

local function strings(value, limit, size)
    local out, seen = {}, {}
    for _, v in ipairs(list(value, limit)) do
        local s = trim(v, size)
        if s and not seen[s] then seen[s] = true; out[#out + 1] = s end
    end
    return out
end

local function ints(value, limit)
    local out = {}
    for _, v in ipairs(list(value, limit)) do if tonumber(v) then out[#out + 1] = math.floor(tonumber(v)) end end
    return out
end

local function urls(value)
    local out = {}
    for _, v in ipairs(list(value, 30)) do out[#out + 1] = Mdw.Url(v) end
    return out
end

local function cid(value)
    if type(value) == 'table' then value = value.cid or value.Cid or value.citizenid or value.CitizenId end
    if type(value) ~= 'string' and type(value) ~= 'number' then return nil end
    return trim(tostring(value), 64)
end

local function people(value, withCharges, old)
    local out, seen, previous = {}, {}, {}
    for _, c in ipairs(old or {}) do if c.cid then previous[c.cid] = c end end
    for _, c in ipairs(list(value, 30)) do
        local id = cid(c)
        if id and not seen[id] then
            seen[id] = true
            local row = { cid = id, role = trim(type(c) == 'table' and c.role, 24) }
            if withCharges and type(c) == 'table' then
                local charges = {}
                for _, ch in ipairs(list(c.charges, 40)) do
                    local chargeId = tonumber(type(ch) == 'table' and ch.id)
                    if chargeId and Records.Charges().byId[chargeId] then charges[#charges + 1] = { id = chargeId, count = Mdw.Clamp(ch.count, 1, 20, 1) } end
                end
                row.charges, row.warrant, row.guilty = charges, c.warrant == true, c.guilty == true
                row.plea, row.reduction = trim(c.plea, 16), Mdw.Clamp(c.reduction, 0, 100, 0)
                row.processed = previous[id] and previous[id].processed or nil
            end
            out[#out + 1] = row
        end
    end
    return out
end

local function cleanData(kind, data, old)
    data, old = type(data) == 'table' and data or {}, old or {}
    local out = {
        tags = strings(data.tags, 12, 32), images = urls(data.images), linked = ints(data.linked, 30), vehicles = strings(data.vehicles, 20, 12),
        evidence = old.evidence or ints(data.evidence, 60), location = trim(data.location, 120), sharedWith = old.sharedWith, legacy = old.legacy,
        officers = people(data.officers, false), citizens = people(data.citizens, kind == 'incident', old.citizens),
    }
    for i, plate in ipairs(out.vehicles) do out.vehicles[i] = plate:upper() end
    if kind == 'report' or kind == 'document' then out.type = trim(data.type, 40) end
    if kind == 'medical' then out.patient, out.injuries = cid(data.patient), strings(data.injuries, 20, 64) end
    if kind == 'legislation' then out.status = trim(data.status, 16) or 'Draft' end
    if kind == 'docket' then
        out.date, out.judge, out.defendant = trim(data.date, 20), cid(data.judge), cid(data.defendant)
        out.case, out.status, out.outcome = tonumber(data.case), trim(data.status, 16) or 'Scheduled', trim(data.outcome, 120)
    end
    if kind == 'training' then
        out.trainee, out.result, out.ratings = cid(data.trainee), trim(data.result, 16), {}
        for key, value in pairs(type(data.ratings) == 'table' and data.ratings or {}) do
            if tonumber(key) and tonumber(value) then out.ratings[tostring(math.floor(tonumber(key)))] = Mdw.Clamp(value, 0, 5) end
        end
    end
    if kind == 'board' then
        out.nodes, out.links = {}, {}
        for _, n in ipairs(list(data.nodes, 80)) do
            if type(n) == 'table' and trim(n.id, 24) then
                out.nodes[#out.nodes + 1] = {
                    id = trim(n.id, 24), type = trim(n.type, 16) or 'note', label = trim(n.label, 80) or '', sub = trim(n.sub, 80),
                    ref = type(n.ref) == 'number' and n.ref or trim(n.ref, 64), image = Mdw.Url(n.image), x = Mdw.Clamp(n.x, 0, 2200), y = Mdw.Clamp(n.y, 0, 1524),
                }
            end
        end
        for _, l in ipairs(list(data.links, 160)) do
            if type(l) == 'table' and trim(l.from, 24) and trim(l.to, 24) then out.links[#out.links + 1] = { from = trim(l.from, 24), to = trim(l.to, 24), label = trim(l.label, 40) } end
        end
    end
    return out
end

-- Reading

local function fetch(id)
    return MySQL.single.await('SELECT *, UNIX_TIMESTAMP(created) AS created_ts, UNIX_TIMESTAMP(updated) AS updated_ts FROM mdw_reports WHERE id = ?', { tonumber(id) or 0 })
end
Records.Fetch = fetch

-- Data of reports written by the old MDT lives in separate columns.
local function dataOf(row)
    local data = decode(row.data)
    if next(data) then return data end
    local function ids(raw) local out = {} for _, v in ipairs(decode(raw)) do local id = cid(v) if id then out[#out + 1] = { cid = id } end end return out end
    local citizens = ids(row.scums)
    for _, p in ipairs(ids(row.persons)) do citizens[#citizens + 1] = p end
    local tags = {}
    for _, t in ipairs(decode(row.tags)) do tags[#tags + 1] = type(t) == 'table' and (t.tag or t.Tag or t.name) or tostring(t) end
    return { tags = tags, officers = ids(row.officers), citizens = citizens, evidence = ints(decode(row.evidence), 60) }
end
Records.DataOf = dataOf

local function canView(session, row, data)
    if session.admin or row.author_cid == session.cid then return true end
    local kind = KINDS[row.kind]
    if kind and kind.public then return true end
    if session.public then return false end
    local share = type(data.sharedWith) == 'table' and data.sharedWith or {}
    for _, d in ipairs(share.departments or {}) do if d == session.job then return true end end
    for _, c in ipairs(share.staff or {}) do if tostring(c) == session.cid then return true end end
    local mine = Mdw.Category(session.job)
    if mine == 'Judicial' then return row.kind ~= 'medical' end
    return Mdw.Category(row.department or 'police') == mine
end

local function shape(row, full)
    local data = dataOf(row)
    local out = {
        id = row.id, kind = row.kind, title = row.title, author = row.author, department = Mdw.DeptLabel(row.department or 'police'),
        shared = row.shared == 1, time = tonumber(row.created_ts) or 0, updated = tonumber(row.updated_ts) or 0, tags = data.tags or {}, status = data.status,
    }
    if not full then return out end
    out.body, out.data = row.report or '', data
    out.citizens = {}
    for _, c in ipairs(data.citizens or {}) do
        local card = Mdw.Card(c.cid) or {}
        for k, v in pairs(c) do card[k] = v end
        if c.charges then
            card.sentence = Records.Sentence(c.charges)
            for _, ch in ipairs(card.charges) do
                local info = Records.Charges().byId[ch.id]
                if info then ch.title, ch.class, ch.months, ch.fine, ch.life = info.title, info.class, info.months, info.fine, info.life end
            end
        end
        out.citizens[#out.citizens + 1] = card
    end
    out.officers = {}
    for _, o in ipairs(data.officers or {}) do out.officers[#out.officers + 1] = Mdw.Card(o.cid) end
    for _, key in ipairs({ 'patient', 'trainee', 'defendant', 'judge' }) do if data[key] then out[key] = Mdw.Card(data[key]) end end
    if data.case then out.caseRecord = MySQL.single.await('SELECT id, title FROM mdw_reports WHERE id = ?', { data.case }) end
    out.linked = #(data.linked or {}) > 0 and MySQL.query.await('SELECT id, kind, title FROM mdw_reports WHERE id IN (?)', { data.linked }) or {}
    out.evidenceItems = MySQL.query.await('SELECT id, COALESCE(label, description) AS label, UNIX_TIMESTAMP(created) AS time FROM mdw_evidence WHERE case_id = ? OR id IN (?)', { row.id, #(data.evidence or {}) > 0 and data.evidence or { -1 } }) or {}
    out.vehicles, out.images = data.vehicles or {}, data.images or {}
    out.sharedWith = data.sharedWith or { departments = {}, staff = {} }
    return out
end

-- People a record is about, kept in mdw_links so citizen profiles can list their history quickly.
local function relink(id, data)
    MySQL.update.await('DELETE FROM mdw_links WHERE report_id = ?', { id })
    local rows = {}
    for _, c in ipairs(data.citizens or {}) do rows[#rows + 1] = { c.cid, 'citizen' } end
    for _, o in ipairs(data.officers or {}) do rows[#rows + 1] = { o.cid, 'officer' } end
    for _, key in ipairs({ 'patient', 'defendant' }) do if data[key] then rows[#rows + 1] = { data[key], 'citizen' } end end
    if data.trainee then rows[#rows + 1] = { data.trainee, 'officer' } end
    for _, r in ipairs(rows) do MySQL.insert.await('INSERT IGNORE INTO mdw_links (report_id, citizenid, role) VALUES (?, ?, ?)', { id, r[1], r[2] }) end
end

function Records.SyncWanted(citizenid)
    local active = MySQL.scalar.await("SELECT COUNT(*) FROM mdw_warrants WHERE citizenid = ? AND status = 'active' AND (expires_at IS NULL OR expires_at > NOW())", { citizenid }) or 0
    MySQL.update.await('UPDATE mdw_profiles SET wanted = ? WHERE citizenid = ?', { active > 0 and 1 or 0, citizenid })
end

local function syncWarrants(id, title, data)
    for _, c in ipairs(data.citizens or {}) do
        local existing = MySQL.single.await('SELECT id, status FROM mdw_warrants WHERE incident_id = ? AND citizenid = ? ORDER BY id DESC LIMIT 1', { id, c.cid })
        if c.warrant and (not existing or existing.status ~= 'active') then
            MySQL.insert.await("INSERT INTO mdw_warrants (citizenid, title, incident_id, status, expires_at) VALUES (?, ?, ?, 'active', NOW() + INTERVAL ? DAY)", { c.cid, title, id, Config.WarrantDays })
        elseif not c.warrant and existing and existing.status == 'active' then
            MySQL.update.await("UPDATE mdw_warrants SET status = 'void' WHERE id = ?", { existing.id })
        end
        Records.SyncWanted(c.cid)
    end
end

function Records.HistoryOf(citizenid)
    local rows = MySQL.query.await([[
        SELECT r.*, l.role, UNIX_TIMESTAMP(r.created) AS created_ts FROM mdw_links l JOIN mdw_reports r ON r.id = l.report_id
        WHERE l.citizenid = ? ORDER BY r.id DESC LIMIT 40
    ]], { citizenid }) or {}
    local out = {}
    for _, r in ipairs(rows) do
        local entry = { id = r.id, kind = r.kind, title = r.title, role = r.role, time = r.created_ts }
        if r.kind == 'incident' and r.role == 'citizen' then
            for _, person in ipairs(dataOf(r).citizens or {}) do
                if person.cid == citizenid then
                    local s = Records.Sentence(person.charges)
                    entry.months, entry.fine, entry.charges, entry.processed = s.months, s.fine, {}, person.processed
                    for _, ch in ipairs(person.charges or {}) do
                        local info = Records.Charges().byId[tonumber(ch.id)]
                        if info then entry.charges[#entry.charges + 1] = { title = info.title, class = info.class, count = ch.count } end
                    end
                end
            end
        end
        out[#out + 1] = entry
    end
    return out
end

function Records.WarrantsOf(citizenid)
    return MySQL.query.await([[
        SELECT id, title, incident_id AS incident, status, UNIX_TIMESTAMP(created_at) AS time, UNIX_TIMESTAMP(expires_at) AS expires
        FROM mdw_warrants WHERE citizenid = ? AND status = 'active' AND (expires_at IS NULL OR expires_at > NOW()) ORDER BY id DESC
    ]], { citizenid }) or {}
end

-- Callbacks

Mdw.Register('records:list', nil, function(session, data)
    local kind = KINDS[data.kind] and data.kind
    if not kind then return { ok = false, error = 'Unknown record type.' } end
    if session.public and not KINDS[kind].public then return { ok = true, list = {} } end
    local query = trim(data.query, 64)
    local page = math.max(0, math.floor(tonumber(data.page) or 0))
    local where, args = { 'kind = ?' }, { kind }
    if query then
        local id = tonumber((query:gsub('^#', '')))
        where[#where + 1] = '(id = ? OR title LIKE ? OR author LIKE ? OR data LIKE ?)'
        local like = Mdw.Like(query)
        push(args, id or -1, like, like, like)
    end
    local tag = trim(data.tag, 32)
    if tag then where[#where + 1] = 'data LIKE ?'; args[#args + 1] = Mdw.Like('"' .. tag .. '"') end
    push(args, MAX_LIST * 3, page * MAX_LIST)
    local rows = MySQL.query.await(('SELECT *, UNIX_TIMESTAMP(created) AS created_ts, UNIX_TIMESTAMP(updated) AS updated_ts FROM mdw_reports WHERE %s ORDER BY id DESC LIMIT ? OFFSET ?'):format(table.concat(where, ' AND ')), args) or {}
    local out = {}
    for _, row in ipairs(rows) do
        if #out >= MAX_LIST then break end
        if canView(session, row, dataOf(row)) then out[#out + 1] = shape(row, false) end
    end
    return { ok = true, list = out, more = #rows >= MAX_LIST }
end)

Mdw.Register('records:get', nil, function(session, data)
    local row = fetch(data.id)
    if not row or not KINDS[row.kind] then return { ok = false, error = 'That record does not exist.' } end
    if not canView(session, row, dataOf(row)) then return { ok = false, error = 'You cannot view this record.' } end
    local record = shape(row, true)
    record.canEdit = not session.public and (session.admin or row.author_cid == session.cid or Mdw.Can(session, KINDS[row.kind].create))
    record.canDelete = not session.public and Mdw.Can(session, KINDS[row.kind].delete)
    return { ok = true, record = record }
end)

Mdw.Register('records:save', nil, function(session, data)
    local id = tonumber(data.id)
    local row = id and fetch(id)
    if id and not row then return { ok = false, error = 'That record does not exist.' } end
    local kind = row and row.kind or (KINDS[data.kind] and data.kind)
    if not kind or not KINDS[kind] then return { ok = false, error = 'Unknown record type.' } end
    if not Mdw.Can(session, KINDS[kind].create) and not (row and row.author_cid == session.cid) then return { ok = false, error = 'Your rank cannot do that.' } end
    local title = trim(data.title, 160)
    if not title then return { ok = false, error = 'Give it a title.' } end
    local old = row and dataOf(row) or {}
    local clean = cleanData(kind, data.data, old)
    if kind == 'incident' and not Mdw.Can(session, 'warrants.manage') then
        local had = {}
        for _, c in ipairs(old.citizens or {}) do had[c.cid] = c.warrant end
        for _, c in ipairs(clean.citizens) do c.warrant = had[c.cid] == true end
    end
    local body = Mdw.Html(data.body)
    local json_ = json.encode(clean)
    if row then
        MySQL.update.await('UPDATE mdw_reports SET title = ?, report = ?, data = ?, tags = ?, updated = NOW() WHERE id = ?', { title, body, json_, json.encode(clean.tags), id })
    else
        id = MySQL.insert.await([[
            INSERT INTO mdw_reports (author, category, title, report, evidence, tags, officers, persons, vehicles, scums, kind, data, author_cid, department)
            VALUES (?, ?, ?, ?, '[]', ?, '[]', '[]', '[]', '[]', ?, ?, ?, ?)
        ]], { session.name, KINDS[kind].label, title, body, json.encode(clean.tags), kind, json_, session.cid, session.department })
    end
    relink(id, clean)
    if kind == 'incident' then syncWarrants(id, title, clean) end
    return { ok = true, id = id }
end)

Mdw.Register('records:delete', nil, function(session, data)
    local row = fetch(data.id)
    if not row or not KINDS[row.kind] then return { ok = false, error = 'That record does not exist.' } end
    if not Mdw.Can(session, KINDS[row.kind].delete) then return { ok = false, error = 'Your rank cannot do that.' } end
    local voided = MySQL.query.await("SELECT DISTINCT citizenid FROM mdw_warrants WHERE incident_id = ? AND status = 'active'", { row.id }) or {}
    MySQL.update.await("UPDATE mdw_warrants SET status = 'void' WHERE incident_id = ? AND status = 'active'", { row.id })
    for _, w in ipairs(voided) do Records.SyncWanted(w.citizenid) end
    MySQL.update.await('UPDATE mdw_evidence SET case_id = NULL WHERE case_id = ?', { row.id })
    MySQL.update.await('DELETE FROM mdw_links WHERE report_id = ?', { row.id })
    MySQL.update.await('DELETE FROM mdw_reports WHERE id = ?', { row.id })
    return { ok = true }
end)

Mdw.Register('records:share', nil, function(session, data)
    local row = fetch(data.id)
    if not row or not KINDS[row.kind] then return { ok = false, error = 'That record does not exist.' } end
    if row.author_cid ~= session.cid and not Mdw.Can(session, KINDS[row.kind].create) then return { ok = false, error = 'Your rank cannot do that.' } end
    local record = dataOf(row)
    local departments, staff = {}, {}
    for _, d in ipairs(list(data.departments, 12)) do if Config.Departments[d] then departments[#departments + 1] = d end end
    for _, c in ipairs(list(data.staff, 40)) do local id = cid(c) if id then staff[#staff + 1] = id end end
    record.sharedWith = { departments = departments, staff = staff }
    MySQL.update.await('UPDATE mdw_reports SET data = ?, shared = ? WHERE id = ?', { json.encode(record), (#departments > 0 or #staff > 0) and 1 or 0, row.id })
    for _, c in ipairs(staff) do
        local Target = FW.Functions.GetPlayerByCitizenId(c)
        if Target then TriggerClientEvent('FW:Notify', Target.PlayerData.source, ('%s shared "%s" with you in the MDW.'):format(session.name, row.title), 'primary') end
    end
    return { ok = true }
end)

Mdw.Register('records:shared', nil, function(session)
    local rows = MySQL.query.await('SELECT *, UNIX_TIMESTAMP(created) AS created_ts, UNIX_TIMESTAMP(updated) AS updated_ts FROM mdw_reports WHERE shared = 1 ORDER BY updated DESC LIMIT 200') or {}
    local out = {}
    for _, row in ipairs(rows) do
        local share, mine = dataOf(row).sharedWith or {}, row.author_cid == session.cid
        local hit = mine
        for _, d in ipairs(share.departments or {}) do if d == session.job then hit = true end end
        for _, c in ipairs(share.staff or {}) do if tostring(c) == session.cid then hit = true end end
        if hit then
            local item = shape(row, false)
            item.byMe = mine
            out[#out + 1] = item
        end
    end
    return { ok = true, list = out }
end)

Mdw.Register('search:records', nil, function(session, data)
    local query, kind = trim(data.query, 64), KINDS[data.kind] and data.kind or nil
    local where, args = {}, {}
    if kind then where[#where + 1] = 'kind = ?'; args[#args + 1] = kind else where[#where + 1] = 'kind IS NOT NULL' end
    if query then
        where[#where + 1] = '(id = ? OR title LIKE ?)'
        push(args, tonumber((query:gsub('^#', ''))) or -1, Mdw.Like(query))
    end
    local rows = MySQL.query.await(('SELECT *, UNIX_TIMESTAMP(created) AS created_ts, UNIX_TIMESTAMP(updated) AS updated_ts FROM mdw_reports WHERE %s ORDER BY id DESC LIMIT 30'):format(table.concat(where, ' AND ')), args) or {}
    local out = {}
    for _, row in ipairs(rows) do if KINDS[row.kind] and canView(session, row, dataOf(row)) then out[#out + 1] = shape(row, false) end end
    return { ok = true, list = out }
end)

-- Penal code

Mdw.Register('charges:list', nil, function()
    local groups, index = {}, {}
    for _, c in ipairs(Records.Charges().list) do
        if not index[c.category] then index[c.category] = #groups + 1; groups[#groups + 1] = { category = c.category, items = {} } end
        local g = groups[index[c.category]]
        g.items[#g.items + 1] = c
    end
    return { ok = true, groups = groups }
end)

Mdw.Register('charges:save', 'penalcode.manage', function(_, data)
    local title, category = trim(data.title, 120), trim(data.category, 80)
    if not title or not category then return { ok = false, error = 'Give the charge a title and category.' } end
    local class = CLASSES[tostring(data.class or ''):lower()] or 'Misdemeanor'
    local row = { category, title, class:lower(), trim(data.description, 500) or '', Mdw.Clamp(data.months, 0, 999), Mdw.Clamp(data.fine, 0, 1000000), Mdw.Clamp(data.points, 0, 20), data.life == true and 1 or 0 }
    local id = tonumber(data.id)
    if id then
        local current = MySQL.scalar.await('SELECT type FROM mdw_charges WHERE id = ?', { id })
        if CLASSES[tostring(current or ''):lower()] == class then row[3] = current end
        row[#row + 1] = id
        MySQL.update.await('UPDATE mdw_charges SET category = ?, name = ?, type = ?, description = ?, jail = ?, fine = ?, points = ?, life = ? WHERE id = ?', row)
    else
        if MySQL.scalar.await('SELECT 1 FROM mdw_charges WHERE name = ? AND deleted = 0', { title }) then return { ok = false, error = 'A charge with that title already exists.' } end
        id = MySQL.insert.await("INSERT INTO mdw_charges (category, name, type, description, jail, fine, points, life, gov_type, accomplice, attempted, deleted) VALUES (?, ?, ?, ?, ?, ?, ?, ?, 'pd', '[]', '[]', 0)", row)
    end
    Records.ClearCharges()
    return { ok = true, id = id }
end)

Mdw.Register('charges:delete', 'penalcode.manage', function(_, data)
    MySQL.update.await('UPDATE mdw_charges SET deleted = 1 WHERE id = ?', { tonumber(data.id) or 0 })
    Records.ClearCharges()
    return { ok = true }
end)
