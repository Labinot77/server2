-- Management tablet: one per unit, upright on the wall (a local prop for whoever is in that unit). Its screen is a
-- fw-dui surface with html/tablet.html; "Use tablet" zooms in with the cursor. Data and changes go through the
-- fw-housing tablet callbacks (owner-only actions, saved with the apartment), so nothing is duplicated here.
local Cfg = Config.Tablet
local SURFACE = 'apt-tablet'
local URL = ('nui://%s/html/tablet.html'):format(GetCurrentResourceName())
local Tablet = nil -- { Unit, HouseId, Entity }
local Focused = false

local function Push(Data, Toast)
    if Tablet then exports['fw-dui']:SetSurfaceContent(SURFACE, { App = Data, Toast = Toast, Tints = Config.Paint.Tints }) end
end

local function Refresh()
    if Tablet then Push(FW.SendCallback('fw-housing:Server:Tablet:Get', Tablet.HouseId)) end
end

-- Upright on the wall: screen (model +Z) into the room, the long side (model X or Y) vertical, back flush on the wall.
local function Mount(Obj, A)
    local Min, Max = GetModelDimensions(GetEntityModel(Obj))
    local Rad = math.rad(A.Origin.w)
    local C, S = math.cos(Rad), math.sin(Rad)
    local In = vector3(C * Cfg.Facing, S * Cfg.Facing, 0.0) -- unit +x, into the room
    local Up = vector3(0.0, 0.0, 1.0)
    local X, Y
    if Max.x - Min.x > Max.y - Min.y then X, Y = Up, vector3(In.y * Up.z, -In.x * Up.z, 0.0) -- Y = In x Up
    else Y, X = Up, vector3(-In.y, In.x, 0.0) end                                            -- X = Up x In
    local Mid = (Min + Max) / 2
    local At = ToWorld(A.Origin, Cfg.Wall) - X * Mid.x - Y * Mid.y + In * (0.005 - Min.z)
    SetEntityMatrix(Obj, Y.x, Y.y, Y.z, X.x, X.y, X.z, In.x, In.y, In.z, At.x, At.y, At.z)
end

local function Remove()
    if not Tablet then return end
    if Focused then exports['fw-dui']:StopFocus() Focused = false end
    exports['fw-dui']:RemoveSurface(SURFACE)
    exports['interact']:RemoveInteractionByEntity(Tablet.Entity)
    if DoesEntityExist(Tablet.Entity) then DeleteEntity(Tablet.Entity) end
    Tablet = nil
end

local function Spawn(A)
    local O = A.Origin
    local Int = GetInteriorAtCoords(O.x, O.y, O.z)
    local Hash = GetHashKey(Cfg.Model)
    RequestModel(Hash)
    local Timeout = GetGameTimer() + 5000
    while not HasModelLoaded(Hash) and GetGameTimer() < Timeout do Citizen.Wait(10) end
    if not HasModelLoaded(Hash) then return end

    local Obj = CreateObjectNoOffset(Hash, O.x, O.y, O.z, false, false, false)
    SetModelAsNoLongerNeeded(Hash)
    FreezeEntityPosition(Obj, true)
    Mount(Obj, A)
    if Int ~= 0 then ForceRoomForEntity(Obj, Int, GetHashKey(A.Room)) end

    Tablet = { Unit = A.Id, HouseId = Apartments[A.Id].HouseId, Entity = Obj }
    exports['fw-dui']:AddSurface(SURFACE, { Entity = Obj, Model = Cfg.Model, Url = URL, Content = {} })
    exports['interact']:AddLocalEntityInteraction({
        entity = Obj, distance = 2.5, interactDst = 1.2,
        options = { { label = 'Use tablet', action = function()
            Refresh()
            Focused = exports['fw-dui']:FocusSurface(SURFACE, { Mouse = true }) and true or false
        end } },
    })
    Refresh()
end

-- The page: { Do = action, Data = {...} } -> fw-housing (owner only), then the new state and a message.
RegisterNUICallback('tablet:action', function(Data, Cb)
    Cb('ok')
    if not Tablet or type(Data) ~= 'table' then return end
    if Data.Do == 'close' then exports['fw-dui']:StopFocus() return end
    if Data.Do == 'addkey' then -- the State ID input needs the cursor: leave the zoom, come back after
        exports['fw-dui']:StopFocus()
        local Input = exports['fw-ui']:CreateInput({ { Label = 'State ID', Name = 'Cid', Icon = 'fas fa-id-card' } })
        if Tablet then Focused = exports['fw-dui']:FocusSurface(SURFACE, { Mouse = true }) and true or false end
        if not Input or not Input.Cid or Input.Cid == '' then return end
        Data.Data = { Cid = Input.Cid }
    end
    local R = FW.SendCallback('fw-housing:Server:Tablet:Action', Tablet.HouseId, Data.Do, Data.Data)
    if not R or not Tablet then return end
    Push(R.Data, R.Msg and { text = R.Msg, ok = R.Ok })
    PlaySoundFrontend(-1, R.Ok and 'SELECT' or 'ERROR', 'HUD_FRONTEND_DEFAULT_SOUNDSET', true)
end)

AddEventHandler('fw-dui:Client:Closed', function(Name) if Name == SURFACE then Focused = false end end)

-- Every second: the tablet exists for the unit you're inside (your own or one you visit).
Citizen.CreateThread(function()
    while true do
        local P, Unit = GetEntityCoords(PlayerPedId()), nil
        for _, A in ipairs(Config.Apartments) do
            if math.abs(P.z - A.Origin.z) < 2.5 and IsInApartment(A, P) then Unit = A break end
        end
        local House = Unit and exports['fw-housing']:GetCurrentHouse()
        local Want = House and House.Mlo == Unit.Id and Unit or nil
        if Tablet and (not Want or Want.Id ~= Tablet.Unit or not DoesEntityExist(Tablet.Entity)) then Remove() end
        if Want and not Tablet then Spawn(Want) end
        Citizen.Wait(1000)
    end
end)

AddEventHandler('onResourceStop', function(Res) if Res == GetCurrentResourceName() then Remove() end end)
