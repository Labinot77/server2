FW = exports['fw-core']:GetCoreObject()
LoggedIn = false

local SpawnCam, MenuCam, FocusCam, Peds, InCharacterSelection = false, false, false, {}, false
ChooseSpawn = true -- read by cl_spawn.lua
local IsUiReady = false

-- todo: add logout spots

RegisterNetEvent('FW:Client:OnPlayerLoaded')
AddEventHandler('FW:Client:OnPlayerLoaded', function()
    LoggedIn = true
end)

RegisterNetEvent('FW:Client:OnPlayerUnload')
AddEventHandler('FW:Client:OnPlayerUnload', function()
    LoggedIn = false
end)

RegisterNetEvent("fw-ui:appRestart")
AddEventHandler("fw-ui:appRestart", function(App)
    if not InCharacterSelection then return end
    if App ~= "root" and App ~= "Characters" then return end

    HideSelector()
    Citizen.Wait(50)
    OpenSelector()
end)

RegisterNetEvent("fw-ui:Ready")
AddEventHandler("fw-ui:Ready", function()
    IsUiReady = true
end)

Citizen.CreateThread(function()
	while true do
		if NetworkIsSessionStarted() and IsUiReady then
            Citizen.Wait(750)
            ShutdownLoadingScreenNui(); ShutdownLoadingScreen()

            -- Resource restarted while a character is already loaded: stay in-game.
            local PlayerData = FW.Functions.GetPlayerData()
            if PlayerData and PlayerData.citizenid then
                LoggedIn = true
            else
                OpenSelector()
            end
            break
		end
        Citizen.Wait(4)
	end
end)

function OpenSelector()
    if InCharacterSelection then return end

    InCharacterSelection = true
    exports['fw-ui']:SetUIFocus(true, true)
    DoScreenFadeOut(0)
    while not IsScreenFadedOut() do Citizen.Wait(10) end

    SetEntityCoords(PlayerPedId(), Config.HideCoords)
    FreezeEntityPosition(PlayerPedId(), true)
    SetEntityVisible(PlayerPedId(), false)

    SpawnCam = CreateCamWithParams("DEFAULT_SCRIPTED_CAMERA", Config.CamCoords.x, Config.CamCoords.y, Config.CamCoords.z, 0.0, 0.0, Config.CamCoords.w, 33.0, false, false)
    MenuCam = CreateCamWithParams("DEFAULT_SCRIPTED_CAMERA", Config.MenuCam.x, Config.MenuCam.y, Config.MenuCam.z, -4.0, 0.0, Config.MenuCam.w, 50.0, false, false)
    SetView("menu")
    RenderScriptCams(true, true, 0, true, false, false)

    Citizen.Wait(1000)
    BuildCharacters()
end

function HideSelector()
    InCharacterSelection = false
    exports['fw-ui']:SetUIFocus(false, false)
    exports['fw-ui']:SendUIMessage('Characters', 'SetVisibility', {
        Visible = false
    })

    DoScreenFadeOut(0)

    FreezeEntityPosition(PlayerPedId(), false)
    SetEntityVisible(PlayerPedId(), true)

    TriggerScreenblurFadeOut(0)
    ClearFocus()
    exports['fw-sync']:SetClientSync(false, {Time = 12, Weather = "CLEAR"}) -- daylight for the spawn map
    DestroyCam(SpawnCam)
    DestroyCam(MenuCam)
    if FocusCam then DestroyCam(FocusCam) FocusCam = false end

    for i = 1, #Peds, 1 do
        DeletePed(Peds[i])
    end
end

function SetView(View)
    local IsMenu = View == "menu"
    SetCamActive(MenuCam, IsMenu)
    SetCamActive(SpawnCam, not IsMenu)
    exports['fw-sync']:SetClientSync(false, IsMenu and {Time = 23, Weather = "CLEAR"} or {Time = 18, Weather = "FOGGY"})

    if IsMenu then
        SetFocusPosAndVel(Config.MenuCam.x, Config.MenuCam.y, Config.MenuCam.z, 0.0, 0.0, 0.0)
        TriggerScreenblurFadeIn(0)
    else
        ClearFocus()
        TriggerScreenblurFadeOut(0)
    end
end

-- Zoom on a ped (Slot) or back to the line-up (nil).
function FocusPed(Slot)
    local Ped = Slot and Peds[Slot]
    if not Ped then
        if FocusCam and IsCamActive(FocusCam) then SetCamActiveWithInterp(SpawnCam, FocusCam, 700, 1, 1) end
        return
    end

    if not FocusCam then FocusCam = CreateCam("DEFAULT_SCRIPTED_CAMERA", false) end
    local From = GetOffsetFromEntityInWorldCoords(Ped, 0.0, 1.9, 0.5)
    local To = GetOffsetFromEntityInWorldCoords(Ped, 0.55, 0.0, 0.4) -- ped sits right of the sidebar
    SetCamCoord(FocusCam, From.x, From.y, From.z)
    PointCamAtCoord(FocusCam, To.x, To.y, To.z)
    SetCamFov(FocusCam, 40.0)
    SetCamActiveWithInterp(FocusCam, SpawnCam, 700, 1, 1)
end

-- Ped turns and walks out the door, then the screen fades.
function WalkOut(Slot)
    local Ped = Peds[Slot]
    if not Ped then return end

    FocusPed(nil)
    local Door = Config.DoorCoords or GetOffsetFromEntityInWorldCoords(Ped, 0.0, -6.0, 0.0)
    TaskGoStraightToCoord(Ped, Door.x, Door.y, Door.z, 1.0, -1, 0.0, 0.0)
    Citizen.Wait(Config.WalkOutTime)
    DoScreenFadeOut(500)
    while not IsScreenFadedOut() do Citizen.Wait(10) end
end

function BuildCharacters()
    FocusPed(nil)
    local Characters = FW.SendCallback("fw-characters:Server:GetCharacters")
    local AllowOverride = FW.SendCallback("fw-characters:Server:AllowOverride")

    exports['fw-ui']:SendUIMessage('Characters', 'LoadCharacters', {
        Characters = Characters,
        AllowOverride = AllowOverride
    })

    for i = 1, 6, 1 do
        local Model = "player_zero"
        
        local PedPos = Config.PedCoords[i]
        if not PedPos then
            goto Skip
        end

        if Peds[i] then
            DeletePed(Peds[i])
        end

        if Characters[i] and Characters[i].Skin then
            Model = Characters[i].Skin.Model
        end

        -- ig_frans_dobbelen crashes CreatePed native, don't know why. Its the only model that does it...
        if Model == "ig_frans_dobbelen" then
            Model = "a_m_m_golfer_01"
        end

        exports['fw-assets']:RequestModelHash(Model)

        local Ped = CreatePed(0, Model, PedPos.x, PedPos.y, PedPos.z, 0.0, false, false)
        local Heading = GetHeadingFromVector_2d(Config.CamCoords.x - PedPos.x, Config.CamCoords.y - PedPos.y)
        SetEntityHeading(Ped, Heading)

        SetEveryoneIgnorePlayer(Ped, true)
        SetEntityInvincible(Ped, true)
        SetBlockingOfNonTemporaryEvents(Ped, true)
        SetPedConfigFlag(Ped, 410, true)
        SetEntityCanBeDamagedByRelationshipGroup(Ped, false, GetHashKey('PLAYER'))
        SetEntityAsMissionEntity(Ped, true, true)

        if Characters[i] and Characters[i].Skin then
            TriggerEvent("fw-clothes:Client:LoadSkin", {
                Ped = Ped,
                Clothes = Characters[i].Skin.Clothes
            })
        else
            SetEntityAlpha(Ped, 180, false)
        end

        Peds[i] = Ped

        ::Skip::
    end

    Citizen.Wait(6000)

    exports['fw-ui']:SendUIMessage('Characters', 'SetVisibility', {
        Visible = true
    })

    if IsScreenFadedOut() then
        DoScreenFadeIn(500)
    end
end

RegisterNetEvent('fw-characters:Client:ShowSelector')
AddEventHandler('fw-characters:Client:ShowSelector', OpenSelector)

RegisterNetEvent("fw-characters:Client:RefreshCharacters")
AddEventHandler("fw-characters:Client:RefreshCharacters", BuildCharacters)

RegisterNUICallback("Characters/CreateCharacter", function(Data, Cb)
    if FW.Throttled("create-character", 1000) then
        return
    end

    HideSelector()
    local Result = FW.SendCallback("fw-character:Server:CreateCharacter", Data)
    Cb(Result)
end)

RegisterNUICallback("Characters/DeleteCharacter", function(Data, Cb)
    DoScreenFadeOut(0)
    FW.TriggerServer("fw-characters:Server:DeleteCharacter", Data)
    Cb("Ok")
end)

RegisterNUICallback("Characters/SetView", function(Data, Cb)
    SetView(Data.View)
    Cb("Ok")
end)

RegisterNUICallback("Characters/Focus", function(Data, Cb)
    FocusPed(Data.Slot)
    Cb("Ok")
end)

RegisterNUICallback("Characters/Disconnect", function(Data, Cb)
    FW.TriggerServer("fw-characters:Server:Disconnect")
    Cb("Ok")
end)

RegisterNUICallback("Characters/PlayCharacter", function(Data, Cb)
    Cb("Ok")
    ChooseSpawn = Data.ChooseSpawn ~= false
    if Data.WalkOut and Data.Slot then WalkOut(Data.Slot) end
    HideSelector()
    FW.TriggerServer("fw-characters:Server:PlayCharacter", { Cid = Data.Cid })
end)

AddEventHandler("onResourceStop", function()
    for i = 1, #Peds, 1 do
        DeletePed(Peds[i])
    end
end)