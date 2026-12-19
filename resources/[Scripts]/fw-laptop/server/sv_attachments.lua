-- Attachments are inserted from the inventory (fw-inventory ItemAttachments); here we only read them.
local function Fail(Msg) return { Success = false, Msg = Msg } end

local function GetLaptop(Player, Slot)
    local Laptop = Slot and Player.Functions.GetItemBySlot(Slot)
    if not Laptop or Laptop.Item ~= 'laptop' then return end
    Laptop.Info = Laptop.Info or {}
    Laptop.Info.Attachments = Laptop.Info.Attachments or {}
    return Laptop
end

local function BuildState(Player, Laptop)
    local Usb = Laptop.Info.Attachments.USB
    local Info = Usb and Usb.Info or {}
    return {
        Success = true,
        Grants = GetLaptopGrants(Laptop.Info),
        Usb = Usb and Usb.Item == 'racing-usb' and {
            Alias = Info.Alias,
            Foreign = Info._Owner ~= nil and Info._Owner ~= Player.PlayerData.citizenid,
        } or false,
    }
end

-- Every callback works on the laptop the player opened (by inventory slot).
local function LaptopCallback(Name, Handler)
    FW.Functions.CreateCallback("fw-laptop:Server:" .. Name, function(Source, Cb, LaptopSlot, ...)
        local Player = FW.Functions.GetPlayer(Source)
        local Laptop = Player and GetLaptop(Player, LaptopSlot)
        if not Laptop then return Cb(Fail("Laptop not found.")) end

        local Err = Handler(Player, Laptop, ...)
        Cb(Err and Fail(Err) or BuildState(Player, Laptop))
    end)
end

LaptopCallback("GetAttachments", function() end)

LaptopCallback("SetRacingAlias", function(Player, Laptop, Alias)
    local Usb = Laptop.Info.Attachments.USB
    if not Usb or Usb.Item ~= 'racing-usb' then return "Insert a Racing USB first." end
    Usb.Info = Usb.Info or {}
    if Usb.Info.Alias then return "This USB already has an alias." end

    Alias = tostring(Alias or ''):match('^%s*(.-)%s*$')
    if #Alias < 3 or #Alias > 20 or not Alias:match('^[%w %-]+$') then
        return "Alias must be 3-20 letters, numbers, spaces or dashes."
    end

    local Taken = exports['ghmattimysql']:executeSync("SELECT 1 FROM `player_inventories` WHERE `info` LIKE ? LIMIT 1", { '%"Alias":"' .. Alias .. '"%' })
    if Taken[1] then return "That alias is already taken." end

    Usb.Info.Alias, Usb.Info._Owner = Alias, Player.PlayerData.citizenid
    Player.Functions.SetItemKV('laptop', Laptop.Slot, 'Attachments', Laptop.Info.Attachments)
end)
