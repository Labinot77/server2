-- Keypads next to an advanced bank's vault + security door (Advanced.Doors[x].Panel): the bank interior's own keypads with
-- a DUI display (html/fleeca/keypad.html). The code worked out from the terminal is typed on the keyboard: digits, Backspace, Enter.
local DUI = exports['fw-dui']
local SCREEN, MODEL, MAX = 'fleeca_keypad', Config.FleecaAdvanced.Models.Panel, 6
local Url = ('nui://%s/html/fleeca/keypad.html'):format(GetCurrentResourceName())
local Pad = nil -- keypad in use: { Id, Door, Label, Code, Busy }

local function Push(Status)
    DUI:Send(SCREEN, 'state', { label = Pad.Label, code = Pad.Code, status = Status or 'idle' })
end

-- Keypads nobody uses share one page: the countdown of the vault door (opens / closes), or the locked screen.
function ShowKeypadTimer(Id)
    local V = FleecaVault[Id]
    local Left = V and (V.Opens or V.Closes)
    DUI:SendIdle(SCREEN, MODEL, 'state', Left and { label = 'Vault door', status = V.Opens and 'timer' or 'closing', left = Left } or {})
end

AddEventHandler('fw-dui:Client:Idle', function(Name)
    local Id = Name == SCREEN and GetCurrentFleeca()
    if not Id or not Config.Fleeca[Id].Advanced then return end
    FleecaAdvRefresh(Id) -- the page is new: the time left has to be exact
    ShowKeypadTimer(Id)
end)

local function Close()
    if not Pad then return end
    Pad = nil
    DUI:StopFocus()
    DUI:Release(SCREEN)
end

-- The keypads are static parts of the interior: fw-dui keeps a transparent copy at each Panel (Static) to draw on.
local function PanelAt(P)
    local Obj = GetClosestObjectOfType(P.x, P.y, P.z, 0.35, joaat(MODEL), false, false, false)
    return Obj ~= 0 and Obj or nil
end

local function Open(Id, Door)
    local D = Config.Fleeca[Id].Advanced.Doors[Door]
    local Obj = PanelAt(D.Panel)
    if Pad or not Obj then return end
    Pad = { Id = Id, Door = Door, Label = D.Label, Code = '' }
    TaskTurnPedToFaceEntity(PlayerPedId(), Obj, 500)
    local Shown, Reason = DUI:Show(SCREEN, Obj)
    if not Shown then
        Pad = nil
        return FW.Functions.Notify(Reason == 'busy' and 'Someone is already using this keypad.' or 'The keypad does not respond.', 'error')
    end
    Push()
    DUI:Focus(SCREEN, {}) -- keyboard only, no cursor
end

local function Submit()
    local P = Pad
    P.Busy = true
    local Ok = FW.SendCallback('fw-heists:Server:FleecaAdv:Panel', P.Id, P.Door, P.Code)
    if Pad == P then
        P.Code = ''
        Push(Ok and 'granted' or 'denied')
    end
    PlaySoundFrontend(-1, Ok and 'Hack_Success' or 'Hack_Failed', 'DLC_HEIST_BIOLAB_PREP_HACKING_SOUNDS', true)
    if Ok then FleecaAdvRefresh(P.Id) end -- prompt gone right away
    if Ok and FleecaVault[P.Id].Opens then FW.Functions.Notify('Code accepted. The time lock is counting down on the keypad.', 'success') end
    Wait(1200)
    P.Busy = false
    if Pad ~= P then return end
    if Ok then Close() else Push() end
end

AddEventHandler('fw-dui:Client:Key', function(Name, Key)
    if Name ~= SCREEN or not Pad or Pad.Busy then return end
    if Key == 'Enter' then
        if #Pad.Code > 0 then CreateThread(Submit) end
        return
    elseif Key == 'Backspace' then
        Pad.Code = Pad.Code:sub(1, -2)
    elseif Key:match('^%d$') and #Pad.Code < MAX then
        Pad.Code = Pad.Code .. Key
    else
        return
    end
    PlaySoundFrontend(-1, 'PIN_BUTTON', 'ATM_SOUNDS', true)
    Push()
end)

AddEventHandler('fw-dui:Client:Closed', function(Name)
    if Name == SCREEN then Close() end
end)

-- ── Setup ──────────────────────────────────────────────────────────────────

local Panels = {} -- every Advanced.Doors[x].Panel
local function RegisterScreen()
    DUI:RegisterScreen(SCREEN, { Url = Url, Models = { MODEL }, Mirror = true, Static = Panels })
end

AddEventHandler('onClientResourceStart', function(Resource)
    if Resource == 'fw-dui' then RegisterScreen() end
end)

CreateThread(function()
    for Id, Bank in ipairs(Config.Fleeca) do
        for Door, D in ipairs(Bank.Advanced and Bank.Advanced.Doors or {}) do
            local P, H = D.Panel, math.rad(D.Panel.w)
            Panels[#Panels + 1] = P
            exports.interact:AddInteraction({
                name = ('fleeca_keypad_%d_%d'):format(Id, Door), distance = 3.0, interactDst = 1.3,
                coords = vec3(P.x + math.sin(H) * 0.08, P.y - math.cos(H) * 0.08, P.z + 0.11), -- in front of its display
                options = { { label = 'Enter code',
                    canInteract = function() -- branch offline, doors in order
                        local V = not Pad and FleecaVault[Id]
                        return V and V.Offline and not V.Opens and not V.Doors[Door] and (Door == 1 or V.Doors[Door - 1]) or false
                    end,
                    action = function() CreateThread(function() Open(Id, Door) end) end } },
            })
        end
    end
    if GetResourceState('fw-dui') == 'started' then RegisterScreen() end
end)

-- /fleecatest panels: is there a keypad to draw on at every Panel? (server/sv_fleeca_test.lua)
RegisterNetEvent('fw-heists:Client:FleecaTest:Panels', function(Id)
    local Lines = {}
    for Door, D in ipairs(Config.Fleeca[Id].Advanced.Doors) do
        Lines[Door] = ('%s: keypad %s (%.1fm away)'):format(D.Label, PanelAt(D.Panel) and 'found' or 'NOT FOUND', #(GetEntityCoords(PlayerPedId()) - D.Panel.xyz))
        print('[fleecatest] ' .. Lines[Door])
    end
    FW.Functions.Notify(table.concat(Lines, ' | '), 'primary', 6000)
end)
