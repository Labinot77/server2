-- Crowbar ATM robbery. The server owns the state; every client spawns the split ATM and money rolls as local props,
-- so nothing networked can be orphaned by a crash, disconnect or restart.
-- Start (split ATM, screen off, minigame) > Heave (last pull) > Open (body falls, rolls drop out one by one).
local C = Config.ATMRobbery
local P = C.Pry
local CrowbarHash = GetHashKey(C.Item)
local Active = {} -- Active[Key] = { Data, Prying, HeaveAt, Spawned, Atm, Frame, Body, Drops }
local Busy, CurrentKey, PryPoint, Crowbar = false, nil, nil, nil

function HoldingCrowbar() -- also cl_fleeca_door.lua
    return GetSelectedPedWeapon(PlayerPedId()) == CrowbarHash
end

local function FindATM(Data)
    return GetClosestObjectOfType(Data.Coords.x, Data.Coords.y, Data.Coords.z, 1.0, GetHashKey(Data.Model), false, false, false)
end

local function SetATMHidden(Entity, Hidden)
    if Entity == 0 or not DoesEntityExist(Entity) then return end
    SetEntityVisible(Entity, not Hidden, false)
    SetEntityCollision(Entity, not Hidden, not Hidden)
end

local function SetScreenOff(Key, Coords)
    if GetResourceState('fw-dui') == 'started' then exports['fw-dui']:SetScreenOff('atm_robbery_' .. Key, Coords) end
end

-- Pickup

local function PickupDrop(Key, Id, Obj)
    if Busy or IsPedInAnyVehicle(PlayerPedId()) then return end
    Busy = true
    TaskTurnPedToFaceEntity(PlayerPedId(), Obj, 500)
    Wait(500)
    local Finished = FW.Functions.CompactProgressbar(C.PickupTime, "Picking up cash..", false, true, {disableMovement = true, disableCarMovement = true, disableMouse = false, disableCombat = true}, { animDict = "random@domestic", anim = "pickup_low", flags = 0 }, {}, {}, false)
    if Finished and DoesEntityExist(Obj) then
        FW.TriggerServer("fw-heists:Server:ATMRobbery:Pickup", Key, Id)
    end
    Busy = false
end

-- Ground below the ATM, as z in ATM space
local function GroundZ(D)
    local Pos = ATMOffsetToWorld(D.Coords, D.Heading, vector2(0.0, C.Front * 0.9))
    local Found, Z = GetGroundZFor_3dCoord(Pos.x, Pos.y, Pos.z + 0.6, false)
    return Found and math.abs(Z - D.Coords.z) < 0.5 and Z - D.Coords.z or 0.0
end

local function SpawnDrop(Key, R, Id, Offset, Falls)
    local D = R.Data
    local Path = ATMRollPath(Offset, R.Landed, R.Ground, C.Roll.Radius, C.Front)
    local End = Path[#Path].To
    local Heading = math.random(0, 359) + 0.0
    local Obj = CreateProp(C.Roll.Model, ATMOffsetToWorld(D.Coords, D.Heading, End) + vector3(0.0, 0.0, End.z), Heading)
    if not Obj then return end
    if Active[Key] ~= R or not R.Spawned or not D.Drops[Id] then return DeleteEntity(Obj) end -- gone while the model loaded
    SetEntityCollision(Obj, false, false)
    R.Drops[Id] = Obj

    if Falls then
        local Spin = math.random(300, 600)
        for I, Hop in ipairs(Path) do
            local Start, T = GetGameTimer(), 0.0
            while T < 1.0 do
                if not DoesEntityExist(Obj) then return end
                T = math.min((GetGameTimer() - Start) / 1000 / Hop.Time, 1.0)
                local At = ATMRollAt(Hop, T)
                local Pos = ATMOffsetToWorld(D.Coords, D.Heading, At)
                SetEntityCoordsNoOffset(Obj, Pos.x, Pos.y, Pos.z + At.z, false, false, false)
                SetEntityRotation(Obj, Spin * T, I == #Path and 0.0 or 25.0 * (1.0 - T), Heading, 2, false)
                Wait(0)
            end
        end
    end
    if not DoesEntityExist(Obj) then return end
    SetEntityCollision(Obj, true, true)

    exports['fw-ui']:AddLocalEntityInteraction({
        entity = Obj,
        distance = 4.0,
        interactDst = C.PickupDistance,
        options = {
            {
                label = 'Pick up',
                canInteract = function() return not Busy end,
                action = function() CreateThread(function() PickupDrop(Key, Id, Obj) end) end,
            },
        },
    })
end

local function DeleteDrop(R, Id)
    local Obj = R.Drops and R.Drops[Id]
    if not Obj then return end
    exports['fw-ui']:RemoveInteractionByEntity(Obj)
    DeleteEntity(Obj)
    R.Drops[Id] = nil
end

-- Broken ATM visuals

local function MoveBody(R, Step)
    local D = R.Data
    local Pos = ATMOffsetToWorld(D.Coords, D.Heading, vector2(0.0, Step[1]))
    SetEntityCoordsNoOffset(R.Body, Pos.x, Pos.y, Pos.z + Step[2], false, false, false)
    SetEntityRotation(R.Body, math.deg(Step[3]), 0.0, D.Heading, 2, false)
end

-- The crowbar works the body loose: it rattles in its frame until it falls
local function Rattle(R)
    while R.Prying and R.Spawned do
        MoveBody(R, { C.Front * math.random() * 0.012, 0.0, math.random() * 0.006 })
        if math.random() < 0.1 then
            PlaySoundFromCoord(-1, "Drill_Pin_Break", R.Data.Coords.x, R.Data.Coords.y, R.Data.Coords.z, "DLC_HEIST_FLEECA_SOUNDSET", false, 15, false)
        end
        Wait(120)
    end
end

-- Falls: the body comes down now and the rolls drop out one by one. Otherwise everything already lies there.
local function Open(Key, R, Falls)
    local D = R.Data
    local Box = Config.ATMModels[D.Model].Box
    R.Ground = GroundZ(D)
    local Path = ATMFallPath(Box, R.Ground, C.BodySlide)
    local Last = Path[#Path]
    R.Landed = ATMLandedBox(Box, Last, R.Ground)

    SetEntityCollision(R.Body, false, false)
    if Falls then
        PlaySoundFromCoord(-1, "Drill_Pin_Break", D.Coords.x, D.Coords.y, D.Coords.z, "DLC_HEIST_FLEECA_SOUNDSET", false, 20, false)
        local Start, Step = GetGameTimer(), 1
        while Step < #Path do
            Step = math.min(#Path, 1 + math.floor((GetGameTimer() - Start) * 0.12)) -- 120 steps per second
            if not R.Spawned then return end
            MoveBody(R, Path[Step])
            Wait(0)
        end
    end
    if not R.Spawned then return end
    MoveBody(R, Last)
    SetEntityCollision(R.Body, true, true)

    if Falls then
        local Pos = ATMOffsetToWorld(D.Coords, D.Heading, vector2(0.0, C.Front * 0.2))
        RequestNamedPtfxAsset("core")
        while not HasNamedPtfxAssetLoaded("core") do Wait(10) end
        UseParticleFxAssetNextCall("core")
        StartParticleFxNonLoopedAtCoord("ent_brk_banknotes", Pos.x, Pos.y, Pos.z + 0.9, 0.0, 0.0, D.Heading, 1.0, false, false, false)
    end
    for Id = 1, C.Drops.Max do
        if Active[Key] ~= R or not R.Spawned then return end
        if D.Drops[Id] and not R.Drops[Id] then
            CreateThread(function() SpawnDrop(Key, R, Id, D.Drops[Id], Falls) end)
            if Falls then Wait(C.DropInterval) end
        end
    end
end

local function DeleteProps(R)
    for Id in pairs(R.Drops) do DeleteDrop(R, Id) end
    if R.Frame then DeleteEntity(R.Frame) end
    if R.Body then DeleteEntity(R.Body) end
    R.Frame, R.Body, R.Atm, R.Spawned = nil, nil, nil, false
end

-- Split models share the original pivot: both spawn exactly where the ATM was
local function Spawn(Key)
    local R = Active[Key]
    local D, M = R.Data, Config.ATMModels[R.Data.Model]
    R.Spawned, R.Drops = true, {}
    R.Frame = CreateProp(M.Frame, D.Coords, D.Heading)
    R.Body = CreateProp(M.Body, D.Coords, D.Heading)
    if Active[Key] ~= R or not R.Frame or not R.Body then return DeleteProps(R) end -- gone while the models loaded

    R.Atm = FindATM(D)
    SetATMHidden(R.Atm, true)
    if R.Prying then CreateThread(function() Rattle(R) end) else Open(Key, R, false) end
end

local function Despawn(Key, Restore)
    local R = Active[Key]
    if not R or not R.Spawned then return end
    DeleteProps(R)
    if Restore then SetATMHidden(FindATM(R.Data), false) end
end

-- Streams robbed ATMs in and out by distance, and keeps re-streamed map ATMs hidden
CreateThread(function()
    while true do
        Wait(2000)
        local Pos = GetEntityCoords(PlayerPedId())
        for Key, R in pairs(Active) do
            local Dist = #(Pos - R.Data.Coords)
            if not R.Spawned and Dist < 80.0 then
                CreateThread(function() Spawn(Key) end)
            elseif R.Spawned and Dist > 100.0 then
                Despawn(Key, false)
            elseif R.Spawned and R.Atm then
                local Atm = FindATM(R.Data)
                if Atm ~= R.Atm or IsEntityVisible(Atm) then R.Atm = Atm SetATMHidden(Atm, true) end
            end
        end
    end
end)

-- fw-ui's pry minigame (M: options of StartPryMinigame), stops when Active() is false or the crowbar is put away. Also cl_fleeca_door.lua.
function PryMinigame(M, Active)
    local Playing = true
    CreateThread(function()
        while Playing do
            if not Active() or not HoldingCrowbar() then exports['fw-ui']:StopPryMinigame() end
            Wait(100)
        end
    end)
    local Success = exports['fw-ui']:StartPryMinigame(M)
    Playing = false
    return Success
end

-- Plays the crowbar clip on Ped by hand: swing it in, push with every E press (others see steady pushes), last heave
local function PlayPry(R, Ped, Own)
    local From, To = P.Stroke[1], P.Stroke[2]
    local Phase, Push, HeaveFrom = P.Start, 0.0, nil
    while Active[ATMKey(R.Data.Coords)] == R and Phase < P.Finish do
        Wait(0)
        if IsEntityPlayingAnim(Ped, P.Dict, P.Name, 3) then
            local Frame = GetFrameTime()
            if R.HeaveAt then
                HeaveFrom = HeaveFrom or Phase
                local Time = GetGameTimer() - R.HeaveAt
                if Time < P.Back then
                    Phase = HeaveFrom + (From - HeaveFrom) * Time / P.Back
                else
                    Phase = From + (Time - P.Back) * P.Speed / P.Length
                end
            elseif Phase < From and Push == 0.0 then
                Phase = math.min(From, Phase + Frame * 1000 / P.Length)
            else
                if not Own then
                    Push = 0.5 + 0.5 * math.sin(GetGameTimer() / 150)
                elseif IsDisabledControlJustPressed(0, 38) then
                    Push = math.min(1.0, Push + 0.45)
                else
                    Push = math.max(0.001, Push - 1.6 * Frame)
                end
                Phase = Phase + (From + (To - From) * Push - Phase) * math.min(1.0, Frame * 12)
            end
            SetEntityAnimSpeed(Ped, P.Dict, P.Name, 0.0)
            SetEntityAnimCurrentTime(Ped, P.Dict, P.Name, math.min(Phase, P.Finish))
        elseif R.HeaveAt and GetGameTimer() - R.HeaveAt > 3000 then
            return
        end
    end
end

-- The held weapon sits wrong in this clip, so it's hidden (still selected) and a prop takes its place
local function SetCrowbarProp(Ped, On)
    if Crowbar then DeleteEntity(Crowbar) end
    Crowbar = nil
    SetPedCurrentWeaponVisible(Ped, not On, true, true, true)
    if not On then return end
    local Hash, Pos = GetHashKey(P.Crowbar), GetEntityCoords(Ped)
    exports['fw-assets']:RequestModelHash(P.Crowbar)
    Crowbar = CreateObject(Hash, Pos.x, Pos.y, Pos.z, true, true, false)
    SetModelAsNoLongerNeeded(Hash)
    SetEntityCollision(Crowbar, false, false)
    AttachEntityToEntity(Crowbar, Ped, GetPedBoneIndex(Ped, P.Bone), 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, true, true, false, true, 2, true)
end

local function StartPry(Entity)
    if Busy or not HoldingCrowbar() then return end
    if CurrentCops < C.RequiredCops then return FW.Functions.Notify("You can't do this now..", "error") end

    Busy = true
    local Model = Config.ATMs[GetEntityModel(Entity)]
    local Result = FW.SendCallback("fw-heists:Server:ATMRobbery:Start", GetEntityCoords(Entity), GetEntityHeading(Entity), Model)
    if not Result.Key then
        Busy = false
        if Result.Error then FW.Functions.Notify(Result.Error, "error") end
        return
    end

    local Key, Ped, M = Result.Key, PlayerPedId(), Config.ATMModels[Model]
    local R = Active[Key]
    CurrentKey = Key
    exports['fw-ui']:DisableInteractions(true)
    LoadDict(P.Dict)
    StandAtTill(Entity, M.Stand)
    SetCrowbarProp(Ped, true)
    TaskPlayAnim(Ped, P.Dict, P.Name, 4.0, 4.0, -1, 2, P.Start, false, false, false)
    CreateThread(function() PlayPry(R, Ped, true) end)
    Wait(700) -- the crowbar is in the seam

    local Success = PryMinigame(C.Minigame, function() return CurrentKey == Key end)
    if Success and CurrentKey == Key then
        R.HeaveAt = GetGameTimer()
        FW.TriggerServer("fw-heists:Server:ATMRobbery:Pry", Key)
        TriggerServerEvent("fw-mdw:Server:SendAlert:ATM", GetEntityCoords(Ped), FW.Functions.GetStreetLabel())
        Wait(ATMHeaveTime())
        Success = HoldingCrowbar() and not IsEntityDead(Ped)
    end
    if CurrentKey == Key then
        FW.TriggerServer(Success and "fw-heists:Server:ATMRobbery:Open" or "fw-heists:Server:ATMRobbery:Cancel", Key)
    else
        Success = false
    end
    if Success then Wait(300) end
    SetCrowbarProp(Ped, false)
    StopAnimTask(Ped, P.Dict, P.Name, 3.0)

    if Success then -- out of the way of the body
        local Pos = GetOffsetFromEntityInWorldCoords(Entity, M.StepBack.x, M.StepBack.y, 0.0)
        TaskGoStraightToCoord(Ped, Pos.x, Pos.y, Pos.z, 1.5, 1200, GetEntityHeading(Entity) + M.StepBack.z, 0.1)
        Wait(1200)
    end
    exports['fw-ui']:DisableInteractions(false)
    CurrentKey, Busy = nil, false
end

-- "Pry open" point on the side of the closest ATM, only while a crowbar is in hand.
-- Separate from the model point (fw-financials), which hides its "ATM" option through CanUseATM.
local function SetPryPoint(Entity)
    if PryPoint and PryPoint.Entity == Entity then return end
    if PryPoint then exports['fw-ui']:RemoveInteraction(PryPoint.Id) end
    PryPoint = nil
    if not Entity then return end

    PryPoint = {
        Entity = Entity,
        Id = exports['fw-ui']:AddLocalEntityInteraction({
            entity = Entity,
            offset = Config.ATMModels[Config.ATMs[GetEntityModel(Entity)]].PryOffset,
            distance = 3.0,
            interactDst = C.InteractDistance,
            options = {
                {
                    label = 'Pry open',
                    canInteract = function(E) return not Busy and HoldingCrowbar() and not Active[ATMKey(GetEntityCoords(E))] and not exports['fw-dui']:IsInUse(E) end,
                    action = function(E) CreateThread(function() StartPry(E) end) end,
                },
            },
        }),
    }
end

CreateThread(function()
    while true do
        local Closest
        if HoldingCrowbar() then
            local Pos = GetEntityCoords(PlayerPedId())
            for Hash in pairs(Config.ATMs) do
                local Obj = GetClosestObjectOfType(Pos.x, Pos.y, Pos.z, 3.0, Hash, false, false, false)
                if Obj ~= 0 then Closest = Obj break end
            end
        end
        SetPryPoint(Closest)
        Wait(Closest and 500 or 1000)
    end
end)

-- Used by fw-financials: no banking with a crowbar in hand or on a broken ATM
exports("CanUseATM", function(Entity)
    return not HoldingCrowbar() and not (Entity and Active[ATMKey(GetEntityCoords(Entity))])
end)

-- Sync

local function IsNear(Data)
    return #(GetEntityCoords(PlayerPedId()) - Data.Coords) < 80.0
end

RegisterNetEvent("fw-heists:Client:ATMRobbery:Start", function(Key, Data, Robber)
    Despawn(Key, false)
    local R = { Data = Data, Prying = true }
    Active[Key] = R
    SetScreenOff(Key, Data.Coords)
    if not IsNear(Data) then return end

    local Player = GetPlayerFromServerId(Robber)
    if Player ~= -1 and Player ~= PlayerId() then CreateThread(function() PlayPry(R, GetPlayerPed(Player), false) end) end
    Spawn(Key)
end)

RegisterNetEvent("fw-heists:Client:ATMRobbery:Heave", function(Key)
    local R = Active[Key]
    if R and not R.HeaveAt then R.HeaveAt = GetGameTimer() end
end)

RegisterNetEvent("fw-heists:Client:ATMRobbery:Open", function(Key, Data)
    local R = Active[Key]
    if not R then
        R = {}
        Active[Key] = R
        SetScreenOff(Key, Data.Coords)
    end
    R.Data, R.Prying = Data, nil
    if R.Spawned and R.Atm then Open(Key, R, true) elseif not R.Spawned and IsNear(Data) then Spawn(Key) end
end)

RegisterNetEvent("fw-heists:Client:ATMRobbery:RemoveDrop", function(Key, Id)
    local R = Active[Key]
    if not R then return end
    R.Data.Drops[Id] = nil
    if R.Spawned then DeleteDrop(R, Id) end
end)

RegisterNetEvent("fw-heists:Client:ATMRobbery:ClearDrops", function(Key)
    local R = Active[Key]
    if not R then return end
    R.Data.Drops = {}
    if R.Spawned then for Id in pairs(R.Drops) do DeleteDrop(R, Id) end end
end)

RegisterNetEvent("fw-heists:Client:ATMRobbery:Clear", function(Key)
    if CurrentKey == Key then CurrentKey = nil end -- server cancelled our robbery
    Despawn(Key, true)
    Active[Key] = nil
    SetScreenOff(Key, nil)
end)

local function Sync()
    for Key, Data in pairs(FW.SendCallback("fw-heists:Server:ATMRobbery:GetState") or {}) do
        if not Active[Key] then
            Active[Key] = { Data = Data }
            SetScreenOff(Key, Data.Coords)
        end
    end
end

AddEventHandler("FW:Client:OnPlayerLoaded", Sync)

CreateThread(function() -- resource restart while logged in
    Wait(2000)
    if FW.Functions.GetPlayerData().citizenid then Sync() end
end)

AddEventHandler("onResourceStop", function(Resource)
    if Resource ~= GetCurrentResourceName() then return end
    for Key in pairs(Active) do
        Despawn(Key, true)
        SetScreenOff(Key, nil)
    end
    if Busy then exports['fw-ui']:DisableInteractions(false) end
    if Crowbar then SetCrowbarProp(PlayerPedId(), false) end
end)

AddEventHandler("onClientResourceStart", function(Resource) -- a restarted fw-dui forgot the switched off screens
    if Resource ~= 'fw-dui' then return end
    for Key, R in pairs(Active) do SetScreenOff(Key, R.Data.Coords) end
end)
