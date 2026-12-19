-- Groups app: laptop groups (fw-laptop/server/sv_groups.lua), separate from the phone's job groups.
for _, Action in ipairs({ "Get", "Create", "Invite", "Kick", "Leave", "Disband" }) do
    RegisterNUICallback("Groups/" .. Action, function(Data, Cb)
        Cb(FW.SendCallback("fw-laptop:Server:Groups:" .. Action, Data) or { Success = false })
    end)
end

RegisterNetEvent("fw-laptop:Client:Groups:SetState", function(Group)
    if LaptopVisible then SendUIMessage("Groups/SetState", Group) end
end)
