local trim, decode = Mdw.Trim, Mdw.Decode
local MAX_NOTE = 60000
local NAME = "LOWER(CONCAT(JSON_UNQUOTE(JSON_EXTRACT(p.charinfo, '$.firstname')), ' ', JSON_UNQUOTE(JSON_EXTRACT(p.charinfo, '$.lastname'))))"

function Mdw.VehicleLabel(model)
    local info = FW.Shared.HashVehicles and FW.Shared.HashVehicles[GetHashKey(tostring(model))]
    return info and info.Name or tostring(model or 'Unknown')
end

local function profileOf(cid)
    return MySQL.single.await('SELECT * FROM mdw_profiles WHERE citizenid = ? ORDER BY id LIMIT 1', { cid }) or {}
end

function Mdw.EnsureProfile(cid, name)
    if not MySQL.scalar.await('SELECT 1 FROM mdw_profiles WHERE citizenid = ? LIMIT 1', { cid }) then
        MySQL.insert.await("INSERT INTO mdw_profiles (citizenid, name, notes, image, tags, wanted) VALUES (?, ?, '', '', '[]', 0)", { cid, name })
    end
end

-- Dashboard and announcements

local function announcements(limit, category)
    return MySQL.query.await(('SELECT id, title, body, category, image, author, UNIX_TIMESTAMP(created_at) AS time FROM mdw_announcements %s ORDER BY id DESC LIMIT ?')
        :format(category and 'WHERE category = ?' or ''), category and { category, limit } or { limit }) or {}
end

Mdw.Register('dashboard', nil, function()
    local warrants = MySQL.query.await([[
        SELECT w.id, w.citizenid AS cid, w.title, UNIX_TIMESTAMP(w.created_at) AS time, UNIX_TIMESTAMP(w.expires_at) AS expires
        FROM mdw_warrants w WHERE w.status = 'active' AND (w.expires_at IS NULL OR w.expires_at > NOW()) ORDER BY w.id DESC LIMIT 20
    ]]) or {}
    for _, w in ipairs(warrants) do w.name = (Mdw.Card(w.cid) or {}).name or 'Unknown' end
    local bolos = MySQL.query.await('SELECT id, title, body, plate, author, UNIX_TIMESTAMP(created_at) AS time FROM mdw_bolos WHERE active = 1 ORDER BY id DESC LIMIT 20') or {}
    return {
        ok = true, warrants = warrants, bolos = bolos, announcements = announcements(10),
        announcementCount = MySQL.scalar.await('SELECT COUNT(*) FROM mdw_announcements') or 0,
        stats = { warrants = #warrants, bolos = #bolos },
    }
end)

Mdw.Register('announcements:list', nil, function(_, data)
    return { ok = true, list = announcements(100, trim(data.category, 32)) }
end)

Mdw.Register('announcements:create', 'announcements.create', function(session, data)
    local title, body = trim(data.title, 120), Mdw.Html(data.body, 8000)
    if not title or body == '' then return { ok = false, error = 'Give the announcement a title and a message.' } end
    local id = MySQL.insert.await('INSERT INTO mdw_announcements (title, body, category, image, author, author_cid) VALUES (?, ?, ?, ?, ?, ?)', {
        title, body, trim(data.category, 32) or 'Law Enforcement', Mdw.Url(data.image) or '', session.name, session.cid,
    })
    return { ok = true, id = id }
end)

Mdw.Register('announcements:delete', 'announcements.delete', function(_, data)
    MySQL.update.await('DELETE FROM mdw_announcements WHERE id = ?', { tonumber(data.id) or 0 })
    return { ok = true }
end)

-- Citizens

Mdw.Register('citizens:list', 'citizens.view', function(_, data)
    local query, dna = trim(data.query, 48), trim(data.dna, 64)
    local where, args = {}, {}
    if query then
        where[#where + 1] = ('(p.citizenid LIKE ? OR %s LIKE ?)'):format(NAME)
        args[#args + 1] = Mdw.Like(query)
        args[#args + 1] = Mdw.Like(query:lower())
    end
    if dna then where[#where + 1] = 'm.dna LIKE ?'; args[#args + 1] = Mdw.Like(dna) end
    local order = data.sort == 'name' and NAME or 'p.id'
    local dir = data.order == 'asc' and 'ASC' or 'DESC'
    local rows = MySQL.query.await(([[
        SELECT p.citizenid, p.charinfo, m.image FROM players p LEFT JOIN mdw_profiles m ON m.id = (SELECT id FROM mdw_profiles WHERE citizenid = p.citizenid LIMIT 1)
        %s ORDER BY %s %s LIMIT 60
    ]]):format(#where > 0 and 'WHERE ' .. table.concat(where, ' AND ') or '', order, dir), args) or {}
    local out = {}
    for _, r in ipairs(rows) do out[#out + 1] = { cid = r.citizenid, name = Mdw.Name(r), photo = Mdw.Url(r.image) } end
    return { ok = true, list = out, total = MySQL.scalar.await('SELECT COUNT(*) FROM players') or #out }
end)

local LICENSES = { driver = 'Drivers License', weapon = 'Weapons License', business = 'Business License', hunting = 'Hunting License', fishing = 'Fishing License', pilot = 'Pilot License' }

Mdw.Register('citizens:get', 'citizens.view', function(_, data)
    local p = Mdw.Player(data.cid)
    if not p then return { ok = false, error = 'That citizen does not exist.' } end
    local cid, info, meta, profile = p.citizenid, decode(p.charinfo), decode(p.metadata), profileOf(p.citizenid)
    local phones = decode(profile.phones)
    if info.phone and info.phone ~= '' then
        local seen = false
        for _, n in ipairs(phones) do if tostring(n) == tostring(info.phone) then seen = true end end
        if not seen then table.insert(phones, 1, tostring(info.phone)) end
    end
    local licenses = {}
    for key, on in pairs(meta.licenses or {}) do if on then licenses[#licenses + 1] = { type = key, label = LICENSES[key] or (key:gsub('^%l', string.upper)) } end end
    local vehicles = {}
    for _, v in ipairs(MySQL.query.await('SELECT plate, vehicle FROM player_vehicles WHERE citizenid = ? AND vinscratched = 0', { cid }) or {}) do
        vehicles[#vehicles + 1] = { plate = v.plate, model = Mdw.VehicleLabel(v.vehicle) }
    end
    local properties = {}
    for _, h in ipairs(MySQL.query.await('SELECT citizenid, name, adress FROM player_houses WHERE citizenid = ? OR keyholders LIKE ?', { cid, Mdw.Like(cid) }) or {}) do
        properties[#properties + 1] = { name = h.adress or h.name, kind = h.citizenid == cid and 'Owner' or 'Keyholder' }
    end
    return {
        ok = true,
        citizen = {
            cid = cid, name = Mdw.Name(p), dob = info.birthdate, sex = info.gender, dna = profile.dna, bodyType = profile.body_type or 'A',
            licensePoints = tonumber(profile.license_points) or 0, photo = Mdw.Url(profile.image), criminalNotes = profile.notes or '',
            sharedNotes = profile.shared_notes or '', intel = profile.intel or '', phones = phones, vehicles = vehicles, properties = properties,
            licenses = licenses, history = Records.HistoryOf(cid), warrants = Records.WarrantsOf(cid),
            jailed = (tonumber(meta.jailtime) or 0) > 0 and meta.jailtime or nil,
        },
    }
end)

Mdw.Register('citizens:save', nil, function(session, data)
    local p = Mdw.Player(data.cid)
    if not p then return { ok = false, error = 'That citizen does not exist.' } end
    Mdw.EnsureProfile(p.citizenid, Mdw.Name(p))
    local sets, args = {}, {}
    local function set(col, value) sets[#sets + 1] = ('`%s` = ?'):format(col); args[#args + 1] = value end
    if Mdw.Can(session, 'citizens.edit') then
        if data.dna ~= nil then set('dna', trim(data.dna, 64) or '') end
        if data.bodyType ~= nil then set('body_type', trim(data.bodyType, 8) or 'A') end
        if data.licensePoints ~= nil then set('license_points', Mdw.Clamp(data.licensePoints, 0, 99)) end
        if data.photo ~= nil then set('image', Mdw.Url(data.photo) or '') end
        if type(data.phones) == 'table' then
            local phones = {}
            for _, n in ipairs(data.phones) do
                local digits = tostring(n):gsub('%D', '')
                if #digits >= 3 and #phones < 10 then phones[#phones + 1] = digits:sub(1, 15) end
            end
            set('phones', json.encode(phones))
        end
    end
    if data.criminalNotes ~= nil and Mdw.Can(session, 'citizens.notes') then set('notes', Mdw.Html(data.criminalNotes, MAX_NOTE)) end
    if data.sharedNotes ~= nil and Mdw.Can(session, 'citizens.shared') then set('shared_notes', Mdw.Html(data.sharedNotes, MAX_NOTE)) end
    if data.intel ~= nil and Mdw.Can(session, 'citizens.notes') then set('intel', Mdw.Html(data.intel, MAX_NOTE)) end
    if #sets == 0 then return { ok = false, error = 'Your rank cannot change that.' } end
    args[#args + 1] = p.citizenid
    MySQL.update.await(('UPDATE mdw_profiles SET %s WHERE citizenid = ?'):format(table.concat(sets, ', ')), args)
    Mdw.ForgetCard(p.citizenid)
    return { ok = true }
end)

-- Staff

local function staffList()
    local rows = MySQL.query.await([[
        SELECT s.citizenid, s.callsign, s.roles, s.image, DATE_FORMAT(s.hired, '%Y-%m-%d') AS hired, p.charinfo, p.job, r.`rank` AS title
        FROM mdw_staff s JOIN players p ON p.citizenid = s.citizenid LEFT JOIN mdw_ranks r ON r.id = s.`rank` WHERE s.deleted = 0
    ]]) or {}
    local roles = {}
    for _, r in ipairs(MySQL.query.await('SELECT id, name FROM mdw_roles') or {}) do roles[r.id] = r end
    local out = {}
    for _, r in ipairs(rows) do
        local job, info = decode(r.job), decode(r.charinfo)
        if Config.Departments[job.name] then
            local roleId = decode(r.roles)[1]
            local rank = roleId and roles[tonumber(roleId)]
            out[#out + 1] = {
                cid = r.citizenid, name = Mdw.Name(r), dob = info.birthdate, department = Mdw.DeptLabel(job.name), category = Mdw.Category(job.name),
                rank = r.title or (rank and rank.name) or (job.grade and job.grade.name) or 'Officer', rankId = rank and rank.id or nil,
                callsign = r.callsign ~= '' and r.callsign or nil, hired = r.hired, photo = Mdw.Url(r.image),
            }
        end
    end
    return out
end

Mdw.Register('staff:list', 'staff.view', function()
    return { ok = true, list = staffList() }
end)

Mdw.Register('staff:get', 'staff.view', function(_, data)
    for _, s in ipairs(staffList()) do
        if s.cid == tostring(data.cid) then
            s.bodyType = profileOf(s.cid).body_type or 'A'
            s.history = Records.HistoryOf(s.cid)
            return { ok = true, staff = s }
        end
    end
    return { ok = false, error = 'That staff member does not exist.' }
end)

Mdw.Register('staff:save', nil, function(session, data)
    local cid = tostring(data.cid or '')
    local exists = MySQL.scalar.await('SELECT id FROM mdw_staff WHERE citizenid = ? AND deleted = 0', { cid })
    if not exists then return { ok = false, error = 'That staff member does not exist.' } end
    local manage = Mdw.Can(session, 'staff.edit')
    if cid ~= session.cid and not manage then return { ok = false, error = 'Your rank cannot do that.' } end
    if data.callsign ~= nil then
        local callsign = trim(data.callsign, 24) or ''
        MySQL.update.await('UPDATE mdw_staff SET callsign = ? WHERE id = ?', { callsign, exists })
        local Target = FW.Functions.GetPlayerByCitizenId(cid)
        if Target then
            Target.Functions.SetMetaData('callsign', callsign)
            TriggerEvent('fw-mdw:Server:SetCallsign', cid, callsign)
        end
    end
    if manage and data.rankId ~= nil then
        local rank = tonumber(data.rankId)
        if rank and not MySQL.scalar.await('SELECT 1 FROM mdw_roles WHERE id = ?', { rank }) then rank = nil end
        MySQL.update.await('UPDATE mdw_staff SET roles = ? WHERE id = ?', { json.encode(rank and { rank } or {}), exists })
    end
    if manage and data.hired ~= nil and tostring(data.hired):match('^%d%d%d%d%-%d%d%-%d%d$') then
        MySQL.update.await('UPDATE mdw_staff SET hired = ? WHERE id = ?', { data.hired, exists })
    end
    local Target = FW.Functions.GetPlayerByCitizenId(cid)
    if Target then Mdw.Forget(Target.PlayerData.source) end
    Mdw.ForgetCard(cid)
    return { ok = true }
end)

-- Ranks (mdw_roles)

Mdw.Register('ranks:list', nil, function()
    local rows = MySQL.query.await('SELECT id, name, description, department, sort, permissions, UNIX_TIMESTAMP(created) AS created, UNIX_TIMESTAMP(updated) AS updated FROM mdw_roles ORDER BY sort, name') or {}
    for _, r in ipairs(rows) do
        r.perms, r.permissions = Mdw.RolePerms(r.permissions), nil
        r.department = r.department or 'police'
        r.departmentLabel = Mdw.DeptLabel(r.department)
        r.description = r.description or ''
        r.sort = r.sort or 1
    end
    return { ok = true, list = rows }
end)

Mdw.Register('ranks:save', 'ranks.manage', function(_, data)
    local name = trim(data.name, 48)
    if not name then return { ok = false, error = 'Give the rank a name.' } end
    local valid, perms = {}, {}
    for _, p in ipairs(Config.Permissions) do valid[p.id] = true end
    for _, p in ipairs(type(data.perms) == 'table' and data.perms or {}) do if valid[p] then perms[#perms + 1] = p end end
    local department = Config.Departments[data.department] and data.department or 'police'
    local args = { name, trim(data.description, 120) or '', department, Mdw.Clamp(data.sort, 0, 99, 1), json.encode(perms) }
    local id = tonumber(data.id)
    if id then
        args[#args + 1] = id
        MySQL.update.await('UPDATE mdw_roles SET name = ?, description = ?, department = ?, sort = ?, permissions = ? WHERE id = ?', args)
    else
        id = MySQL.insert.await("INSERT INTO mdw_roles (name, description, department, sort, permissions, icon, color) VALUES (?, ?, ?, ?, ?, '', '')", args)
    end
    return { ok = true, id = id }
end)

Mdw.Register('ranks:delete', 'ranks.manage', function(_, data)
    local id = tonumber(data.id) or 0
    for _, s in ipairs(MySQL.query.await('SELECT id, roles FROM mdw_staff WHERE roles LIKE ?', { Mdw.Like(tostring(id)) }) or {}) do
        local roles = {}
        for _, r in ipairs(decode(s.roles)) do if tonumber(r) ~= id then roles[#roles + 1] = r end end
        MySQL.update.await('UPDATE mdw_staff SET roles = ? WHERE id = ?', { json.encode(roles), s.id })
    end
    MySQL.update.await('DELETE FROM mdw_roles WHERE id = ?', { id })
    return { ok = true }
end)

-- Training rating categories

Mdw.Register('training:list', nil, function()
    local rows = MySQL.query.await('SELECT id, name, department, weight, active FROM mdw_training ORDER BY weight DESC, name') or {}
    for _, r in ipairs(rows) do r.departmentLabel, r.active = Mdw.DeptLabel(r.department), r.active == 1 end
    return { ok = true, list = rows }
end)

Mdw.Register('training:save', 'training.manage', function(_, data)
    local name = trim(data.name, 64)
    if not name then return { ok = false, error = 'Give the category a name.' } end
    local args = { name, Config.Departments[data.department] and data.department or 'police', Mdw.Clamp(data.weight, 1, 100, 1), data.active ~= false and 1 or 0 }
    local id = tonumber(data.id)
    if id then
        args[#args + 1] = id
        MySQL.update.await('UPDATE mdw_training SET name = ?, department = ?, weight = ?, active = ? WHERE id = ?', args)
    else
        id = MySQL.insert.await('INSERT INTO mdw_training (name, department, weight, active) VALUES (?, ?, ?, ?)', args)
    end
    return { ok = true, id = id }
end)

Mdw.Register('training:delete', 'training.manage', function(_, data)
    MySQL.update.await('DELETE FROM mdw_training WHERE id = ?', { tonumber(data.id) or 0 })
    return { ok = true }
end)

-- People pickers

Mdw.Register('search:people', nil, function(session, data)
    local query = trim(data.query, 48)
    local out = {}
    if data.staff == true then
        for _, s in ipairs(staffList()) do
            if not query or s.name:lower():find(query:lower(), 1, true) or s.cid == query or (s.callsign or ''):lower() == query:lower() then
                out[#out + 1] = { cid = s.cid, name = s.name, callsign = s.callsign, department = s.department, photo = s.photo }
                if #out >= 25 then break end
            end
        end
        return { ok = true, list = out }
    end
    if not Mdw.Can(session, 'citizens.view') then return { ok = true, list = {} } end
    local where, args = '', {}
    if query then
        where = ('WHERE p.citizenid LIKE ? OR %s LIKE ?'):format(NAME)
        args = { Mdw.Like(query), Mdw.Like(query:lower()) }
    end
    for _, r in ipairs(MySQL.query.await(('SELECT p.citizenid, p.charinfo FROM players p %s ORDER BY p.id DESC LIMIT 25'):format(where), args) or {}) do
        out[#out + 1] = { cid = r.citizenid, name = Mdw.Name(r) }
    end
    return { ok = true, list = out }
end)
