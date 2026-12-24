-- fw-dui: named screens (e.g. 'atm', 'bennys_laptop') drawn as world-space quads on props (cl_render.lua).
--   Show(Name, Entity) starts a session on that prop (server decides, everyone sees it), Release ends it.
--   Props nobody uses show the model's idle page (Idle = true in the config).
--
-- Events for the resource that registered the screen (TriggerEvent, client side):
--   fw-dui:Client:Shown  (Name, Entity, PropId)  your page is on Entity (PropId = fw-admin placed prop id, or nil)
--   fw-dui:Client:Hidden (Name)                  your session ended
--   fw-dui:Client:Cursor (Name, X, Y)            focused without Mouse: cursor moved (percent)
--   fw-dui:Client:Click  (Name, X, Y)            focused without Mouse: left click
--   fw-dui:Client:Closed (Name)                  the player left the focused screen
--   fw-dui:Client:Idle   (Name, Model)           the model's idle page loaded: send idle content with SendIdle

Screens = {} -- [Name] = { Name, Url, Desktop, Mirror, MirrorKeys, Models = { [hash] = data }, Active, Entity, Model, ... }
DESKTOP_URL = ('nui://%s/html/desktop/index.html'):format(GetCurrentResourceName())

-- The page a screen sends to: its session's page while in use.
function View(S) return S.Active and S.Active.Page or {} end

-- ── fw-admin placed props ──────────────────────────────────────────────────

function GetPropId(Entity)
    if GetResourceState('fw-admin') ~= 'started' then return end
    for Id, Prop in pairs(exports['fw-admin']:GetPlacedProps() or {}) do
        if Prop.Entity == Entity then return Id end
    end
end

-- ── Static map props ───────────────────────────────────────────────────────
-- A prop placed in a ymap / MLO without physics is a building, not an object: interact (and the renderer) can't
-- find it. For Static = { vector4(x, y, z, heading) } a transparent local copy of the screen's model is kept at each
-- point while you're within 60m, unless a real object of the model is already there (StaticRadius).

local function ClearProxies(S)
    for _, Obj in pairs(S.Proxies) do
        if Obj and DoesEntityExist(Obj) then DeleteEntity(Obj) end
    end
    S.Proxies = {}
end

CreateThread(function()
    while true do
        local C = GetEntityCoords(PlayerPedId())
        for _, S in pairs(Screens) do
            local Hash = S.Static and S.FirstModel
            for i, P in ipairs(Hash and S.Static or {}) do
                local Near, Obj = #(C - vector3(P.x, P.y, P.z)) < 60.0, S.Proxies[i]
                if Near and Obj == nil then
                    if GetClosestObjectOfType(P.x, P.y, P.z, S.StaticRadius, Hash, false, false, false) ~= 0 then
                        S.Proxies[i] = false -- a real object is there
                    else
                        RequestModel(Hash)
                        local Deadline = GetGameTimer() + 3000
                        while not HasModelLoaded(Hash) and GetGameTimer() < Deadline do Wait(10) end
                        Obj = CreateObjectNoOffset(Hash, P.x, P.y, P.z, false, false, false) -- exactly on the map prop
                        SetEntityHeading(Obj, P.w or 0.0)
                        FreezeEntityPosition(Obj, true)
                        SetEntityCollision(Obj, false, false)
                        SetEntityAlpha(Obj, 0, false) -- transparent, not invisible: invisible entities are skipped by lookups
                        SetModelAsNoLongerNeeded(Hash)
                        S.Proxies[i] = Obj
                    end
                elseif not Near and Obj ~= nil then
                    if Obj then DeleteEntity(Obj) end
                    S.Proxies[i] = nil
                end
            end
        end
        Wait(2000)
    end
end)

-- ── Screens ────────────────────────────────────────────────────────────────

local function Destroy(S)
    if Focused and Focused.S == S then StopFocus() end
    SessionRelease(S)
    ClearProxies(S)
    for _, D in pairs(S.Models) do
        if Idles[D.Name] and Idles[D.Name].Screen == S.Name then DropIdle(D.Name) end
    end
    Screens[S.Name] = nil
end

--[[ Options:
    Url        = page, e.g. 'nui://fw-financials/html/atm/index.html'
    Models     = { 'prop_fleeca_atm', ... } (Config.Models names or aliases)
    Mirror     = true: other players see what the user does on it (cursor, clicks, Send messages)
    MirrorKeys = true: watchers get the typed characters (default: * so passwords don't leak)
    Desktop    = true: the shared computer desktop (html/desktop) as the page, apps set with SetApps
    Static     = { vector4(x, y, z, heading), ... }: the model placed as static map props (see above)
    StaticRadius = a real object of the model within this range of a Static point is used (default 0.3)
    Distance / Placed / Anchor / SameInterior / SwapFrom: ignored (range-based screens and model swaps are gone)
]]
local function RegisterScreen(Name, Options)
    if Screens[Name] then Destroy(Screens[Name]) end
    local S = {
        Name = Name, Url = Options.Url or (Options.Desktop and DESKTOP_URL), Desktop = Options.Desktop == true,
        Mirror = Options.Mirror == true, MirrorKeys = Options.MirrorKeys == true,
        Static = Options.Static, StaticRadius = Options.StaticRadius or 0.3, Proxies = {},
        Owner = GetInvokingResource() or GetCurrentResourceName(), Models = {},
    }
    for _, Model in ipairs(Options.Models or {}) do
        local D = Config.Find(Model)
        if D then
            S.Models[joaat(Model)], S.Models[joaat(D.Name)] = D, D
            for _, A in ipairs(D.Aliases or {}) do S.Models[joaat(A)] = D end
            S.FirstModel = S.FirstModel or joaat(Model)
        else
            print(('[fw-dui] %s: model %s is not in fw-dui Config.Models (add its corners with /duieditor)'):format(Name, Model))
        end
    end
    Screens[Name] = S
    PreloadIdle(S)
end

-- Starts using the screen on Entity. Yields until the page is loaded.
-- Returns true + Entity, or false + a reason ('busy' = someone uses this prop, 'model', 'timeout', ...).
local function Show(Name, Entity)
    local S = Screens[Name]
    local D = S and DoesEntityExist(Entity) and S.Models[GetEntityModel(Entity)]
    if not D then return false, 'model' end
    if S.Active and S.Entity == Entity then return true, Entity end

    SessionRelease(S)
    local Started = GetGameTimer()
    ScheduleCamera(Name, Entity, D) -- fly-in timed to end when the page is loaded
    local R, Reason = SessionClaim(S, Entity, D)
    if not R or Screens[Name] ~= S then
        if R then S.Active = R SessionRelease(S) end
        CancelPendingCamera(Name)
        return false, Reason
    end
    S.Active, S.Entity, S.Model = R, Entity, D
    CameraLoaded(Name, D, GetGameTimer() - Started)
    TriggerEvent('fw-dui:Client:Shown', Name, Entity, GetPropId(Entity))
    return true, Entity
end

-- Done using it: the session ends for everyone, the prop shows its idle page again.
local function Release(Name)
    local S = Screens[Name]
    if not S then return end
    CancelPendingCamera(Name)
    if S.Active then
        SessionRelease(S)
        S.Entity, S.Model = nil, nil
        TriggerEvent('fw-dui:Client:Hidden', Name)
    end
end

-- MirrorData: what players watching get instead of Data (e.g. balances hidden); false = not mirrored.
function Send(Name, Action, Data, MirrorData)
    local S = Screens[Name]
    local P = S and View(S)
    if not P or not P.Loaded then return end
    PageMessage(P, Action, Data)
    if MirrorData ~= false then MirrorPush(S, { 'msg', Action, MirrorData == nil and Data or MirrorData }) end
end

-- ── Desktop (computers) ────────────────────────────────────────────────────

-- The desktop draws its own cursor: the page can't see the mouse while it's over an app window (iframe).
function DesktopCursor(S, X, Y, Visible)
    if S.Desktop then PageMessage(View(S), 'desktop:cursor', { x = X, y = Y, visible = Visible }) end
end

-- Apps = { { id, label, icon = 'fas fa-...', color, url, width, height }, ... }, Open = app id to open (optional).
local function SetApps(Name, Apps, Open) Send(Name, 'desktop:setup', { apps = Apps or {}, open = Open }) end

-- Message for one app; it receives { action = Action, data = Data }. MirrorData as in Send.
local function SendApp(Name, AppId, Action, Data, MirrorData)
    local Mirror = MirrorData
    if MirrorData ~= nil and MirrorData ~= false then Mirror = { id = AppId, action = Action, data = MirrorData } end
    Send(Name, 'desktop:app', { id = AppId, action = Action, data = Data }, Mirror)
end

-- ── Exports ────────────────────────────────────────────────────────────────

exports('RegisterScreen', RegisterScreen)
exports('Show', Show)
exports('Release', Release)
exports('Send', Send)
exports('SetApps', SetApps)
exports('SendApp', SendApp)
exports('OpenApp', function(Name, AppId) Send(Name, 'desktop:open', { id = AppId }) end)
exports('CloseApp', function(Name, AppId) Send(Name, 'desktop:close', { id = AppId }) end)
exports('GetViewport', function(Model) local D = Config.Find(Model) return D and D.Viewport end)
exports('GetEntity', function(Name) return Screens[Name] and Screens[Name].Entity end)
exports('GetPropId', GetPropId)
exports('GetBaseModel', function(Entity) local D = Config.ModelsByHash[GetEntityModel(Entity)] return D and D.Name end)
exports('GetScreenOf', function(Entity)
    for Name, S in pairs(Screens) do
        if S.Entity == Entity then return Name end
    end
end)
exports('IsInUse', function(Entity) -- a player uses this prop right now
    local C = GetEntityCoords(Entity)
    for _, R in pairs(Sessions) do
        if #(R.Coords - C) < 0.35 then return true, R.Owner end
    end
    return false
end)
-- Kept for older callers: props are no longer swapped to copies.
exports('GetVariant', function() return nil end)
exports('GetVariants', function() return {} end)
exports('RegisterSwapper', function() end)

-- A stopping resource takes its screens with it.
AddEventHandler('onResourceStop', function(Resource)
    local Self = Resource == GetCurrentResourceName()
    for _, S in pairs(Screens) do
        if Self or S.Owner == Resource then Destroy(S) end
    end
end)

-- ── Debug ──────────────────────────────────────────────────────────────────

-- /duiprop <model>: coords + heading of the nearest prop of that model, or where you look (for Static = { vector4 })
RegisterCommand('duiprop', function(_, Args)
    local C = GetEntityCoords(PlayerPedId())
    local Entity = GetClosestObjectOfType(C.x, C.y, C.z, 5.0, joaat(Args[1] or ''), false, false, false)
    if Entity ~= 0 then
        local P = GetEntityCoords(Entity)
        return print(('[fw-dui] %s: vector4(%.2f, %.2f, %.2f, %.1f)'):format(Args[1], P.x, P.y, P.z, GetEntityHeading(Entity)))
    end
    local Hit, Pos, Normal = AimHit(8.0)
    print(('[fw-dui] no %s object within 5m: a static map prop? Use its ymap position + heading in Static.'):format(Args[1] or '?'))
    if Hit then
        print(('[fw-dui] you are looking at: vector4(%.2f, %.2f, %.2f, %.1f) (heading from the surface, may need +180)'):format(
            Pos.x, Pos.y, Pos.z, (GetHeadingFromVector_2d(Normal.x, Normal.y) + 180.0) % 360.0))
    end
end, false)

-- /duidebug: screens, sessions and pages (F8).
RegisterCommand('duidebug', function()
    print('[fw-dui] screens:')
    for Name, S in pairs(Screens) do
        print(('  %s | url=%s | in use: %s | entity=%s'):format(Name, tostring(S.Url), S.Active and S.Active.Key or 'no', tostring(S.Entity)))
    end
    SessionsDebug()
    SurfacesDebug()
    PagesDebug()
end, false)

-- Raycast from the gameplay camera. Returns hit, position, surface normal, entity.
function AimHit(Distance, Flags)
    local Cam, Rot = GetFinalRenderedCamCoord(), GetFinalRenderedCamRot(2)
    local X, Z = math.rad(Rot.x), math.rad(Rot.z)
    local Dir = vector3(-math.sin(Z) * math.abs(math.cos(X)), math.cos(Z) * math.abs(math.cos(X)), math.sin(X))
    local To = Cam + Dir * Distance
    local _, Hit, Pos, Normal, Entity = GetShapeTestResult(StartExpensiveSynchronousShapeTestLosProbe(Cam.x, Cam.y, Cam.z, To.x, To.y, To.z, Flags or -1, PlayerPedId(), 0))
    return Hit == 1, Pos, Normal, Entity
end
