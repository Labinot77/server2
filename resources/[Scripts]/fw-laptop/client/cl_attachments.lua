-- Racing: alias is saved on the USB inside the opened laptop (LaptopSlot).
RegisterNUICallback("Racing/SetAlias", function(Data, Cb)
    if not LaptopSlot then return Cb({ Success = false, Msg = "Open the laptop from your inventory." }) end
    Cb(FW.SendCallback("fw-laptop:Server:SetRacingAlias", LaptopSlot, Data.Alias))
end)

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
