-- Focus: the camera locks on a shown screen and the mouse drives a cursor on it.
--   Options.Mouse = true  -> real mouse events go to the page (SendDuiMouse*)
--   Options.Mouse = false -> fw-dui:Client:Cursor / Click events, the resource hit-tests itself
--   Options.X / Y         -> start cursor in percent (default 50 / 50)
--   Options.Sensitivity   -> cursor speed (default Config.CursorSensitivity)

Focused = nil -- { S, Cam, Transition, X, Y, Options, Closeable }
local Pending = nil -- fly-in scheduled / running while Show loads the page: { Name, Cam?, Transition? }
local LoadTimes = {} -- [model name] = ms the last Show of that model took

function CreateScreenCam(Entity, Model)
    local Pos, Target, Fov, Transition = ScreenCamera(Entity, Model) -- cl_geometry.lua
    local Cam = CreateCam('DEFAULT_SCRIPTED_CAMERA', true)
    SetCamCoord(Cam, Pos.x, Pos.y, Pos.z)
    PointCamAtCoord(Cam, Target.x, Target.y, Target.z)
    SetCamFov(Cam, Fov)
    return Cam, Transition
end

local function EaseBack(Cam, Transition)
    local FirstPerson = GetFollowPedCamViewMode() == 4 -- easing into first person plays GTA's switch effect: cut
    RenderScriptCams(false, not FirstPerson, FirstPerson and 0 or Transition, true, true)
    DestroyCam(Cam, false)
end

-- The fly-in is timed to END when the page is loaded: it starts (load time - Transition) ms after the click.
-- Load time = how long this model took last time (Config.LoadEstimate the first time). Example: load 1000ms,
-- Transition 500ms -> 500ms wait, then the fly-in. Focus takes the camera over (started or not); without a Focus
-- within 2s after Show returned (lock refused, preview command, ...) it eases back.
function ScheduleCamera(Name, Entity, Model)
    if Focused then return end
    CancelPendingCamera()
    local P = { Name = Name }
    Pending = P
    local Transition = (Model.Camera and Model.Camera.Transition) or Config.Camera.Transition
    SetTimeout(math.max(0, (LoadTimes[Model.Name] or Config.LoadEstimate) - Transition), function()
        if Pending ~= P or not DoesEntityExist(Entity) then return end
        P.Cam, P.Transition = CreateScreenCam(Entity, Model)
        RenderScriptCams(true, true, P.Transition, true, true)
    end)
end

function CameraLoaded(Name, Model, Ms)
    LoadTimes[Model.Name] = Ms
    Trace('shown %s in %d ms', Name, Ms) -- /duitrace
    local P = Pending
    if P and P.Name == Name then SetTimeout(2000, function() if Pending == P then CancelPendingCamera() end end) end
end

function CancelPendingCamera(Name)
    if not Pending or (Name and Pending.Name ~= Name) then return end
    if Pending.Cam then EaseBack(Pending.Cam, Pending.Transition) end
    Pending = nil
end

-- HUD + minimap off while focused. fw-hud keeps the radar on itself (pd watch), so it's blocked there.
-- Other HUDs: listen to fw-dui:Client:Focus (true / false) or set Config.OnFocus.
local function SetHud(Focused)
    if GetResourceState('fw-hud') == 'started' then exports['fw-hud']:SetHudBlocked(Focused and 'all' or false) end
    TriggerEvent('hud:client:ToggleHUD', not Focused)
    TriggerEvent('fw-dui:Client:Focus', Focused)
    if Config.OnFocus then Config.OnFocus(Focused) end
end

local function Clamp(V, Min, Size) return math.max(Min, math.min(Min + Size, V)) end

local function SetInteractDisabled(Disabled)
    if GetResourceState('interact') == 'started' then exports['interact']:Disable(Disabled) end
end

-- The ESC that closed the screen is still held when controls come back, and GTA opens the pause menu
-- (Settings) on it. Keep the pause keys blocked until ESC is released, plus a short moment.
local function BlockPauseMenu()
    CreateThread(function()
        local Until = GetGameTimer() + 300
        while GetGameTimer() < Until or IsDisabledControlPressed(0, 200) or IsDisabledControlPressed(0, 322) do
            DisableControlAction(0, 199, true) -- P
            DisableControlAction(0, 200, true) -- ESC
            DisableControlAction(0, 322, true) -- ESC (frontend)
            if IsPauseMenuActive() then SetPauseMenuActive(false) end
            Wait(0)
        end
    end)
end

function StopFocus()
    if not Focused then return end
    if Focused.View then Focused = nil return end -- a ViewSurface close-up: its loop restores the camera
    BlockPauseMenu()
    local F = Focused
    Focused = nil
    DesktopCursor(F.S, nil, nil, false)

    EaseBack(F.Cam, F.Transition)

    FreezeEntityPosition(PlayerPedId(), false)
    SetInteractDisabled(false)
    LocalPlayer.state:set('duiFocus', false, false)
    SetHud(false)
end

-- S = a screen, or a surface wrapped as one (FocusSurface). Name = what Cursor / Click / Closed events carry.
local function FocusOn(Name, S, Options)
    if Focused or not S or not S.Entity or not S.Model then return false end
    Options = Options or {}

    local Cam, Transition
    if Pending and Pending.Name == Name and Pending.Cam then -- already flying in: keep going, no second transition
        Cam, Transition, Pending = Pending.Cam, Pending.Transition, nil
    else
        CancelPendingCamera()
        Cam, Transition = CreateScreenCam(S.Entity, S.Model)
        RenderScriptCams(true, true, Transition, true, true)
    end

    local VP = S.Model.Viewport or { 0.0, 0.0, 100.0, 100.0 }
    local F = { S = S, Cam = Cam, Transition = Transition, X = Options.X or VP[1] + VP[3] / 2, Y = Options.Y or VP[2] + VP[4] / 2, Options = Options, Closeable = true }
    Focused = F

    FreezeEntityPosition(PlayerPedId(), true)
    SetInteractDisabled(true)
    -- Other resources skip their keys while this is set (fw-core FW.AddKeybind, fw-inventory hotbar).
    LocalPlayer.state:set('duiFocus', true, false)
    SetHud(true)

    CreateThread(function()
        local Sensitivity, Last = Options.Sensitivity or Config.CursorSensitivity, nil
        local V = View(S) -- the session's page
        while Focused == F do
            DisableAllControlActions(0)
            EnableControlAction(0, 249, true) -- push to talk
            HideHudAndRadarThisFrame()
            DisplayRadar(false)

            local Closed = not S.Entity or not DoesEntityExist(S.Entity) or IsEntityDead(PlayerPedId())
                or (S.Surface and not Surfaces[S.Surface]) -- the surface was removed
                or IsBroken(S.Entity) -- blown up (Breakable models)
                or (F.Closeable and not IsNuiFocused() -- an input dialog (fw-ui) is open: ESC is for that dialog
                    and (IsDisabledControlJustPressed(0, 200) or IsDisabledControlJustPressed(0, 25))) -- ESC / right click (Backspace types)
            if Closed then
                StopFocus()
                TriggerEvent('fw-dui:Client:Closed', Name)
                break
            end

            F.X = Clamp(F.X + GetDisabledControlNormal(0, 1) * Sensitivity, VP[1], VP[3])
            F.Y = Clamp(F.Y + GetDisabledControlNormal(0, 2) * Sensitivity, VP[2], VP[4])

            local Key = ('%.1f:%.1f'):format(F.X, F.Y)
            if Key ~= Last then
                Last = Key
                if Options.Mouse then
                    SendDuiMouseMove(V.Dui, math.floor(F.X / 100 * V.Width), math.floor(F.Y / 100 * V.Height))
                    DesktopCursor(S, F.X, F.Y, true)
                    MirrorPush(S, { 'move', F.X, F.Y })
                else
                    TriggerEvent('fw-dui:Client:Cursor', Name, F.X, F.Y)
                end
            end

            if Options.Mouse then
                -- clicks carry the cursor position, so watchers without the moves (far away) still click the same spot
                if IsDisabledControlJustPressed(0, 24) then SendDuiMouseDown(V.Dui, 'left') MirrorPush(S, { 'down', F.X, F.Y }) end
                if IsDisabledControlJustReleased(0, 24) then SendDuiMouseUp(V.Dui, 'left') MirrorPush(S, { 'up', F.X, F.Y }) end
                if IsDisabledControlJustPressed(0, 241) then SendDuiMouseWheel(V.Dui, 120, 0) MirrorPush(S, { 'wheel', 120, F.X, F.Y }) end
                if IsDisabledControlJustPressed(0, 242) then SendDuiMouseWheel(V.Dui, -120, 0) MirrorPush(S, { 'wheel', -120, F.X, F.Y }) end
            elseif IsDisabledControlJustPressed(0, 24) then
                TriggerEvent('fw-dui:Client:Click', Name, F.X, F.Y)
            end

            Wait(0)
        end
    end)

    return true
end

local function Focus(Name, Options) return FocusOn(Name, Screens[Name], Options) end

-- Focus on a surface (cl_surfaces.lua): same camera + cursor, events carry the surface id as Name. No mirroring:
-- the owning resource syncs the surface's content itself.
local function FocusSurface(Id, Options)
    local Sf = Surfaces[Id]
    if not Sf then return false end
    return FocusOn(Id, { Name = Id, Surface = Id, Entity = Sf.Entity, Model = Sf.Model, Active = Sf }, Options)
end

exports('Focus', Focus)
exports('FocusSurface', FocusSurface)
exports('StopFocus', StopFocus)
exports('IsFocused', function() return Focused ~= nil end)
-- false blocks ESC / Backspace / right click (e.g. while an ATM transaction runs)
exports('SetCloseable', function(Closeable) if Focused then Focused.Closeable = Closeable end end)

-- ── Close-up view of a surface (e.g. reading a sticky note) ────────────────
-- The camera flies in front of the surface (its own camera rules, pulled in when a wall / prop is in the way) and
-- stays until ESC / right click / Backspace. Yields until the player stopped looking. Returns false if it can't.
exports('ViewSurface', function(Id, Hint)
    local Sf = Surfaces[Id]
    if Focused or Pending or not Sf or not DoesEntityExist(Sf.Entity) then return false end
    local Entity = Sf.Entity
    local Pos, Target, Fov, Transition = ScreenCamera(Entity, Sf.Model)

    -- Something between the surface and the camera: put the camera just in front of it.
    local Dir = Pos - Target
    local Len = #Dir
    local Ray = StartExpensiveSynchronousShapeTestLosProbe(Target.x + Dir.x / Len * 0.02, Target.y + Dir.y / Len * 0.02, Target.z + Dir.z / Len * 0.02,
        Pos.x, Pos.y, Pos.z, 1 + 16, Entity, 0)
    local _, Hit, HitPos = GetShapeTestResult(Ray)
    if Hit == 1 then Pos = Target + Dir / Len * math.max(0.08, #(HitPos - Target) - 0.03) end

    local Cam = CreateCam('DEFAULT_SCRIPTED_CAMERA', true)
    SetCamCoord(Cam, Pos.x, Pos.y, Pos.z)
    PointCamAtCoord(Cam, Target.x, Target.y, Target.z)
    SetCamFov(Cam, Fov)
    RenderScriptCams(true, true, Transition, true, true)

    local F = { View = true }
    Focused = F
    FreezeEntityPosition(PlayerPedId(), true)
    SetInteractDisabled(true)
    LocalPlayer.state:set('duiFocus', true, false)
    SetHud(true)
    if GetResourceState('fw-ui') == 'started' then exports['fw-ui']:ShowKeyHints({ { 'ESC', Hint or 'Stop reading' } }) end

    while Focused == F do
        DisableAllControlActions(0)
        EnableControlAction(0, 249, true) -- push to talk
        HideHudAndRadarThisFrame()
        if not DoesEntityExist(Entity) or not Surfaces[Id] or IsEntityDead(PlayerPedId())
            or IsDisabledControlJustPressed(0, 200) or IsDisabledControlJustPressed(0, 25) or IsDisabledControlJustPressed(0, 194) then
            break
        end
        Wait(0)
    end

    if GetResourceState('fw-ui') == 'started' then exports['fw-ui']:HideKeyHints() end
    if Focused == F then Focused = nil end
    BlockPauseMenu()
    EaseBack(Cam, Transition)
    FreezeEntityPosition(PlayerPedId(), false)
    SetInteractDisabled(false)
    LocalPlayer.state:set('duiFocus', false, false)
    SetHud(false)
    return true
end)
