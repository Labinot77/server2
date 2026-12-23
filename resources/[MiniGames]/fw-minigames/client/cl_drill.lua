-- Drill minigame (html/js/drill.js runs the game, this side only reacts).
-- exports['fw-minigames']:StartDrillMinigame({
--     Speed = 1.0, Drain = 1.0, Wear = 1.0,  -- multipliers: drilling speed, lubricant/coolant use, wear of the bit
--     Entity = Drill,                        -- plays the drill sound for everyone nearby (default: the player)
--     OnDrill = function(Drilling) end,      -- the player starts/stops drilling
-- }) -> true when the lock is drilled out, false when the bit broke or the player stopped
local Sounds = 'DLC_HEIST_FLEECA_SOUNDSET'
local AudioBanks = { Sounds, 'DLC_MPHEIST\\HEIST_FLEECA_DRILL', 'DLC_MPHEIST\\HEIST_FLEECA_DRILL_2' }
local Hints = { { 'SPACE', 'Hold to drill' }, { 'Q', 'Refill lubricant' }, { 'E', 'Refill coolant' }, { 'ESC', 'Stop' } }
local Game -- { Result = promise, Options, SoundId }

local function Finish(Success)
    if not Game then return end
    local Ended = Game
    Game = nil
    SetNuiFocus(false, false)
    SendNUIMessage({ action = 'StopDrillMinigame' })
    exports['fw-ui']:HideKeyHints()
    StopSound(Ended.SoundId)
    ReleaseSoundId(Ended.SoundId)
    for _, Bank in ipairs(AudioBanks) do ReleaseNamedScriptAudioBank(Bank) end
    Ended.Result:resolve(Success)
end

local function LoadAudio()
    local Timeout = GetGameTimer() + 2000
    for _, Bank in ipairs(AudioBanks) do
        while not RequestScriptAudioBank(Bank, false, -1) and GetGameTimer() < Timeout do Wait(50) end
    end
end

function StartDrillMinigame(Options)
    if Game then return false end
    Options = Options or {}
    local This = { Result = promise.new(), Options = Options, SoundId = GetSoundId() }
    Game = This
    LoadAudio()

    SetNuiFocus(true, false)
    SendNUIMessage({ action = 'StartDrillMinigame', Speed = Options.Speed, Drain = Options.Drain, Wear = Options.Wear })
    exports['fw-ui']:ShowKeyHints(Hints)

    CreateThread(function()
        while Game == This do
            if IsEntityDead(PlayerPedId()) then Finish(false) end
            Wait(250)
        end
        local Ends = GetGameTimer() + 500
        while GetGameTimer() < Ends do -- the ESC that stopped the game must not open the pause menu
            DisableControlAction(0, 200, true)
            Wait(0)
        end
    end)

    return Citizen.Await(This.Result)
end
exports('StartDrillMinigame', StartDrillMinigame)

RegisterNUICallback('Minigames/Drill/State', function(Data, Cb)
    Cb('ok')
    if not Game then return end
    if Data.Drilling then
        PlaySoundFromEntity(Game.SoundId, 'Drill', Game.Options.Entity or PlayerPedId(), Sounds, true, 0)
    else
        StopSound(Game.SoundId)
    end
    if Game.Options.OnDrill then Game.Options.OnDrill(Data.Drilling) end
end)

RegisterNUICallback('Minigames/Drill/Pin', function(_, Cb)
    Cb('ok')
    PlaySoundFrontend(-1, 'Drill_Pin_Break', Sounds, true)
end)

RegisterNUICallback('Minigames/Drill/Finish', function(Data, Cb)
    Cb('ok')
    Finish(Data.Success)
end)

AddEventHandler('onResourceStop', function(Resource)
    if Resource == GetCurrentResourceName() then Finish(false) end
end)
