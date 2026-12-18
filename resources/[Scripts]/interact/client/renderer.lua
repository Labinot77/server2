local interactions = require 'client.api'
local utils = require 'client.helpers'
local settings = require 'config.settings'
local CURRENT_SELECTION = 1
local CURRENT_OPTION = 0

-- CACHE
local Wait = Wait
local IsControlJustPressed = IsControlJustPressed
local IsNuiFocused = IsNuiFocused
local IsPedDeadOrDying = IsPedDeadOrDying
local IsPedCuffed = IsPedCuffed

local IsDisabledControlJustPressed = IsDisabledControlJustPressed
local DisableControlAction = DisableControlAction

local visibleOptions = {}

-- Arrow keys + mouse wheel. 241/242 are the raw cursor scroll inputs, 14/15/16/17 the weapon-wheel ones.
local scrollUpControls = { 172, 241, 15, 17 }   -- arrow up, scroll up
local scrollDownControls = { 173, 242, 14, 16 } -- arrow down, scroll down
local weaponScrollControls = { 14, 15, 16, 17, 99, 100, 261, 262 }

-- Disabled controls never report through IsControlJustPressed, so check both.
local function controlPressed(controls)
    for i = 1, #controls do
        local control = controls[i]
        if IsControlJustPressed(0, control) or IsDisabledControlJustPressed(0, control) then
            return true
        end
    end
    return false
end

-- Collects the options whose canInteract passes into visibleOptions and returns how many there are.
local function getVisibleOptions(interaction)
    table.wipe(visibleOptions)
    local amount = 0
    local options = interaction.options
    for i = 1, #options do
        local option = options[i]
        local ok = option ~= nil
        if ok and option.canInteract then
            ok = false
            pcall(function() ok = option.canInteract(interaction.entity, interaction.coords, option.args) end)
        end
        if ok then
            amount += 1
            visibleOptions[amount] = option
        end
    end
    return amount
end

-- Several options: shown in fw-menu (radial) instead of a scroll list. The menu gets a snapshot of this point's
-- options; picking one re-checks its canInteract, then runs it exactly like E would.
local menuLabel = { { label = settings.Prompt.menuLabel or 'Options' } }
local menu = nil -- { interaction, options }

local function useMenu()
    return GetResourceState('fw-menu') == 'started'
end

local triggerOption

local function openMenu(interaction)
    local options, items = {}, {}
    for i = 1, #visibleOptions do
        local option = visibleOptions[i]
        options[i] = option
        items[i] = { Title = option.label or '', Icon = option.icon, Event = 'interact:client:menuOption', Parameters = i }
    end
    menu = { interaction = interaction, options = options }
    if not exports['fw-menu']:OpenCustom(items) then menu = nil end
end

AddEventHandler('interact:client:menuOption', function(index)
    local m = menu
    menu = nil
    local option = m and m.options[tonumber(index) or 0]
    if not option then return end
    local ok = true
    if option.canInteract then
        ok = false
        pcall(function() ok = option.canInteract(m.interaction.entity, m.interaction.coords, option.args) end)
    end
    if ok then triggerOption(m.interaction, option) end
end)

function triggerOption(interaction, option)
    if option.action then
        pcall(function() option.action(interaction.entity, interaction.coords, option.args) end)
    elseif option.serverEvent then
        TriggerServerEvent(option.serverEvent, option.args)
    elseif option.event then
        TriggerEvent(option.event, option)
    end
end

local nearby = {}
local screenCoords, screenCount = {}, 0
local hoverRadius = settings.Prompt.hoverRadius
local GetAspectRatio = GetAspectRatio
local math_sqrt = math.sqrt

local function CreateInteractions()
    local aspect = GetAspectRatio(false)
    local active, activeCoords, activeAmount, activeIndex
    local bestDist = hoverRadius
    screenCount = 0

    -- Pass 1: find every on-screen point and pick the in-range one closest to the crosshair.
    for i = 1, #nearby do
        local interaction = nearby[i]
        local coords = interaction.coords or utils.getCoordsFromInteract(interaction)
        local onScreen, sx, sy = GetScreenCoordFromWorldCoord(coords.x, coords.y, coords.z)

        if onScreen and not interaction.blocked then
            local amount = getVisibleOptions(interaction)

            if amount > 0 then
                screenCount += 1
                screenCoords[screenCount] = coords

                if interaction.curDist <= interaction.interactDst then
                    local dx, dy = (sx - 0.5) * aspect, sy - 0.5
                    local dist = math_sqrt(dx * dx + dy * dy)
                    if dist < bestDist then
                        bestDist = dist
                        active, activeCoords, activeAmount, activeIndex = interaction, coords, amount, screenCount
                    end
                end
            end
        end
    end

    if screenCount == 0 then
        CURRENT_OPTION = 0
        return
    end

    -- Pass 2: dots for everything except the hovered point, which gets the prompt instead.
    for i = 1, screenCount do
        if i ~= activeIndex then
            utils.drawDot(screenCoords[i])
        end
    end

    if settings.Prompt.crosshair then
        utils.drawCrosshair()
    end

    if not active then
        CURRENT_OPTION = 0
        return
    end

    -- Rebuild the option list for the hovered point (pass 1 overwrote it while scanning).
    getVisibleOptions(active)

    -- Bone and model interactions have no id, so fall back to the entity.
    local key = active.id or active.entity
    if key ~= CURRENT_OPTION then
        CURRENT_OPTION = key
        CURRENT_SELECTION = 1
    end

    if CURRENT_SELECTION > activeAmount then
        CURRENT_SELECTION = activeAmount
    end

    if activeAmount > 1 and useMenu() then
        utils.drawPrompt(activeCoords, menuLabel, 1)
        if IsControlJustPressed(0, 38) then openMenu(active) end
        return
    end

    if activeAmount > 1 then -- fw-menu not running: the old scroll list
        -- Stop the mouse wheel from cycling weapons while it scrolls the options.
        for i = 1, #weaponScrollControls do
            DisableControlAction(0, weaponScrollControls[i], true)
        end

        if CURRENT_SELECTION > 1 and controlPressed(scrollUpControls) then
            CURRENT_SELECTION -= 1
        elseif CURRENT_SELECTION < activeAmount and controlPressed(scrollDownControls) then
            CURRENT_SELECTION += 1
        end
    end

    utils.drawPrompt(activeCoords, visibleOptions, CURRENT_SELECTION)

    if IsControlJustPressed(0, 38) then
        triggerOption(active, visibleOptions[CURRENT_SELECTION])
    end
end

local function isDisabled()
    if LocalPlayer.state.interactionsDisabled then
        return true
    end

    if settings.Disable.onDeath and (IsPedDeadOrDying(cache.ped) or LocalPlayer.state.isDead) then
        return true
    end

    if settings.Disable.onNuiFocus and IsNuiFocused() then
        return true
    end

    if settings.Disable.onVehicle and cache.vehicle then
        return true
    end

    if settings.Disable.onHandCuff and IsPedCuffed(cache.ped) then
        return true
    end

    return false
end

-- Fast thread
CreateThread(function ()
    lib.requestStreamedTextureDict('interact_txd')
    while true do
        local wait = 500
        if next(nearby) and not isDisabled() then
            wait = 0
            CreateInteractions()
        end
        Wait(wait)
    end
end)

-- Line of sight (ox_lib lib.raycast): a point is blocked when the ray from the camera hits the world / an object
-- (closed door) before it. Hitting the interaction's own entity counts as visible. Yields a frame per ray.
local los = settings.LineOfSight
local GetFinalRenderedCamCoord = GetFinalRenderedCamCoord

local function updateLineOfSight()
    if not los.enabled then return end
    local list, cam = nearby, GetFinalRenderedCamCoord()
    for i = 1, #list do
        local interaction = list[i]
        local coords = interaction.coords or utils.getCoordsFromInteract(interaction)
        local hit, entityHit, endCoords = lib.raycast.fromCoords(cam, coords, 1 | 16, 4)
        interaction.blocked = (hit == true or hit == 1) and entityHit ~= interaction.entity and #(endCoords - coords) > los.tolerance
    end
end

CreateThread(function()
    while true do
        if next(nearby) then updateLineOfSight() end
        Wait(los.interval)
    end
end)

-- Slow checker thread
CreateThread(function()
    while true do
        nearby = interactions.getNearbyInteractions()
        updateLineOfSight() -- check fresh entries right away
        Wait(500)
    end
end)