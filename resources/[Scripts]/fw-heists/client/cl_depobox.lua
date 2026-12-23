-- Deposit boxes in the Fleeca and Paleto vaults (config/sh_depobox.lua). Every client spawns its own local props, only in the bank it's in.
local C = Config.DepositBoxes
local Stages, Props = {}, {}               -- Stages[BankId][BoxId] (sv_depobox.lua), Props[BoxId] = { Door, Hole, Tin, Heading, Open }
local Current, L, Interior, Busy = nil, nil, 0, false -- bank the props are spawned in + its layout
for Id in pairs(C.Interiors) do Stages[Id] = {} end

-- Local prop without collision in the vault of the bank you're in. Also used by cl_fleeca_table.lua.
function CreateVaultProp(Model, Coords, Heading)
    local Hash = joaat(Model)
    RequestModel(Hash)
    local Timeout = GetGameTimer() + 5000
    while not HasModelLoaded(Hash) do
        if GetGameTimer() > Timeout then return print(('[fw-heists] Model %s did not load'):format(Model)) end
        Wait(10)
    end
    local Obj = CreateObjectNoOffset(Hash, Coords.x, Coords.y, Coords.z, false, false, false)
    SetEntityHeading(Obj, Heading)
    FreezeEntityPosition(Obj, true)
    SetEntityCollision(Obj, false, false)
    ForceRoomForEntity(Obj, Interior, joaat(L.Room)) -- the inside of a box lies behind the wall
    SetModelAsNoLongerNeeded(Hash)
    return Obj
end

local function DeleteProp(P, Key)
    if not P[Key] then return end
    exports.interact:RemoveInteractionByEntity(P[Key])
    DeleteEntity(P[Key])
    P[Key] = nil
end

-- Not through the wall from the room behind it
local function InFront(Entity) return GetOffsetFromEntityGivenWorldCoords(Entity, GetEntityCoords(PlayerPedId())).y < 0.0 end

local function Fingerprint()
    if not IsWearingHandshoes() and math.random(100) <= 85 then TriggerServerEvent('fw-police:Server:CreateEvidence', 'Fingerprint') end
end

local Scene = {} -- while drilling: { Bag, Drill }

local function EndScene()
    for _, Entity in pairs(Scene) do DeleteEntity(Entity) end
    Scene = {}
end

local function LockOffset(BoxId) return vector3(0.001 + L.Boxes[BoxId].Width * 0.871, 0.0, L.Lock.x) end

-- Bag down, drill out of the bag and on the lock, minigame, drill back in the bag. Cracked: open the door, the box stays in it (Take).
local function DrillLock(Id, BoxId, Door)
    local D, Ped, Heading = C.Drill, PlayerPedId(), GetEntityHeading(Door)
    local Origin = GetOffsetFromEntityInWorldCoords(Door, LockOffset(BoxId) - D.Tip)
    local Floor = C.Interiors[Id].z + L.SceneZ
    local Lift = math.max(0.0, math.min(Origin.z - Floor, D.MaxLift))
    local Tilt = math.asin((Origin.z - Floor - Lift) / D.Length)
    Origin = GetOffsetFromEntityInWorldCoords(Door, LockOffset(BoxId) - D.Tip + vector3(0.0, D.Length * (1.0 - math.cos(Tilt)), 0.0))
    Origin = vector3(Origin.x, Origin.y, Floor + Lift)

    local Start -- of the clip that plays
    local function Play(Clip, Loop, From) -- From: ms into the clip
        local Length = GetAnimDuration(D.Dict, Clip) * 1000
        From = From or 0
        Start = GetGameTimer() - From
        PlaySyncedScene(Origin, Heading, D.Dict, Clip, { [Scene.Bag] = 'bag_' .. Clip }, Loop, From / Length)
        return math.floor(Length)
    end
    local function WaitUntil(Time) Wait(math.max(0, Start + Time - GetGameTimer())) end
    local function Finish(Success) FW.TriggerServer('fw-heists:Server:DepositBox:Finish', Id, BoxId, Success) end

    TriggerEvent('fw-inventory:Client:ResetWeapon')
    exports['fw-assets']:RequestAnimationDict(D.Dict)
    exports['fw-assets']:RequestModelHash(D.Model)
    GoToSyncedScene(Id, Origin, Heading, D.Dict, 'intro')

    Scene.Bag = CreateSyncedProp(D.Bag, GetEntityCoords(Ped), Heading)
    local Duration = Play('intro')
    WaitUntil(D.Grab)
    Scene.Drill = CreateSyncedProp(D.Model, GetEntityCoords(Ped), Heading)
    AttachEntityToEntity(Scene.Drill, Ped, GetPedBoneIndex(Ped, 28422), 0.0, 0.0, 0.0, -math.deg(Tilt), 0.0, 0.0, false, false, false, false, 2, true)
    WaitUntil(Duration)

    Play('drill_straight_idle', true)
    local Success = exports['fw-minigames']:StartDrillMinigame({ Entity = Scene.Drill })
    if IsEntityDead(Ped) then
        Finish(false)
        return EndScene()
    end

    local Clip = Success and 'outro' or 'exit'
    Duration = Play(Clip)
    WaitUntil(D.Away[Clip])
    DeleteEntity(Scene.Drill)
    Scene.Drill = nil
    if Success then
        WaitUntil(D.Open)
        Finish(true)
        WaitUntil(D.Opened)
        Play(Clip, false, D.PickUp) -- skips the part where the robber takes the box
    else
        Finish(false)
        FW.Functions.Notify('You failed to drill the lock..', 'error')
    end
    WaitUntil(Duration)
    EndScene()
    ClearPedTasks(Ped)
    RemoveAnimDict(D.Dict)
end

local function Drill(Id, BoxId)
    if Busy then return end
    Busy = true
    local Result = FW.SendCallback('fw-heists:Server:DepositBox:Start', Id, BoxId)
    if Result ~= true then
        Busy = false
        return FW.Functions.Notify(Result, 'error')
    end

    TriggerServerEvent('fw-ui:Server:gain:stress', math.random(6, 12))
    TriggerServerEvent('fw-inventory:Server:DecayItem', L.Item, nil, math.random(10, 20) + 0.0)
    Fingerprint()
    DrillLock(Id, BoxId, Props[BoxId].Door)
    Busy = false
end

local function Take(Id, BoxId)
    if Busy then return end
    Busy = true
    local Anim = C.TakeAnim
    TaskTurnPedToFaceEntity(PlayerPedId(), Props[BoxId].Tin, 400)
    Wait(400)
    local Finished = FW.Functions.CompactProgressbar(C.TakeTime, 'Taking deposit box..', false, true, { disableMovement = true, disableCarMovement = true, disableMouse = false, disableCombat = true }, { animDict = Anim.Dict, anim = Anim.Name, flags = 1 }, {}, {}, false)
    StopAnimTask(PlayerPedId(), Anim.Dict, Anim.Name, 2.0)
    if Finished and Stages[Id][BoxId] == 'open' then FW.TriggerServer('fw-heists:Server:DepositBox:Take', Id, BoxId) end
    Busy = false
end

local function Swing(P)
    local Start = GetGameTimer()
    while P.Door and P.Open do
        local T = math.min((GetGameTimer() - Start) / C.OpenTime, 1.0)
        SetEntityHeading(P.Door, P.Heading - C.OpenAngle * (1.0 - (1.0 - T) ^ 3))
        if T == 1.0 then break end
        Wait(0)
    end
end

-- Brings the props of a box in line with its stage
local function Update(BoxId, Animate)
    local P, Id = Props[BoxId], Current
    if not P or not P.Door or P.Updating then return end -- a running update picks up the new stage itself
    P.Updating = true
    local Stage = Stages[Id][BoxId]
    local Open = Stage == 'open' or Stage == 'empty'

    if Open and not P.Hole then
        P.Hole = CreateVaultProp(L.Hole, GetEntityCoords(P.Door), P.Heading)
        if P.Hole then AttachEntityToEntity(P.Hole, P.Door, 0, LockOffset(BoxId) + vector3(0.0, L.Lock.y, 0.0), 0.0, 0.0, 0.0, false, false, false, false, 2, true) end
    end
    if Stage == 'open' and not P.Tin then
        P.Tin = CreateVaultProp(C.Tin, P.TinPos, P.Heading)
        if P.Tin then
            exports.interact:AddLocalEntityInteraction({
                entity = P.Tin, offset = vec3(0.0, -0.14, 0.06), distance = 3.0, interactDst = C.InteractDistance,
                options = { {
                    label = 'Take deposit box',
                    canInteract = function() return not Busy and P.Tin ~= nil and InFront(P.Tin) end,
                    action = function() CreateThread(function() Take(Id, BoxId) end) end,
                } },
            })
        end
    end
    P.Updating = false
    if Props[BoxId] ~= P then -- left the bank while a model loaded
        DeleteProp(P, 'Hole')
        return DeleteProp(P, 'Tin')
    end
    if Stage ~= Stages[Id][BoxId] then return Update(BoxId, Animate) end -- changed while a model loaded

    if Stage ~= 'open' then DeleteProp(P, 'Tin') end
    if not Open then DeleteProp(P, 'Hole') end
    if Open == P.Open then return end
    P.Open = Open
    if Open and Animate then return Swing(P) end
    SetEntityHeading(P.Door, Open and P.Heading - C.OpenAngle or P.Heading)
end

local function Despawn()
    for BoxId, P in pairs(Props) do
        Props[BoxId] = nil
        P.Open = false
        for _, Key in ipairs({ 'Tin', 'Hole', 'Door' }) do DeleteProp(P, Key) end
    end
    if Current ~= 'paleto' then TriggerEvent('fw-heists:Client:Fleeca:Left') end
    Current = nil
end

local function Spawn(Id)
    Current, L = Id, GetDepositLayout(Id)
    if Id ~= 'paleto' then TriggerEvent('fw-heists:Client:Fleeca:Entered', Id) end
    for BoxId, Box in ipairs(L.Boxes) do
        local Coords = GetDepositBoxCoords(Id, BoxId)
        local P = { Heading = Coords.w, Open = false }
        Props[BoxId] = P
        P.Door = CreateVaultProp(L.Door:format(BoxId), Coords, Coords.w)
        if Props[BoxId] ~= P then return DeleteProp(P, 'Door') end -- left the bank while the model loaded
        if P.Door then
            P.TinPos = GetOffsetFromEntityInWorldCoords(P.Door, Box.Width / 2 + 0.001, 0.160, -L.Height / 2 - 0.002) -- centred on the floor of the box
            exports.interact:AddLocalEntityInteraction({
                entity = P.Door, offset = vec3(Box.Width * 0.87, 0.0, 0.0), distance = 3.0, interactDst = C.InteractDistance,
                options = { {
                    label = ('Drill box %d'):format(Box.Number),
                    canInteract = function() return not Busy and not Stages[Id][BoxId] and P.Door ~= nil and InFront(P.Door) end,
                    action = function() CreateThread(function() Drill(Id, BoxId) end) end,
                } },
            })
            Update(BoxId)
        end
    end
end

local PaletoVault = FleecaToWorld('paleto', C.Layouts.paleto.Center).xyz

-- Nearest bank with deposit boxes + a point in its vault
local function GetCurrentBank()
    local Id, Bank = GetCurrentFleeca()
    if Id then return Id, Bank.Vault end
    if #(GetEntityCoords(PlayerPedId()) - PaletoVault) < 50.0 then return 'paleto', PaletoVault end
end

-- Spawned once the player is inside the bank, so the interior is loaded
CreateThread(function()
    while true do
        local Id, Vault = GetCurrentBank()
        local Inside = Id and GetInteriorAtCoords(Vault.x, Vault.y, Vault.z) or 0
        if Inside == 0 or GetInteriorFromEntity(PlayerPedId()) ~= Inside then Id = nil end
        if Id ~= Current and not (Current and Busy) then
            if Current then Despawn() end
            if Id then
                Interior = Inside
                Spawn(Id)
            end
        end
        Wait(Vault and 500 or 2000)
    end
end)

RegisterNetEvent('fw-heists:Client:DepositBox:Set', function(Id, BoxId, Stage)
    Stages[Id][BoxId] = Stage
    if Id == Current then Update(BoxId, true) end
end)

local function Sync()
    for _, S in ipairs(FW.SendCallback('fw-heists:Server:DepositBox:GetState') or {}) do
        Stages[S[1]][S[2]] = S[3]
        if S[1] == Current then Update(S[2]) end
    end
end

AddEventHandler('FW:Client:OnPlayerLoaded', Sync)

CreateThread(function() -- resource restart while logged in
    Wait(2000)
    if FW.Functions.GetPlayerData().citizenid then Sync() end
end)

AddEventHandler('onResourceStop', function(Resource)
    if Resource ~= GetCurrentResourceName() then return end
    EndScene()
    Despawn()
end)
