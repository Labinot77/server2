-- Drill minigame (html/js/drill.js runs the game, this side only reacts).
-- exports['fw-minigames']:StartDrillMinigame({
--     Speed = 1.0, Drain = 1.0, Wear = 1.0,  -- multipliers: drilling speed, lubricant/coolant use, wear of the bit
--     Entity = Drill,                        -- the drill prop: sound, debris and smoke come from it (default: sound from the player)
-- }) -> true when the lock is drilled out, false when the bit broke or the player stopped
local Sounds = 'DLC_HEIST_FLEECA_SOUNDSET'
local AudioBanks = { 'DLC_MPHEIST\\HEIST_FLEECA_DRILL', 'DLC_MPHEIST\\HEIST_FLEECA_DRILL_2' }
local Hints = { { 'SPACE', 'Hold to drill' }, { 'Q', 'Refill lubricant' }, { 'E', 'Refill coolant' }, { 'ESC', 'Stop' } }
local Ptfx = { Dict = 'fm_mission_controler', Debris = 'scr_drill_debris', Smoke = 'scr_drill_overheat' }
local Game -- { Result = promise, Entity, SoundId, Fx = { [Name] = handle } }

-- Debris / smoke at the tip of the drill, for everyone
local function SetFx(Name, Power)
    local Fx = Game.Fx[Name]
    if Fx and not Power then
        StopParticleFxLooped(Fx, false)
        Game.Fx[Name] = nil
    elseif Power and Game.Prop then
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
    StopSound(Ended.SoundId)
    ReleaseSoundId(Ended.SoundId)
    for _, Bank in ipairs(AudioBanks) do ReleaseNamedScriptAudioBank(Bank) end
    RemoveNamedPtfxAsset(Ptfx.Dict)
    Ended.Result:resolve(Success)
end

local function LoadEffects()
    local Timeout = GetGameTimer() + 2000
    RequestNamedPtfxAsset(Ptfx.Dict)
    for _, Bank in ipairs(AudioBanks) do
        while not RequestScriptAudioBank(Bank, false, -1) and GetGameTimer() < Timeout do Wait(50) end
    end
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
    local This = { Result = promise.new(), Entity = Options.Entity or PlayerPedId(), Prop = Options.Entity ~= nil, SoundId = GetSoundId(), Fx = {} }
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
    if Data.Drilling ~= Game.Drilling then
        Game.Drilling = Data.Drilling
        if Data.Drilling then PlaySoundFromEntity(Game.SoundId, 'Drill', Game.Entity, Sounds, true, 0) else StopSound(Game.SoundId) end
    end
    if Data.Drilling then SetVariableOnSound(Game.SoundId, 'DrillState', Data.Pin and 1.0 or 0.5) end
    SetFx(Ptfx.Debris, Data.Drilling and (Data.Pin and 1.0 or 0.6) or nil)
    SetFx(Ptfx.Smoke, Data.Hot and 1.0 or nil)
end)

RegisterNUICallback('Minigames/Drill/Pin', function(_, Cb)
    Cb('ok')
    PlaySoundFrontend(-1, 'Drill_Pin_Break', Sounds, true)
end)

RegisterNUICallback('Minigames/Drill/Finish', function(Data, Cb)
    Cb('ok')
    if Data.Broken then PlaySoundFrontend(-1, 'Drill_Jam', Sounds, true) end
    Finish(Data.Success)
end)

AddEventHandler('onResourceStop', function(Resource)
    if Resource == GetCurrentResourceName() then Finish(false) end
end)
