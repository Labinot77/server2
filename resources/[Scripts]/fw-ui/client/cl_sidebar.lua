local SidebarPromise = nil

-- Blocking: returns the picked item's Id (or its index), false on back.
exports("OpenSidebar", function(Data)
    if SidebarPromise then return false end
    SidebarPromise = promise:new()
    SendUIMessage("Sidebar", "Open", Data)
    SetNuiFocus(true, true)
    return Citizen.Await(SidebarPromise)
end)

RegisterNUICallback("Sidebar/Done", function(Data, Cb)
    SetNuiFocus(false, false)
    local P = SidebarPromise
    SidebarPromise = nil
    if P then P:resolve(Data.Id) end
    Cb("Ok")
end)
