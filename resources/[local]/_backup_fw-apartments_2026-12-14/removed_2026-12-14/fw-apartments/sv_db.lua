-- Database: schema, character profile + furniture (unit coordinates), leases.
DB = {}

local function Vec(T) return T and vec3(T.x + 0.0, T.y + 0.0, T.z + 0.0) end
local function Json(V) return json.encode({ x = V.x, y = V.y, z = V.z }) end

function DB.Init()
    for Query in LoadResourceFile(GetCurrentResourceName(), 'sql/fw-apartments.sql'):gsub('%-%-[^\n]*', ''):gmatch('[^;]+') do
        if Query:find('%S') then MySQL.query.await(Query) end
    end
end

-- { Profile = row or defaults, Furniture = { fw-housing decorations in unit coordinates } } or nil on a database error.
function DB.LoadCharacter(Cid)
    local Ok, Profile, Rows = pcall(function()
        return MySQL.single.await('SELECT * FROM `apartment_profiles` WHERE `citizenid` = ?', { Cid }),
            MySQL.query.await('SELECT * FROM `apartment_furniture` WHERE `citizenid` = ? ORDER BY `decor_id`', { Cid })
    end)
    if not Ok or Rows == nil then return nil end

    local Furniture = {}
    for _, R in ipairs(Rows) do
        local Data = R.data and json.decode(R.data) or {}
        Furniture[#Furniture + 1] = {
            Id = R.decor_id, Model = R.model, Type = R.type,
            Coords = Vec(json.decode(R.position)), Rot = Vec(json.decode(R.rotation)),
            Wall = Data.Wall, Tint = Data.Tint,
        }
    end
    return {
        Profile = Profile or { citizenid = Cid, door_locked = Config.DefaultLocked and 1 or 0 },
        Furniture = Furniture,
    }
end

-- Replaces the character's furniture + profile in one transaction (no duplicates, nothing half written).
function DB.SaveCharacter(Cid, Furniture, Profile)
    local Now, Queries = os.time(), {
        { query = 'DELETE FROM `apartment_furniture` WHERE `citizenid` = ?', values = { Cid } },
        { query = [[INSERT INTO `apartment_profiles` (`citizenid`, `last_apartment`, `wall_color`, `floor_color`, `ceiling_color`, `door_locked`, `keyholders`, `mlo_data`, `updated_at`)
            VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?) ON DUPLICATE KEY UPDATE `last_apartment` = VALUES(`last_apartment`), `wall_color` = VALUES(`wall_color`),
            `floor_color` = VALUES(`floor_color`), `ceiling_color` = VALUES(`ceiling_color`), `door_locked` = VALUES(`door_locked`),
            `keyholders` = VALUES(`keyholders`), `mlo_data` = VALUES(`mlo_data`), `updated_at` = VALUES(`updated_at`)]],
          values = { Cid, Profile.last_apartment, Profile.wall_color, Profile.floor_color, Profile.ceiling_color, Profile.door_locked,
                     Profile.keyholders, Profile.mlo_data, Now } },
    }
    for _, D in ipairs(Furniture) do
        Queries[#Queries + 1] = {
            query = 'INSERT INTO `apartment_furniture` (`citizenid`, `decor_id`, `model`, `type`, `position`, `rotation`, `data`, `updated_at`) VALUES (?, ?, ?, ?, ?, ?, ?, ?)',
            values = { Cid, D.Id, D.Model, D.Type or 'furniture', Json(D.Coords), Json(D.Rot), json.encode({ Wall = D.Wall, Tint = D.Tint }), Now },
        }
    end
    local Ok, Result = pcall(MySQL.transaction.await, Queries)
    return Ok and Result == true
end

function DB.SetProfileField(Cid, Field, Value)
    MySQL.query(('INSERT INTO `apartment_profiles` (`citizenid`, `%s`, `updated_at`) VALUES (?, ?, ?) ON DUPLICATE KEY UPDATE `%s` = VALUES(`%s`), `updated_at` = VALUES(`updated_at`)')
        :format(Field, Field, Field), { Cid, Value, os.time() })
end

-- // Leases \\ --

function DB.PutLease(AptId, Cid, Source, BootId)
    -- REPLACE drops any row with the same unit or the same character (stale lease) before inserting.
    MySQL.query('REPLACE INTO `apartment_sessions` (`apartment_id`, `citizenid`, `source`, `boot_id`, `assigned_at`, `last_seen`) VALUES (?, ?, ?, ?, ?, ?)',
        { AptId, Cid, Source, BootId, os.time(), os.time() })
end

function DB.DropLease(AptId, Cid)
    MySQL.query('DELETE FROM `apartment_sessions` WHERE `apartment_id` = ? AND `citizenid` = ?', { AptId, Cid })
end

function DB.Heartbeat(BootId)
    MySQL.query('UPDATE `apartment_sessions` SET `last_seen` = ? WHERE `boot_id` = ?', { os.time(), BootId })
end

function DB.GetLeases()
    return MySQL.query.await('SELECT * FROM `apartment_sessions`') or {}
end

function DB.DropOtherBoots(BootId)
    MySQL.query.await('DELETE FROM `apartment_sessions` WHERE `boot_id` <> ?', { BootId })
end
