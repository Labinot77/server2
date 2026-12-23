-- Staff door of every Fleeca (Config.FleecaDoor, server/sv_fleeca_door.lua): "Pry open" while a crowbar is in hand.
-- Once open it's a normal fw-doors door that swings when you walk into it.
local C = Config.FleecaDoor
local Busy, Point = false, nil -- Point = { Id = interaction, FleecaId }

local function DoorAt(Id)
    local P = Config.Fleeca[Id].StaffDoor
    local Door = GetClosestObjectOfType(P.x, P.y, P.z, 1.0, joaat(C.Model), false, false, false)
    return Door ~= 0 and Door or nil
end

local function ClearPoint()
    if Point then exports.interact:RemoveInteraction(Point.Id) end
    Point = nil
end

local function Pry(Id, Door)
    local Result = FW.SendCallback('fw-heists:Server:FleecaDoor:Start', Id)
    if Result ~= true then return FW.Functions.Notify(Result, 'error') end

    local Ped, A = PlayerPedId(), C.Anim
    if not IsWearingHandshoes() and math.random(100) <= 85 then TriggerServerEvent('fw-police:Server:CreateEvidence', 'Fingerprint') end
    TaskTurnPedToFaceEntity(Ped, Door, 800)
    exports['fw-assets']:RequestAnimationDict(A.Dict)
    Wait(800)
    TaskPlayAnim(Ped, A.Dict, A.Name, 3.0, 3.0, -1, 1, 0, false, false, false)

    exports.interact:Disable(true)
    local Success = PryMinigame(C.Minigame, function() return true end)
    exports.interact:Disable(false)
    if Success then
        Success = FW.Functions.CompactProgressbar(C.PryTime, 'Prying open the door..', false, true,
            { disableMovement = true, disableCarMovement = true, disableMouse = false, disableCombat = true },
            { animDict = A.Dict, anim = A.Name, flags = 1 }, {}, {}, false)
    end
    StopAnimTask(Ped, A.Dict, A.Name, 1.0)
    FW.TriggerServer('fw-heists:Server:FleecaDoor:Finish', Id, Success == true)
    if Success then ClearPoint() end
end

-- On the edge opposite the hinge, so it doesn't cover the door's own lock prompt (fw-doors).
local function SetPoint(Id, Door)
    ClearPoint()
    local Min, Max = GetModelDimensions(GetEntityModel(Door))
    local Edge = math.abs(Min.x) > Max.x and Min.x + 0.12 or Max.x - 0.12
    Point = { FleecaId = Id, Id = exports.interact:AddInteraction({
        name = 'fleeca_staff_door_' .. Id, coords = GetOffsetFromEntityInWorldCoords(Door, Edge, 0.0, -0.05), distance = 4.0, interactDst = 1.3,
        options = { { label = 'Pry open', canInteract = function() return not Busy and HoldingCrowbar() end,
            action = function()
                if Busy then return end
                Busy = true
                CreateThread(function()
                    Pry(Id, Door)
                    Busy = false
                end)
            end } },
    }) }
end

CreateThread(function()
    while true do
        local Near
        if HoldingCrowbar() then
            local Pos = GetEntityCoords(PlayerPedId())
            for Id, Bank in ipairs(Config.Fleeca) do
                if #(Pos - Bank.StaffDoor) < 5.0 then Near = Id break end
            end
        end
        if not Busy then
            local Door = Near and DataManager.Get(GetFleecaPrefix(Near) .. 'door-lockpicked', 0) ~= 1 and DoorAt(Near)
            if not Door then ClearPoint() elseif not Point or Point.FleecaId ~= Near then SetPoint(Near, Door) end
        end
        Wait(Near and 1000 or 1500)
    end
end)
