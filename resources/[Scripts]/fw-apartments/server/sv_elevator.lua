-- One elevator per tower. The server owns where the car is and where it goes; every client animates it from that.
local Cfg = Config.Elevator
local Elevators = {} -- [Tower] = { Floor, Queue = {}, Move = { From, To, Start, Duration } }

local function State(E)
    return { Floor = E.Floor, Queue = E.Queue,
        Move = E.Move and { From = E.Move.From, To = E.Move.To, Duration = E.Move.Duration, Elapsed = GetGameTimer() - E.Move.Start } }
end

local function Broadcast(Tower) TriggerClientEvent('fw-apartments:Client:Elevator', -1, Tower, State(Elevators[Tower])) end

local function Run(Tower)
    local E = Elevators[Tower]
    while true do
        local To = E.Queue[1]
        if not To then
            Citizen.Wait(200)
        else
            if To ~= E.Floor then
                local Duration = math.floor(math.abs(To - E.Floor) * Config.FloorHeight / Cfg.Speed * 1000) + 500 -- +0.5 s for speeding up / slowing down
                E.Move = { From = E.Floor, To = To, Start = GetGameTimer(), Duration = Duration }
                Broadcast(Tower)
                Citizen.Wait(Duration)
                E.Floor, E.Move = To, nil
            end
            table.remove(E.Queue, 1)
            Broadcast(Tower)
            Citizen.Wait(Cfg.OpenTime) -- doors are open while it waits here
        end
    end
end

for Tower in pairs(Config.Towers) do
    Elevators[Tower] = { Floor = 1, Queue = {} }
    Citizen.CreateThread(function() Run(Tower) end)
end

-- Call button on a landing, or a floor picked on the panel in the car.
RegisterNetEvent('fw-apartments:Server:Elevator:Call', function(Tower, Floor)
    local Src, E = source, Elevators[Tower]
    Floor = math.tointeger(tonumber(Floor))
    if not E or not Floor or Floor < 1 or Floor > Config.Floors then return end
    local S, P = Config.Towers[Tower].Stairs, GetEntityCoords(GetPlayerPed(Src))
    if #(vector2(P.x, P.y) - vector2(S.x, S.y)) > 20.0 then return end -- only from that stairwell / car
    if not E.Move and E.Floor == Floor and #E.Queue == 0 then return end -- already here
    for _, F in ipairs(E.Queue) do if F == Floor then return end end
    E.Queue[#E.Queue + 1] = Floor
    Broadcast(Tower)
end)

FW.Functions.CreateCallback('fw-apartments:Server:Elevator:State', function(_, Cb)
    local List = {}
    for Tower, E in pairs(Elevators) do List[Tower] = State(E) end
    Cb(List)
end)
