-- Furniture (unit coordinates) + fw-housing data per character.
DB = {}

local function Vec(T) return vec3(T.x + 0.0, T.y + 0.0, T.z + 0.0) end
local function Json(V) return json.encode({ x = V.x, y = V.y, z = V.z }) end

function DB.Init()
    for Query in LoadResourceFile(GetCurrentResourceName(), 'sql/fw-apartments.sql'):gsub('%-%-[^\n]*', ''):gmatch('[^;]+') do
        if Query:find('%S') then MySQL.query.await(Query) end
    end
end

-- { Keyholders, MloData, Furniture } or nil on a database error.
function DB.Load(Cid)
    local Ok, Profile, Rows = pcall(function()
        return MySQL.single.await('SELECT * FROM `apartment_profiles` WHERE `citizenid` = ?', { Cid }),
            MySQL.query.await('SELECT * FROM `apartment_furniture` WHERE `citizenid` = ? ORDER BY `decor_id`', { Cid })
    end)
    if not Ok or not Rows then return nil end

    local Furniture = {}
    for _, R in ipairs(Rows) do
        local Data = R.data and json.decode(R.data) or {}
        Furniture[#Furniture + 1] = {
            Id = R.decor_id, Model = R.model, Type = R.type, Wall = Data.Wall, Tint = Data.Tint,
            Coords = Vec(json.decode(R.position)), Rot = Vec(json.decode(R.rotation)),
        }
    end
    return {
        Keyholders = Profile and Profile.keyholders and json.decode(Profile.keyholders) or { Cid },
        MloData = Profile and Profile.mlo_data and json.decode(Profile.mlo_data) or {},
        Furniture = Furniture,
    }
end

-- Replaces everything of the character in one transaction (no duplicates, nothing half written).
function DB.Save(Cid, Furniture, Keyholders, MloData)
    local Queries = {
        { query = 'DELETE FROM `apartment_furniture` WHERE `citizenid` = ?', values = { Cid } },
        { query = 'REPLACE INTO `apartment_profiles` (`citizenid`, `keyholders`, `mlo_data`) VALUES (?, ?, ?)',
          values = { Cid, json.encode(Keyholders), json.encode(MloData) } },
    }
    for _, D in ipairs(Furniture) do
        Queries[#Queries + 1] = {
            query = 'INSERT INTO `apartment_furniture` (`citizenid`, `decor_id`, `model`, `type`, `position`, `rotation`, `data`, `updated_at`) VALUES (?, ?, ?, ?, ?, ?, ?, ?)',
            values = { Cid, D.Id, D.Model, D.Type or 'furniture', Json(D.Coords), Json(D.Rot), json.encode({ Wall = D.Wall, Tint = D.Tint }), os.time() },
        }
    end
    local Ok, Result = pcall(MySQL.transaction.await, Queries)
    return Ok and Result == true
end
