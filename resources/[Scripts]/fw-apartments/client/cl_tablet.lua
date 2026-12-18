-- Management tablet: furniture (hei_prop_dlc_tablet) the owner moves with F1 > Decorate; fw-housing spawns it. Here it
-- gets its screen (fw-dui surface, html/tablet.html) and "Use tablet". A unit without one gets it upright by the door.
-- Data and changes go through the fw-housing tablet callbacks (owner-only actions, saved with the apartment).
local Cfg = Config.Tablet
local SURFACE = 'apt-tablet'
local URL = ('nui://%s/html/tablet.html'):format(GetCurrentResourceName())
local HASH = GetHashKey(Cfg.Model)
local Tablet = nil -- { Unit, HouseId, Entity }
local Focused, Asked = false, {}
local App, Typed, Submit = nil, '', 0 -- last tablet data, the State ID being typed, Enter presses

-- Data nil = only the typed State ID changed.
local function Push(Data, Toast)
    if Data then App = Data end
    if Tablet then exports['fw-dui']:SetSurfaceContent(SURFACE, { App = App, Toast = Toast, Tints = Config.WallColors, Typed = Typed, Submit = Submit }) end
end

local function Refresh()
    if Tablet then Push(FW.SendCallback('fw-housing:Server:Tablet:Get', Tablet.HouseId)) end
end

local function Detach()
    if not Tablet then return end
    if Focused then exports['fw-dui']:StopFocus() Focused = false end
    exports['fw-dui']:RemoveSurface(SURFACE)
    if DoesEntityExist(Tablet.Entity) then exports['interact']:RemoveInteractionByEntity(Tablet.Entity) end
    Tablet = nil
end

local function Attach(A, Entity)
    Detach()
    Tablet = { Unit = A.Id, HouseId = A.HouseId, Entity = Entity }
    exports['fw-dui']:AddSurface(SURFACE, { Entity = Entity, Model = Cfg.Model, Url = URL, Content = {} })
    exports['interact']:AddLocalEntityInteraction({
        entity = Entity, distance = 2.5, interactDst = 1.2,
        options = { { label = 'Use tablet', action = function()
            Refresh()
            Focused = exports['fw-dui']:FocusSurface(SURFACE, { Mouse = true }) and true or false
        end } },
    })
    Refresh()
end

-- Upright on the wall by the door: screen (model +Z) into the room, long side (model X or Y) vertical, back on the wall.
local function DefaultSpot(A)
    RequestModel(HASH)
    local Timeout = GetGameTimer() + 5000
    while not HasModelLoaded(HASH) and GetGameTimer() < Timeout do Citizen.Wait(10) end
    if not HasModelLoaded(HASH) then return end
    local Min, Max = GetModelDimensions(HASH)
    local Rad = math.rad(A.Origin.w)
    local In, Up = vector3(math.cos(Rad), math.sin(Rad), 0.0), vector3(0.0, 0.0, 1.0)
    local X, Y
    if Max.x - Min.x > Max.y - Min.y then X, Y = Up, vector3(In.y, -In.x, 0.0) else Y, X = Up, vector3(-In.y, In.x, 0.0) end
    local Mid = (Min + Max) / 2
    local At = ToWorld(A.Origin, Cfg.Wall) - X * Mid.x - Y * Mid.y + In * (0.005 - Min.z)
    local Obj = CreateObjectNoOffset(HASH, At.x, At.y, At.z, false, false, false)
    SetEntityMatrix(Obj, Y.x, Y.y, Y.z, X.x, X.y, X.z, In.x, In.y, In.z, At.x, At.y, At.z)
    local C, R = GetEntityCoords(Obj), GetEntityRotation(Obj, 2)
    DeleteEntity(Obj)
    SetModelAsNoLongerNeeded(HASH)
    TriggerServerEvent('fw-apartments:Server:Tablet:Default', { x = C.x, y = C.y, z = C.z }, { x = R.x, y = R.y, z = R.z })
end

-- The page: { Do = action, Data = {...} } -> fw-housing (owner only), then the new state and a message.
RegisterNUICallback('tablet:action', function(Data, Cb)
    Cb('ok')
    if not Tablet or type(Data) ~= 'table' then return end
    if Data.Do == 'close' then exports['fw-dui']:StopFocus() return end
    if Data.Do == 'addkey' then -- the State ID typed on the screen + the permissions picked on the page
        if Typed == '' then return Push(nil, { text = 'Enter a State ID.', ok = false }) end
        Data.Data = { Cid = Typed, Perms = type(Data.Data) == 'table' and Data.Data.Perms or nil }
        Typed = ''
    end
    local R = FW.SendCallback('fw-housing:Server:Tablet:Action', Tablet.HouseId, Data.Do, Data.Data)
    if not R or not Tablet then return end
    Push(R.Data, R.Msg and { text = R.Msg, ok = R.Ok })
    PlaySoundFrontend(-1, R.Ok and 'SELECT' or 'ERROR', 'HUD_FRONTEND_DEFAULT_SOUNDSET', true)
end)

AddEventHandler('fw-dui:Client:Closed', function(Name) if Name == SURFACE then Focused = false end end)

-- Typing the State ID (fw-dui typing, like the ATM): letters / digits, Backspace, Enter = Give keys.
AddEventHandler('fw-dui:Client:Key', function(Name, Key)
    if Name ~= SURFACE or not Tablet then return end
    if Key:match('^%w$') and #Typed < 16 then Typed = Typed .. Key:upper()
    elseif Key == 'Backspace' then Typed = Typed:sub(1, -2)
    elseif Key == 'Enter' then Submit = Submit + 1
    else return end
    Push()
end)

-- Every second: find the unit's tablet prop (it moves / respawns when the owner decorates) and keep the screen on it.
Citizen.CreateThread(function()
    while true do
        local P, Unit = GetEntityCoords(PlayerPedId()), nil
        for _, A in ipairs(Config.Apartments) do
            if math.abs(P.z - A.Origin.z) < 2.5 and IsInApartment(A, P) then Unit = A break end
        end
        local House = Unit and exports['fw-housing']:GetCurrentHouse()
        local Decor = nil
        if House and House.Mlo == Unit.Id then
            for _, D in ipairs(House.Decorations or {}) do
                if D.Model == Cfg.Model then Decor = D break end
            end
            local Me = FW.Functions.GetPlayerData().citizenid
            if Decor then Asked[Unit.Id .. Me] = nil end -- deleted later: put back by the door
            if not Decor and not House.Stripped and House.Owner == Me and not Asked[Unit.Id .. Me] then
                Asked[Unit.Id .. Me] = true
                DefaultSpot(Unit)
            end
        end
        local Entity = Decor and GetClosestObjectOfType(Decor.Coords.x, Decor.Coords.y, Decor.Coords.z, 0.3, HASH, false, false, false) or 0
        if Entity ~= 0 and (not Tablet or Tablet.Entity ~= Entity) then Attach(Unit, Entity)
        elseif Entity == 0 and Tablet then Detach() end
        Citizen.Wait(1000)
    end
end)

AddEventHandler('onResourceStop', function(Res) if Res == GetCurrentResourceName() then Detach() end end)
