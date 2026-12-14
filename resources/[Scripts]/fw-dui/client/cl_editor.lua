-- /duieditor: calibrate a model's screen corners live on the prop you look at (admins, see sv_calibration.lua).
-- The panel (html/editor) edits a working copy of the corners; this file draws it on the prop every frame (test
-- pattern or the real page, corner markers, edges, normal) and saves / exports it. Hold right mouse to look around.

local Corners = { 'tl', 'tr', 'bl', 'br' }
local E = nil -- { Entity, Model, D, Work = { tl, tr, bl, br }, Res, Sel, Preview, Pattern, Cam }

-- ── Saved calibrations (all clients) ───────────────────────────────────────
local Saved = {} -- [model] = { Corners, Resolution } from data/screens.json

RegisterNetEvent('fw-dui:Client:Calibration:All', function(List)
    Saved = List or {}
    for Model, Data in pairs(Saved) do ApplyCalibration(Model, Data) end
end)

RegisterNetEvent('fw-dui:Client:Calibration:Set', function(Model, Data)
    Saved[Model] = Data
    ApplyCalibration(Model, Data)
end)

CreateThread(function() TriggerServerEvent('fw-dui:Server:Calibration:Get') end)

-- ── Helpers ────────────────────────────────────────────────────────────────

local function Plain(C) -- vectors -> { x, y, z } tables for the panel / server
    local Out = {}
    for _, K in ipairs(Corners) do Out[K] = { x = C[K].x, y = C[K].y, z = C[K].z } end
    return Out
end

local function FromPlain(C)
    local Out = {}
    for _, K in ipairs(Corners) do Out[K] = vector3(C[K].x + 0.0, C[K].y + 0.0, C[K].z + 0.0) end
    return Out
end

local function ModelName(Entity)
    local D = Config.ModelsByHash[GetEntityModel(Entity)]
    if D then return D.Name end
    local Ok, Name = pcall(GetEntityArchetypeName, Entity)
    return Ok and Name ~= '' and Name or tostring(GetEntityModel(Entity))
end

-- A first guess for a prop that has no screen yet: its front face (-y), upper middle part.
local function Guess(Entity)
    local Min, Max = GetModelDimensions(GetEntityModel(Entity))
    local W, H = (Max.x - Min.x) * 0.8, (Max.z - Min.z) * 0.5
    return Config.Rect((Min.x + Max.x) / 2, Min.y, Min.z + (Max.z - Min.z) * 0.65, W, H)
end

local function HasFace(Obj, Model)
    for _, D in ipairs(Config.FacesByHash[GetEntityModel(Obj)] or {}) do
        if not Model or D.Name == Model then return true end
    end
end

local function Nearest(Model, Range)
    local C, Best, BestDist = GetEntityCoords(PlayerPedId()), nil, Range
    for _, Obj in ipairs(GetGamePool('CObject')) do
        local Dist = HasFace(Obj, Model) and #(GetEntityCoords(Obj) - C)
        if Dist and Dist < BestDist then Best, BestDist = Obj, Dist end
    end
    return Best
end

-- The face of Entity the camera looks at (a prop with screens on several sides: the one you stand in front of).
local function FacingFace(Entity)
    local Cam, Best, BestDot = GetFinalRenderedCamCoord(), nil, -math.huge
    for _, D in ipairs(Config.FacesByHash[GetEntityModel(Entity)] or {}) do
        local G = Geometry(D)
        local Q = G and WorldQuad(Entity, G)
        local Dot = Q and (Cam.x - Q.Center.x) * Q.Normal.x + (Cam.y - Q.Center.y) * Q.Normal.y + (Cam.z - Q.Center.z) * Q.Normal.z
        if Dot and Dot > BestDot then Best, BestDot = D.Name, Dot end
    end
    return Best
end

local function Lua(Name, C, Res)
    local function P(V) return ('%.4f, %.4f, %.4f'):format(V.x, V.y, V.z) end
    local D = Config.Models[Name]
    return ("    ['%s'] = { %sCorners = Corners(%s,  %s,  %s,  %s), Resolution = { %d, %d } },"):format(
        Name, D and D.Prop and ("Prop = '%s', "):format(D.Prop) or '', P(C.tl), P(C.tr), P(C.bl), P(C.br), Res[1], Res[2])
end

-- ── Editing ────────────────────────────────────────────────────────────────

local function PreviewData() -- the working copy as model data, for the fitted quad + camera
    return { Resolution = E.Res, Viewport = E.D and E.D.Viewport, Offset = E.D and E.D.Offset }
end

local function State()
    local List = {}
    for Name in pairs(Config.Models) do List[#List + 1] = { name = Name, saved = Saved[Name] ~= nil } end
    table.sort(List, function(A, B) return A.name < B.name end)
    return { model = E.Model, corners = Plain(E.Work), resolution = E.Res, selected = E.Sel, models = List,
        saved = Saved[E.Model] ~= nil, known = E.D ~= nil, preview = E.Preview, camera = E.Cam and 'screen' or 'player' }
end

local function Push() SendNUIMessage({ action = 'state', data = State() }) end

local function SetCamera(On)
    if E.Cam then
        RenderScriptCams(false, true, 300, true, true)
        DestroyCam(E.Cam, false)
        E.Cam = nil
    end
    if not On then return end
    local D = PreviewData()
    local Pos, Target = ScreenCamera(E.Entity, D, LocalQuad(D, E.Work))
    E.Cam = CreateCam('DEFAULT_SCRIPTED_CAMERA', true)
    SetCamCoord(E.Cam, Pos.x, Pos.y, Pos.z)
    PointCamAtCoord(E.Cam, Target.x, Target.y, Target.z)
    SetCamFov(E.Cam, Config.Camera.Fov)
    RenderScriptCams(true, true, 300, true, true)
end

-- Face = a face name of the prop ('prop_gas_pump_1d:rear'), default: the one facing the camera.
local function Target(Entity, Face)
    if E.Entity then Hidden[E.Entity] = nil end
    local Model = Face or FacingFace(Entity) or ModelName(Entity)
    local D = Config.Models[Model]
    if D then Geometry(D) end -- Auto models: their corners from the model's size
    E.Entity, E.Model, E.D = Entity, Model, D
    E.Work = D and D.Corners and { tl = D.Corners.tl, tr = D.Corners.tr, bl = D.Corners.bl, br = D.Corners.br } or Guess(Entity)
    E.Res = D and { D.Resolution[1], D.Resolution[2] } or { 1280, 720 }
    Hidden[Entity] = true
    if E.Cam then SetCamera(true) end
    Push()
end

local function LoadPattern()
    if E.Pattern then DestroyPage(E.Pattern) E.Pattern = nil end
    local Res = E.Res
    CreateThread(function()
        local P = NewPage(('nui://%s/html/editor/pattern.html'):format(GetCurrentResourceName()), Res[1], Res[2])
        if E and E.Res == Res and not E.Pattern then E.Pattern = P else DestroyPage(P) end
    end)
end

local function Close()
    if not E then return end
    SetCamera(false)
    if E.Entity then Hidden[E.Entity] = nil end
    if E.Pattern then DestroyPage(E.Pattern) end
    E = nil
    SetNuiFocus(false, false)
    SetNuiFocusKeepInput(false)
    SendNUIMessage({ action = 'close' })
end

-- Every frame while editing: the preview quad, the raw corners, edges and normal; look around with right mouse.
local function Draw()
    local C = { tl = ToWorld(E.Entity, E.Work.tl), tr = ToWorld(E.Entity, E.Work.tr), bl = ToWorld(E.Entity, E.Work.bl), br = ToWorld(E.Entity, E.Work.br) }

    if E.Preview ~= 'off' then
        local D = PreviewData()
        local Page = E.Preview == 'page' and PageOn(E.Entity) or E.Pattern
        if Page and Page.Tex then DrawQuad(WorldQuad(E.Entity, LocalQuad(D, E.Work)), Page.Tex, GetFinalRenderedCamCoord()) end
    end

    local function Line(A, B, R, G, Bl) DrawLine(A.x, A.y, A.z, B.x, B.y, B.z, R, G, Bl, 255) end
    Line(C.tl, C.tr, 255, 220, 0) Line(C.tr, C.br, 255, 220, 0) Line(C.br, C.bl, 255, 220, 0) Line(C.bl, C.tl, 255, 220, 0)
    Line(C.tl, C.br, 255, 220, 0) -- diagonal: a bent / twisted screen shows at once

    local Center = (C.tl + C.tr + C.bl + C.br) / 4
    local N = Cross3(C.bl - C.tl, C.tr - C.tl)
    N = N / math.max(#N, 0.0001)
    Line(Center, Center + N * 0.08, 0, 255, 120)

    for _, K in ipairs(Corners) do
        local P, Sel = C[K], K == E.Sel
        local S = Sel and 0.012 or 0.007
        DrawMarker(28, P.x, P.y, P.z, 0, 0, 0, 0, 0, 0, S, S, S, Sel and 255 or 60, Sel and 60 or 160, Sel and 60 or 255, 230, false, false, 2, false, nil, nil, false)
    end

    -- crosshair + where E would put a corner (player camera only)
    if not E.Cam then
        DrawRect(0.5, 0.5, 0.003, 0.005, 255, 255, 255, 220)
        local Hit, P = AimHit(6.0)
        if Hit then DrawMarker(28, P.x, P.y, P.z, 0, 0, 0, 0, 0, 0, 0.006, 0.006, 0.006, 255, 255, 255, 200, false, false, 2, false, nil, nil, false) end
    end

    -- look around only while right mouse is held, nothing else reaches the game
    DisableAllControlActions(0)
    if not E.Cam and IsDisabledControlPressed(0, 25) then
        EnableControlAction(0, 1, true)
        EnableControlAction(0, 2, true)
    end
end

local function Open()
    if E then return end
    local Hit, _, _, Entity = AimHit(6.0, 16)
    local Aimed = Hit and Entity ~= 0 and GetEntityType(Entity) == 3 and Entity or nil
    local Start = (Aimed and Config.FacesByHash[GetEntityModel(Aimed)] and Aimed) or Nearest(nil, 5.0) or Aimed
    if not Start then return TriggerEvent('chat:addMessage', { args = { 'fw-dui', 'Look at a prop (or stand within 5m of a screen prop) and try again.' } }) end

    E = { Sel = 'tl', Preview = 'pattern' }
    Target(Start)
    LoadPattern()
    SetNuiFocus(true, true)
    SetNuiFocusKeepInput(true)
    SendNUIMessage({ action = 'open', data = State() })

    CreateThread(function()
        while E do
            if not DoesEntityExist(E.Entity) then Close() break end
            Draw()
            Wait(0)
        end
    end)
end

RegisterCommand('duieditor', function() TriggerServerEvent('fw-dui:Server:Calibration:Open') end, false)

RegisterNetEvent('fw-dui:Client:Calibration:Allowed', function(Allowed)
    if Allowed then Open() else TriggerEvent('chat:addMessage', { args = { 'fw-dui', 'The screen editor is for admins.' } }) end
end)

-- ── Panel callbacks ────────────────────────────────────────────────────────

local function On(Name, Fn)
    RegisterNUICallback(Name, function(Data, Cb)
        if not E then return Cb({}) end
        Cb(Fn(Data or {}) or {})
    end)
end

On('corners', function(Data)
    E.Work = FromPlain(Data.corners)
    if E.Cam then SetCamera(true) end
end)

On('select', function(Data) E.Sel = Data.corner end)

On('resolution', function(Data)
    local W, H = tonumber(Data.w), tonumber(Data.h)
    if not W or not H or W < 64 or H < 64 then return end
    E.Res = { math.floor(W), math.floor(H) }
    LoadPattern()
end)

On('preview', function(Data) E.Preview = Data.mode end)
On('camera', function(Data) SetCamera(Data.mode == 'screen') return State() end)
On('typing', function(Data) SetNuiFocusKeepInput(not Data.on) end) -- typing in a field: keys only to the panel

-- A corner (default: the selected one) to where you aim (the prop's collision: In / Out may be needed after).
On('snap', function(Data)
    local Hit, Pos = AimHit(6.0)
    if not Hit then return { error = 'Nothing under the crosshair: aim at the screen' } end
    E.Sel = Data.corner or E.Sel
    E.Work[E.Sel] = FromWorld(E.Entity, Pos)
    return State()
end)

-- The prop you look at (any object: one without a screen yet starts from a guess on its front).
On('target', function()
    local Hit, _, _, Entity = AimHit(8.0, 16)
    if not Hit or Entity == 0 or GetEntityType(Entity) ~= 3 then return { error = 'Aim at a prop first' } end
    Target(Entity)
    return State()
end)

On('model', function(Data)
    local Entity = Nearest(Data.name, 25.0)
    if not Entity then return { error = ('No %s within 25m'):format(Data.name) } end
    Target(Entity, Data.name)
    return State()
end)

On('save', function()
    TriggerServerEvent('fw-dui:Server:Calibration:Save', E.Model, Plain(E.Work), E.Res)
    SetTimeout(500, function() if E then E.D = Config.Models[E.Model] Push() end end)
    return { ok = ('Saved %s for everyone'):format(E.Model) }
end)

On('revert', function() -- back to what's live (saved, else config)
    if E.Entity then Target(E.Entity, E.Model) end
    return State()
end)

On('reset', function() -- delete the saved calibration: the config's corners again
    TriggerServerEvent('fw-dui:Server:Calibration:Delete', E.Model)
    local D = E.D
    if D and D.Default then E.Work = { tl = D.Default.tl, tr = D.Default.tr, bl = D.Default.bl, br = D.Default.br } E.Res = { D.DefaultResolution[1], D.DefaultResolution[2] } end
    return State()
end)

On('export', function(Data)
    local Lines = {}
    if Data.all then
        for Name, Cal in pairs(Saved) do Lines[#Lines + 1] = Lua(Name, FromPlain(Cal.Corners), Cal.Resolution or Config.Models[Name].Resolution) end
        table.sort(Lines)
    end
    if not Data.all or #Lines == 0 then Lines[1] = Lua(E.Model, E.Work, E.Res) end
    local Text = table.concat(Lines, '\n')
    print('[fw-dui] paste into Config.Models (config/sh_config.lua):\n' .. Text)
    return { lua = Text }
end)

On('close', Close)

AddEventHandler('onResourceStop', function(Resource) if Resource == GetCurrentResourceName() then Close() end end)
