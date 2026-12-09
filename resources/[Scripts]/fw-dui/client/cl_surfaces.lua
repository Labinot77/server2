-- Surfaces: a page on one entity with its own content, e.g. a sticky note. Drawn by the renderer like screens (the
-- model's corners from the config / editor), following the entity every frame. One page per surface id, created
-- when the surface is added, freed when it's removed. Content goes to the page only when it changed.
--   exports AddSurface(Id, { Entity, Model?, Url?, Resolution?, Content?, Static? }), SetSurfaceContent(Id, Content),
--   SendSurface(Id, Action, Data), RemoveSurface(Id), EditSurfaceText(Id, Title) (text editor, yields), CleanText(Content)
--   FocusSurface(Id, Options) (cl_focus.lua): camera + cursor on it, like Focus for screens.
-- Model may be a face name ('prop_gas_pump_1d:rear'). Static = true: the entity never moves (placed once per scan).
-- Without Url the page is html/text (plain styled text, see config/sh_text.lua). Syncing the content between
-- players is the owning resource's job (it knows who may change it): send the id + content, call SetSurfaceContent.

Surfaces = {} -- [Id] = { Id, Entity, Model (data), Url, Res, Content, Sent, Page, Owner }
local TEXT_URL = ('nui://%s/html/text/index.html'):format(GetCurrentResourceName())

local function Push(Sf)
    if not (Sf.Page and Sf.Page.Loaded) or Sf.Content == nil then return end
    local Json = json.encode(Sf.Content)
    if Json == Sf.Sent then return end
    Sf.Sent = Json
    PageMessage(Sf.Page, 'content', Sf.Content)
end

local function Remove(Id)
    local Sf = Surfaces[Id]
    if not Sf then return end
    Surfaces[Id] = nil
    if Sf.Page then FreePage(Sf.Page) end
end

local function Add(Id, Options)
    local Entity = Options.Entity
    if not Entity or not DoesEntityExist(Entity) then return false end
    local D = Config.Find(Options.Model or GetEntityModel(Entity))
    if not D then
        print(('[fw-dui] surface %s: model %s is not in Config.Models'):format(Id, tostring(Options.Model or GetEntityModel(Entity))))
        return false
    end
    local Content = Options.Content and (Options.Url and Options.Content or CleanText(Options.Content))

    local Sf = Surfaces[Id]
    if Sf then -- same id again: no second page, just the new entity / content
        Sf.Entity, Sf.Model = Entity, D
        if Content then Sf.Content = Content Push(Sf) end
        return true
    end

    Sf = { Id = Id, Entity = Entity, Model = D, Url = Options.Url or TEXT_URL, Res = Options.Resolution or D.Resolution,
        Content = Content, Static = Options.Static == true, Owner = GetInvokingResource() or GetCurrentResourceName() }
    Surfaces[Id] = Sf
    CreateThread(function()
        local P = NewPage(Sf.Url, Sf.Res[1], Sf.Res[2])
        if Surfaces[Id] ~= Sf then return FreePage(P) end -- removed while loading
        Sf.Page = P
        Push(Sf)
    end)
    return true
end

local function SetContent(Id, Content)
    local Sf = Surfaces[Id]
    if not Sf then return false end
    Sf.Content = Sf.Url == TEXT_URL and CleanText(Content) or Content
    Push(Sf)
    return true
end

exports('AddSurface', Add)
exports('SetSurfaceContent', SetContent)
exports('RemoveSurface', Remove)
-- A one-off message to a surface's page, not kept as content (e.g. the cursor while it's focused).
exports('SendSurface', function(Id, Action, Data)
    local Sf = Surfaces[Id]
    if Sf and Sf.Page then PageMessage(Sf.Page, Action, Data) end
end)
exports('GetSurfaceContent', function(Id) return Surfaces[Id] and Surfaces[Id].Content end)
exports('CleanText', CleanText)

-- ── Text editor ────────────────────────────────────────────────────────────
-- Opens the text panel for a text surface. Every change shows on the surface right away (only on this client).
-- Yields until closed: { action = 'save', content } | { action = 'reset' } | nil (cancelled: the old content is back).
local Editing = nil -- { Id, Original, P }

local function Finish(Result)
    local Ed = Editing
    if not Ed then return end
    Editing = nil
    SetNuiFocus(false, false)
    SendNUIMessage({ action = 'text:close' })
    if not Result and Surfaces[Ed.Id] then SetContent(Ed.Id, Ed.Original) end
    Ed.P:resolve(Result)
end

exports('EditSurfaceText', function(Id, Title)
    local Sf = Surfaces[Id]
    if not Sf or Editing or IsNuiFocused() then return nil end
    Editing = { Id = Id, Original = Sf.Content, P = promise.new() }
    SetNuiFocus(true, true)
    SendNUIMessage({ action = 'text:open', data = { title = Title or 'Text', content = Sf.Content or CleanText({}), max = Config.TextMaxLength } })
    return Citizen.Await(Editing.P)
end)

RegisterNUICallback('text:preview', function(Data, Cb)
    Cb({})
    if Editing then SetContent(Editing.Id, Data.content) end
end)

RegisterNUICallback('text:done', function(Data, Cb)
    Cb({})
    if not Editing then return end
    if Data.action == 'save' then return Finish({ action = 'save', content = CleanText(Data.content) }) end
    if Data.action == 'reset' then return Finish({ action = 'reset' }) end
    Finish(nil)
end)

-- A stopping resource takes its surfaces with it.
AddEventHandler('onResourceStop', function(Resource)
    local Self = Resource == GetCurrentResourceName()
    if Editing and Surfaces[Editing.Id] and (Self or Surfaces[Editing.Id].Owner == Resource) then Finish(nil) end
    for Id, Sf in pairs(Surfaces) do
        if Self then DestroyPage(Sf.Page) elseif Sf.Owner == Resource then Remove(Id) end
    end
end)

function SurfacesDebug()
    print('[fw-dui] surfaces:')
    for Id, Sf in pairs(Surfaces) do
        print(('  %s | %s | entity %s | page %s'):format(Id, Sf.Model.Name, tostring(Sf.Entity), Sf.Page and (Sf.Page.Loaded and 'ready' or 'booting') or 'loading'))
    end
end
