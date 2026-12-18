-- Attachments + Racing alias: all act on the laptop that was opened (LaptopSlot).
local function LaptopCall(Name, ...)
    if not LaptopSlot then return { Success = false, Msg = "Open the laptop from your inventory." } end
    return FW.SendCallback("fw-laptop:Server:" .. Name, LaptopSlot, ...)
end

RegisterNUICallback("Attachments/Get", function(Data, Cb) Cb(LaptopCall("GetAttachments")) end)
RegisterNUICallback("Attachments/Attach", function(Data, Cb) Cb(LaptopCall("Attach", Data.Slot)) end)
RegisterNUICallback("Attachments/Detach", function(Data, Cb) Cb(LaptopCall("Detach", Data.Port)) end)
RegisterNUICallback("Racing/SetAlias", function(Data, Cb) Cb(LaptopCall("SetRacingAlias", Data.Alias)) end)

-- Racing: thin wrappers around fw-racing (same as the phone app).
local RacingExports = {
    GetTracks = "GetTracks", SetGPS = "SetGPS", Preview = "Preview", CreateRace = "CreateRace",
    StartRace = "StartRace", EndRace = "EndRace", LeaveRace = "LeaveRace", JoinRace = "JoinRace",
}

for Name, Export in pairs(RacingExports) do
    RegisterNUICallback("Racing/" .. Name, function(Data, Cb)
        Cb(exports['fw-racing'][Export](exports['fw-racing'], Data) or "Ok")
    end)
end

RegisterNUICallback("Racing/GetRaces", function(Data, Cb)
    Cb(FW.SendCallback("fw-racing:Server:GetRaces", false))
end)

RegisterNUICallback("Racing/GetLeaderboard", function(Data, Cb)
    Cb(exports['fw-racing']:GetTrackLeaderboard(Data.Id))
end)
