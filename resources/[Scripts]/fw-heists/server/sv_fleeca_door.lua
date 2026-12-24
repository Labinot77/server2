-- Staff door of every Fleeca (Config.FleecaDoor): pried open with a crowbar once the branch is offline.
local C = Config.FleecaDoor
local Crowbar = joaat(C.Item)
local MinTime = C.PryTime * 0.9 + C.Minigame.Stages * C.Minigame.PressesPerStage * C.Minigame.MinInterval * 0.9
local Prying = {} -- [FleecaId] = { Owner, Time }

local function State(Id, Name) return DataManager.Get(GetFleecaPrefix(Id) .. Name, 0) end

local function CanPry(Source, Id)
    local Player, Bank, Ped = FW.Functions.GetPlayer(Source), Config.Fleeca[Id], GetPlayerPed(Source)
    return Player and Bank and not Player.PlayerData.metadata.isdead and #(GetEntityCoords(Ped) - Bank.StaffDoor) <= C.MaxDistance
        and GetSelectedPedWeapon(Ped) == Crowbar and Player.Functions.GetItemByName(C.Item) ~= nil
end

function OpenFleecaStaffDoor(Id) -- also /fleecatest staff
    DataManager.Set(GetFleecaPrefix(Id) .. 'door-lockpicked', 1)
    TriggerEvent('fw-doors:Server:SetLockStateById', Config.Fleeca[Id].DoorIds[1], 0)
end

-- true or the reason it's refused
FW.Functions.CreateCallback('fw-heists:Server:FleecaDoor:Start', function(Source, Cb, Id)
    if not CanPry(Source, Id) then return Cb('You need a crowbar in your hands..') end
    if State(Id, 'powerbox') == 0 then return Cb('The alarm is still online, cut the internet connection outside first..') end
    if State(Id, 'door-lockpicked') == 1 then return Cb('The door is already open..') end

    local Now, P = GetGameTimer(), Prying[Id]
    if P and P.Owner ~= Source and GetPlayerPing(P.Owner) > 0 and Now - P.Time < C.Minigame.TimeLimit + C.PryTime + 5000 then
        return Cb('Someone is already on it..')
    end
    Prying[Id] = { Owner = Source, Time = Now }
    Cb(true)
end)

FW.RegisterServer('fw-heists:Server:FleecaDoor:Finish', function(Source, Id, Success)
    local P = Prying[Id]
    if not P or P.Owner ~= Source then return end
    Prying[Id] = nil
    if Success == true and GetGameTimer() - P.Time >= MinTime and State(Id, 'powerbox') ~= 0 and CanPry(Source, Id) then OpenFleecaStaffDoor(Id) end
end)
