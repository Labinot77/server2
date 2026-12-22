-- Racing app: thin wrappers around fw-racing.
local Racing = exports['fw-racing']

-- NUI name -> fw-racing export, both get the same Data.
local RacingExports = {
    GetTracks = "GetTracks", SetGPS = "SetGPS", Preview = "Preview",
    CreateRace = "CreateRace", StartRace = "StartRace", EndRace = "EndRace", LeaveRace = "LeaveRace", JoinRace = "JoinRace",
    GetTexts = "GetRaceTexts", SendMessage = "SendTextMessage",
    CanCreateTracks = "CanCreateTracks", IsCreatingTrack = "IsCreatingTrack",
    CreateRaceTrack = "CreateRaceTrack", CancelCreation = "CancelCreation", SaveRaceTrack = "SaveRaceTrack",
}

for Name, Export in pairs(RacingExports) do
    RegisterNUICallback("Racing/" .. Name, function(Data, Cb)
        local Result = Racing[Export](Racing, Data)
        if Result == nil then Result = "Ok" end
        Cb(Result)
    end)
end

RegisterNUICallback("Racing/GetRaces", function(Data, Cb)
    Cb(FW.SendCallback("fw-racing:Server:GetRaces", Racing:IsGovWithUsb() and true or false))
end)

RegisterNUICallback("Racing/GetLeaderboard", function(Data, Cb)
    Cb(Racing:GetTrackLeaderboard(Data.Id))
end)

-- The alias is saved on the USB inside the opened laptop (LaptopSlot).
RegisterNUICallback("Racing/SetAlias", function(Data, Cb)
    if not LaptopSlot then return Cb({ Success = false, Msg = "Open the laptop from your inventory." }) end
    Cb(FW.SendCallback("fw-laptop:Server:SetRacingAlias", LaptopSlot, Data.Alias))
end)

-- Race chat (called by fw-racing). Laptop closed: a phone notification instead.
exports("UpdateRacingChat", function(Data)
    if LaptopVisible then return SendUIMessage("Racing/UpdateChat", Data) end
    local Last = Data.Texts[1]
    TriggerEvent("fw-phone:Client:Notification", ("new-racing-text-%s-%s"):format(Data.RaceId, math.random(1, 999)),
        "fas fa-flag-checkered", { "white", "#039380" }, "Racing", Last.TimestampLabel .. " - " .. Last.Message)
end)
