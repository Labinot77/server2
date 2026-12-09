-- Sessions: a prop someone uses (server/sv_sessions.lua decides who). Every client keeps the server's list and runs a
-- page for each session (up to Config.MaxPages, nearest first only when there are more), wherever the player is.
-- A client with a page subscribes to the session: it gets everything sent so far, then every new page message,
-- click and (when close) cursor move of the user, so everyone sees the same screen.
--   Session = { Key, Type, Coords, Owner, Screen, Mirror, Page?, Entity?, Loading? }

Sessions = {}
local Requests, RequestId = {}, 0
local Me = GetPlayerServerId(PlayerId())

-- ── Trace (/duitrace, /duitrace live) ──────────────────────────────────────
local TraceLog, TraceLive = {}, false
function Trace(Fmt, ...)
    local Line = ('[%7.1fs] '):format(GetGameTimer() / 1000) .. Fmt:format(...)
    TraceLog[#TraceLog + 1] = Line
    if #TraceLog > 80 then table.remove(TraceLog, 1) end
    if TraceLive then print('[fw-dui] ' .. Line) end
end

local function Normalise(R)
    if R then R.Coords = vector3(R.Coords.x, R.Coords.y, R.Coords.z) end
    return R
end

-- The prop of model data D at Coords (map props, fw-admin props, resource props alike).
function FindProp(D, Coords)
    local Best, BestDist = nil, 0.35
    for _, Obj in ipairs(GetGamePool('CObject')) do
        if Config.ModelsByHash[GetEntityModel(Obj)] == D then
            local Dist = #(GetEntityCoords(Obj) - Coords)
            if Dist < BestDist then Best, BestDist = Obj, Dist end
        end
    end
    return Best
end

-- ── Replay: the user's events on my page ───────────────────────────────────
-- Events: { 'msg', Action, Data } | { 'move', X, Y } | { 'down', X, Y } | { 'up', X, Y } | { 'wheel', Delta, X, Y }
local function MoveTo(R, X, Y)
    local P = R.Page
    SendDuiMouseMove(P.Dui, math.floor(X / 100 * P.Width), math.floor(Y / 100 * P.Height))
    if R.Desktop then PageMessage(P, 'desktop:cursor', { x = X, y = Y, visible = true }) end
end

local function Replay(R, E)
    local P, Type = R.Page, E[1]
    if Type == 'msg' then
        PageMessage(P, E[2], E[3])
    elseif Type == 'move' then
        MoveTo(R, E[2], E[3])
    elseif Type == 'down' or Type == 'up' then
        if E[2] then MoveTo(R, E[2], E[3]) end -- clicks carry the cursor: right even without the moves before
        if Type == 'down' then SendDuiMouseDown(P.Dui, 'left') else SendDuiMouseUp(P.Dui, 'left') end
    elseif Type == 'wheel' then
        if E[3] then MoveTo(R, E[3], E[4]) end
        SendDuiMouseWheel(P.Dui, E[2], 0)
    end
end

RegisterNetEvent('fw-dui:Client:SessionEvents', function(Key, Events)
    local R = Sessions[Key]
    if not R or R.Owner == Me or not R.Page or not R.Page.Loaded then return end -- loading: subscribes after
    for _, E in ipairs(Events) do Replay(R, E) end
end)

-- ── Pages for other players' sessions ──────────────────────────────────────

local function Attach(R)
    local S = Screens[R.Screen]
    local D = Config.Find(R.Type)
    if not S or not D or R.Page or R.Loading then return end
    R.Loading, R.Desktop = true, S.Desktop
    local P = NewPage(S.Url, D.Resolution[1], D.Resolution[2])
    R.Loading = false
    if Sessions[R.Key] ~= R then return FreePage(P) end -- ended while loading
    R.Page = P
    Trace('watching %s (owner %s)', R.Key, R.Owner)
    TriggerServerEvent('fw-dui:Server:Subscribe', R.Key) -- history, then live events
end

local function Detach(R)
    if R.Page then
        if R.Owner ~= Me then TriggerServerEvent('fw-dui:Server:Unsubscribe', R.Key) end
        FreePage(R.Page)
        R.Page = nil
    end
end

-- Which sessions get a page: all of them, unless there are more than Config.MaxPages (then the nearest).
CreateThread(function()
    while true do
        local List = {}
        for _, R in pairs(Sessions) do
            if R.Owner ~= Me and Screens[R.Screen] then List[#List + 1] = R end
        end
        if #List > Config.MaxPages then
            local C = GetEntityCoords(PlayerPedId())
            table.sort(List, function(A, B) return #(A.Coords - C) < #(B.Coords - C) end)
        end
        for i, R in ipairs(List) do
            if i <= Config.MaxPages then
                if not R.Page and not R.Loading then CreateThread(function() Attach(R) end) end
            elseif R.Page then
                Detach(R)
            end
        end
        Wait(1000)
    end
end)

-- ── Owner: claim / release (Show / Release in _cl_main.lua) ─────────────────

-- Yields: the server's answer, then the page. Returns the session, or nil + reason ('busy', 'too far', ...).
function SessionClaim(S, Entity, D)
    RequestId = RequestId + 1
    local Id, P = RequestId, promise.new()
    Requests[Id] = P
    local C = GetEntityCoords(Entity)
    TriggerServerEvent('fw-dui:Server:Claim', Id, D.Name, { x = C.x, y = C.y, z = C.z }, S.Name, S.Mirror)
    SetTimeout(5000, function() if Requests[Id] then Requests[Id] = nil P:resolve({ false, 'timeout' }) end end)

    -- Load the page while the server answers: the booted idle page of this model, a spare, or a new one.
    local Page = TakeIdlePage(D, S.Url)
    if not Page then Page = NewPage(S.Url, D.Resolution[1], D.Resolution[2]) end

    local Result = Citizen.Await(P)
    local R = Normalise(Result[1])
    if not R then
        Trace('claim %s refused: %s', D.Name, tostring(Result[2]))
        FreePage(Page)
        return nil, Result[2]
    end
    if Sessions[R.Key] and Sessions[R.Key] ~= R then Detach(Sessions[R.Key]) end
    R.Page, R.Entity, R.Desktop, R.Queue = Page, Entity, S.Desktop, {}
    Sessions[R.Key] = R
    Trace('claim %s OK', R.Key)
    if S.Mirror then
        CreateThread(function() -- the user's events, batched 10x per second
            while Sessions[R.Key] == R do
                if #R.Queue > 0 then
                    TriggerServerEvent('fw-dui:Server:SessionEvents', R.Key, R.Queue)
                    R.Queue = {}
                end
                Wait(100)
            end
        end)
    end
    return R
end

function SessionRelease(S)
    local R = S.Active
    if not R then return end
    S.Active = nil
    if R.Queue and #R.Queue > 0 then TriggerServerEvent('fw-dui:Server:SessionEvents', R.Key, R.Queue) end
    TriggerServerEvent('fw-dui:Server:Release', R.Key)
    if Sessions[R.Key] == R then Sessions[R.Key] = nil end
    Detach(R)
    Trace('release %s', R.Key)
end

-- Events of the screen in use (Send, cursor, clicks) for the players watching.
function MirrorPush(S, E)
    local Q = S.Active and S.Active.Queue
    if not S.Mirror or not Q then return end
    local Last = Q[#Q]
    if E[1] == 'move' and Last and Last[1] == 'move' then
        Q[#Q] = E -- only the latest cursor position matters
    elseif #Q < 60 then
        Q[#Q + 1] = E
    end
end

RegisterNetEvent('fw-dui:Client:Claimed', function(Id, Record, Reason)
    local P = Requests[Id]
    Requests[Id] = nil
    if P then P:resolve({ Record, Reason }) end
end)

-- ── The server's list ──────────────────────────────────────────────────────

local function Ended(Key)
    local R = Sessions[Key]
    if not R then return end
    Sessions[Key] = nil
    for _, S in pairs(Screens) do -- ended by the server while I still used it (walked away, ...)
        if S.Active == R then
            S.Active, S.Entity, S.Model = nil, nil, nil
            if Focused and Focused.S == S then
                StopFocus()
                TriggerEvent('fw-dui:Client:Closed', S.Name)
            end
            TriggerEvent('fw-dui:Client:Hidden', S.Name)
        end
    end
    Detach(R)
end

RegisterNetEvent('fw-dui:Client:SessionSet', function(Key, Record)
    if not Record then return Ended(Key) end
    if not Sessions[Key] then Sessions[Key] = Normalise(Record) end -- a record never changes after it's made
end)

RegisterNetEvent('fw-dui:Client:SessionSync', function(List)
    for Key, R in pairs(List or {}) do
        if not Sessions[Key] then Sessions[Key] = Normalise(R) end
    end
end)

CreateThread(function() TriggerServerEvent('fw-dui:Server:Sync') end)

AddEventHandler('onResourceStop', function(Resource)
    if Resource ~= GetCurrentResourceName() then return end
    for _, R in pairs(Sessions) do DestroyPage(R.Page) end
end)

RegisterCommand('duitrace', function(_, Args)
    if Args[1] == 'live' or Args[1] == 'off' then
        TraceLive = Args[1] == 'live'
        return print('[fw-dui] live trace ' .. (TraceLive and 'ON' or 'OFF'))
    end
    for _, Line in ipairs(TraceLog) do print(Line) end
end, false)

function SessionsDebug()
    local C = GetEntityCoords(PlayerPedId())
    print('[fw-dui] sessions:')
    for Key, R in pairs(Sessions) do
        print(('  %s | owner %s%s | screen %s | %.0fm | page %s'):format(Key, R.Owner, R.Owner == Me and ' (me)' or '', R.Screen,
            #(C - R.Coords), R.Page and (R.Page.Loaded and 'ready' or 'booting') or (R.Loading and 'loading' or 'none')))
    end
end
