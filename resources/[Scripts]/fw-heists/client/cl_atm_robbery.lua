-- Crowbar ATM robbery. The server owns the state; every client spawns the broken ATM and cash as local props,
-- so nothing networked can be orphaned by a crash, disconnect or restart.
local C = Config.ATMRobbery
local CrowbarHash = GetHashKey(C.Item)
local Active, Shaking = {}, {} -- Active[Key] = { Data, Spawned, Atm, Props, Drops }
local Busy, CurrentKey, PryPoint = false, nil, nil
local BlockedControls = { 21, 22, 24, 25, 30, 31, 140, 141, 142, 257, 263 }

function HoldingCrowbar() -- also cl_fleeca_door.lua
    return GetSelectedPedWeapon(PlayerPedId()) == CrowbarHash
end

local function LoadModel(Model)
    local Hash = GetHashKey(Model)
    RequestModel(Hash)
    local Timeout = GetGameTimer() + 5000
    while not HasModelLoaded(Hash) and GetGameTimer() < Timeout do Wait(10) end
    return Hash
end

local function LoadDict(Dict)
    RequestAnimDict(Dict)
    while not HasAnimDictLoaded(Dict) do Wait(10) end
end

local function CreateProp(Model, Coords, Heading)
    local Hash = LoadModel(Model)
    local Obj = CreateObjectNoOffset(Hash, Coords.x, Coords.y, Coords.z, false, false, false)
    SetEntityHeading(Obj, Heading)
    SetModelAsNoLongerNeeded(Hash)
    return Obj
end

local function FindATM(Data)
    return GetClosestObjectOfType(Data.Coords.x, Data.Coords.y, Data.Coords.z, 1.0, GetHashKey(Data.Model), false, false, false)
end

local function SetATMHidden(Entity, Hidden)
    if Entity == 0 or not DoesEntityExist(Entity) then return end
    SetEntityVisible(Entity, not Hidden, false)
    SetEntityCollision(Entity, not Hidden, not Hidden)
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

local function SpawnDrop(Key, R, Id, Offset)
    local Pos = ATMOffsetToWorld(R.Data.Coords, R.Data.Heading, Offset)
    local Obj = CreateProp(C.CashModel, Pos + vector3(0.0, 0.0, 0.4), math.random(0, 359) + 0.0)
    PlaceObjectOnGroundProperly(Obj)
    FreezeEntityPosition(Obj, true)
    R.Drops[Id] = Obj

    exports.interact:AddLocalEntityInteraction({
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
    exports.interact:RemoveInteractionByEntity(Obj)
    DeleteEntity(Obj)
    R.Drops[Id] = nil
end

-- Broken ATM visuals

-- Slides the unit out of the frame with collision off (the frame and the wall would jam it), then lets it drop
local function PopOut(Body, Frame, Coords, Dir, Animate)
    FreezeEntityPosition(Body, true)
    SetEntityCollision(Body, false, false)
    local Start, Time = GetGameTimer(), Animate and C.BodyPopTime or 0
    repeat
        local T = Time > 0 and math.min(1.0, (GetGameTimer() - Start) / Time) or 1.0
        local Dist = C.BodyPopOut * T
        SetEntityCoordsNoOffset(Body, Coords.x + Dir.x * Dist, Coords.y + Dir.y * Dist, Coords.z, false, false, false)
        if T < 1.0 then Wait(0) end
    until T >= 1.0
    if not DoesEntityExist(Body) then return end

    SetEntityCollision(Body, true, true)
    SetEntityNoCollisionEntity(Body, Frame, true)
    SetEntityDynamic(Body, true)
    FreezeEntityPosition(Body, false)
    ActivatePhysics(Body)
    ApplyForceToEntity(Body, 1, Dir.x * C.BodyPush, Dir.y * C.BodyPush, 0.0, 0.0, 0.0, 1.5, 0, false, true, true, false, true)
end

local function Spawn(Key, Spill)
    local R = Active[Key]
    local D = R.Data
    R.Spawned, R.Props, R.Drops = true, {}, {}
    R.Atm = FindATM(D)
    SetATMHidden(R.Atm, true)

    -- Split models share the original pivot: both spawn exactly where the ATM was
    local M = Config.ATMModels[D.Model]
    local Frame = CreateProp(M.Frame, D.Coords, D.Heading)
    FreezeEntityPosition(Frame, true)

    local Dir = ATMOffsetToWorld(vector3(0.0, 0.0, 0.0), D.Heading, vector2(0.0, C.Front))
    local Body = CreateProp(M.Body, D.Coords, D.Heading)
    R.Props[1], R.Props[2] = Frame, Body
    if R.Atm ~= 0 then -- match a tilted map placement exactly
        local Rot = GetEntityRotation(R.Atm, 2)
        SetEntityRotation(Frame, Rot.x, Rot.y, Rot.z, 2, false)
        SetEntityRotation(Body, Rot.x, Rot.y, Rot.z, 2, false)
    end

    PopOut(Body, Frame, D.Coords, Dir, Spill)

    if Spill then
        PlaySoundFromCoord(-1, "Drill_Pin_Break", D.Coords.x, D.Coords.y, D.Coords.z, "DLC_HEIST_FLEECA_SOUNDSET", false, 20, false)
        RequestNamedPtfxAsset("core")
        while not HasNamedPtfxAssetLoaded("core") do Wait(10) end
        UseParticleFxAssetNextCall("core")
        StartParticleFxNonLoopedAtCoord("ent_brk_banknotes", D.Coords.x + Dir.x * 0.5, D.Coords.y + Dir.y * 0.5, D.Coords.z + 0.8, 0.0, 0.0, D.Heading, 1.5, false, false, false)
    end

    CreateThread(function()
        if Spill then Wait(400) end
        for Id, Offset in pairs(D.Drops) do
            if Active[Key] ~= R or not R.Spawned then return end
            if D.Drops[Id] and not R.Drops[Id] then SpawnDrop(Key, R, Id, Offset) end
            if Spill then Wait(150) end -- cash keeps spilling out
        end
    end)
end

local function Despawn(Key, Restore)
    local R = Active[Key]
    if not R or not R.Spawned then return end
    for Id in pairs(R.Drops) do DeleteDrop(R, Id) end
    for _, Obj in ipairs(R.Props) do DeleteEntity(Obj) end
    if Restore then SetATMHidden(FindATM(R.Data), false) end
    R.Spawned = false
end

-- Streams robbed ATMs in and out by distance, and keeps re-streamed map ATMs hidden
CreateThread(function()
    while true do
        Wait(2000)
        local Pos = GetEntityCoords(PlayerPedId())
        for Key, R in pairs(Active) do
            local Dist = #(Pos - R.Data.Coords)
            if not R.Spawned and Dist < 80.0 then
                Spawn(Key, false)
            elseif R.Spawned and Dist > 100.0 then
                Despawn(Key, false)
            elseif R.Spawned then
                local Atm = FindATM(R.Data)
                if Atm ~= R.Atm or IsEntityVisible(Atm) then R.Atm = Atm SetATMHidden(Atm, true) end
            end
        end
    end
end)

-- Pry minigame (UI in html/hints.html, same style as the trolley key hints). M = Config.ATMRobbery.Minigame like table,
-- Active() = false stops it. Also cl_fleeca_door.lua.

function PryMinigame(M, Active)
    local Stage, Fill, LastPress, Sent = 0, 0.0, 0, -1
    local Ends = GetGameTimer() + M.TimeLimit
    SendNUIMessage({ action = 'hints', hints = { { key = 'X', label = 'Stop prying' } } })

    while Stage < M.Stages do
        Wait(0)
        local Time = GetGameTimer()
        if not Active() or Time > Ends or IsEntityDead(PlayerPedId()) or not HoldingCrowbar() or IsDisabledControlJustPressed(0, 73) then
            break
        end

        for _, Control in ipairs(BlockedControls) do DisableControlAction(0, Control, true) end
        DisableControlAction(0, 38, true)
        DisableControlAction(0, 73, true)

        if IsDisabledControlJustPressed(0, 38) and Time - LastPress >= M.MinInterval then
            LastPress, Fill = Time, Fill + 1.0 / M.PressesPerStage
        end
        Fill = math.max(0.0, Fill - M.Decay * GetFrameTime())
        if Fill >= 1.0 then Stage, Fill = Stage + 1, 0.0 end

        local State = Stage + math.floor(Fill * 50) / 50
        if State ~= Sent then
            Sent = State
            SendNUIMessage({ action = 'mash', progress = Fill, stage = Stage, stages = M.Stages })
        end
    end

    SendNUIMessage({ action = 'mash' })
    SendNUIMessage({ action = 'hints' })
    return Stage >= M.Stages
end

local function StartPry(Entity)
    if Busy or not HoldingCrowbar() then return end
    if CurrentCops < C.RequiredCops then return FW.Functions.Notify("You can't do this now..", "error") end

    Busy = true
    local Result = FW.SendCallback("fw-heists:Server:ATMRobbery:Start", GetEntityCoords(Entity), GetEntityHeading(Entity), Config.ATMs[GetEntityModel(Entity)])
    if not Result.Key then
        Busy = false
        if Result.Error then FW.Functions.Notify(Result.Error, "error") end
        return
    end

    local Key, Ped = Result.Key, PlayerPedId()
    CurrentKey = Key
    TaskTurnPedToFaceEntity(Ped, Entity, 800)
    Wait(800)

    LoadDict(C.Anim.Dict)
    TaskPlayAnim(Ped, C.Anim.Dict, C.Anim.Name, 3.0, 3.0, -1, 1, 0, false, false, false)
    exports.interact:Disable(true)
    local Success = PryMinigame(C.Minigame, function() return CurrentKey == Key end)
    exports.interact:Disable(false)

    if Success then
        FW.TriggerServer("fw-heists:Server:ATMRobbery:Pry", Key)
        TriggerServerEvent("fw-mdw:Server:SendAlert:ATM", GetEntityCoords(Ped), FW.Functions.GetStreetLabel())
        Success = FW.Functions.CompactProgressbar(C.PryTime, "Prying open ATM..", false, true, {disableMovement = true, disableCarMovement = true, disableMouse = false, disableCombat = true}, { animDict = C.Anim.Dict, anim = C.Anim.Name, flags = 1 }, {}, {}, false)
    end
    StopAnimTask(Ped, C.Anim.Dict, C.Anim.Name, 1.0)

    if CurrentKey == Key then
        FW.TriggerServer(Success and "fw-heists:Server:ATMRobbery:Open" or "fw-heists:Server:ATMRobbery:Cancel", Key)
    end
    CurrentKey, Busy = nil, false
end

-- "Pry open" point on the side of the closest ATM, only while a crowbar is in hand.
-- Separate from the model point (fw-financials), which hides its "ATM" option through CanUseATM.
local function SetPryPoint(Entity)
    if PryPoint and PryPoint.Entity == Entity then return end
    if PryPoint then exports.interact:RemoveInteraction(PryPoint.Id) end
    PryPoint = nil
    if not Entity then return end

    PryPoint = {
        Entity = Entity,
        Id = exports.interact:AddLocalEntityInteraction({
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

RegisterNetEvent("fw-heists:Client:ATMRobbery:Prying", function(Key, Coords, Model)
    if #(GetEntityCoords(PlayerPedId()) - Coords) > 50.0 then return end
    local Atm = FindATM({ Coords = Coords, Model = Model })
    if Atm == 0 then return end

    Shaking[Key] = true
    local Ends = GetGameTimer() + C.PryTime
    while Shaking[Key] and GetGameTimer() < Ends do
        SetEntityCoordsNoOffset(Atm, Coords.x + (math.random() - 0.5) * 0.02, Coords.y + (math.random() - 0.5) * 0.02, Coords.z, false, false, false)
        if math.random() < 0.1 then
            PlaySoundFromCoord(-1, "Drill_Pin_Break", Coords.x, Coords.y, Coords.z, "DLC_HEIST_FLEECA_SOUNDSET", false, 15, false)
        end
        Wait(120)
    end
    SetEntityCoordsNoOffset(Atm, Coords.x, Coords.y, Coords.z, false, false, false)
    Shaking[Key] = nil
end)

RegisterNetEvent("fw-heists:Client:ATMRobbery:Open", function(Key, Data)
    Shaking[Key] = nil
    Despawn(Key, false)
    Active[Key] = { Data = Data }
    if #(GetEntityCoords(PlayerPedId()) - Data.Coords) < 80.0 then Spawn(Key, true) end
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
    Shaking[Key] = nil
    if CurrentKey == Key then CurrentKey = nil end -- server cancelled our robbery
    Despawn(Key, true)
    Active[Key] = nil
end)

local function Sync()
    for Key, Data in pairs(FW.SendCallback("fw-heists:Server:ATMRobbery:GetState") or {}) do
        if not Active[Key] then Active[Key] = { Data = Data } end
    end
end

AddEventHandler("FW:Client:OnPlayerLoaded", Sync)

CreateThread(function() -- resource restart while logged in
    Wait(2000)
    if FW.Functions.GetPlayerData().citizenid then Sync() end
end)

AddEventHandler("onResourceStop", function(Resource)
    if Resource ~= GetCurrentResourceName() then return end
    for Key in pairs(Active) do Despawn(Key, true) end
    if Busy then exports.interact:Disable(false) end
end)
