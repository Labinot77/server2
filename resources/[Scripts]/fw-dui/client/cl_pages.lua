-- Pages = DUI browsers + their runtime texture. Created when a screen needs one (a session, an idle page, the editor),
-- never because a player walked up. Ended pages are reloaded fresh and kept as spares (Config.SparePages), so the
-- next Show of that page needs no load at all; spares and idle pages die after Config.SpareTimeout unused.
--   Page = { Dui, Tex, Width, Height, Url, ReadyAt, Loaded }

local Txd = CreateRuntimeTxd('fw_dui')
local TexCount, Spares = 0, {} -- Spares = { { Page, Since }, ... }

-- Yields until a page with Url at W x H is booted. Prefers a spare already showing Url, then any spare of that size.
function NewPage(Url, W, H)
    local Pick
    for i, S in ipairs(Spares) do
        local P = S.Page
        if P.Width == W and P.Height == H and (not Pick or P.Url == Url) then Pick = i end
    end
    local P
    if Pick then
        P = table.remove(Spares, Pick).Page
        if P.Url ~= Url then
            SetDuiUrl(P.Dui, Url)
            P.Url, P.ReadyAt = Url, GetGameTimer() + 500
        end
    else
        P = { Dui = CreateDui(Url, W, H), Width = W, Height = H, Url = Url }
        local Deadline = GetGameTimer() + 4000
        while not IsDuiAvailable(P.Dui) and GetGameTimer() < Deadline do Wait(0) end
        TexCount = TexCount + 1 -- runtime textures can't be recreated: a new name per browser
        P.Tex = ('dui_%d'):format(TexCount)
        CreateRuntimeTextureFromDuiHandle(Txd, P.Tex, GetDuiHandle(P.Dui)) -- only once available, else it stays black
        P.ReadyAt = GetGameTimer() + 1500 -- a cold browser takes longer
    end
    while GetGameTimer() < P.ReadyAt do Wait(0) end -- booted before the first message
    P.Loaded = true
    return P
end

function DestroyPage(P)
    if P and P.Dui then DestroyDui(P.Dui) end
    if P then P.Dui, P.Loaded = nil, false end
end

-- Done with a page: reloaded fresh (clean state for the next user) and kept as a spare, or destroyed.
function FreePage(P)
    if not P or not P.Dui then return end
    P.Loaded = false
    if #Spares >= Config.SparePages then return DestroyPage(P) end
    SetDuiUrl(P.Dui, P.Url)
    P.ReadyAt = GetGameTimer() + 500
    Spares[#Spares + 1] = { Page = P, Since = GetGameTimer() }
end

function PageMessage(P, Action, Data)
    if P and P.Loaded then SendDuiMessage(P.Dui, json.encode({ action = Action, data = Data })) end
end

-- ── Idle pages ─────────────────────────────────────────────────────────────
-- One shared page per model (Config.Models[x].Idle), drawn on every prop of it nobody uses. Created the first time
-- such a prop is drawn (or on register with Config.IdlePreload) and then kept: walking past doesn't create and
-- destroy browsers. Destroyed after Config.SpareTimeout without being drawn.
--   Desktop screens: an empty desktop. Others: fw-dui:Client:Idle (Name, Model), the resource sends idle content.
Idles = {} -- [Model] = { Page, Screen, Loading, Seen }

local function ScreenFor(D) -- the screen that shows this model (desktop screens first)
    local Best
    for _, S in pairs(Screens) do
        if S.Models[joaat(D.Name)] and (not Best or (S.Desktop and not Best.Desktop)) then Best = S end
    end
    return Best
end

-- The idle page of model D if it's ready (starts loading it otherwise). Marks it as used now.
-- Faces (D.Prop) share their prop model's idle page: one browser for every side of every prop of that model.
function IdlePage(D)
    D = D.Prop and Config.Models[D.Prop] or D
    local I = Idles[D.Name]
    if I then
        I.Seen = GetGameTimer()
        return I.Page and I.Page.Loaded and I.Page or nil
    end
    local S = ScreenFor(D)
    if not S then return end
    I = { Screen = S.Name, Seen = GetGameTimer() }
    Idles[D.Name] = I
    CreateThread(function()
        local P = NewPage(S.Url, D.Resolution[1], D.Resolution[2])
        if Idles[D.Name] ~= I then return FreePage(P) end
        I.Page = P
        if S.Desktop then PageMessage(P, 'desktop:setup', { apps = {} }) end
        Trace('idle page %s (screen %s)', D.Name, S.Name)
        TriggerEvent('fw-dui:Client:Idle', S.Name, D.Name)
    end)
end

-- Takes model D's booted idle page for a session when it shows Url (instant start). The idle page reloads itself.
function TakeIdlePage(D, Url)
    local I = Idles[D.Name]
    if not (I and I.Page and I.Page.Loaded and I.Page.Url == Url) then return end
    Idles[D.Name] = nil
    return I.Page
end

function DropIdle(Model)
    local I = Idles[Model]
    Idles[Model] = nil
    if I and I.Page then FreePage(I.Page) end
end

-- Idle content for one model's idle page (e.g. the ATM's idle screen). Not mirrored: every client shows the same.
exports('SendIdle', function(Name, Model, Action, Data)
    local I = Idles[Model]
    if I and I.Screen == Name then PageMessage(I.Page, Action, Data) end
end)

-- Preload: idle pages for every registered screen's models up front (Config.IdlePreload).
function PreloadIdle(S)
    if not Config.IdlePreload then return end
    for _, D in pairs(S.Models) do
        if D.Idle then IdlePage(D) end
    end
end

-- Lifetime of spares and idle pages.
CreateThread(function()
    while true do
        Wait(10000)
        local Now, Max = GetGameTimer(), Config.SpareTimeout * 1000
        for i = #Spares, 1, -1 do
            if Now - Spares[i].Since > Max then DestroyPage(table.remove(Spares, i).Page) end
        end
        for Model, I in pairs(Idles) do
            if I.Page and not Config.IdlePreload and Now - I.Seen > Max then
                Idles[Model] = nil
                DestroyPage(I.Page)
            end
        end
    end
end)

AddEventHandler('onResourceStop', function(Resource)
    if Resource ~= GetCurrentResourceName() then return end
    for _, S in ipairs(Spares) do DestroyPage(S.Page) end
    for _, I in pairs(Idles) do DestroyPage(I.Page) end
end)

function PagesDebug()
    print(('[fw-dui] spares: %d | idle pages:'):format(#Spares))
    for Model, I in pairs(Idles) do
        print(('  %s | %s | screen %s | drawn %ds ago'):format(Model, I.Page and 'ready' or 'loading', I.Screen, (GetGameTimer() - I.Seen) // 1000))
    end
end
