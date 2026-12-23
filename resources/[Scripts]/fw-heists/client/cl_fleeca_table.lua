-- Cash + gold on the vault table (Config.FleecaAdvanced.Table, server/sv_fleeca_table.lua). Every client has its own local
-- props, only in the bank it's in. While someone grabs a stack, a networked one plays the synced scene instead.
local C = Config.FleecaAdvanced.Table
local Current, Busy = nil, false
local Props, Stages = {}, {} -- [Spot] = entity / 'taking' | 'taken' | nil

local function Remove(Spot)
    if not Props[Spot] then return end
    exports.interact:RemoveInteractionByEntity(Props[Spot])
    DeleteEntity(Props[Spot])
    Props[Spot] = nil
end

local function CreateSynced(Model, Coords, Heading)
    exports['fw-assets']:RequestModelHash(Model)
    local Obj = CreateObjectNoOffset(joaat(Model), Coords.x, Coords.y, Coords.z, true, false, false)
    SetEntityHeading(Obj, Heading)
    SetEntityCollision(Obj, false, false)
    FreezeEntityPosition(Obj, true)
    SetModelAsNoLongerNeeded(joaat(Model))
    return Obj
end

local function Grab(Id, Spot)
    if not FW.SendCallback('fw-heists:Server:FleecaTable:Start', Id, Spot) then return FW.Functions.Notify("You can't do this right now..", 'error') end

    local Ped, Type, At = PlayerPedId(), C.Types[C.Spots[Spot].Type], FleecaToWorld(Id, C.Spots[Spot].Coords)
    local Stack = CreateSynced(Type.Model, At, At.w)
    local Bag = CreateSynced(C.Bag, GetEntityCoords(Ped), 0.0)
    exports['fw-assets']:RequestAnimationDict(Type.Dict)
    if not IsWearingHandshoes() and math.random(100) <= 85 then TriggerServerEvent('fw-police:Server:CreateEvidence', 'Fingerprint') end

    -- Origin of the animations, with the loot exactly where it lies
    local A, O = math.rad(At.w), C.SceneOffset
    local Origin = vector3(At.x - O.x * math.cos(A) + O.y * math.sin(A), At.y - O.x * math.sin(A) - O.y * math.cos(A), At.z - O.z)
    local function Play(Clip, StackClip)
        local Scene = NetworkCreateSynchronisedScene(Origin.x, Origin.y, Origin.z, 0.0, 0.0, At.w, 2, true, false, 1065353216, 0, 1.0)
        NetworkAddPedToSynchronisedScene(Ped, Scene, Type.Dict, Clip, 1.5, -4.0, 1, 16, 1148846080, 0)
        NetworkAddEntityToSynchronisedScene(Bag, Scene, Type.Dict, Clip .. '_bag', 4.0, -8.0, 1)
        if StackClip then NetworkAddEntityToSynchronisedScene(Stack, Scene, Type.Dict, StackClip, 4.0, -8.0, 1) end
        NetworkStartSynchronisedScene(Scene)
        return Scene, math.floor(GetAnimDuration(Type.Dict, Clip) * 1000)
    end

    local Start = GetAnimInitialOffsetPosition(Type.Dict, 'enter', Origin.x, Origin.y, Origin.z, 0.0, 0.0, At.w, 0.0, 2)
    TaskFollowNavMeshToCoord(Ped, Start.x, Start.y, Start.z, 1.0, 3000, 0.2, false, At.w)
    local Timeout = GetGameTimer() + 3000
    while GetGameTimer() < Timeout and #(GetEntityCoords(Ped).xy - Start.xy) > 0.35 do Wait(50) end

    local _, Duration = Play('enter')
    Wait(Duration)
    local Scene, GrabTime = Play('grab', Type.Clip)
    local Part = GrabLoop(Scene, 1.0, GrabTime)
    FW.TriggerServer('fw-heists:Server:FleecaTable:Finish', Id, Spot, Part)
    DeleteEntity(Stack)
    _, Duration = Play('exit')
    Wait(Duration)
    DeleteEntity(Bag)
    ClearPedTasks(Ped)
    RemoveAnimDict(Type.Dict)
end

local function Place(Spot)
    local Id, Type, At = Current, C.Types[C.Spots[Spot].Type], FleecaToWorld(Current, C.Spots[Spot].Coords)
    local Obj = CreateVaultProp(Type.Model, At, At.w)
    if not Obj then return end
    if Current ~= Id or Stages[Spot] or Props[Spot] then return DeleteEntity(Obj) end -- changed while the model loaded
    Props[Spot] = Obj
    exports.interact:AddLocalEntityInteraction({
        entity = Obj, offset = vec3(0.0, 0.0, 0.15), distance = 3.0, interactDst = 1.4,
        options = { {
            label = Type.Label,
            canInteract = function()
                local V = FleecaVault[Id]
                return not Busy and V ~= nil and V.Gate == 2
            end,
            action = function()
                if Busy then return end
                Busy = true
                CreateThread(function()
                    Grab(Id, Spot)
                    Busy = false
                end)
            end,
        } },
    })
end

local function Set(Spot, Stage)
    Stages[Spot] = Stage or nil
    if Stage then Remove(Spot) elseif not Props[Spot] then Place(Spot) end
end

AddEventHandler('fw-heists:Client:Fleeca:Entered', function(Id)
    if not Config.Fleeca[Id].Advanced then return end
    Current = Id
    local At = FleecaToWorld(Id, C.Center)
    for _, Model in ipairs(C.Hide) do CreateModelHide(At.x, At.y, At.z, 0.5, joaat(Model), true) end
    local List = FW.SendCallback('fw-heists:Server:FleecaTable:GetState', Id)
    for Spot in ipairs(C.Spots) do
        if Current ~= Id then return end
        Set(Spot, List[Spot])
    end
end)

AddEventHandler('fw-heists:Client:Fleeca:Left', function()
    Current = nil
    for Spot in ipairs(C.Spots) do Remove(Spot) end
end)

RegisterNetEvent('fw-heists:Client:FleecaTable:Set', function(Id, Spot, Stage)
    if Id == Current then Set(Spot, Stage) end
end)

AddEventHandler('onResourceStop', function(Resource)
    if Resource ~= GetCurrentResourceName() then return end
    for Spot in ipairs(C.Spots) do Remove(Spot) end
    for Id, Bank in ipairs(Config.Fleeca) do
        local At = Bank.Advanced and FleecaToWorld(Id, C.Center)
        for _, Model in ipairs(At and C.Hide or {}) do RemoveModelHide(At.x, At.y, At.z, 0.5, joaat(Model), false) end
    end
end)
