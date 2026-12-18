local TABLET_DICT, TABLET_ANIM = 'amb@code_human_in_bus_passenger_idles@female@tablet@base', 'base'
local SOUNDSET = 'HUD_FRONTEND_DEFAULT_SOUNDSET'
local SOUNDS = {
    nav = 'NAV_UP_DOWN', sweep = 'NAV_LEFT_RIGHT', tab = 'NAV_LEFT_RIGHT', select = 'SELECT', back = 'BACK', cancel = 'CANCEL', close = 'BACK', open = 'SELECT',
    toggleOn = 'SELECT', toggleOff = 'CANCEL', error = 'ERROR', save = 'SELECT',
}

local function ui(kind, payload)
    SendNUIMessage({ type = kind, _argsJson = json.encode({ payload == nil and false or payload }) })
end

local function stopTablet()
    exports['fw-assets']:RemoveProp()
    StopAnimTask(PlayerPedId(), TABLET_DICT, TABLET_ANIM, 1.0)
end

local function close()
    if not MdwOpen then return end
    MdwOpen = false
    SetNuiFocus(false, false)
    stopTablet()
    exports['fw-hud']:SetHudVisibleState(true)
    ui('mdw:close')
end

-- Opens the MDW. Public terminals (city hall) only show the public DOJ pages.
local function open(public, page)
    if MdwOpen or IsPauseMenuActive() or IsEntityDead(PlayerPedId()) then return end
    if not FW.SendCallback('fw-mdw:Server:CanOpen', public == true) then
        return FW.Functions.Notify('Je hebt geen toegang tot de MDW.', 'error')
    end
    MdwOpen = true
    exports['fw-assets']:AddProp('Tablet')
    exports['fw-assets']:RequestAnimationDict(TABLET_DICT)
    if not IsPedInAnyVehicle(PlayerPedId(), false) then
        TaskPlayAnim(PlayerPedId(), TABLET_DICT, TABLET_ANIM, 3.0, 3.0, -1, 49, 0, false, false, false)
    end
    SetNuiFocus(true, true)
    ui('mdw:open', page or (public and { page = 'legislation' }) or nil)
end

FW.AddKeybind('openMDW', 'Hulpdiensten', 'MDW Openen', '', function(IsPressed)
    if IsPressed and LoggedIn then open(false) end
end)

-- Kept for existing callers: (IsPublic, Job). The job argument is no longer needed.
RegisterNetEvent('fw-mdw:Client:OpenMDW')
AddEventHandler('fw-mdw:Client:OpenMDW', function(IsPublic)
    open(IsPublic == true)
end)

RegisterNetEvent('FW:Client:OnPlayerUnload')
AddEventHandler('FW:Client:OnPlayerUnload', close)

exports('OpenMdw', function(page) open(false, page) end)
exports('CloseMdw', close)
exports('IsMdwOpen', function() return MdwOpen end)

RegisterNUICallback('close', function(_, cb)
    cb(true)
    close()
end)

RegisterNUICallback('loaded', function(_, cb) cb({}) end)

RegisterNUICallback('mdw:sound', function(data, cb)
    cb({})
    local sound = SOUNDS[type(data) == 'table' and data.name or '']
    if sound then PlaySoundFrontend(-1, sound, SOUNDSET, true) end
end)

-- Every other UI request goes to the server, which checks the caller's MDW permissions.
local SERVER = {
    'session', 'dashboard', 'history:list', 'history:add',
    'announcements:list', 'announcements:create', 'announcements:delete',
    'citizens:list', 'citizens:get', 'citizens:save',
    'staff:list', 'staff:get', 'staff:save',
    'ranks:list', 'ranks:save', 'ranks:delete',
    'training:list', 'training:save', 'training:delete',
    'records:list', 'records:get', 'records:save', 'records:delete', 'records:share', 'records:shared',
    'charges:list', 'charges:save', 'charges:delete',
    'warrants:list', 'warrants:void', 'warrants:extend',
    'bolos:list', 'bolos:save', 'bolos:toggle', 'bolos:delete',
    'calendar:list', 'calendar:save', 'calendar:delete',
    'vehicles:list', 'vehicles:get', 'vehicles:save',
    'gallery:list', 'gallery:add', 'gallery:caption', 'gallery:delete',
    'evidence:list', 'evidence:save', 'evidence:move', 'evidence:delete',
    'search:people', 'search:records', 'justice:process',
}

for _, name in ipairs(SERVER) do
    RegisterNUICallback(name, function(data, cb)
        cb(FW.SendCallback('fw-mdw:Server:' .. name, type(data) == 'table' and data or {}) or {})
    end)
end

CreateThread(function()
    while true do
        if MdwOpen then
            DisableControlAction(0, 1, true)
            DisableControlAction(0, 2, true)
            DisableControlAction(0, 24, true)
            DisableControlAction(0, 25, true)
            DisableControlAction(0, 200, true)
            if IsEntityDead(PlayerPedId()) then close() end
            Wait(0)
        else
            Wait(500)
        end
    end
end)

AddEventHandler('onResourceStop', function(resource)
    if resource ~= GetCurrentResourceName() or not MdwOpen then return end
    SetNuiFocus(false, false)
    stopTablet()
end)
