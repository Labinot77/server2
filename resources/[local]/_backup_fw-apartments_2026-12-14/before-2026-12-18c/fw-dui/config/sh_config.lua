Config = {}

-- Focus camera. Models without their own Camera get one in front of their screen, worked out from the corners:
-- Fill = how much of the view height the screen takes.
Config.Camera = { Fov = 40.0, Fill = 0.8, Transition = 600 }
Config.CursorSensitivity = 14.0
-- Called with true / false when a screen gets / loses focus (HUDs that need an export call to hide).
Config.OnFocus = nil
-- Holding a key while typing on a screen: first repeat after Delay ms, then one every Rate ms.
Config.KeyRepeat = { Delay = 550, Rate = 130 }

-- ── Rendering ──────────────────────────────────────────────────────────────
-- Pages are drawn as a world-space quad on top of the prop's screen (DrawSpritePoly), not swapped into its texture.
Config.DrawDistance = 35.0   -- screens are drawn within this range (drawing only, pages don't depend on it)
Config.ScanInterval = 750    -- ms between looking up which props to draw on (not every frame)
Config.SurfaceOffset = 0.002 -- metres the page floats in front of its corners, so it never z-fights the glass
-- 'contain': a page whose aspect differs from the screen is fitted inside it (no stretching), 'stretch': fills it.
Config.Fit = 'contain'

-- ── Pages (DUI browsers) ───────────────────────────────────────────────────
-- A page exists while its screen is in use (a session), on every client, wherever the player is.
Config.MaxPages = 8         -- most session pages one client runs at once; with more sessions the nearest get one
Config.SparePages = 2       -- booted pages kept after a session ends, so the next Show of that page is instant
Config.SpareTimeout = 300   -- seconds an unused spare page / idle page is kept before it's destroyed
Config.IdlePreload = false  -- true: idle pages are created when the screen registers instead of on first sight
Config.LoadEstimate = 1500  -- ms, first guess for how long a page takes to load (times the camera fly-in)

-- ── Sessions (server) ──────────────────────────────────────────────────────
Config.LeaveDistance = 15.0      -- the user walked this far from the prop (for 10s): the session ends
Config.CursorSyncDistance = 40.0 -- cursor movement only goes to players this close; content + clicks go to everyone
Config.MaxHistory = 300          -- page events kept per session for players whose page loads later

-- ── Calibration editor (/duieditor) ────────────────────────────────────────
-- fw-core 'admin' / 'god', or this ace. Saved corners go to data/screens.json and override the ones below.
Config.EditorAce = 'command'

-- Screen corners in the prop's own space (x = right, y = forward, z = up), as seen from the front:
-- Corners(tl.x, tl.y, tl.z,  tr.x, tr.y, tr.z,  bl.x, bl.y, bl.z,  br.x, br.y, br.z)
local function Corners(a, b, c, d, e, f, g, h, i, j, k, l)
    return { tl = vec3(a, b, c), tr = vec3(d, e, f), bl = vec3(g, h, i), br = vec3(j, k, l) }
end

-- The same from a centre + size, for a screen facing -y, leaning back Tilt degrees. Back = true: facing +y (the
-- prop's rear side, e.g. the second screen of a gas pump), corners as seen from behind.
local function Rect(X, Y, Z, W, H, Tilt, Back)
    local S = Back and -1.0 or 1.0
    local R, U = vec3(S * W / 2, 0.0, 0.0), vec3(0.0, S * math.sin(math.rad(Tilt or 0.0)), math.cos(math.rad(Tilt or 0.0))) * (H / 2)
    local C = vec3(X, Y, Z)
    return { tl = C - R + U, tr = C + R + U, bl = C - R - U, br = C + R - U }
end
Config.Corners, Config.Rect = Corners, Rect

--[[
    Per model:
      Corners    = the screen's four corners (calibrate with /duieditor). Without: Auto = 'top' / 'front' uses that
                   whole face of the model (Inset = metres off each edge) until calibrated
      Resolution = page size in pixels (default 1280 x 720). A different aspect than the screen is fitted (Fit).
      Viewport   = optional { X, Y, W, H } in % of the page: only that part is shown (cursor stays inside it)
      Camera     = optional { Offset, LookAt, Fov, Transition } (prop space), else the automatic one
      Idle       = true: props nobody uses show one shared idle page (desktop: empty desktop, others: the screen's
                   page + fw-dui:Client:Idle so the resource can send idle content with SendIdle)
      Offset     = optional metres in front of the corners (default Config.SurfaceOffset)
      Breakable  = true: no screen on a prop that's broken / blown up (e.g. gas pumps), back when it respawns
      Aliases    = other model names with the same screen (e.g. the old _dui copies some resources still spawn)
      Prop       = faces: this entry is an extra screen on props of model Prop (name it 'prop:face'), e.g. a gas
                   pump's rear screen. Calibrated on its own; shares the base model's idle page.
    Rect(...) entries are estimates: calibrate them with /duieditor and Save.
]]
Config.Models = {
    -- fw-apartments elevator car: floor panel on the right wall inside the door (car space, from the 3dp_apt_elevator mesh)
    ['3dp_apt_elevator'] = { Corners = Rect(0.49, 1.285, 1.46, 0.28, 0.48), Resolution = { 420, 720 } },
    -- fw-apartments landing (doorframe space, screens face the landing = -x): floor indicator above the doors, call button beside them
    ['3dp_apt_stairs_ele_doorframe'] = { Corners = Corners(-0.21, 0.30, 1.52,  -0.21, -0.30, 1.52,  -0.21, 0.30, 1.32,  -0.21, -0.30, 1.32), Resolution = { 600, 200 } },
    -- fw-apartments management tablet, mounted upright on the wall: the screen is its top face, page up = its long side
    ['hei_prop_dlc_tablet'] = { Auto = 'top-portrait', Inset = 0.012, Resolution = { 720, 1080 } },
    ['3dp_apt_stairs_ele_doorframe:call'] = { Prop = '3dp_apt_stairs_ele_doorframe', Corners = Corners(-0.21, -1.14, 0.17,  -0.21, -1.30, 0.17,  -0.21, -1.14, -0.07,  -0.21, -1.30, -0.07), Resolution = { 200, 300 } },
    ['as_prop_as_laptop_01a'] = {
        Corners = Rect(0.0, 0.05, 0.13, 0.30, 0.19, 15.0), Resolution = { 1280, 800 }, Idle = true,
        Aliases = { 'as_prop_as_laptop_01a_dui_01', 'as_prop_as_laptop_01a_dui_02' },
    },
    ['v_res_lest_monitor'] = {
        Corners = Rect(0.009, 0.0, 0.355, 0.40, 0.30), Resolution = { 1280, 960 }, Idle = true,
        Camera = { Offset = vector3(0.016, -0.750, 0.419), LookAt = vector3(0.009, 0.000, 0.355), Fov = 45.0, Transition = 600 },
        Aliases = { 'v_res_lest_monitor_dui_01', 'v_res_lest_monitor_dui_02' },
    },
    ['prop_monitor_01a'] = {
        Corners = Rect(-0.001, 0.0, 0.301, 0.38, 0.285), Resolution = { 1280, 960 }, Idle = true,
        Camera = { Offset = vector3(0.007, -0.701, 0.400), LookAt = vector3(-0.001, 0.000, 0.301), Fov = 46.0, Transition = 600 },
        Aliases = { 'prop_monitor_01a_dui_01', 'prop_monitor_01a_dui_02' },
    },
    ['prop_monitor_01b'] = {
        Corners = Rect(-0.003, 0.0, 0.292, 0.40, 0.30), Resolution = { 1280, 960 }, Idle = true,
        Camera = { Offset = vector3(0.000, -0.627, 0.405), LookAt = vector3(-0.003, 0.000, 0.292), Fov = 56.0, Transition = 600 },
        Aliases = { 'prop_monitor_01b_dui_01', 'prop_monitor_01b_dui_02' },
    },
    ['prop_monitor_w_large'] = { -- The Brick House pawn monitor
        Corners = Rect(0.0, 0.0, 0.42, 0.80, 0.45), Resolution = { 1280, 720 }, Idle = true,
        Camera = { Offset = vector3(0.0, -1.05, 0.45), LookAt = vector3(0.0, 0.0, 0.42), Fov = 45.0, Transition = 600 },
        Aliases = { 'prop_monitor_w_large_dui_01', 'prop_monitor_w_large_dui_02' },
    },
    ['sf_prop_sf_tablet_01a'] = { -- house tablet (fw-housing, House app)
        Corners = Rect(0.004, 0.0, 0.002, 0.22, 0.10), Resolution = { 1280, 527 }, Idle = true,
        Viewport = { 8.4, 0.6, 84.0, 99.4 },
        Camera = { Offset = vector3(0.050, -0.413, 0.011), LookAt = vector3(0.004, 0.000, 0.002), Fov = 45.0, Transition = 600 },
        Aliases = { 'sf_prop_sf_tablet_01a_dui_01', 'sf_prop_sf_tablet_01a_dui_02' },
    },
    ['ch_prop_casino_keypad_02'] = {
        Corners = Rect(0.0, 0.0, 0.02, 0.08, 0.04), Resolution = { 512, 256 }, Idle = true,
        Camera = { Offset = vector3(0.0, -0.4, 0.02), LookAt = vector3(0.0, 0.0, 0.02), Fov = 35.0, Transition = 500 },
        Aliases = { 'ch_prop_casino_keypad_02_dui_01', 'ch_prop_casino_keypad_02_dui_02' },
    },
    ['v_corp_bk_secpanel'] = {
        Corners = Rect(0.0, 0.0, 0.05, 0.10, 0.075), Resolution = { 512, 384 }, Idle = true,
        Camera = { Offset = vector3(0.0, -0.45, 0.05), LookAt = vector3(0.0, 0.0, 0.05), Fov = 35.0, Transition = 500 },
        Aliases = { 'v_corp_bk_secpanel_dui_01', 'v_corp_bk_secpanel_dui_02' },
    },

    -- Bank robbery sticky note (fw-heists): a text surface, no screen. Auto = its whole top face until calibrated.
    ['hei_prop_hei_post_note_01'] = { Auto = 'top', Inset = 0.002, Resolution = { 1024, 1024 } }, -- sharp in a close-up

    -- Gas pump (fw-vehicles): the whole upper panel (screen, keypad, buttons) on both sides. Idle is switched on by
    -- fw-vehicles inside gas station zones; Breakable: no panel on a pump that's blown up.
    ['prop_gas_pump_1d'] = { Breakable = true, Corners = Rect(-0.07, -0.30, 1.475, 0.82, 0.37), Resolution = { 2048, 920 } },
    ['prop_gas_pump_1d:rear'] = { Prop = 'prop_gas_pump_1d', Breakable = true, Corners = Rect(0.07, 0.30, 1.475, 0.82, 0.37, 0.0, true), Resolution = { 2048, 920 } },

    ['prop_fleeca_atm'] = {
        Corners = Corners(-0.285, 0.131, 1.279, 0.042, 0.131, 1.279, -0.285, 0.065, 1.023, 0.042, 0.065, 1.023),
        Resolution = { 1326, 948 }, Idle = true,
        Camera = { Offset = vector3(-0.1205, -0.415, 1.2125), LookAt = vector3(-0.1205, 0.085, 1.1425), Fov = 40.0, Transition = 500 },
        Aliases = { 'prop_fleeca_atm_dui_01', 'prop_fleeca_atm_dui_02' },
    },
    ['prop_atm_01'] = {
        Corners = Corners(-0.166, -0.123, 1.176, 0.058, -0.123, 1.176, -0.166, -0.154, 0.996, 0.058, -0.154, 0.996),
        Resolution = { 1326, 1004 }, Idle = true,
        Camera = { Offset = vector3(-0.053, -0.62, 1.15), LookAt = vector3(-0.053, -0.12, 1.08), Fov = 40.0, Transition = 500 },
        Aliases = { 'prop_atm_01_dui_01', 'prop_atm_01_dui_02' },
    },
    ['prop_atm_02'] = {
        Corners = Corners(-0.285, 0.119, 1.258, 0.042, 0.119, 1.258, -0.285, 0.058, 1.022, 0.042, 0.058, 1.022),
        Resolution = { 1326, 1004 }, Idle = true,
        Camera = { Offset = vector3(-0.1205, -0.415, 1.21), LookAt = vector3(-0.1205, 0.085, 1.14), Fov = 30.0, Transition = 500 },
        Aliases = { 'prop_atm_02_dui_01', 'prop_atm_02_dui_02' },
    },
    ['prop_atm_03'] = {
        Corners = Corners(-0.285, 0.102, 1.265, 0.042, 0.102, 1.265, -0.285, 0.041, 1.029, 0.042, 0.041, 1.029),
        Resolution = { 1326, 1004 }, Idle = true,
        Camera = { Offset = vector3(-0.1205, -0.43, 1.21), LookAt = vector3(-0.1205, 0.07, 1.14), Fov = 30.0, Transition = 500 },
        Aliases = { 'prop_atm_03_dui_01', 'prop_atm_03_dui_02' },
    },
}

-- ── Normalised (client + server) ───────────────────────────────────────────
-- Config.ModelsByHash[hash of the model or an alias] = Data. Data.Version goes up when the corners change.
-- Config.FacesByHash[prop hash] = { Data, ... }: every screen drawn on that prop (base model + its Prop faces).
Config.ModelsByHash, Config.FacesByHash = {}, {}

local function AddFace(Hash, Data)
    local List = Config.FacesByHash[Hash] or {}
    Config.FacesByHash[Hash] = List
    for _, D in ipairs(List) do if D == Data then return end end
    List[#List + 1] = Data
end

function Config.AddModel(Name, Data)
    Data.Name, Data.Version = Name, (Data.Version or 0) + 1
    Data.Resolution = Data.Resolution or { 1280, 720 }
    Data.Idle = Data.Idle and true or nil
    Data.Default = Data.Default or Data.Corners -- the config's own corners + resolution (editor Reset)
    Data.DefaultResolution = Data.DefaultResolution or Data.Resolution
    Config.Models[Name] = Data
    Config.ModelsByHash[joaat(Name)] = Data
    for _, Prop in ipairs({ Data.Prop or Name, table.unpack(Data.Aliases or {}) }) do
        if not Data.Prop then Config.ModelsByHash[joaat(Prop)] = Data end
        AddFace(joaat(Prop), Data)
    end
    return Data
end

-- Model data by name, alias or hash (nil = not a screen model).
function Config.Find(Model)
    if type(Model) == 'string' then return Config.Models[Model] or Config.ModelsByHash[joaat(Model)] end
    return Config.ModelsByHash[Model]
end

for Name, Data in pairs(Config.Models) do Config.AddModel(Name, Data) end

-- Saved calibration (data/screens.json, /duieditor) over the config: Data = { Corners, Resolution } or nil = config.
-- A model that isn't in the config (any prop picked in the editor) becomes a screen model.
function Config.ApplyCalibration(Model, Data)
    local D = Config.Models[Model]
    if not Data then
        if D then D.Corners, D.Resolution, D.Version = D.Default, D.DefaultResolution, D.Version + 1 end
        return D
    end
    local C = {}
    for K, P in pairs(Data.Corners) do C[K] = vector3(P.x, P.y, P.z) end
    if not D then return Config.AddModel(Model, { Corners = C, Resolution = Data.Resolution, Default = C }) end
    D.Corners, D.Resolution, D.Version = C, Data.Resolution or D.DefaultResolution, D.Version + 1
    return D
end
ApplyCalibration = Config.ApplyCalibration
