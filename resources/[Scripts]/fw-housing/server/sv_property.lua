-- Property app on the laptop (fw-laptop): the house lists and the realtors' "for sale" switch.
local FW = exports['fw-core']:GetCoreObject()

local function Card(House, Cid)
    return {
        Id = House.Id, DbId = House.DbId, Adress = House.Adress, Category = House.Category, Class = House.Class, Tier = House.Tier,
        Price = House.Price or 0, Coords = { x = House.Coords.x, y = House.Coords.y, z = House.Coords.z }, Mlo = House.Mlo ~= nil,
        Garage = House.Garage and true or false, Selling = House.Selling, Locked = House.Locked, IsOwner = House.Owner == Cid,
    }
end

-- Listed = for sale, Mine = owned / has keys, Unsold = every house without an owner (realtors only).
FW.Functions.CreateCallback("fw-housing:Server:Property:GetList", function(Source, Cb)
    local Player = FW.Functions.GetPlayer(Source)
    if not Player then return Cb(false) end

    local Cid, IsRealtor = Player.PlayerData.citizenid, (IsPlayerRealtor(Source))
    local Listed, Mine, Unsold = {}, {}, {}
    for _, House in pairs(Config.Houses) do
        if House.Virtual then goto Continue end -- fw-apartments units
        if House.Owned then
            local HasKey = House.Owner == Cid
            for _, Keyholder in pairs(House.Keyholders) do HasKey = HasKey or Keyholder == Cid end
            if HasKey then Mine[#Mine + 1] = Card(House, Cid) end
        else
            if House.Selling then Listed[#Listed + 1] = Card(House, Cid) end
            if IsRealtor then Unsold[#Unsold + 1] = Card(House, Cid) end
        end
        ::Continue::
    end
    Cb({ Listed = Listed, Mine = Mine, Unsold = Unsold, IsRealtor = IsRealtor })
end)

FW.Functions.CreateCallback("fw-housing:Server:Property:SetListed", function(Source, Cb, DbId, State)
    if not IsPlayerRealtor(Source) then return Cb({ Success = false, Msg = "Only realtors can do this." }) end
    for HouseId, House in pairs(Config.Houses) do
        if House.DbId == DbId and not House.Virtual then
            if House.Owned then return Cb({ Success = false, Msg = "This house already has an owner." }) end
            if State and not (House.Price and House.Price > 0) then return Cb({ Success = false, Msg = "Set a price first." }) end
            House.Selling = State == true
            exports['ghmattimysql']:executeSync("UPDATE `player_houses` SET `selling` = ? WHERE `id` = ?", { House.Selling and 1 or 0, DbId })
            TriggerClientEvent("fw-housing:Client:SyncHouse", -1, HouseId, House)
            return Cb({ Success = true })
        end
    end
    Cb({ Success = false, Msg = "House not found." })
end)
