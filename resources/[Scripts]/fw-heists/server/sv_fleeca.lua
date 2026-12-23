-- Everything back to normal (doors locked, states cleared). Also used by /fleecatest reset.
function ResetFleeca(FleecaId)
    DataManager.Set(GetFleecaPrefix(FleecaId) .. "powerbox", 0)
    DataManager.Set(GetFleecaPrefix(FleecaId) .. "vault", 0)
    DataManager.Set(GetFleecaPrefix(FleecaId) .. "vault-gate", 0)
    DataManager.Set(GetFleecaPrefix(FleecaId) .. "door-lockpicked", 0)

    for k, v in pairs(Config.Fleeca[FleecaId].DoorIds) do
        TriggerEvent('fw-doors:Server:SetLockStateById', v, 1)
    end

    TriggerEvent("fw-heists:Server:Fleeca:OnReset", FleecaId)
    print("[HEISTS]: Fleeca " .. tostring(FleecaId) .. " Reset")
end

-- Starts the robbery: cooldown + everything back to normal after 90 minutes. Also used by sv_fleeca_advanced.lua.
function StartFleecaRobbery(Source, FleecaId)
    if Config.Fleeca[FleecaId] == nil then return end

    local CidToAdd = nil
    local Player = FW.Functions.GetPlayer(Source)
    if Player then
        CidToAdd = Player.PlayerData.citizenid
    end

    Config.Fleeca[FleecaId].Robber = CidToAdd
    
    StartGlobalCooldown()
    Citizen.SetTimeout((60 * 1000) * 90, function()
        ResetFleeca(FleecaId)
        if CidToAdd then
            IncreaseProgression(CidToAdd, 5)
            Config.Fleeca[FleecaId].Robber = nil
        end
    end)
end

FW.RegisterServer("fw-heists:Server:Fleeca:Reset", function(Source, FleecaId)
    if Config.Fleeca[FleecaId] and Config.Fleeca[FleecaId].Advanced then return end -- started by the network hack
    StartFleecaRobbery(Source, FleecaId)
end)

-- FW.RegisterServer("fw-heists:Server:Fleeca:ForceReset", function(Source, FleecaId)
--     if Config.Fleeca[FleecaId] == nil then return end

--     local Player = FW.Functions.GetPlayer(Source)
--     if Player == nil then return end

--     if Player.PlayerData.job.name ~= 'police' then return end

--     for i = 1, 5, 1 do
--         DataManager.Set(GetFleecaPrefix(FleecaId) .. "loot-" .. i, 2)
--     end

--     local RobberCid = Config.Fleeca[FleecaId].Robber
--     if RobberCid then
--         DecreaseProgression(Config.Fleeca[FleecaId].Robber, 15)
--         Config.Fleeca[FleecaId].Robber = nil
--     end

--     Player.Functions.Notify("Bankalarm ingeschakeld.", "success")

--     print(("[HEISTS]: Fleeca " .. tostring(FleecaId) .. " Reset (Forced by %s)"):format(Player.PlayerData.citizenid))
--     TriggerEvent('fw-logs:Server:Log', 'police', 'Fleeca Reset', ("User: [%s] - %s - %s %s\nFleeca ID: %s\nRobber: %s"):format(Player.PlayerData.source, Player.PlayerData.citizenid, Player.PlayerData.charinfo.firstname, Player.PlayerData.charinfo.lastname, FleecaId, RobberCid or 'unknown'), 'error')
-- end)

FW.RegisterServer("fw-heists:Server:Fleeca:LeftArea", function(Source, FleecaId)
    if Config.Fleeca[FleecaId] == nil then return end
    LockDepositBoxes(FleecaId)
end)