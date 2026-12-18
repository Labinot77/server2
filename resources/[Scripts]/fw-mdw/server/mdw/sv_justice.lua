local trim, decode = Mdw.Trim, Mdw.Decode

-- Warrants

Mdw.Register('warrants:list', nil, function(_, data)
    local filters = {
        active = "status = 'active' AND (expires_at IS NULL OR expires_at > NOW())",
        expired = "status = 'active' AND expires_at <= NOW()",
        served = "status = 'served'",
        void = "status = 'void'",
    }
    local rows = MySQL.query.await(([[
        SELECT id, citizenid AS cid, title, incident_id AS incident, status, UNIX_TIMESTAMP(created_at) AS time, UNIX_TIMESTAMP(expires_at) AS expires
        FROM mdw_warrants WHERE %s ORDER BY id DESC LIMIT 100
    ]]):format(filters[data.status] or filters.active)) or {}
    for _, w in ipairs(rows) do
        local card = Mdw.Card(w.cid) or {}
        w.name, w.photo = card.name or 'Unknown', card.photo
    end
    return { ok = true, list = rows }
end)

local function setWarrant(id, sql, ...)
    local cid = MySQL.scalar.await('SELECT citizenid FROM mdw_warrants WHERE id = ?', { id })
    if not cid then return { ok = false, error = 'That warrant does not exist.' } end
    local args = { ... }
    args[#args + 1] = id
    MySQL.update.await(sql, args)
    Records.SyncWanted(cid)
    return { ok = true }
end

Mdw.Register('warrants:void', 'warrants.manage', function(_, data)
    return setWarrant(tonumber(data.id) or 0, "UPDATE mdw_warrants SET status = 'void' WHERE id = ?")
end)

Mdw.Register('warrants:extend', 'warrants.manage', function(_, data)
    return setWarrant(tonumber(data.id) or 0, "UPDATE mdw_warrants SET status = 'active', expires_at = NOW() + INTERVAL ? DAY WHERE id = ?", Config.WarrantDays)
end)

-- BOLOs

Mdw.Register('bolos:list', nil, function(_, data)
    local rows = MySQL.query.await('SELECT id, title, body, plate, data, active, author, UNIX_TIMESTAMP(created_at) AS time FROM mdw_bolos WHERE active = ? ORDER BY id DESC LIMIT 100', { data.active ~= false and 1 or 0 }) or {}
    for _, r in ipairs(rows) do r.data, r.active = decode(r.data), r.active == 1 end
    return { ok = true, list = rows }
end)

Mdw.Register('bolos:save', 'bolos.manage', function(session, data)
    local title = trim(data.title, 120)
    if not title then return { ok = false, error = 'Give the BOLO a title.' } end
    local extra = type(data.data) == 'table' and data.data or {}
    local images = {}
    for i, url in ipairs(type(extra.images) == 'table' and extra.images or {}) do if i <= 12 then images[#images + 1] = Mdw.Url(url) end end
    local clean = json.encode({
        kind = ({ person = true, vehicle = true, other = true })[extra.kind] and extra.kind or 'vehicle',
        model = trim(extra.model, 48), color = trim(extra.color, 32), images = images,
    })
    local plate = trim(data.plate, 12)
    plate = plate and plate:upper()
    local id = tonumber(data.id)
    if id then
        MySQL.update.await('UPDATE mdw_bolos SET title = ?, body = ?, plate = ?, data = ? WHERE id = ?', { title, Mdw.Html(data.body, 8000), plate or '', clean, id })
    else
        id = MySQL.insert.await('INSERT INTO mdw_bolos (title, body, plate, data, author) VALUES (?, ?, ?, ?, ?)', { title, Mdw.Html(data.body, 8000), plate or '', clean, session.name })
    end
    return { ok = true, id = id }
end)

Mdw.Register('bolos:toggle', 'bolos.manage', function(_, data)
    MySQL.update.await('UPDATE mdw_bolos SET active = ? WHERE id = ?', { data.active == true and 1 or 0, tonumber(data.id) or 0 })
    return { ok = true }
end)

Mdw.Register('bolos:delete', 'bolos.manage', function(_, data)
    MySQL.update.await('DELETE FROM mdw_bolos WHERE id = ?', { tonumber(data.id) or 0 })
    return { ok = true }
end)

-- Calendar

Mdw.Register('calendar:list', nil, function(_, data)
    local first = ('%04d-%02d-01'):format(Mdw.Clamp(data.year, 2000, 2100, tonumber(os.date('%Y'))), Mdw.Clamp(data.month, 1, 12, tonumber(os.date('%m'))))
    return { ok = true, list = MySQL.query.await([[
        SELECT id, title, description, category, author, UNIX_TIMESTAMP(starts_at) AS starts, UNIX_TIMESTAMP(ends_at) AS ends
        FROM mdw_calendar WHERE starts_at >= ? - INTERVAL 7 DAY AND starts_at < ? + INTERVAL 45 DAY ORDER BY starts_at
    ]], { first, first }) or {} }
end)

Mdw.Register('calendar:save', 'calendar.manage', function(session, data)
    local title, starts = trim(data.title, 120), tonumber(data.starts)
    if not title or not starts then return { ok = false, error = 'Give the event a title and a start time.' } end
    local ends = tonumber(data.ends)
    if ends and ends < starts then return { ok = false, error = 'The event cannot end before it starts.' } end
    local args = { title, trim(data.description, 1000) or '', trim(data.category, 32) or 'Law Enforcement', starts, ends or 0 }
    local id = tonumber(data.id)
    if id then
        args[#args + 1] = id
        MySQL.update.await('UPDATE mdw_calendar SET title = ?, description = ?, category = ?, starts_at = FROM_UNIXTIME(?), ends_at = FROM_UNIXTIME(NULLIF(?, 0)) WHERE id = ?', args)
    else
        args[#args + 1] = session.name
        id = MySQL.insert.await('INSERT INTO mdw_calendar (title, description, category, starts_at, ends_at, author) VALUES (?, ?, ?, FROM_UNIXTIME(?), FROM_UNIXTIME(NULLIF(?, 0)), ?)', args)
    end
    return { ok = true, id = id }
end)

Mdw.Register('calendar:delete', 'calendar.manage', function(_, data)
    MySQL.update.await('DELETE FROM mdw_calendar WHERE id = ?', { tonumber(data.id) or 0 })
    return { ok = true }
end)

-- Vehicles (player_vehicles + mdw_vehicles notes/flags)

local function flagsOf(plate)
    local row = MySQL.single.await('SELECT notes, image, flags FROM mdw_vehicles WHERE plate = ?', { plate }) or {}
    return row, decode(row.flags)
end

Mdw.Register('vehicles:list', nil, function(_, data)
    local query = trim(data.query, 12)
    local rows = query and MySQL.query.await('SELECT plate, citizenid, vehicle FROM player_vehicles WHERE plate LIKE ? LIMIT 60', { Mdw.Like(query) })
        or MySQL.query.await('SELECT plate, citizenid, vehicle FROM player_vehicles ORDER BY id DESC LIMIT 60')
    local out = {}
    for _, r in ipairs(rows or {}) do
        local owner = Mdw.Card(r.citizenid) or {}
        local info, flags = flagsOf(r.plate)
        out[#out + 1] = {
            plate = r.plate, model = Mdw.VehicleLabel(r.vehicle), ownerName = owner.name or 'Unknown', ownerCid = r.citizenid, image = info.image, flags = flags,
            bolo = MySQL.scalar.await('SELECT 1 FROM mdw_bolos WHERE plate = ? AND active = 1 LIMIT 1', { r.plate }) ~= nil,
        }
    end
    return { ok = true, list = out }
end)

Mdw.Register('vehicles:get', nil, function(_, data)
    local plate = trim(data.plate, 12)
    local row = plate and MySQL.single.await('SELECT plate, citizenid, vehicle FROM player_vehicles WHERE plate = ? LIMIT 1', { plate })
    if not row then return { ok = false, error = 'That vehicle is not registered.' } end
    local info, flags = flagsOf(row.plate)
    local owner = Mdw.Card(row.citizenid)
    return {
        ok = true,
        vehicle = {
            plate = row.plate, model = Mdw.VehicleLabel(row.vehicle), owner = owner and { cid = owner.cid, name = owner.name } or nil,
            notes = info.notes or '', image = info.image, flags = flags,
            incidents = MySQL.query.await('SELECT id, kind, title, UNIX_TIMESTAMP(created) AS time FROM mdw_reports WHERE kind IS NOT NULL AND data LIKE ? ORDER BY id DESC LIMIT 20', { Mdw.Like('"' .. row.plate .. '"') }) or {},
            bolos = MySQL.query.await('SELECT id, title, active FROM mdw_bolos WHERE plate = ? ORDER BY id DESC LIMIT 10', { row.plate }) or {},
        },
    }
end)

Mdw.Register('vehicles:save', 'vehicles.edit', function(_, data)
    local plate = trim(data.plate, 12)
    if not plate or not MySQL.scalar.await('SELECT 1 FROM player_vehicles WHERE plate = ?', { plate }) then return { ok = false, error = 'That vehicle is not registered.' } end
    local f = type(data.flags) == 'table' and data.flags or {}
    local flags = json.encode({ stolen = f.stolen == true, impounded = f.impounded == true, flagged = f.flagged == true, code5 = f.code5 == true })
    MySQL.insert.await('INSERT INTO mdw_vehicles (plate, notes, image, flags) VALUES (?, ?, ?, ?) ON DUPLICATE KEY UPDATE notes = VALUES(notes), image = VALUES(image), flags = VALUES(flags)', {
        plate, Mdw.Html(data.notes, 20000), Mdw.Url(data.image) or '', flags,
    })
    return { ok = true }
end)

-- Gallery

local function uuid()
    return (('xxxxxxxx-xxxx-4xxx-yxxx-xxxxxxxxxxxx'):gsub('[xy]', function(c)
        return ('%x'):format(c == 'x' and math.random(0, 15) or math.random(8, 11))
    end))
end

Mdw.Register('gallery:list', nil, function(session, data)
    local sql = 'SELECT id, url, caption, location, author, UNIX_TIMESTAMP(created_at) AS time FROM mdw_gallery %s ORDER BY created_at DESC LIMIT 200'
    local rows = data.mine == true and MySQL.query.await(sql:format('WHERE author_cid = ?'), { session.cid }) or MySQL.query.await(sql:format(''))
    return { ok = true, list = rows or {} }
end)

Mdw.Register('gallery:add', nil, function(session, data)
    local url = Mdw.Url(data.url)
    if not url then return { ok = false, error = 'That is not a valid image link.' } end
    MySQL.insert.await('INSERT INTO mdw_gallery (id, url, caption, location, author, author_cid) VALUES (?, ?, ?, ?, ?, ?)', { uuid(), url, trim(data.caption, 160) or '', trim(data.location, 120) or '', session.name, session.cid })
    return { ok = true }
end)

Mdw.Register('gallery:caption', nil, function(session, data)
    MySQL.update.await('UPDATE mdw_gallery SET caption = ? WHERE id = ? AND (author_cid = ? OR ?)', { trim(data.caption, 160) or '', tostring(data.id or ''), session.cid, session.admin and 1 or 0 })
    return { ok = true }
end)

Mdw.Register('gallery:delete', nil, function(session, data)
    local row = MySQL.single.await('SELECT author_cid FROM mdw_gallery WHERE id = ?', { tostring(data.id or '') })
    if not row then return { ok = false, error = 'That photo does not exist.' } end
    if row.author_cid ~= session.cid and not Mdw.Can(session, 'gallery.delete') then return { ok = false, error = 'Your rank cannot do that.' } end
    MySQL.update.await('DELETE FROM mdw_gallery WHERE id = ?', { tostring(data.id) })
    return { ok = true }
end)

-- Evidence (mdw_evidence)

local function evidenceRow(r)
    local data = decode(r.data)
    if not data.serial and not data.dna and r.identifier and r.identifier ~= '' then data.serial = r.identifier end
    return {
        id = r.id, kind = tostring(r.type or 'item'):lower(), label = r.label or r.description or 'Evidence', data = data, location = r.location,
        case = r.case_id, collected_by = r.collected_by, inspected = r.inspected ~= 0, time = r.time,
    }
end

Mdw.Register('evidence:list', nil, function(_, data)
    local query = trim(data.query, 48)
    local sql = 'SELECT *, UNIX_TIMESTAMP(created) AS time FROM mdw_evidence %s ORDER BY id DESC LIMIT 100'
    local rows
    if query then
        local id = tonumber((query:gsub('^#', ''))) or -1
        local like = Mdw.Like(query)
        rows = MySQL.query.await(sql:format('WHERE id = ? OR case_id = ? OR label LIKE ? OR description LIKE ? OR identifier LIKE ? OR data LIKE ?'), { id, id, like, like, like, like })
    else
        rows = MySQL.query.await(sql:format(''))
    end
    local out = {}
    for _, r in ipairs(rows or {}) do out[#out + 1] = evidenceRow(r) end
    return { ok = true, list = out }
end)

Mdw.Register('evidence:save', 'evidence.manage', function(session, data)
    local label = trim(data.label, 120)
    if not label then return { ok = false, error = 'Give the evidence a label.' } end
    local kind = ({ casing = true, projectile = true, blood = true, fingerprint = true, item = true })[data.kind] and data.kind or 'item'
    local details = { serial = trim(data.serial, 64), dna = trim(data.dna, 64), weapon = trim(data.weapon, 64) }
    local id = MySQL.insert.await("INSERT INTO mdw_evidence (type, identifier, description, citizenid, tags, label, location, collected_by, inspected, data) VALUES (?, ?, ?, '', '[]', ?, ?, ?, 1, ?)", {
        kind, details.serial or details.dna or '', label, label, trim(data.location, 120) or '', session.name, json.encode(details),
    })
    return { ok = true, id = id }
end)

Mdw.Register('evidence:move', 'evidence.manage', function(_, data)
    local id, caseId = tonumber(data.id) or 0, tonumber(data.case)
    if not MySQL.scalar.await('SELECT 1 FROM mdw_evidence WHERE id = ?', { id }) then return { ok = false, error = 'That evidence does not exist.' } end
    local record = caseId and Records.Fetch(caseId)
    if caseId and (not record or record.kind ~= 'incident') then return { ok = false, error = 'That incident does not exist.' } end
    MySQL.update.await('UPDATE mdw_evidence SET case_id = ? WHERE id = ?', { caseId, id })
    return { ok = true }
end)

Mdw.Register('evidence:delete', 'evidence.manage', function(_, data)
    MySQL.update.await('DELETE FROM mdw_evidence WHERE id = ?', { tonumber(data.id) or 0 })
    return { ok = true }
end)

-- Processing an incident: jail through fw-prison's metadata and fines from the bank account.

Mdw.Register('justice:process', 'justice.process', function(session, data)
    local row = Records.Fetch(data.id)
    if not row or row.kind ~= 'incident' then return { ok = false, error = 'That incident does not exist.' } end
    local record = Records.DataOf(row)
    local person
    for _, c in ipairs(record.citizens or {}) do if c.cid == tostring(data.cid) then person = c end end
    if not person or #(person.charges or {}) == 0 then return { ok = false, error = 'That citizen has no charges on this incident.' } end
    local processed = person.processed or {}
    local s = Records.Sentence(person.charges)
    local factor = 1 - (person.reduction or 0) / 100
    local months, fine = math.floor(s.months * factor + 0.5), math.floor(s.fine * factor + 0.5)
    if s.life then months = Config.MaxJailMonths end

    local Target = FW.Functions.GetPlayerByCitizenId(person.cid)
    if not Target then return { ok = false, error = 'That citizen is not in the city.' } end
    local message
    if data.action == 'jail' then
        if processed.jail then return { ok = false, error = 'Already jailed for this incident.' } end
        if months <= 0 then return { ok = false, error = 'These charges carry no jail time.' } end
        local total = months + (tonumber(Target.PlayerData.metadata.paroletime) or 0)
        Target.Functions.SetMetaData('paroletime', 0)
        Target.Functions.SetMetaData('jailtime', total)
        local c = Target.PlayerData.charinfo
        TriggerClientEvent('fw-assets:Client:JailMugshot', Target.PlayerData.source, ('%s %s'):format(c.firstname, c.lastname), total, person.cid, os.date('%d/%m/%Y'))
        processed.jail, message = months, ('Jailed for %d months.'):format(months)
    elseif data.action == 'fine' then
        if processed.fine then return { ok = false, error = 'Already fined for this incident.' } end
        if fine <= 0 then return { ok = false, error = 'These charges carry no fine.' } end
        Target.Functions.RemoveMoney('bank', fine, ('MDW incident #%d'):format(row.id))
        TriggerClientEvent('FW:Notify', Target.PlayerData.source, ('You were fined $%d.'):format(fine), 'error')
        processed.fine, message = fine, ('Fined $%d.'):format(fine)
    else
        return { ok = false, error = 'Unknown action.' }
    end
    if s.points > 0 and not processed.points then
        Mdw.EnsureProfile(person.cid, Mdw.Name(Mdw.Player(person.cid)))
        MySQL.update.await('UPDATE mdw_profiles SET license_points = license_points + ? WHERE citizenid = ?', { s.points, person.cid })
        processed.points = s.points
    end
    processed.by, processed.at = session.name, os.time()
    person.processed = processed
    if data.action == 'jail' then
        MySQL.update.await("UPDATE mdw_warrants SET status = 'served' WHERE incident_id = ? AND citizenid = ? AND status = 'active'", { row.id, person.cid })
        Records.SyncWanted(person.cid)
    end
    MySQL.update.await('UPDATE mdw_reports SET data = ? WHERE id = ?', { json.encode(record), row.id })
    return { ok = true, message = message }
end)
