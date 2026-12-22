-- Property app: buy listed houses, manage your own, realtor tools. Everything runs on fw-housing.
local Housing = exports['fw-housing']

-- Every reply goes through Cb, also when there is no house (nil -> false).
local function On(Name, Handler)
    RegisterNUICallback("Property/" .. Name, function(Data, Cb) Cb(Handler(Data) or false) end)
end

local function DistanceTo(Coords)
    return #(GetEntityCoords(PlayerPedId()) - vector3(Coords.x, Coords.y, Coords.z))
end

local function AddLocation(List)
    for _, House in ipairs(List) do
        House.Zone = GetLabelText(GetNameOfZone(House.Coords.x, House.Coords.y, House.Coords.z))
        House.Distance = DistanceTo(House.Coords)
    end
end

-- { Listed, Mine, Unsold (realtors), IsRealtor, Balance, Room, CanQuickEdit }
On("GetData", function()
    local Result = FW.SendCallback("fw-housing:Server:Property:GetList")
    if not Result then return end
    AddLocation(Result.Listed)
    AddLocation(Result.Mine)
    AddLocation(Result.Unsold)

    local PlayerData = FW.Functions.GetPlayerData()
    Result.Balance = exports['fw-financials']:GetAccountBalance(PlayerData.charinfo.account)
    Result.Room = PlayerData.metadata.apartmentid
    Result.CanQuickEdit = Housing:GetCurrentHouse() and Housing:IsInside() and Housing:HasKeyToCurrent() or false
    return Result
end)

On("Purchase", function(Data)
    return FW.SendCallback("fw-housing:Server:PurchaseHouse", Data.Id, { DbId = Data.DbId, Price = Data.Price })
end)

On("SetGPS", function(Data)
    SetNewWaypoint(Data.x + 0.0, Data.y + 0.0)
    return true
end)

-- // Your properties \\ --

On("ToggleLock", function(Data)
    TriggerEvent('fw-housing:Client:LockProperty', Data.Id)
    return true
end)

On("GetKeys", function(Data) return FW.SendCallback("fw-housing:Server:GetHousingKeys", Data.Id) end)

On("SetKey", function(Data)
    TriggerServerEvent("fw-housing:Server:SetKeyState", Data.Id, Data.Cid, Data.State)
    return true
end)

-- The house being edited: Data.Id, or the one the player is at. False when too far away or without access.
local function GetEditableHouse(Id)
    local Current = Housing:GetCurrentHouse()
    local IsCurrent = Current and (not Id or Current.Id == Id)
    local House = IsCurrent and Current or Id and Housing:GetHouse(Id)
    if not House or not (Housing:CanRealtor() or Housing:HasKeyToHouseId(House.Id)) then return false end
    return (IsCurrent or DistanceTo(House.Coords) <= 50.0) and House
end

On("CanEdit", function(Data)
    local House = GetEditableHouse(Data.Id)
    return House and { Id = House.Id, Adress = House.Adress, Mlo = House.Mlo ~= nil }
end)

-- Interaction = Garage | Stash | Backdoor | Wardrobe, placed where the player stands.
On("SetLocation", function(Data)
    local House, Ped, IsInside = GetEditableHouse(Data.Id), PlayerPedId(), Housing:IsInside()
    if not House then return { Success = false, Msg = "You must be near the property to do this." } end
    if Data.Interaction == "Garage" and IsInside and not House.Mlo then return { Success = false, Msg = "The garage has to be outside." } end
    TriggerServerEvent("fw-housing:Server:SetInteractLocation", House.Id, Data.Interaction, GetEntityCoords(Ped), GetEntityHeading(Ped), IsInside)
    return { Success = true }
end)

-- // Realtor \\ --

-- The house the player stands at.
On("GetCurrent", function()
    local House = Housing:GetCurrentHouse()
    return House and {
        Id = House.Id, DbId = House.DbId, Adress = House.Adress, Category = House.Category, Class = House.Class,
        Tier = House.Tier, Price = House.Price, Owned = House.Owned, Selling = House.Selling, Mlo = House.Mlo ~= nil,
    }
end)

On("SetListed", function(Data) return FW.SendCallback("fw-housing:Server:Property:SetListed", Data.DbId, Data.State) end)

On("Create", function(Data)
    local Street, Id = FW.Functions.GetStreetLabel(), FW.Shared.RandomInt(6)
    return FW.SendCallback("fw-housing:Server:CreateHouse", {
        Class = Data.Class, Name = Street:lower() .. '-' .. Id, Adress = Street .. ' ' .. Id,
    })
end)

On("Edit", function(Data)
    local House = Housing:GetCurrentHouse()
    return House and FW.SendCallback("fw-housing:Server:EditHouse", { Tier = Data.Tier, Price = Data.Price }, { DbId = House.DbId })
end)

On("Delete", function()
    local House = Housing:GetCurrentHouse()
    if not House then return end
    TriggerServerEvent("fw-housing:Server:DeleteHouse", House.Id)
    return true
end)

On("SellTo", function(Data)
    local House = Housing:GetCurrentHouse()
    if not House then return end
    TriggerServerEvent("fw-housing:Server:SellLocation", House.Id, { Cid = Data.Cid, Commission = Data.Commission })
    return true
end)
