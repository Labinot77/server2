-- Sticky notes (config/sh_stickynotes.lua, server/sv_stickynotes.lua).
--   Players: the notes of the bank you're in are spawned (local props, the writing is an fw-dui text surface on each)
--   and removed when you leave. "Read note" flies the camera in close (fw-dui ViewSurface).
--   Admins: /stickynotes (or "Edit note") opens the fw-ui StickyNotes menu: overview, list, placement with a live
--   preview prop, text editor. Changes are saved by the server, which sends them to everyone.

local Cfg = Config.StickyNotes
local DUI = exports['fw-dui']
local UI = exports['fw-ui']
local Interact = exports['interact']

local Notes, Banks = {}, {} -- from the server: [id] = note, [id] = bank
local Current = nil         -- bank the player is in
local Spawned = {}          -- [note id] = entity
local Menu = nil            -- open menu: { Work = note being edited, Preview = entity, Selected = id }

local function SurfaceId(Id) return 'stickynote:' .. Id end
local function DuiUp() return GetResourceState('fw-dui') == 'started' end
local function V3(T) return vector3(T.x + 0.0, T.y + 0.0, T.z + 0.0) end

-- Position + rotation (degrees, rotation order 2) + the notes' scale.
local function Place(Obj, Pos, Rot)
    SetEntityCoordsNoOffset(Obj, Pos.x, Pos.y, Pos.z, false, false, false)
    SetEntityRotation(Obj, Rot.x, Rot.y, Rot.z, 2, false)
    local F, R, U, P = GetEntityMatrix(Obj)
    local S = Cfg.Scale
    SetEntityMatrix(Obj, F.x * S, F.y * S, F.z * S, R.x * S, R.y * S, R.z * S, U.x * S, U.y * S, U.z * S, P.x, P.y, P.z)
end

local function Create(Model, Pos, Rot)
    local Hash = joaat(Model)
    RequestModel(Hash)
    local Deadline = GetGameTimer() + 5000
    while not HasModelLoaded(Hash) and GetGameTimer() < Deadline do Wait(10) end
    local Obj = CreateObject(Hash, Pos.x, Pos.y, Pos.z, false, false, false)
    SetEntityCollision(Obj, false, false)
    FreezeEntityPosition(Obj, true)
    Place(Obj, Pos, Rot)
    SetModelAsNoLongerNeeded(Hash)
    return Obj
end

-- ── Spawning (the bank you're in) ──────────────────────────────────────────

local function Read(Id)
    if not DuiUp() or not DUI:ViewSurface(SurfaceId(Id), 'Stop reading') then
        local N = Notes[Id]
        FW.Functions.Notify(N and N.Content.text ~= '' and N.Content.text:gsub('%s*\n+%s*', ' / ') or 'The note is blank.', 'primary', 8000)
    end
end

local function Despawn(Id)
    local Obj = Spawned[Id]
    if not Obj then return end
    Spawned[Id] = nil
    Interact:RemoveInteractionByEntity(Obj)
    if DuiUp() then DUI:RemoveSurface(SurfaceId(Id)) end
    if DoesEntityExist(Obj) then DeleteEntity(Obj) end
end

local function Spawn(N)
    if Spawned[N.Id] then Despawn(N.Id) end
    local Obj = Create(N.Model, V3(N.Pos), V3(N.Rot))
    Spawned[N.Id] = Obj
    if DuiUp() then DUI:AddSurface(SurfaceId(N.Id), { Entity = Obj, Model = N.Model, Content = N.Content }) end
    Interact:AddLocalEntityInteraction({
        entity = Obj, distance = 3.0, interactDst = 1.5,
        options = {
            { label = 'Read note', action = function() CreateThread(function() Read(N.Id) end) end },
            { label = 'Edit note', canInteract = function() return LocalPlayer.state.stickyNoteAdmin == true end,
                action = function() ExecuteCommand('stickynotes ' .. N.Id) end },
        },
    })
end

-- Spawned = exactly the notes of the current bank (except the one being edited: its preview stands in for it).
local function Refresh()
    for Id in pairs(Spawned) do
        local N = Notes[Id]
        if not N or N.Bank ~= Current or (Menu and Menu.Work and Menu.Work.Id == Id) then Despawn(Id) end
    end
    for Id, N in pairs(Notes) do
        if N.Bank == Current and not Spawned[Id] and not (Menu and Menu.Work and Menu.Work.Id == Id) then Spawn(N) end
    end
end

local function BankAt(C)
    local Best, BestDist = nil, math.huge
    for Id, B in pairs(Banks) do
        local Dist = #(C - V3(B.Center))
        if Dist <= B.Radius and Dist < BestDist then Best, BestDist = Id, Dist end
    end
    return Best
end

CreateThread(function()
    TriggerServerEvent('fw-heists:Server:StickyNotes:Sync')
    while true do
        local Bank = BankAt(GetEntityCoords(PlayerPedId()))
        if Bank ~= Current then
            Current = Bank
            Refresh()
        end
        Wait(1000)
    end
end)

-- ── From the server ────────────────────────────────────────────────────────

local function NotesList()
    local List = {}
    for _, N in pairs(Notes) do List[#List + 1] = N end
    table.sort(List, function(A, B) return A.Updated > B.Updated end)
    return List
end

local function BanksList()
    local List = {}
    for _, B in pairs(Banks) do List[#List + 1] = B end
    table.sort(List, function(A, B) return A.Label < B.Label end)
    return List
end

RegisterNetEvent('fw-heists:Client:StickyNotes:All', function(List, BankList)
    Notes, Banks = {}, BankList or {}
    for _, N in pairs(List or {}) do Notes[N.Id] = N end
    Current = BankAt(GetEntityCoords(PlayerPedId()))
    for Id in pairs(Spawned) do Despawn(Id) end
    Refresh()
end)

RegisterNetEvent('fw-heists:Client:StickyNotes:Set', function(Id, N)
    local Old = Notes[Id]
    Notes[Id] = N
    if Menu then UI:SendUIMessage('StickyNotes', 'Note', { Id = Id, Note = N or false }) end
    if Spawned[Id] and N and Old and N.Bank == Old.Bank and N.Model == Old.Model then
        Place(Spawned[Id], V3(N.Pos), V3(N.Rot)) -- same prop, moved and / or new text
        if DuiUp() then DUI:SetSurfaceContent(SurfaceId(Id), N.Content) end
    elseif Spawned[Id] then
        Despawn(Id)
    end
    Refresh()
end)

RegisterNetEvent('fw-heists:Client:StickyNotes:Banks', function(List)
    Banks = List or {}
    Current = BankAt(GetEntityCoords(PlayerPedId()))
    Refresh()
    if Menu then UI:SendUIMessage('StickyNotes', 'Banks', BanksList()) end
end)

AddEventHandler('onClientResourceStart', function(Resource)
    if Resource ~= 'fw-dui' then return end
    for Id in pairs(Spawned) do Despawn(Id) end -- surfaces are gone with fw-dui: spawn them again
    Refresh()
end)

-- ── Menu: placement preview ────────────────────────────────────────────────

local function EndPreview()
    if not Menu then return end
    if Menu.Preview then
        if DuiUp() then DUI:RemoveSurface(SurfaceId('preview')) end
        if DoesEntityExist(Menu.Preview) then DeleteEntity(Menu.Preview) end
    end
    Menu.Preview, Menu.Work = nil, nil
    Refresh() -- the note being edited comes back
end

local function UpdatePreview()
    local W = Menu.Work
    if not Menu.Preview or not DoesEntityExist(Menu.Preview) or GetEntityModel(Menu.Preview) ~= joaat(W.Model) then
        if Menu.Preview then DeleteEntity(Menu.Preview) end
        Menu.Preview = Create(W.Model, V3(W.Pos), V3(W.Rot))
        if DuiUp() then DUI:AddSurface(SurfaceId('preview'), { Entity = Menu.Preview, Model = W.Model, Content = W.Raw }) end
    else
        Place(Menu.Preview, V3(W.Pos), V3(W.Rot))
    end
end

local function Plain(V) return { x = V.x, y = V.y, z = V.z } end

local function StartEdit(Id)
    EndPreview()
    local N = Id and Notes[Id]
    local C = GetEntityCoords(PlayerPedId())
    local Front = C + GetEntityForwardVector(PlayerPedId()) * 0.6
    Menu.Work = N and { Id = N.Id, Bank = N.Bank, Model = N.Model, Pos = Plain(N.Pos), Rot = Plain(N.Rot), Raw = N.Raw }
        or { Bank = Current or BankAt(C), Model = Cfg.Models[1], Pos = Plain(Front), Rot = { x = 0.0, y = 0.0, z = GetEntityHeading(PlayerPedId()) }, Raw = Cfg.Default }
    Refresh()
    UpdatePreview()
    return Menu.Work
end

-- Where the crosshair hits: position on the surface, the note lying flat on it (writing up = away from the camera
-- on desks, upright on walls / monitors / doors).
local function AimTransform()
    local Cam, Rot = GetFinalRenderedCamCoord(), GetFinalRenderedCamRot(2)
    local X, Z = math.rad(Rot.x), math.rad(Rot.z)
    local Dir = vector3(-math.sin(Z) * math.abs(math.cos(X)), math.cos(Z) * math.abs(math.cos(X)), math.sin(X))
    local To = Cam + Dir * 8.0
    local _, Hit, Pos, Normal = GetShapeTestResult(StartExpensiveSynchronousShapeTestLosProbe(Cam.x, Cam.y, Cam.z, To.x, To.y, To.z, 1 + 16, Menu.Preview or PlayerPedId(), 0))
    if Hit ~= 1 or #Normal < 0.5 then return end

    local Up = Normal / #Normal
    local Fwd
    if math.abs(Up.z) > 0.7 then -- desk / floor: text top away from the camera
        Fwd = vector3(Dir.x, Dir.y, 0.0)
    else                         -- wall: text top up
        Fwd = vector3(0.0, 0.0, 1.0) - Up * Up.z
    end
    Fwd = Fwd / math.max(#Fwd, 0.0001)
    local Right = vector3(Fwd.y * Up.z - Fwd.z * Up.y, Fwd.z * Up.x - Fwd.x * Up.z, Fwd.x * Up.y - Fwd.y * Up.x)

    -- Rotation from that basis: let the game work out the angles on the preview prop.
    local P = Pos + Up * 0.002
    SetEntityMatrix(Menu.Preview, Fwd.x, Fwd.y, Fwd.z, Right.x, Right.y, Right.z, Up.x, Up.y, Up.z, P.x, P.y, P.z)
    local R = GetEntityRotation(Menu.Preview, 2)
    return Plain(P), { x = R.x, y = R.y, z = R.z }
end

-- ── Menu ───────────────────────────────────────────────────────────────────

local function CloseMenu()
    if not Menu then return end
    EndPreview()
    Menu = nil
    UI:SetUIFocus(false, false)
    UI:SetNuiFocusKeepInput(false)
    UI:SendUIMessage('StickyNotes', 'SetVisibility', { Visible = false })
end

-- While open: hold right mouse to look around, the selected note gets a marker, the preview its axes.
local function MenuLoop()
    while Menu do
        DisableAllControlActions(0)
        if IsDisabledControlPressed(0, 25) then
            EnableControlAction(0, 1, true)
            EnableControlAction(0, 2, true)
        end
        local Sel = Menu.Selected and Spawned[Menu.Selected]
        if Sel and DoesEntityExist(Sel) then
            local P = GetEntityCoords(Sel)
            DrawMarker(2, P.x, P.y, P.z + 0.12, 0, 0, 0, 180.0, 0, 0, 0.05, 0.05, 0.05, 34, 165, 75, 220, true, false, 2, false, nil, nil, false)
        end
        if Menu.Preview and DoesEntityExist(Menu.Preview) then
            local F, R, U, P = GetEntityMatrix(Menu.Preview)
            local function Axis(V, Cr, Cg, Cb) local E = P + V / #V * 0.08 DrawLine(P.x, P.y, P.z, E.x, E.y, E.z, Cr, Cg, Cb, 255) end
            Axis(R, 255, 60, 60) Axis(F, 60, 255, 60) Axis(U, 60, 140, 255)
        end
        Wait(0)
    end
end

RegisterCommand('stickynotes', function(_, Args)
    if Menu then return end
    local Data = FW.SendCallback('fw-heists:Server:StickyNotes:Open')
    if not Data then return FW.Functions.Notify('Only admins can manage sticky notes.', 'error') end
    Menu = {}
    LocalPlayer.state:set('stickyNoteAdmin', true, false)
    local Edit = tonumber(Args[1]) and Notes[tonumber(Args[1])] and StartEdit(tonumber(Args[1])) or nil

    UI:SendUIMessage('StickyNotes', 'SetVisibility', {
        Visible = true, Resource = GetCurrentResourceName(), Notes = NotesList(), Banks = BanksList(), Models = Data.Models,
        Default = Data.Default, MaxLength = Data.MaxLength, Current = Current, Work = Edit, Tab = Edit and 'Text' or 'Overview',
    })
    UI:SetUIFocus(true, true)
    UI:SetNuiFocusKeepInput(true)
    CreateThread(MenuLoop)
end, false)

-- Admins see "Edit note" on notes: asked once, the menu sets it too.
CreateThread(function()
    Wait(5000)
    LocalPlayer.state:set('stickyNoteAdmin', FW.SendCallback('fw-heists:Server:StickyNotes:IsAdmin') == true, false)
end)

local function On(Name, Fn)
    RegisterNUICallback('StickyNotes/' .. Name, function(Data, Cb)
        if not Menu then return Cb({}) end
        Cb(Fn(Data or {}) or {})
    end)
end

On('Close', CloseMenu)
On('Typing', function(Data) UI:SetNuiFocusKeepInput(not Data.On) end) -- typing in a field: keys only to the menu
On('Select', function(Data) Menu.Selected = tonumber(Data.Id) end)
On('Goto', function(Data)
    local N = Notes[tonumber(Data.Id)]
    if not N then return end
    local P = V3(N.Pos)
    SetEntityCoords(PlayerPedId(), P.x, P.y - 0.8, P.z - 0.5, false, false, false, false)
    Menu.Selected = N.Id
end)

On('Edit', function(Data) return { Work = StartEdit(tonumber(Data.Id)) } end)
On('Cancel', function() EndPreview() end)

-- Placement / text changes from the menu: shown on the preview right away, nothing saved yet.
On('Update', function(Data)
    local W = Menu.Work
    if not W or type(Data.Work) ~= 'table' then return end
    local New = Data.Work
    W.Bank, W.Model = New.Bank, New.Model or W.Model
    W.Pos, W.Rot = New.Pos or W.Pos, New.Rot or W.Rot
    if New.Raw then
        W.Raw = New.Raw
        if DuiUp() then DUI:SetSurfaceContent(SurfaceId('preview'), W.Raw) end
    end
    UpdatePreview()
end)

On('Aim', function()
    if not Menu.Work or not Menu.Preview then return end
    local Pos, Rot = AimTransform()
    if not Pos then
        UpdatePreview()
        return { Error = 'Aim at a surface first (hold right mouse to look around)' }
    end
    Menu.Work.Pos, Menu.Work.Rot = Pos, Rot
    UpdatePreview()
    return { Work = Menu.Work }
end)

On('Save', function()
    local W = Menu.Work
    if not W then return end
    local Result = FW.SendCallback('fw-heists:Server:StickyNotes:Save', { Id = W.Id, Bank = W.Bank, Model = W.Model, Pos = W.Pos, Rot = W.Rot, Content = W.Raw })
    if Result and Result.Ok then EndPreview() end
    return Result or { Error = 'No answer from the server' }
end)

On('Delete', function(Data)
    local Id = tonumber(Data.Id)
    if Menu.Work and Menu.Work.Id == Id then EndPreview() end
    return FW.SendCallback('fw-heists:Server:StickyNotes:Delete', Id)
end)

On('AddBank', function(Data) return FW.SendCallback('fw-heists:Server:StickyNotes:AddBank', Data.Label, Data.Radius) end)
On('DeleteBank', function(Data) return FW.SendCallback('fw-heists:Server:StickyNotes:DeleteBank', Data.Id) end)

AddEventHandler('onResourceStop', function(Resource)
    if Resource ~= GetCurrentResourceName() then return end
    CloseMenu()
    for Id in pairs(Spawned) do Despawn(Id) end
end)
