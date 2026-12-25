-- Store registers. Every client swaps the map tills for local ones with a drawer that opens.
local C = Config.Register
local Tills, Open = {}, {} -- Tills[Id] = { Obj, Cash }, Open[Id] = { [Slot] = true }
local Busy, SentAlert, Screwdriver = false, false, nil

-- Screwdriver in the hand: using the item takes it out or puts it away

local function CanHold(Ped)
    return not (IsEntityDead(Ped) or IsPedInAnyVehicle(Ped, false) or IsPedArmed(Ped, 7)) and exports['fw-inventory']:HasEnoughOfItem(C.Item, 1)
end

local function PutAway()
    if Screwdriver then DeleteEntity(Screwdriver) end
    Screwdriver = nil
end

RegisterNetEvent("fw-heists:Client:ToggleScrewdriver", function()
    if Busy then return end
    if Screwdriver then return PutAway() end
    local Ped, H = PlayerPedId(), C.Hand
    if not CanHold(Ped) then return FW.Functions.Notify("You can't hold this now..", "error") end

    exports['fw-assets']:RequestModelHash(H.Model)
    if Screwdriver then return end
    local Pos = GetEntityCoords(Ped)
    local Obj = CreateObject(GetHashKey(H.Model), Pos.x, Pos.y, Pos.z, true, true, false)
    Screwdriver = Obj
    SetModelAsNoLongerNeeded(GetHashKey(H.Model))
    SetEntityCollision(Obj, false, false)
    AttachEntityToEntity(Obj, Ped, GetPedBoneIndex(Ped, H.Bone), H.Offset.x, H.Offset.y, H.Offset.z, H.Rotation.x, H.Rotation.y, H.Rotation.z, true, true, false, true, 2, true)

    while Screwdriver == Obj do
        Wait(500)
        if Screwdriver == Obj and not CanHold(PlayerPedId()) then PutAway() end
    end
end)

-- Robbery

-- The drawer opens towards the cashier, so only from behind the counter
local function IsBehindCounter(Obj)
    return GetOffsetFromEntityGivenWorldCoords(Obj, GetEntityCoords(PlayerPedId())).y < 0.0
end

-- Slides the last bit, so the hands of the animations meet the drawer
local function SlideTo(Ped, Pos, Heading)
    local From, Turn = GetEntityCoords(Ped), (Heading - GetEntityHeading(Ped) + 180.0) % 360.0 - 180.0
    if #(From.xy - Pos.xy) > 0.6 then return end -- something is in the way
    local Start, Done = GetGameTimer(), 0.0
    while Done < 1.0 do
        Wait(0)
        Done = math.min((GetGameTimer() - Start) / 250, 1.0)
        SetEntityCoordsNoOffset(Ped, From.x + (Pos.x - From.x) * Done, From.y + (Pos.y - From.y) * Done, From.z, false, false, false)
        SetEntityHeading(Ped, Heading - Turn * (1.0 - Done))
    end
end

local function StandAtTill(Obj, Stand)
    local Ped, Pos = PlayerPedId(), GetOffsetFromEntityInWorldCoords(Obj, Stand.x, Stand.y, 0.0)
    local Heading, Timeout = GetEntityHeading(Obj) + Stand.z, GetGameTimer() + 1500
    if #(GetEntityCoords(Ped).xy - Pos.xy) > 0.4 then
        TaskGoStraightToCoord(Ped, Pos.x, Pos.y, Pos.z, 1.0, 1500, Heading, 0.1)
        while GetGameTimer() < Timeout and #(GetEntityCoords(Ped).xy - Pos.xy) > 0.15 do Wait(50) end
        ClearPedTasks(Ped)
    end
    SlideTo(Ped, Pos, Heading)
end

local function SendAlert()
    if SentAlert or math.random() >= 0.8 then return end
    SentAlert = true
    TriggerServerEvent("fw-mdw:Server:SendAlert:StoreHeist", GetEntityCoords(PlayerPedId()), FW.Functions.GetStreetLabel())
    SetTimeout(30000, function() SentAlert = false end)
end

local function PryWithScrewdriver(Ped, Till)
    local P = C.Pry
    exports.interact:Disable(true) -- E is spammed right next to the shop ped
    LoadDict(P.Dict)
    StandAtTill(Till, P.Stand)
    TaskPlayAnim(Ped, P.Dict, P.Intro, 4.0, 4.0, -1, 2, 0.0, false, false, false)
    Wait(P.IntroTime)
    TaskPlayAnim(Ped, P.Dict, P.Loop, 8.0, 4.0, -1, 1, 0.0, false, false, false)
    local Success = exports['fw-ui']:StartPryMinigame(C.Minigame)
    StopAnimTask(Ped, P.Dict, P.Loop, 2.0)
    exports.interact:Disable(false)
    return Success
end

-- The drawer opens for everyone while the hands pull it
local function PullDrawer(Ped, Till, Id)
    local P = C.Pull
    LoadDict(P.Dict)
    StandAtTill(Till, P.Stand)
    TaskPlayAnim(Ped, P.Dict, P.Name, 4.0, 4.0, -1, 0, P.Start, false, false, false)
    Wait(P.DrawerAt)
    FW.TriggerServer("fw-heists:Server:Register:Finish", Id, true)
    Wait(P.Duration - P.DrawerAt)
    StopAnimTask(Ped, P.Dict, P.Name, 2.0)
end

local function PryOpen(Id)
    if Busy then return end
    Busy = true
    local Result = FW.SendCallback("fw-heists:Server:Register:Start", Id)
    if Result ~= true then
        Busy = false
        return FW.Functions.Notify(Result, "error")
    end

    SendAlert()
    TriggerServerEvent('fw-ui:Server:gain:stress', math.random(1, 3))
    if math.random(100) > 75 and not IsWearingHandshoes() then TriggerServerEvent("fw-police:Server:CreateEvidence", "Fingerprint") end

    local Ped, Till = PlayerPedId(), Tills[Id] and Tills[Id].Obj
    local Success = Till and PryWithScrewdriver(Ped, Till)
    if Success then
        PullDrawer(Ped, Till, Id)
    else
        FW.TriggerServer("fw-heists:Server:Register:Finish", Id, false)
        FW.Functions.Notify("The screwdriver slipped..", "error")
    end
    TriggerServerEvent('fw-inventory:Server:DecayItem', C.Item, nil, Success and 5.0 or 15.0)
    Busy = false
end

-- One grab empties the drawer: a stack disappears (for everyone) and is paid every PickupTime. Cancelling keeps the rest in the drawer.
local function GrabCash(Id)
    if Busy or not Open[Id] then return end
    Busy = true
    StandAtTill(Tills[Id].Obj, C.Cash.Stand)
    local Anim, Slots, Grabbing = C.Cash.Anim, {}, true
    for Slot in pairs(Open[Id] or {}) do Slots[#Slots + 1] = Slot end

    CreateThread(function()
        for _, Slot in ipairs(Slots) do
            Wait(C.Cash.PickupTime)
            if not Grabbing then return end
            FW.TriggerServer("fw-heists:Server:Register:Pickup", Id, Slot)
        end
    end)

    if Screwdriver then SetEntityVisible(Screwdriver, false, false) end -- would jump out of the hand in this animation
    FW.Functions.CompactProgressbar(#Slots * C.Cash.PickupTime + 200, "Grabbing cash..", false, true, { disableMovement = true, disableCarMovement = true, disableMouse = false, disableCombat = true }, { animDict = Anim.Dict, anim = Anim.Name, flags = 1 }, {}, {}, false)
    Grabbing = false
    StopAnimTask(PlayerPedId(), Anim.Dict, Anim.Name, 2.0)
    if Screwdriver then SetEntityVisible(Screwdriver, true, false) end
    Busy = false
end

-- Props

local function SetMapTill(Pos, Hidden)
    local Hash = GetHashKey(C.MapModel)
    if Hidden then CreateModelHide(Pos.x, Pos.y, Pos.z, 0.3, Hash, true) else RemoveModelHide(Pos.x, Pos.y, Pos.z, 0.3, Hash, false) end
end

local function DeleteTill(T)
    for _, Obj in pairs(T.Cash) do DeleteEntity(Obj) end
    if not T.Obj then return end
    exports.interact:RemoveInteractionByEntity(T.Obj)
    DeleteEntity(T.Obj)
end

local function Despawn(Id)
    local T = Tills[Id]
    if not T then return end
    Tills[Id] = nil
    SetMapTill(Config.Registers[Id], false)
    DeleteTill(T)
end

-- The cash hangs on the drawer, so it slides out with it
local function SpawnCash(Id)
    local T = Tills[Id]
    for Slot in pairs(Open[Id]) do
        local Pos = C.Cash.Slots[Slot]
        local Obj = CreateProp(C.Cash.Model, Config.Registers[Id].xyz, 0.0)
        if not Obj then return end
        if Tills[Id] ~= T or not Open[Id] or not Open[Id][Slot] then return DeleteEntity(Obj) end -- closed while the model loaded
        T.Cash[Slot] = Obj
        AttachEntityToEntity(Obj, T.Obj, GetEntityBoneIndexByName(T.Obj, C.Drawer.Bone), Pos.x, Pos.y, Pos.z, 0.0, 0.0, 0.0, false, false, false, false, 2, true)
    end
end

local function OpenDrawer(T, Clip, Start)
    LoadDict(C.Drawer.Dict)
    if not DoesEntityExist(T.Obj) then return end
    PlayEntityAnim(T.Obj, Clip, C.Drawer.Dict, 1000.0, false, true, false, Start, 0)
    Wait(0)
    SetEntityAnimSpeed(T.Obj, C.Drawer.Dict, Clip, C.Drawer.Speed)
end

local function Spawn(Id)
    local Pos, T = Config.Registers[Id], { Cash = {} }
    Tills[Id] = T
    T.Obj = CreateProp(C.Model, Pos.xyz, Pos.w)
    if not T.Obj then return end
    if Tills[Id] ~= T then return DeleteTill(T) end -- despawned while loading
    SetMapTill(Pos, true)

    exports.interact:AddLocalEntityInteraction({
        entity = T.Obj, distance = 3.0, interactDst = C.InteractDistance,
        options = {
            {
                label = 'Pry open register',
                canInteract = function() return Screwdriver and not Busy and not Open[Id] and IsBehindCounter(T.Obj) end,
                action = function() CreateThread(function() PryOpen(Id) end) end,
            },
            {
                label = 'Grab cash',
                canInteract = function() return not Busy and Open[Id] and next(Open[Id]) ~= nil and IsBehindCounter(T.Obj) end,
                action = function() CreateThread(function() GrabCash(Id) end) end,
            },
            {
                label = 'Inspect register',
                canInteract = function() return not Busy and IsLaw() end,
                action = function()
                    if Open[Id] then FW.Functions.Notify("This register has been pried open!", "error") else FW.Functions.Notify("This register looks fine..", "success") end
                end,
            },
        },
    })

    if Open[Id] then
        SpawnCash(Id)
        OpenDrawer(T, C.Drawer.Opened, 0.0)
    end
end

-- Spawned once the player is inside the store, so the tills land in the right interior
CreateThread(function()
    while true do
        local Ped, Near = PlayerPedId(), false
        local Pos, Interior = GetEntityCoords(Ped), GetInteriorFromEntity(Ped)
        for Id, Till in ipairs(Config.Registers) do
            local Dist = #(Pos - Till.xyz)
            if Dist < 50.0 then Near = true end
            if Tills[Id] then
                if Dist > 40.0 then Despawn(Id) end
            elseif Dist < 30.0 then
                local StoreInterior = GetInteriorAtCoords(Till.x, Till.y, Till.z)
                if StoreInterior == 0 or StoreInterior == Interior then Spawn(Id) end
            end
        end
        Wait(Near and 500 or 2000)
    end
end)

-- Sync

local function SetOpen(Id, Slots)
    Open[Id] = {}
    for _, Slot in ipairs(Slots) do Open[Id][Slot] = true end
end

RegisterNetEvent("fw-heists:Client:Register:Open", function(Id, Slots)
    SetOpen(Id, Slots)
    local T = Tills[Id]
    if not T or not T.Obj then return end -- still loading: spawns open
    SpawnCash(Id)
    OpenDrawer(T, C.Drawer.Open, C.Drawer.Start)
end)

RegisterNetEvent("fw-heists:Client:Register:RemoveCash", function(Id, Slot)
    if Open[Id] then Open[Id][Slot] = nil end
    local T = Tills[Id]
    if not T or not T.Cash[Slot] then return end
    DeleteEntity(T.Cash[Slot])
    T.Cash[Slot] = nil
end)

RegisterNetEvent("fw-heists:Client:Register:Close", function(Id)
    Open[Id] = nil
    Despawn(Id) -- respawns closed
end)

local function Sync()
    for _, T in ipairs(FW.SendCallback("fw-heists:Server:Register:GetState") or {}) do
        SetOpen(T.Id, T.Slots)
        Despawn(T.Id) -- respawns open
    end
end

AddEventHandler("FW:Client:OnPlayerLoaded", Sync)

CreateThread(function() -- resource restart while logged in
    Wait(2000)
    if FW.Functions.GetPlayerData().citizenid then Sync() end
end)

AddEventHandler("onResourceStop", function(Resource)
    if Resource ~= GetCurrentResourceName() then return end
    PutAway()
    if Busy then exports.interact:Disable(false) end
    for Id in pairs(Tills) do Despawn(Id) end
end)
