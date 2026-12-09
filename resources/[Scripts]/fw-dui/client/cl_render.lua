-- Renderer. A scan (every Config.ScanInterval ms) works out what to draw within Config.DrawDistance: session pages
-- on the props in use, surfaces (cl_surfaces.lua, e.g. sticky notes) on their entity, the idle page on every other
-- screen prop. The frame loop only draws those quads (front side only) and idles while there's nothing to draw.
-- Surfaces are re-placed every frame (they follow a prop that moves); screens use the quad from the scan.
-- A prop can carry several screens (faces, e.g. both sides of a gas pump): quads + busy state are per face.

local Draws = {}   -- { { Q = world quad, Tex, Entity?, G? }, ... } built by the scan (Entity = follows it per frame)
local Quads = {}   -- [entity .. face name] = reused world quad table
Hidden = {}        -- [entity] = true: not drawn by the renderer (the editor draws its own preview there)

local function Key(Entity, D) return Entity .. D.Name end

-- Breakable models (gas pumps): a prop that's blown up / broken shows no screen. A respawned prop is a new entity.
function IsBroken(Entity)
    local D = Config.ModelsByHash[GetEntityModel(Entity)]
    return D ~= nil and D.Breakable == true
        and (HasObjectBeenBroken(Entity) or (GetEntityMaxHealth(Entity) > 0 and GetEntityHealth(Entity) <= 0))
end
exports('IsBroken', IsBroken)

local function Add(List, Entity, D, Tex, Follow)
    local G = Geometry(D)
    if not G then return end -- auto corners: the model isn't loaded yet
    local K = Key(Entity, D)
    local Q = WorldQuad(Entity, G, Quads[K])
    Quads[K] = Q
    List[#List + 1] = { Q = Q, Tex = Tex, Entity = Follow and Entity, G = Follow and G }
    return K
end

CreateThread(function()
    while true do
        local List, Busy, Seen = {}, {}, {}
        local C, Max = GetEntityCoords(PlayerPedId()), Config.DrawDistance

        for _, R in pairs(Sessions) do
            local D = Config.Find(R.Type)
            if D and #(R.Coords - C) <= Max + 1.0 then
                local E = R.Entity
                if not (E and DoesEntityExist(E) and #(GetEntityCoords(E) - R.Coords) < 0.35) then E = FindProp(D, R.Coords) R.Entity = E end
                if E then
                    Busy[Key(E, D)] = true -- in use: no idle page here, even while the session page loads / has no slot
                    local K = R.Page and R.Page.Loaded and not Hidden[E] and not IsBroken(E) and Add(List, E, D, R.Page.Tex)
                    if K then Seen[K] = true end
                end
            end
        end

        for _, Sf in pairs(Surfaces) do
            local E = Sf.Entity
            if Sf.Page and Sf.Page.Loaded and DoesEntityExist(E) and not Hidden[E] and not IsBroken(E) and #(GetEntityCoords(E) - C) <= Max then
                Busy[Key(E, Sf.Model)] = true -- until its page is loaded the idle page stays on
                local K = Add(List, E, Sf.Model, Sf.Page.Tex, not Sf.Static)
                if K then Seen[K] = true end
            end
        end

        for _, Obj in ipairs(GetGamePool('CObject')) do
            local Faces = Config.FacesByHash[GetEntityModel(Obj)]
            if Faces and not Hidden[Obj] and #(GetEntityCoords(Obj) - C) <= Max and not IsBroken(Obj) then
                for _, D in ipairs(Faces) do
                    if D.Idle and not Busy[Key(Obj, D)] then
                        local P = IdlePage(D)
                        local K = P and Add(List, Obj, D, P.Tex)
                        if K then Seen[K] = true end
                    end
                end
            end
        end

        for K in pairs(Quads) do
            if not Seen[K] then Quads[K] = nil end
        end
        Draws = List
        Wait(Config.ScanInterval)
    end
end)

CreateThread(function()
    while true do
        if #Draws == 0 then
            Wait(250)
        else
            local Cam = GetFinalRenderedCamCoord()
            for i = 1, #Draws do
                local Dr = Draws[i]
                if Dr.Entity then
                    if DoesEntityExist(Dr.Entity) then WorldQuad(Dr.Entity, Dr.G, Dr.Q) DrawQuad(Dr.Q, Dr.Tex, Cam) end
                else
                    DrawQuad(Dr.Q, Dr.Tex, Cam)
                end
            end
            Wait(0)
        end
    end
end)

-- The page now on Entity (session, surface or idle), for the editor's 'page' preview.
function PageOn(Entity)
    for _, R in pairs(Sessions) do
        if R.Entity == Entity and R.Page and R.Page.Loaded then return R.Page end
    end
    for _, Sf in pairs(Surfaces) do
        if Sf.Entity == Entity and Sf.Page and Sf.Page.Loaded then return Sf.Page end
    end
    local D = Config.ModelsByHash[GetEntityModel(Entity)]
    return D and D.Idle and IdlePage(D)
end

-- Every face (screen) of a prop in world space: { { Name, Center, Normal }, ... }, e.g. to tell which side of a
-- gas pump a player stands at.
exports('GetFaces', function(Entity)
    local Out = {}
    for _, D in ipairs(DoesEntityExist(Entity) and Config.FacesByHash[GetEntityModel(Entity)] or {}) do
        local G = Geometry(D)
        if G then
            local Q = WorldQuad(Entity, G)
            Out[#Out + 1] = { Name = D.Name, Center = Q.Center, Normal = Q.Normal }
        end
    end
    return Out
end)

-- Idle pages on / off for a model and its faces (fw-vehicles: pump screens only inside gas station zones).
-- The idle page itself is kept (Config.SpareTimeout), so switching back on is instant.
exports('SetModelIdle', function(Model, On)
    for _, D in pairs(Config.Models) do
        if D.Name == Model or D.Prop == Model then D.Idle = On and true or nil end
    end
end)
