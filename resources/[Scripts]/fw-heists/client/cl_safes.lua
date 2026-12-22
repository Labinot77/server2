-- Store safes. Every client spawns its own local props, so nothing networked can be orphaned.
local C = Config.StoreSafe
local M = C.Minigame
local TICK = 360.0 / M.Ticks
local Props, Open, Dials = {}, {}, {} -- Props[Id] = { Body, Door, Dial, Stand, Cash, Loaded, Ready }, Open[Id] = { [Slot] = true }, Dials[Id] = { Dir, Angle, Hold }
local Busy, CurrentId = false, nil
local LawJobs = { police = true, storesecurity = true }

local function IsLaw()
    local Job = FW.Functions.GetPlayerData().job
    return Job and LawJobs[Job.name] and Job.onduty
end

local function LoadDict(Dict)
    RequestAnimDict(Dict)
    while not HasAnimDictLoaded(Dict) do Wait(10) end
end

local function CreateProp(Model, Coords, Heading)
    local Hash = GetHashKey(Model)
    RequestModel(Hash)
    local Timeout = GetGameTimer() + 5000
    while not HasModelLoaded(Hash) do
        if GetGameTimer() > Timeout then return print(("[fw-heists] Safe model %s did not load"):format(Model)) end
        Wait(10)
    end
    local Obj = CreateObjectNoOffset(Hash, Coords.x, Coords.y, Coords.z, false, false, false)
    SetEntityHeading(Obj, Heading)
    FreezeEntityPosition(Obj, true)
    SetModelAsNoLongerNeeded(Hash)
    return Obj
end

local function SetDial(P, Angle)
    local O = C.DialOffset
    AttachEntityToEntity(P.Dial, P.Door, 0, O.x, O.y, O.z, 0.0, Angle % 360.0, 0.0, false, false, false, false, 2, true)
end

-- Turns a dial one frame further. The same math runs for the robber and everyone watching.
local function StepDial(D)
    local Dt = GetFrameTime()
    D.Hold = math.min(D.Hold + Dt, M.RampTime)
    D.Angle = D.Angle + D.Dir * (M.Speed[1] + (M.Speed[2] - M.Speed[1]) * D.Hold / M.RampTime) * Dt
end

-- Cash

local function PickupCash(Id, Slot)
    if Busy then return end
    Busy = true
    TaskTurnPedToFaceEntity(PlayerPedId(), Props[Id].Body, 400)
    Wait(400)
    local Finished = FW.Functions.CompactProgressbar(C.Cash.PickupTime, "Grabbing cash..", false, true, { disableMovement = true, disableCarMovement = true, disableMouse = false, disableCombat = true }, { animDict = C.Cash.Anim.Dict, anim = C.Cash.Anim.Name, flags = 1 }, {}, {}, false)
    StopAnimTask(PlayerPedId(), C.Cash.Anim.Dict, C.Cash.Anim.Name, 2.0)
    if Finished and Open[Id] and Open[Id][Slot] then FW.TriggerServer("fw-heists:Server:Safe:Pickup", Id, Slot) end
    Busy = false
end

local function SpawnCash(Id)
    local P, Safe = Props[Id], Config.Safes[Id]
    for Slot in pairs(Open[Id]) do
        local Obj = CreateProp(C.Models.Cash, SafeToWorld(Safe, C.Cash.Slots[Slot]), Safe.Coords.w)
        if not Obj then return end
        if Props[Id] ~= P or not Open[Id] or not Open[Id][Slot] then
            DeleteEntity(Obj) -- taken or closed while the model loaded
        else
            P.Cash[Slot] = Obj
            exports.interact:AddLocalEntityInteraction({
                entity = Obj, distance = 2.5, interactDst = C.Cash.PickupDistance,
                options = { {
                    label = 'Grab cash',
                    canInteract = function() return not Busy and P.Ready end,
                    action = function() CreateThread(function() PickupCash(Id, Slot) end) end,
                } },
            })
        end
        if not Open[Id] then return end
    end
end

local function DeleteCash(P, Slot)
    if not P.Cash[Slot] then return end
    exports.interact:RemoveInteractionByEntity(P.Cash[Slot])
    DeleteEntity(P.Cash[Slot])
    P.Cash[Slot] = nil
end

-- Minigame

local function CreateDialCam(Safe)
    local From, To = SafeToWorld(Safe, C.Camera.From), SafeToWorld(Safe, C.DialOffset)
    local Cam = CreateCamWithParams("DEFAULT_SCRIPTED_CAMERA", From.x, From.y, From.z, 0.0, 0.0, 0.0, C.Camera.Fov, false, 2)
    PointCamAtCoord(Cam, To.x, To.y, To.z)
    SetCamActive(Cam, true)
    RenderScriptCams(true, true, 600, true, true)
    return Cam
end

-- Turn the dial until a pin clicks, then confirm. Only clicks when passed in the lock's own direction.
local function CrackMinigame(Id)
    local P, Ped, Dict = Props[Id], PlayerPedId(), C.Player.Dict
    local D = { Dir = 0, Angle = 0.0, Hold = 0.0 }
    local Lock, Mistakes, Tick, Target, Anim, Hot = 1, 0, 0, nil, nil, nil
    local Ends = GetGameTimer() + M.TimeLimit

    local function Play(Name, Flag)
        if Anim == Name then return end
        Anim = Name
        TaskPlayAnim(Ped, Dict, Name, 3.0, 3.0, -1, Flag or 1, 0.0, false, false, false)
    end
    local function LockDir() return Lock % 2 == 1 and 1 or -1 end
    local function NextTarget() Target = Tick + LockDir() * math.random(M.Travel[1], M.Travel[2]) end
    local function Offset(T) -- clicks from T to the target, the short way round
        return (T - Target + M.Ticks // 2) % M.Ticks - M.Ticks // 2
    end
    local function ShowHints()
        SendNUIMessage({ action = 'hints', hints = { { key = LockDir() == 1 and 'D' or 'A', label = LockDir() == 1 and 'Turn right' or 'Turn left' }, { key = 'E', label = 'Set pin' }, { key = 'X', label = 'Stop' } } })
    end
    local function ShowLocks(IsHot)
        Hot = IsHot
        SendNUIMessage({ action = 'locks', done = Lock - 1, total = M.Locks, hot = IsHot })
    end

    NextTarget()
    ShowHints()
    ShowLocks(false)

    while Lock <= M.Locks and Mistakes < M.MaxMistakes do
        Wait(0)
        DisableAllControlActions(0)
        EnableControlAction(0, 249, true) -- push to talk
        if CurrentId ~= Id or Props[Id] ~= P or GetGameTimer() > Ends or IsEntityDead(Ped) or IsPedRagdoll(Ped) or IsDisabledControlJustPressed(0, 73) then break end

        local Dir = (IsDisabledControlPressed(0, 35) and 1 or 0) - (IsDisabledControlPressed(0, 34) and 1 or 0)
        if Dir ~= D.Dir then
            D.Dir, D.Hold = Dir, 0.0
            FW.TriggerServer("fw-heists:Server:Safe:Dial", Id, Dir, D.Angle)
        end
        Play(Dir == 1 and 'dial_turn_clock_normal' or Dir == -1 and 'dial_turn_anti_normal' or 'idle_base')

        if Dir ~= 0 then
            StepDial(D)
            SetDial(P, D.Angle)
            local Now = math.floor(D.Angle / TICK + 0.5)
            if Now ~= Tick then
                PlaySoundFrontend(-1, "TUMBLER_TURN", "SAFE_CRACK_SOUNDSET", true)
                -- Every click passed this frame counts, so a slow frame can't skip the pin
                for T = Tick + Dir, Now, Dir do
                    if Dir == LockDir() and Offset(T) == 0 then PlaySoundFrontend(-1, "TUMBLER_PIN_FALL", "SAFE_CRACK_SOUNDSET", true) end
                end
                Tick = Now
            end
        end

        local OnPin = math.abs(Offset(Tick)) <= M.Tolerance
        if OnPin ~= Hot then ShowLocks(OnPin) end

        if IsDisabledControlJustPressed(0, 38) then
            if D.Dir ~= 0 then
                D.Dir, D.Hold = 0, 0.0
                FW.TriggerServer("fw-heists:Server:Safe:Dial", Id, 0, D.Angle)
            end
            if OnPin then
                PlaySoundFrontend(-1, "TUMBLER_RESET", "SAFE_CRACK_SOUNDSET", true)
                Lock = Lock + 1
            else
                Mistakes = Mistakes + 1
                PlaySoundFrontend(-1, "ERROR", "HUD_FRONTEND_DEFAULT_SOUNDSET", true)
                Play('dial_turn_fail_2', 0)
                Wait(1200)
            end
            if Lock <= M.Locks then NextTarget() ShowHints() ShowLocks(false) end
        end
    end

    if Lock > M.Locks then ShowLocks(false) end
    SendNUIMessage({ action = 'hints' })
    return Lock > M.Locks
end

local function StartCrack(Id)
    if Busy then return end
    Busy = true
    local Result = FW.SendCallback("fw-heists:Server:Safe:Start", Id)
    if Result ~= true then
        Busy = false
        return FW.Functions.Notify(Result, "error")
    end
    CurrentId = Id

    local Item = exports['fw-inventory']:GetItemByName(C.Item)
    if Item then TriggerServerEvent('fw-inventory:Server:DecayItem', C.Item, Item.Slot, 50.0) end
    TriggerServerEvent("fw-mdw:Server:SendAlert:StoreHeist", GetEntityCoords(PlayerPedId()), FW.Functions.GetStreetLabel(), true)
    TriggerServerEvent('fw-ui:Server:gain:stress', math.random(6, 12))
    if not IsWearingHandshoes() and math.random(100) <= 85 then TriggerServerEvent("fw-police:Server:CreateEvidence", "Fingerprint") end

    local Ped, Safe = PlayerPedId(), Config.Safes[Id]
    local Pos = SafeToWorld(Safe, C.Player.Offset)
    LoadDict(C.Player.Dict)
    RequestAmbientAudioBank("SAFE_CRACK", false)
    exports.interact:Disable(true)

    TaskGoStraightToCoord(Ped, Pos.x, Pos.y, Pos.z, 1.0, 1500, Safe.Coords.w, 0.1)
    local Timeout = GetGameTimer() + 1500
    while GetGameTimer() < Timeout and #(GetEntityCoords(Ped).xy - Pos.xy) > 0.15 do Wait(50) end
    SetEntityCoords(Ped, Pos.x, Pos.y, Pos.z, false, false, false, false)
    SetEntityHeading(Ped, Safe.Coords.w)
    FreezeEntityPosition(Ped, true)

    local Cam = CreateDialCam(Safe)
    local Success = CrackMinigame(Id)
    RenderScriptCams(false, true, 600, true, true)
    DestroyCam(Cam, false)
    SendNUIMessage({ action = 'locks' })
    FreezeEntityPosition(Ped, false)
    ReleaseNamedScriptAudioBank("SAFE_CRACK")
    exports.interact:Disable(false)

    if CurrentId == Id then FW.TriggerServer(Success and "fw-heists:Server:Safe:Open" or "fw-heists:Server:Safe:Cancel", Id) end
    if not Success then
        ClearPedTasks(Ped)
        FW.Functions.Notify("You failed to crack the safe..", "error")
    end
    CurrentId, Busy = nil, false
end

-- Opening

local function PlayOpenScene(Id)
    Busy = true
    local O, Ped, Safe = C.Open, PlayerPedId(), Config.Safes[Id]
    local Dict, Yaw = O.Dict:format(IsPedMale(Ped) and 'male' or 'female'), Safe.Coords.w + O.Yaw
    LoadDict(Dict)
    local Floor = SafeToWorld(Safe, vector2(0.0, 0.0), O.Floor)
    local Pos = Floor - (ATMOffsetToWorld(Floor, Yaw, O.Origin) - Floor)

    local Scene = NetworkCreateSynchronisedScene(Pos.x, Pos.y, Pos.z, 0.0, 0.0, Yaw, 2, false, false, 1.0, O.Start / O.Length, 1.0)
    NetworkAddPedToSynchronisedScene(Ped, Scene, Dict, O.Clip, 2.0, -2.0, 1, 16, 1000.0, 0)
    NetworkStartSynchronisedScene(Scene)
    Wait(O.Length - O.Start)
    NetworkStopSynchronisedScene(Scene)
    ClearPedTasks(Ped)
    RemoveAnimDict(Dict)
    Busy = false
end

local function SwingDoor(P, Heading)
    local Keys, Start = C.Open.Door, GetGameTimer() - C.Open.Start
    local Last = Keys[#Keys]
    while DoesEntityExist(P.Door) do
        local T = GetGameTimer() - Start
        if T >= Last[1] then break end
        for i = 1, #Keys - 1 do
            local A, B = Keys[i], Keys[i + 1]
            if T >= A[1] and T < B[1] then SetEntityHeading(P.Door, Heading + A[2] + (B[2] - A[2]) * (T - A[1]) / (B[1] - A[1])) end
        end
        Wait(0)
    end
    if DoesEntityExist(P.Door) then SetEntityHeading(P.Door, Heading + C.OpenAngle) end
    P.Ready = true
end

-- Props

local function SetHidden(Safe, Hidden)
    for _, H in ipairs(Config.SafeStores[Safe.Store].Hide) do
        local Pos, Hash = SafeToWorld(Safe, vector2(H[2], H[3]), H[4]), GetHashKey(H[1])
        if Hidden then CreateModelHide(Pos.x, Pos.y, Pos.z, 0.3, Hash, true) else RemoveModelHide(Pos.x, Pos.y, Pos.z, 0.3, Hash, false) end
    end
end

local function DeleteProps(P)
    if P.Body then exports.interact:RemoveInteractionByEntity(P.Body) end
    for Slot in pairs(P.Cash) do DeleteCash(P, Slot) end
    for _, Key in ipairs({ 'Dial', 'Door', 'Body', 'Stand' }) do
        if P[Key] then DeleteEntity(P[Key]) end
    end
end

local function Despawn(Id)
    local P = Props[Id]
    if not P then return end
    Props[Id] = nil
    SetHidden(Config.Safes[Id], false)
    DeleteProps(P)
end

local function Spawn(Id)
    local Safe, P = Config.Safes[Id], { Cash = {} }
    local Pos, Heading, Stand = Safe.Coords.xyz, Safe.Coords.w, Config.SafeStores[Safe.Store].Stand
    Props[Id] = P
    SetHidden(Safe, true)
    if Stand then P.Stand = CreateProp(Stand.Model, SafeToWorld(Safe, Stand.Offset), Heading) end
    P.Body = CreateProp(C.Models.Body, Pos, Heading)
    P.Door = CreateProp(C.Models.Door, Pos, Heading)
    P.Dial = CreateProp(C.Models.Dial, Pos, Heading)
    if Props[Id] ~= P then return DeleteProps(P) end -- despawned while loading
    if not (P.Body and P.Door and P.Dial) then return end
    SetDial(P, 0.0)
    P.Loaded = true

    exports.interact:AddLocalEntityInteraction({
        entity = P.Body, offset = vec3(C.DialOffset.x, C.DialOffset.y, C.DialOffset.z), distance = 4.0, interactDst = C.InteractDistance,
        options = {
            {
                label = 'Crack safe',
                canInteract = function() return not Busy and not Open[Id] and not Dials[Id] end,
                action = function() CreateThread(function() StartCrack(Id) end) end,
            },
            {
                label = 'Secure safe',
                canInteract = function() return not Busy and P.Ready and IsLaw() end,
                action = function() FW.TriggerServer("fw-heists:Server:Safe:Secure", Id) end,
            },
        },
    })

    if Open[Id] then
        SetEntityHeading(P.Door, Heading + C.OpenAngle)
        P.Ready = true
        SpawnCash(Id)
    end
end

-- Spawned once the player is inside the store, so the props land in the right interior
CreateThread(function()
    while true do
        local Ped, Near = PlayerPedId(), false
        local Pos, Interior = GetEntityCoords(Ped), GetInteriorFromEntity(Ped)
        for Id, Safe in ipairs(Config.Safes) do
            local Dist = #(Pos - Safe.Coords.xyz)
            if Dist < 50.0 then Near = true end
            if Props[Id] then
                if Dist > 40.0 then Despawn(Id) end
            elseif Dist < 30.0 then
                local StoreInterior = GetInteriorAtCoords(Safe.Coords.x, Safe.Coords.y, Safe.Coords.z)
                if StoreInterior == 0 or StoreInterior == Interior then Spawn(Id) end
            end
        end
        Wait(Near and 500 or 2000)
    end
end)

-- Sync

RegisterNetEvent("fw-heists:Client:Safe:Dial", function(Id, Robber, Dir, Angle)
    if Robber == GetPlayerServerId(PlayerId()) or not (Props[Id] and Props[Id].Loaded) then return end
    local D = Dials[Id]
    if D then
        D.Dir, D.Angle, D.Hold = Dir, Angle, 0.0
        return
    end

    D = { Dir = Dir, Angle = Angle, Hold = 0.0 }
    Dials[Id] = D
    while Dials[Id] == D and Props[Id] do
        if D.Dir ~= 0 then StepDial(D) end
        SetDial(Props[Id], D.Angle)
        Wait(D.Dir ~= 0 and 0 or 50)
    end
    if Dials[Id] == D then Dials[Id] = nil end
end)

RegisterNetEvent("fw-heists:Client:Safe:Open", function(Id, Robber, Slots)
    Dials[Id], Open[Id] = nil, {}
    for _, Slot in ipairs(Slots) do Open[Id][Slot] = true end
    if Robber == GetPlayerServerId(PlayerId()) then CreateThread(function() PlayOpenScene(Id) end) end

    local P = Props[Id]
    if not P or not P.Loaded then return end -- still loading: spawns open
    CreateThread(function() SwingDoor(P, Config.Safes[Id].Coords.w) end)
    SpawnCash(Id)
end)

RegisterNetEvent("fw-heists:Client:Safe:RemoveCash", function(Id, Slot)
    if Open[Id] then Open[Id][Slot] = nil end
    if Props[Id] then DeleteCash(Props[Id], Slot) end
end)

-- Cancelled, secured by police or back in stock: shut and locked again
RegisterNetEvent("fw-heists:Client:Safe:Close", function(Id)
    Dials[Id], Open[Id] = nil, nil
    if CurrentId == Id then CurrentId = nil end
    local P = Props[Id]
    if not P or not P.Loaded then return end
    for Slot in pairs(P.Cash) do DeleteCash(P, Slot) end
    P.Ready = false
    SetEntityHeading(P.Door, Config.Safes[Id].Coords.w)
    SetDial(P, 0.0)
end)

local function Sync()
    for _, S in ipairs(FW.SendCallback("fw-heists:Server:Safe:GetState") or {}) do
        Open[S.Id] = {}
        for _, Slot in ipairs(S.Slots) do Open[S.Id][Slot] = true end
        Despawn(S.Id) -- respawns open
    end
end

AddEventHandler("FW:Client:OnPlayerLoaded", Sync)

CreateThread(function() -- resource restart while logged in
    Wait(2000)
    if FW.Functions.GetPlayerData().citizenid then Sync() end
end)

AddEventHandler("onResourceStop", function(Resource)
    if Resource ~= GetCurrentResourceName() then return end
    for Id in pairs(Props) do Despawn(Id) end
    if not CurrentId then return end
    exports.interact:Disable(false)
    RenderScriptCams(false, false, 0, true, true)
    FreezeEntityPosition(PlayerPedId(), false)
end)
