-- Elevators. Per tower: the car moving up and down the shaft (local prop, state from the server), the MLO's own sliding
-- door leaves (we slide them: open when the car is on that floor and you're near), and three fw-dui pages (html/panel.html):
--   car   = floor panel inside the car (zoom in, click a floor)
--   floor = indicator above the landing doors (where the car is)
--   call  = call button beside the landing doors (interact: Call elevator)
local Cfg = Config.Elevator
local ROOM = GetHashKey('room01') -- the stairwell MLOs (v_3dp_apt_stairs_01a / 01b) have one room
local URL = ('nui://%s/html/panel.html'):format(GetCurrentResourceName())
local Lifts = {}         -- [Tower] = { State, MoveStart, Int, Car, Frames = { [Floor] = entity }, Leaves = { [Floor] = { leaf, leaf } } }
local PanelOpen = false  -- Tower while zoomed in on its car panel

local function Ease(T) return T < 0.5 and 2 * T * T or 1 - (-2 * T + 2) ^ 2 / 2 end

local function LoadModel(Name)
    local Hash = GetHashKey(Name)
    if not IsModelInCdimage(Hash) then return nil end
    RequestModel(Hash)
    local Timeout = GetGameTimer() + 5000
    while not HasModelLoaded(Hash) and GetGameTimer() < Timeout do Citizen.Wait(10) end
    return HasModelLoaded(Hash) and Hash or nil
end

local function FloorZ(Floor) return Cfg.Car.z + (Floor - 1) * Config.FloorHeight end

-- Car height now: constant Speed with 0.5 s speed-up / slow-down (server: Duration = distance / Speed + 0.5 s).
local RAMP = 0.5
local function CarZ(L)
    local S = L.State
    if not S.Move then return FloorZ(S.Floor) end
    local From, To = FloorZ(S.Move.From), FloorZ(S.Move.To)
    local Dist, Total = math.abs(To - From), S.Move.Duration / 1000
    local T = math.min(Total, (GetGameTimer() - L.MoveStart) / 1000)
    local V = Dist / (Total - RAMP)
    local D = T < RAMP and 0.5 * V / RAMP * T * T
        or T < Total - RAMP and V * (T - RAMP / 2)
        or Dist - 0.5 * V / RAMP * (Total - T) ^ 2
    return From + (To > From and 1 or -1) * D
end

local function CarOrigin(Tower, Z)
    local St = Config.Towers[Tower].Stairs
    local P = ToWorld(St, vec3(Cfg.Car.x, Cfg.Car.y, Z))
    return vec4(P.x, P.y, P.z, (St.w + Cfg.Car.w) % 360.0)
end


-- SetEntityCoords takes an entity out of its interior room; put it straight back (else it renders as outdoors).
local function Place(L, Entity, P)
    SetEntityCoordsNoOffset(Entity, P.x, P.y, P.z, false, false, false)
    ForceRoomForEntity(Entity, L.Int, ROOM)
end

-- // MLO landing doors: we slide the map's own leaves (found by model at their spot, frozen, moved every frame) \\ --

local DOOR = GetHashKey(Cfg.DoorModel)

local function Leaves(Tower, Floor)
    local L = Lifts[Tower]
    L.Leaves = L.Leaves or {}
    if not L.Leaves[Floor] then
        L.Leaves[Floor] = {}
        for I, D in ipairs(Cfg.Doors) do
            local P = GetTowerPoint(Tower, D, Floor)
            local R = math.rad(P.w)
            L.Leaves[Floor][I] = { Base = P.xyz, Dir = vec3(math.cos(R), math.sin(R), 0.0), Open = 0.0 } -- Dir = leaf's own +x
        end
    end
    return L.Leaves[Floor]
end

-- Map objects stream in and out: (re)find the leaves of the floors near you.
local function FindLeaves(Tower, Floors)
    for Floor in pairs(Floors) do
        for _, D in ipairs(Leaves(Tower, Floor)) do
            if not D.Entity or not DoesEntityExist(D.Entity) then
                local E = GetClosestObjectOfType(D.Base.x, D.Base.y, D.Base.z, 1.2, DOOR, false, false, false)
                D.Entity = E ~= 0 and E or nil
                if D.Entity then FreezeEntityPosition(E, true) D.Placed = nil end
            end
        end
    end
end

-- // fw-dui pages \\ --

local function SurfaceId(Tower, Kind, Floor) return ('fw-apartments:%s:%s:%s'):format(Tower, Kind, Floor or '') end

local function Content(Tower, Mode, Here)
    local S = Lifts[Tower].State
    local Queue = {}
    for _, F in ipairs(S.Queue) do Queue[F] = true end
    return {
        Mode = Mode, Tower = Config.Towers[Tower].Label, Floors = Config.Floors, Floor = S.Floor, Here = Here, Queue = S.Queue,
        Moving = S.Move and (S.Move.To > S.Move.From and 'up' or 'down') or false, Target = S.Move and S.Move.To or false,
        Called = Here and (Queue[Here] or (S.Move and S.Move.To == Here)) or false,
    }
end

local function RefreshPages(Tower)
    local L = Lifts[Tower]
    if L.Car then exports['fw-dui']:SetSurfaceContent(SurfaceId(Tower, 'car'), Content(Tower, 'car')) end
    for Floor in pairs(L.Frames or {}) do
        exports['fw-dui']:SetSurfaceContent(SurfaceId(Tower, 'floor', Floor), Content(Tower, 'floor', Floor))
        exports['fw-dui']:SetSurfaceContent(SurfaceId(Tower, 'call', Floor), Content(Tower, 'call', Floor))
    end
end

-- Landing pages only on your floor and the ones next to it (fw-dui runs a browser per page).
local function SetLandings(Tower, Near)
    local L = Lifts[Tower]
    L.Frames = L.Frames or {}
    for Floor, E in pairs(L.Frames) do
        if not Near or not Near[Floor] then
            exports['fw-dui']:RemoveSurface(SurfaceId(Tower, 'floor', Floor))
            exports['fw-dui']:RemoveSurface(SurfaceId(Tower, 'call', Floor))
            DeleteEntity(E)
            L.Frames[Floor] = nil
        end
    end
    for Floor in pairs(Near or {}) do
        if not L.Frames[Floor] then
            local Hash = LoadModel(Cfg.FrameModel)
            if not Hash then return end
            local P, St = GetTowerPoint(Tower, Cfg.Frame, Floor), Config.Towers[Tower].Stairs
            local E = CreateObjectNoOffset(Hash, P.x, P.y, P.z, false, false, false) -- invisible copy: carries the pages
            SetEntityHeading(E, St.w)
            SetEntityAlpha(E, 0, false)
            SetEntityCollision(E, false, false)
            FreezeEntityPosition(E, true)
            ForceRoomForEntity(E, L.Int, ROOM)
            L.Frames[Floor] = E
            exports['fw-dui']:AddSurface(SurfaceId(Tower, 'floor', Floor), { Entity = E, Model = Cfg.FrameModel, Url = URL, Static = true, Content = Content(Tower, 'floor', Floor) })
            exports['fw-dui']:AddSurface(SurfaceId(Tower, 'call', Floor), { Entity = E, Model = Cfg.FrameModel .. ':call', Url = URL, Static = true, Content = Content(Tower, 'call', Floor) })
        end
    end
end

-- // Car panel: zoom in (fw-dui focus), click a floor (html/panel.html posts 'elevator:pick') \\ --

local function UsePanel(Tower)
    if PanelOpen or exports['fw-dui']:IsFocused() then return end
    if exports['fw-dui']:FocusSurface(SurfaceId(Tower, 'car'), { Mouse = true }) then PanelOpen = Tower end
end

RegisterNUICallback('elevator:pick', function(Data, Cb)
    Cb('ok')
    local Tower, Floor = PanelOpen, tonumber(Data and Data.floor)
    if not Tower or not Floor then return end
    PanelOpen = false
    exports['fw-dui']:StopFocus()
    TriggerServerEvent('fw-apartments:Server:Elevator:Call', Tower, Floor)
end)

AddEventHandler('fw-dui:Client:Closed', function(Name)
    if PanelOpen and Name == SurfaceId(PanelOpen, 'car') then PanelOpen = false end
end)

-- // Car \\ --

local function Spawn(Tower)
    local L = Lifts[Tower]
    local St = Config.Towers[Tower].Stairs
    local Int = GetInteriorAtCoords(St.x, St.y, St.z)
    if Int == 0 or not IsInteriorReady(Int) then return end -- stairwell not streamed in yet
    local Hash = LoadModel(Cfg.CarModel)
    if not Hash then return end
    L.Int = Int
    local O = CarOrigin(Tower, CarZ(L))
    L.Car = CreateObjectNoOffset(Hash, O.x, O.y, O.z, false, false, false)
    SetEntityHeading(L.Car, O.w)
    FreezeEntityPosition(L.Car, true)
    ForceRoomForEntity(L.Car, Int, ROOM)
    exports['interact']:AddLocalEntityInteraction({
        entity = L.Car, offset = Cfg.Panel, distance = 2.5, interactDst = 1.2,
        options = { { label = 'Floor panel', action = function() UsePanel(Tower) end } },
    })
    exports['fw-dui']:AddSurface(SurfaceId(Tower, 'car'), { Entity = L.Car, Model = Cfg.CarModel, Url = URL, Content = Content(Tower, 'car') })
end

local function Despawn(Tower)
    local L = Lifts[Tower]
    if not L or not L.Car then return end
    SetLandings(Tower, nil)
    for _, List in pairs(L.Leaves or {}) do
        for _, D in ipairs(List) do
            if D.Entity and DoesEntityExist(D.Entity) then SetEntityCoordsNoOffset(D.Entity, D.Base.x, D.Base.y, D.Base.z, false, false, false) end
            D.Entity, D.Open, D.Placed = nil, 0.0, nil
        end
    end
    exports['fw-dui']:RemoveSurface(SurfaceId(Tower, 'car'))
    exports['interact']:RemoveInteractionByEntity(L.Car)
    DeleteEntity(L.Car)
    L.Car, L.LastZ = nil, nil
end

-- // State from the server \\ --

local function SetState(Tower, S)
    local L = Lifts[Tower] or {}
    Lifts[Tower] = L
    L.State = S
    if S.Move then L.MoveStart = GetGameTimer() - (S.Move.Elapsed or 0) end

    RefreshPages(Tower)
end

RegisterNetEvent('fw-apartments:Client:Elevator', SetState)

Citizen.CreateThread(function()
    for Tower, S in pairs(FW.SendCallback('fw-apartments:Server:Elevator:State') or {}) do
        if not Lifts[Tower] then SetState(Tower, S) end
    end
end)

-- // Call buttons \\ --

Citizen.CreateThread(function()
    for Tower in pairs(Config.Towers) do
        for Floor = 1, Config.Floors do
            exports['interact']:AddInteraction({
                coords = GetTowerPoint(Tower, Cfg.Call, Floor).xyz, distance = 3.0, interactDst = 1.3,
                options = { { label = 'Call elevator', action = function() TriggerServerEvent('fw-apartments:Server:Elevator:Call', Tower, Floor) end } },
            })
        end
    end
end)

-- // Streaming (1 s): car near the stairwell, landing pages on your floor +-1 \\ --

Citizen.CreateThread(function()
    while true do
        local P = GetEntityCoords(PlayerPedId())
        for Tower, T in pairs(Config.Towers) do
            local L = Lifts[Tower]
            local Near = L and L.State and #(vector2(P.x, P.y) - vector2(T.Stairs.x, T.Stairs.y)) < Cfg.StreamDistance
            if Near and not L.Car then Spawn(Tower) elseif not Near and L and L.Car then Despawn(Tower) end
            if Near and L.Car then
                local Floor = math.floor((P.z - GetTowerPoint(Tower, Cfg.Car, 1).z) / Config.FloorHeight + 0.5) + 1
                local List = {}
                for F = Floor - 1, Floor + 1 do if F >= 1 and F <= Config.Floors then List[F] = true end end
                SetLandings(Tower, List)
                FindLeaves(Tower, List)
                L.NearFloors = List
            end
        end
        Citizen.Wait(1000)
    end
end)

-- // Every frame while a car is spawned: move it, carry riders \\ --

Citizen.CreateThread(function()
    while true do
        local Any = false
        for Tower, L in pairs(Lifts) do
            if L.Car then
                Any = true
                -- Car: while it travels it's pushed with collision (SlideObject), so it carries whoever stands in it
                -- like a platform (you keep walking, nobody is teleported). Standing still it's frozen in place.
                local Z = CarZ(L)
                local O = CarOrigin(Tower, Z)
                if L.State.Move then
                    if not L.Sliding then
                        L.Sliding = true
                        FreezeEntityPosition(L.Car, false)
                        SetEntityHasGravity(L.Car, false)
                    end
                    local C = GetEntityCoords(L.Car)
                    SlideObject(L.Car, O.x, O.y, O.z, math.abs(O.x - C.x), math.abs(O.y - C.y), math.abs(O.z - C.z), true)
                    SetEntityRotation(L.Car, 0.0, 0.0, O.w, 2, true)
                    ForceRoomForEntity(L.Car, L.Int, ROOM)
                elseif L.Sliding or Z ~= L.LastZ then
                    L.Sliding = false
                    FreezeEntityPosition(L.Car, true)
                    Place(L, L.Car, O)
                end
                L.LastZ = Z

                -- Going down the car drops away faster than you fall: you're attached to its floor where you stand
                -- until it stops. Going up the floor pushes you, so you can keep walking.
                local Ped, Move = PlayerPedId(), L.State.Move
                if Move and Move.To < Move.From and not L.Rider and not IsEntityAttached(Ped) then
                    local Off = GetOffsetFromEntityGivenWorldCoords(L.Car, GetEntityCoords(Ped))
                    local B = Cfg.CarBox
                    if Off.x >= B.MinX and Off.x <= B.MaxX and Off.y >= B.MinY and Off.y <= B.MaxY and Off.z >= -0.2 and Off.z <= 2.6 then
                        AttachEntityToEntity(Ped, L.Car, 0, Off.x, Off.y, Off.z, 0.0, 0.0, GetEntityHeading(Ped) - GetEntityHeading(L.Car), false, false, false, false, 2, true)
                        L.Rider = true
                    end
                end
                if L.Rider then
                    ForceRoomForGameViewport(L.Int, ROOM) -- keep the stairwell rendering around you
                    if not Move then
                        DetachEntity(Ped, true, false)
                        ClearRoomForGameViewport()
                        L.Rider = nil
                    end
                end

                -- Doors: open on the car's floor while you're near them, closed everywhere else.
                local S, Me, Step = L.State, GetEntityCoords(PlayerPedId()), GetFrameTime() * 1000 / Cfg.DoorTime
                for Floor in pairs(L.NearFloors or {}) do
                    for _, D in ipairs(Leaves(Tower, Floor)) do
                        local Want = (not S.Move and S.Floor == Floor and #(Me - D.Base) < Cfg.DoorRange) and 1.0 or 0.0
                        D.Open = Want > D.Open and math.min(Want, D.Open + Step) or math.max(Want, D.Open - Step)
                        if D.Entity and D.Placed ~= D.Open then
                            D.Placed = D.Open
                            Place(L, D.Entity, D.Base - D.Dir * (Ease(D.Open) * Cfg.DoorSlide))
                        end
                    end
                end

            end
        end
        Citizen.Wait(Any and 0 or 500)
    end
end)

AddEventHandler('onResourceStop', function(Res)
    if Res ~= GetCurrentResourceName() then return end
    for Tower, L in pairs(Lifts) do
        if L.Rider then DetachEntity(PlayerPedId(), true, false) ClearRoomForGameViewport() end
        Despawn(Tower)
    end
    if PanelOpen then exports['fw-dui']:StopFocus() end
end)
