-- Drill minigame (html/js/drill.js runs the game, this side only reacts).
-- exports['fw-minigames']:StartDrillMinigame({
--     Speed = 1.0, Drain = 1.0, Wear = 1.0,  -- multipliers: drilling speed, lubricant/coolant use, wear of the bit
--     Entity = Drill,                        -- the drill prop: debris and smoke come from it
-- }) -> true when the lock is drilled out, false when the bit broke or the player stopped
local SoundRange = 15.0 -- how far other players hear the drill (loudness: html/js/drill-sound.js)
local Hints = { { 'SPACE', 'Hold to drill' }, { 'Q', 'Refill lubricant' }, { 'E', 'Refill coolant' }, { 'ESC', 'Stop' } }
local Ptfx = { Dict = 'fm_mission_controler', Debris = 'scr_drill_debris', Smoke = 'scr_drill_overheat' }
local Game -- { Result = promise, Entity, Fx = { [Name] = handle } }

-- Debris / smoke at the tip of the drill, for everyone
local function SetFx(Name, Power)
    local Fx = Game.Fx[Name]
    if Fx and not Power then
        StopParticleFxLooped(Fx, false)
        Game.Fx[Name] = nil
    elseif Power and Game.Entity then
        if not Fx then
            UseParticleFxAsset(Ptfx.Dict)
            Fx = StartNetworkedParticleFxLoopedOnEntity(Name, Game.Entity, 0.0, -0.55, 0.01, 90.0, 90.0, 90.0, 0.8, false, false, false)
            Game.Fx[Name] = Fx
        end
        SetParticleFxLoopedEvolution(Fx, 'power', Power, false)
    end
end

local function Finish(Success)
    if not Game then return end
    for Name in pairs(Game.Fx) do SetFx(Name) end
    local Ended = Game
    Game = nil
    SetNuiFocus(false, false)
    SetNuiFocusKeepInput(false)
    LocalPlayer.state:set('keybindsBlocked', false, false)
    exports.interact:Disable(false)
    SendNUIMessage({ action = 'StopDrillMinigame' })
    exports['fw-ui']:HideKeyHints()
    LocalPlayer.state:set('drilling', false, true)
    RemoveNamedPtfxAsset(Ptfx.Dict)
    Ended.Result:resolve(Success)
end

local function LoadEffects()
    local Timeout = GetGameTimer() + 2000
    RequestNamedPtfxAsset(Ptfx.Dict)
    while not HasNamedPtfxAssetLoaded(Ptfx.Dict) and GetGameTimer() < Timeout do Wait(50) end
end

-- The camera stays free: the game keeps the mouse, every other control is off
local Allowed = { 0, 1, 2, 249 } -- switch view, look around, push to talk
local function BlockControls()
    DisableAllControlActions(0)
    for _, Control in ipairs(Allowed) do EnableControlAction(0, Control, true) end
end

function StartDrillMinigame(Options)
    if Game then return false end
    Options = Options or {}
    local This = { Result = promise.new(), Entity = Options.Entity, Fx = {} }
    Game = This
    LoadEffects()

    SetNuiFocus(true, false)
    SetNuiFocusKeepInput(true)
    LocalPlayer.state:set('keybindsBlocked', true, false)
    exports.interact:Disable(true)
    SendNUIMessage({ action = 'StartDrillMinigame', Speed = Options.Speed, Drain = Options.Drain, Wear = Options.Wear })
    exports['fw-ui']:ShowKeyHints(Hints)

    CreateThread(function()
        while Game == This do
            if IsEntityDead(PlayerPedId()) then Finish(false) end
            BlockControls()
            Wait(0)
        end
        local Ends = GetGameTimer() + 500
        while GetGameTimer() < Ends do -- the ESC that stopped the game must not open the pause menu
            BlockControls()
            Wait(0)
        end
    end)

    return Citizen.Await(This.Result)
end
exports('StartDrillMinigame', StartDrillMinigame)

-- { Drilling, Pin = drilling through a pin, Hot = low on lubricant or coolant }
RegisterNUICallback('Minigames/Drill/State', function(Data, Cb)
    Cb('ok')
    if not Game then return end
    LocalPlayer.state:set('drilling', Data.Drilling and (Data.Pin and 'pin' or 'drill'), true)
    SetFx(Ptfx.Debris, Data.Drilling and (Data.Pin and 1.0 or 0.6) or nil)
    SetFx(Ptfx.Smoke, Data.Hot and 1.0 or nil)
end)

RegisterNUICallback('Minigames/Drill/Finish', function(Data, Cb)
    Cb('ok')
    Finish(Data.Success)
end)

-- Drill sound of the players around you (your own: js/drill.js), from their 'drilling' state ('drill' | 'pin' | false). Only runs while someone drills.
local Drilling = {} -- [Player] = state

local function SendSound(Player)
    local State, Ped = Drilling[Player], GetPlayerPed(Player)
    local Dist = #(GetEntityCoords(Ped) - GetEntityCoords(PlayerPedId()))
    if Ped == 0 or not NetworkIsPlayerActive(Player) or Dist > SoundRange then State = false end
    SendNUIMessage({ action = 'DrillSound', Player = Player, State = State, Volume = (1.0 - math.min(Dist / SoundRange, 1.0)) ^ 2 })
end

AddStateBagChangeHandler('drilling', nil, function(Bag, _, State)
    local Player = GetPlayerFromStateBagName(Bag)
    if Player == PlayerId() or Bag ~= ('player:%d'):format(GetPlayerServerId(Player)) then return end -- yourself, or not around
    local Running = next(Drilling) ~= nil
    Drilling[Player] = State or nil
    SendSound(Player)
    if Running or not State then return end
    CreateThread(function()
        while next(Drilling) do
            Wait(200)
            for Id in pairs(Drilling) do
                SendSound(Id) -- distance changes
                if not NetworkIsPlayerActive(Id) then Drilling[Id] = nil end
            end
        end
    end)
end)

AddEventHandler('onResourceStop', function(Resource)
    if Resource == GetCurrentResourceName() then Finish(false) end
end)
