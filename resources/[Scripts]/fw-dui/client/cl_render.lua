-- Renderer. A scan (every Config.ScanInterval ms) works out what to draw within Config.DrawDistance: session pages
-- on the props in use, surfaces (cl_surfaces.lua, e.g. sticky notes) on their entity, the idle page on every other
-- screen prop. The frame loop only draws those quads (front side only) and idles while there's nothing to draw.
-- Surfaces are re-placed every frame (they follow a prop that moves); screens use the quad from the scan.

local Draws = {}   -- { { Q = world quad, Tex, Entity?, G? }, ... } built by the scan (Entity = follows it per frame)
local Quads = {}   -- [entity] = reused world quad table
Hidden = {}        -- [entity] = true: not drawn by the renderer (the editor draws its own preview there)

local function Add(List, Entity, D, Tex, Follow)
    local G = Geometry(D)
    if not G then return end -- auto corners: the model isn't loaded yet
    local Q = WorldQuad(Entity, G, Quads[Entity])
    Quads[Entity] = Q
    List[#List + 1] = { Q = Q, Tex = Tex, Entity = Follow and Entity, G = Follow and G }
    return true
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
                    Busy[E] = true -- in use: no idle page here, even while the session page loads / has no slot
                    if R.Page and R.Page.Loaded and not Hidden[E] and Add(List, E, D, R.Page.Tex) then Seen[E] = true end
                end
            end
        end

        for _, Sf in pairs(Surfaces) do
            local E = Sf.Entity
            if Sf.Page and Sf.Page.Loaded and DoesEntityExist(E) and not Hidden[E] and #(GetEntityCoords(E) - C) <= Max then
                Busy[E] = true
                if Add(List, E, Sf.Model, Sf.Page.Tex, true) then Seen[E] = true end
            end
        end

        for _, Obj in ipairs(GetGamePool('CObject')) do
            local D = Config.ModelsByHash[GetEntityModel(Obj)]
            if D and D.Idle and not Busy[Obj] and not Hidden[Obj] and #(GetEntityCoords(Obj) - C) <= Max then
                local P = IdlePage(D)
                if P and Add(List, Obj, D, P.Tex) then Seen[Obj] = true end
            end
        end

        for E in pairs(Quads) do
            if not Seen[E] then Quads[E] = nil end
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
