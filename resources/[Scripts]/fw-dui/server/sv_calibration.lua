-- Calibrated screens (the /duieditor): kept in data/screens.json, sent to every client, and they override the
-- config's corners. Saving / deleting is for admins only (fw-core admin / god, or Config.EditorAce).
--   File: { [model] = { Corners = { tl = { x, y, z }, ... }, Resolution = { w, h } } }

local FILE = 'data/screens.json'
local Saved = json.decode(LoadResourceFile(GetCurrentResourceName(), FILE) or '') or {}

for Model, Data in pairs(Saved) do ApplyCalibration(Model, Data) end -- the server validates claims against these too

local function IsEditor(Source)
    local Ok, FW = pcall(function() return exports['fw-core']:GetCoreObject() end)
    if Ok and FW and (FW.Functions.HasPermission(Source, 'admin') or FW.Functions.HasPermission(Source, 'god')) then return true end
    return IsPlayerAceAllowed(Source, Config.EditorAce)
end

local function ValidCorners(C)
    if type(C) ~= 'table' then return false end
    for _, K in ipairs({ 'tl', 'tr', 'bl', 'br' }) do
        local P = C[K]
        if type(P) ~= 'table' or type(P.x) ~= 'number' or type(P.y) ~= 'number' or type(P.z) ~= 'number' then return false end
        if math.abs(P.x) > 20 or math.abs(P.y) > 20 or math.abs(P.z) > 20 then return false end
    end
    return true
end

local function Write()
    SaveResourceFile(GetCurrentResourceName(), FILE, json.encode(Saved, { indent = true }), -1)
end

RegisterNetEvent('fw-dui:Server:Calibration:Get', function()
    TriggerClientEvent('fw-dui:Client:Calibration:All', source, Saved)
end)

-- Opening the editor: the client asks first.
RegisterNetEvent('fw-dui:Server:Calibration:Open', function()
    local Source = source
    TriggerClientEvent('fw-dui:Client:Calibration:Allowed', Source, IsEditor(Source))
end)

RegisterNetEvent('fw-dui:Server:Calibration:Save', function(Model, Corners, Resolution)
    local Source = source
    if not IsEditor(Source) or type(Model) ~= 'string' or #Model > 64 or not ValidCorners(Corners) then return end
    local W, H = type(Resolution) == 'table' and tonumber(Resolution[1]), type(Resolution) == 'table' and tonumber(Resolution[2])
    local Res = W and H and { math.floor(math.max(64, math.min(3840, W))), math.floor(math.max(64, math.min(2160, H))) } or nil
    local C = {}
    for _, K in ipairs({ 'tl', 'tr', 'bl', 'br' }) do C[K] = { x = Corners[K].x, y = Corners[K].y, z = Corners[K].z } end
    Saved[Model] = { Corners = C, Resolution = Res }
    Write()
    ApplyCalibration(Model, Saved[Model])
    print(('[fw-dui] %s saved the screen of %s'):format(GetPlayerName(Source), Model))
    TriggerClientEvent('fw-dui:Client:Calibration:Set', -1, Model, Saved[Model])
end)

-- Back to the corners in config/sh_config.lua.
RegisterNetEvent('fw-dui:Server:Calibration:Delete', function(Model)
    local Source = source
    if not IsEditor(Source) or Saved[Model] == nil then return end
    Saved[Model] = nil
    Write()
    ApplyCalibration(Model, nil)
    TriggerClientEvent('fw-dui:Client:Calibration:Set', -1, Model, nil)
end)

-- For other resources: the same admin check (e.g. who may edit sticky notes) and the text surface cleaner.
exports('IsEditor', IsEditor)
exports('CleanText', CleanText)
