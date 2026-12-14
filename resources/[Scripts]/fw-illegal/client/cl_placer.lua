-- Placement mode for placeables (same controls as fw-housing's furniture editor): a see-through preview that
-- follows the crosshair, green / red outline for valid / invalid, scroll to rotate, arrows for height.
local UI = exports['fw-ui']
local Controls = { 14, 15, 16, 17, 24, 25, 37, 44, 45, 140, 141, 142, 172, 173, 174, 175, 177, 199, 200, 257, 261, 262 }

local function Raycast(Distance, Ignore)
    local From, Rot = GetGameplayCamCoord(), GetGameplayCamRot(2)
    local X, Z = math.rad(Rot.x), math.rad(Rot.z)
    local Dir = vector3(-math.sin(Z) * math.abs(math.cos(X)), math.cos(Z) * math.abs(math.cos(X)), math.sin(X))
    local To = From + Dir * Distance
    local Ray = StartExpensiveSynchronousShapeTestLosProbe(From.x, From.y, From.z, To.x, To.y, To.z, 1 + 16, Ignore, 4)
    local _, Hit, Coords, Normal = GetShapeTestResult(Ray)
    return Hit == 1, Coords, Normal
end

-- Valid spot: on a flat-ish surface, in reach, above ground and water, allowed by Config.Placement.Check.
local function Validate(Type, Pos, Surface, Normal)
    if not Surface then return false end
    if #(GetEntityCoords(PlayerPedId()) - Pos) > Config.Placement.MaxDistance then return false, 'Too far away.' end
    if Normal.z < 0.8 then return false, 'This surface is too steep.' end
    local Found, Ground = GetGroundZFor_3dCoord(Pos.x, Pos.y, Pos.z + 0.5, false)
    if Found and Pos.z < Ground - 0.1 then return false, 'You can\'t place that underground.' end
    local InWater, Water = GetWaterHeight(Pos.x, Pos.y, Pos.z)
    if InWater and Water > Pos.z then return false, 'You can\'t place that in water.' end
    return Config.Placement.Check(Type, Pos, Placeables.Objects)
end

local function Outline(Ent, R, G, B)
    if SetEntityDrawOutline == nil then return end
    SetEntityDrawOutline(Ent, true)
    SetEntityDrawOutlineColor(R, G, B, 255)
end

-- Yields. Returns Coords, Heading when confirmed, nil when cancelled.
function RunPlacement(Type)
    local T = Config.Placeables[Type]
    local Hash = joaat(T.Model)
    exports['fw-assets']:RequestModelHash(Hash)
    local Min = GetModelDimensions(Hash)
    local Ped = PlayerPedId()
    local Start = GetOffsetFromEntityInWorldCoords(Ped, 0.0, 1.5, 0.0)

    local Ghost = CreateObjectNoOffset(Hash, Start.x, Start.y, Start.z, false, false, false)
    SetEntityCollision(Ghost, false, false)
    SetEntityAlpha(Ghost, 200, false)
    FreezeEntityPosition(Ghost, true)
    SetModelAsNoLongerNeeded(Hash)

    local Heading, Height, Base, Normal = GetEntityHeading(Ped), 0.0, Start, vector3(0.0, 0.0, 1.0)
    local Result, Surface, Reason, LastNotify = nil, false, nil, 0

    while true do
        Citizen.Wait(0)
        for _, C in ipairs(Controls) do DisableControlAction(0, C, true) end
        if IsEntityDead(Ped) or IsPedInAnyVehicle(Ped, false) then break end

        local Hit, Coords, N = Raycast(Config.Placement.MaxDistance + 4.0, Ghost)
        Surface = Hit
        if Hit then Base, Normal = Coords, N end

        local Fine = IsControlPressed(0, 21) -- SHIFT
        if IsDisabledControlJustPressed(0, 15) then Heading = Heading + (Fine and 1.0 or 15.0) end
        if IsDisabledControlJustPressed(0, 14) then Heading = Heading - (Fine and 1.0 or 15.0) end
        if IsDisabledControlPressed(0, 174) then Heading = Heading + (Fine and 0.25 or 1.5) end
        if IsDisabledControlPressed(0, 175) then Heading = Heading - (Fine and 0.25 or 1.5) end
        if IsDisabledControlPressed(0, 172) then Height = math.min(Config.Placement.MaxHeight, Height + 0.005) end
        if IsDisabledControlPressed(0, 173) then Height = math.max(0.0, Height - 0.005) end
        if IsDisabledControlJustPressed(0, 45) then Height = 0.0 end
        Heading = Heading % 360.0

        local Pos = vector3(Base.x, Base.y, Base.z - Min.z + Height)
        SetEntityCoordsNoOffset(Ghost, Pos.x, Pos.y, Pos.z, false, false, false)
        SetEntityHeading(Ghost, Heading)

        local Valid
        Valid, Reason = Validate(Type, Pos, Surface, Normal)
        Outline(Ghost, Valid and 46 or 220, Valid and 204 or 53, Valid and 113 or 69)
        UI:ShowKeyHints({ { '', T.Label }, { 'LMB', 'Place' }, { 'SCROLL', 'Rotate' }, { 'SHIFT', 'Fine' }, { { 'UP', 'DOWN' }, 'Height' }, { 'R', 'Reset' }, { 'BACKSPACE', 'Cancel' } })

        if IsDisabledControlJustPressed(0, 24) or IsControlJustPressed(0, 191) then
            if Valid then
                Result = { Pos, Heading }
                break
            elseif GetGameTimer() - LastNotify > 1500 then
                LastNotify = GetGameTimer()
                FW.Functions.Notify(Reason or 'You can\'t place that here.', 'error')
            end
        end
        if IsDisabledControlJustPressed(0, 177) or IsDisabledControlJustPressed(0, 200) or IsDisabledControlJustPressed(0, 25) then break end
    end

    DeleteEntity(Ghost)
    UI:HideKeyHints()
    -- Swallow the key press so ESC doesn't open the pause menu right after cancelling.
    local Release = GetGameTimer() + 300
    while GetGameTimer() < Release do
        for _, C in ipairs(Controls) do DisableControlAction(0, C, true) end
        Citizen.Wait(0)
    end
    if Result then return Result[1], Result[2] end
end
