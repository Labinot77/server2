-- Screen geometry: a model's four corners (prop space) -> the quad the page is drawn on, in world space.
-- The local part (fit to the page's aspect, offset off the glass) is cached per model until its corners change;
-- the world part is one GetEntityMatrix per prop, done by the renderer's scan, not every frame.

local function Lerp(A, B, T) return A + (B - A) * T end

local function Normalize(V)
    local L = #V
    return L > 0 and V / L or vector3(0.0, 0.0, 1.0)
end

local function Cross(A, B) return vector3(A.y * B.z - A.z * B.y, A.z * B.x - A.x * B.z, A.x * B.y - A.y * B.x) end
Cross3 = Cross

-- The page's shown part (Viewport, % of the page) as UVs + its aspect ratio.
local function PageArea(D)
    local V = D.Viewport or { 0.0, 0.0, 100.0, 100.0 }
    local U0, V0, U1, V1 = V[1] / 100, V[2] / 100, (V[1] + V[3]) / 100, (V[2] + V[4]) / 100
    return U0, V0, U1, V1, (D.Resolution[1] * (U1 - U0)) / (D.Resolution[2] * (V1 - V0))
end

-- Local quad of a set of corners: { tl, tr, bl, br, Normal, Width, Height, U0, V0, U1, V1 }.
function LocalQuad(D, C)
    local TL, TR, BL, BR = C.tl, C.tr, C.bl, C.br
    local Right, Down = Lerp(TR - TL, BR - BL, 0.5), Lerp(BL - TL, BR - TR, 0.5)
    local W, H = #Right, #Down
    local U0, V0, U1, V1, Aspect = PageArea(D)

    if Config.Fit ~= 'stretch' and W > 0 and H > 0 then
        local Screen = W / H
        if Aspect > Screen then -- page wider than the screen: use the full width, less height
            local Pad = (1 - Screen / Aspect) / 2
            TL, BL, TR, BR = Lerp(C.tl, C.bl, Pad), Lerp(C.tl, C.bl, 1 - Pad), Lerp(C.tr, C.br, Pad), Lerp(C.tr, C.br, 1 - Pad)
            H = H * (1 - 2 * Pad)
        elseif Aspect < Screen then -- narrower: full height, less width
            local Pad = (1 - Aspect / Screen) / 2
            TL, TR, BL, BR = Lerp(C.tl, C.tr, Pad), Lerp(C.tl, C.tr, 1 - Pad), Lerp(C.bl, C.br, Pad), Lerp(C.bl, C.br, 1 - Pad)
            W = W * (1 - 2 * Pad)
        end
    end

    local N = Normalize(Cross(Down, Right)) -- out of the screen, towards the viewer
    local Off = N * (D.Offset or Config.SurfaceOffset)
    return { tl = TL + Off, tr = TR + Off, bl = BL + Off, br = BR + Off, Normal = N, Width = W, Height = H, U0 = U0, V0 = V0, U1 = U1, V1 = V1 }
end

-- Models with Auto = 'top' / 'front' and no Corners: the whole top / front face of the model, from its dimensions
-- (minus Inset metres at each edge). A start until the editor saves real corners.
local function AutoCorners(D)
    local Hash = joaat(D.Name)
    if not HasModelLoaded(Hash) then return end
    local Min, Max = GetModelDimensions(Hash)
    local I = D.Inset or 0.0
    if D.Auto == 'top-portrait' and (Max.x - Min.x) > (Max.y - Min.y) then -- top face, page up = the long side (+x)
        local Z = Max.z
        return { tl = vec3(Max.x - I, Max.y - I, Z), tr = vec3(Max.x - I, Min.y + I, Z), bl = vec3(Min.x + I, Max.y - I, Z), br = vec3(Min.x + I, Min.y + I, Z) }
    end
    if D.Auto == 'top' or D.Auto == 'top-portrait' then
        local Z = Max.z
        return { tl = vec3(Min.x + I, Max.y - I, Z), tr = vec3(Max.x - I, Max.y - I, Z), bl = vec3(Min.x + I, Min.y + I, Z), br = vec3(Max.x - I, Min.y + I, Z) }
    end
    return Config.Rect((Min.x + Max.x) / 2, Min.y, (Min.z + Max.z) / 2, (Max.x - Min.x) - 2 * I, (Max.z - Min.z) - 2 * I)
end

function Geometry(D)
    if not D.Corners then
        D.Corners = AutoCorners(D)
        if not D.Corners then return end
        D.Default = D.Corners
    end
    local G = D.Geo
    if not G or G.Version ~= D.Version then
        G = LocalQuad(D, D.Corners)
        G.Version = D.Version
        D.Geo = G
    end
    return G
end

-- Prop space (x right, y forward, z up) <-> world, from the entity's matrix, so props scaled with SetEntityMatrix
-- (e.g. the bigger sticky notes) carry their scale. GetEntityMatrix returns forward, right, up, position.
function ToWorld(Entity, L)
    local Forward, Right, Up, Pos = GetEntityMatrix(Entity)
    return Pos + Right * L.x + Forward * L.y + Up * L.z
end

function FromWorld(Entity, P)
    local Forward, Right, Up, Pos = GetEntityMatrix(Entity)
    local D = P - Pos
    local function On(A) return (D.x * A.x + D.y * A.y + D.z * A.z) / (A.x * A.x + A.y * A.y + A.z * A.z) end
    return vector3(On(Right), On(Forward), On(Up))
end

-- World quad of local quad G on Entity. Reuses Out (no table per prop per scan / frame).
function WorldQuad(Entity, G, Out)
    local Forward, Right, Up, Pos = GetEntityMatrix(Entity)
    local function W(L) return Pos + Right * L.x + Forward * L.y + Up * L.z end
    Out = Out or {}
    Out.tl, Out.tr, Out.bl, Out.br = W(G.tl), W(G.tr), W(G.bl), W(G.br)
    Out.Center = (Out.tl + Out.br) * 0.5
    Out.Normal = Normalize(Cross(Out.bl - Out.tl, Out.tr - Out.tl))
    Out.U0, Out.V0, Out.U1, Out.V1 = G.U0, G.V0, G.U1, G.V1
    return Out
end

-- Draws texture Tex (fw_dui txd) on world quad Q. Only from the front (the page is never seen through the prop).
-- Both windings are drawn: whichever side the engine culls, the front one shows.
function DrawQuad(Q, Tex, CamPos, R, G, B, A)
    local Center = Q.Center
    if (CamPos.x - Center.x) * Q.Normal.x + (CamPos.y - Center.y) * Q.Normal.y + (CamPos.z - Center.z) * Q.Normal.z <= 0.0 then return end
    local TL, TR, BL, BR = Q.tl, Q.tr, Q.bl, Q.br
    local U0, V0, U1, V1 = Q.U0, Q.V0, Q.U1, Q.V1
    R, G, B, A = R or 255, G or 255, B or 255, A or 255
    DrawSpritePoly(TL.x, TL.y, TL.z, BL.x, BL.y, BL.z, TR.x, TR.y, TR.z, R, G, B, A, 'fw_dui', Tex, U0, V0, 1.0, U0, V1, 1.0, U1, V0, 1.0)
    DrawSpritePoly(TR.x, TR.y, TR.z, BL.x, BL.y, BL.z, BR.x, BR.y, BR.z, R, G, B, A, 'fw_dui', Tex, U1, V0, 1.0, U0, V1, 1.0, U1, V1, 1.0)
    DrawSpritePoly(TL.x, TL.y, TL.z, TR.x, TR.y, TR.z, BL.x, BL.y, BL.z, R, G, B, A, 'fw_dui', Tex, U0, V0, 1.0, U1, V0, 1.0, U0, V1, 1.0)
    DrawSpritePoly(TR.x, TR.y, TR.z, BR.x, BR.y, BR.z, BL.x, BL.y, BL.z, R, G, B, A, 'fw_dui', Tex, U1, V0, 1.0, U1, V1, 1.0, U0, V1, 1.0)
end

-- Focus camera: the model's own Camera, else straight in front of the screen at a distance where it fills
-- Config.Camera.Fill of the view. Returns world position, look-at point, fov, transition. G = local quad override.
function ScreenCamera(Entity, D, G)
    local C = D.Camera
    if C and C.Offset and not G then
        return GetOffsetFromEntityInWorldCoords(Entity, C.Offset.x, C.Offset.y, C.Offset.z),
            GetOffsetFromEntityInWorldCoords(Entity, C.LookAt.x, C.LookAt.y, C.LookAt.z),
            C.Fov or Config.Camera.Fov, C.Transition or Config.Camera.Transition
    end
    G = G or Geometry(D)
    if not G then -- no corners yet: in front of the prop
        local P = GetEntityCoords(Entity)
        return GetOffsetFromEntityInWorldCoords(Entity, 0.0, -0.6, 0.3), P, Config.Camera.Fov, Config.Camera.Transition
    end
    local Q, Fov = WorldQuad(Entity, G), (C and C.Fov) or Config.Camera.Fov
    local Need = math.max(#(Q.bl - Q.tl), #(Q.tr - Q.tl) / GetAspectRatio(false)) / Config.Camera.Fill -- world size: scaled props too
    local Dist = (Need / 2) / math.tan(math.rad(Fov) / 2)
    return Q.Center + Q.Normal * Dist, Q.Center, Fov, (C and C.Transition) or Config.Camera.Transition
end
