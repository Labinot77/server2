local ImagePath = 'https://cfx-nui-fw-inventory/html/img/items/'

local function Fail(Msg) return { Success = false, Msg = Msg } end

local function FormatItem(Item, Info, CreateDate, Cid)
    local Data = exports['fw-inventory']:GetItemData(Item)
    return {
        Name = Item,
        Label = Data.Label,
        Image = ImagePath .. Data.Image,
        Quality = exports['fw-inventory']:CalculateQuality(Item, CreateDate or 0),
        Alias = Info and Info.Alias,
        Foreign = Info and Info._Owner ~= nil and Info._Owner ~= Cid,
    }
end

local function GetLaptop(Player, Slot)
    local Laptop = Slot and Player.Functions.GetItemBySlot(Slot)
    if not Laptop or Laptop.Item ~= 'laptop' then return end
    Laptop.Info = Laptop.Info or {}
    Laptop.Info.Attachments = Laptop.Info.Attachments or {}
    return Laptop
end

local function SaveAttachments(Player, Laptop)
    return Player.Functions.SetItemKV('laptop', Laptop.Slot, 'Attachments', Laptop.Info.Attachments)
end

local function BuildState(Player, Laptop)
    local Cid = Player.PlayerData.citizenid
    local Slots, Available = {}, {}

    for _, Slot in ipairs(Config.AttachmentSlots) do
        local Att = Laptop.Info.Attachments[Slot.Id]
        Slots[#Slots + 1] = { Id = Slot.Id, Label = Slot.Label, Icon = Slot.Icon, Item = Att and FormatItem(Att.Item, Att.Info, Att.CreateDate, Cid) or false }
    end

    for _, Item in pairs(Player.PlayerData.inventory) do
        if Item and Config.Attachments[Item.Item] then
            local Data = FormatItem(Item.Item, Item.Info, Item.CreateDate, Cid)
            Data.Slot, Data.Port = Item.Slot, Config.Attachments[Item.Item].Slot
            Available[#Available + 1] = Data
        end
    end
    table.sort(Available, function(A, B) return A.Slot < B.Slot end)

    return { Success = true, Slots = Slots, Available = Available, Grants = GetLaptopGrants(Laptop.Info) }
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

LaptopCallback("Attach", function(Player, Laptop, ItemSlot)
    local Item = Player.Functions.GetItemBySlot(ItemSlot)
    local Cfg = Item and Config.Attachments[Item.Item]
    if not Cfg then return "This item can't be attached." end
    if Laptop.Info.Attachments[Cfg.Slot] then return "That port is already in use." end
    if not Player.Functions.RemoveItem(Item.Item, 1, ItemSlot, true) then return "You're missing the item." end

    Laptop.Info.Attachments[Cfg.Slot] = { Item = Item.Item, Info = Item.Info or {}, CreateDate = Item.CreateDate }
    SaveAttachments(Player, Laptop)
end)

LaptopCallback("Detach", function(Player, Laptop, Port)
    local Att = Laptop.Info.Attachments[Port]
    if not Att then return "Nothing is attached there." end

    local InvName = 'ply-' .. Player.PlayerData.citizenid
    local Slot = exports['fw-inventory']:FindSlot(InvName, Att.Item, "")
    if not Slot then return "Your inventory is full." end

    Laptop.Info.Attachments[Port] = nil
    if not SaveAttachments(Player, Laptop) then return "Couldn't remove the attachment." end

    -- Direct insert keeps the original CreateDate, so ejecting doesn't reset decay.
    exports['ghmattimysql']:executeSync("INSERT INTO `player_inventories` (inventory, item_name, custom_type, slot, info, createdate) VALUES (?, ?, '', ?, ?, ?)", {
        InvName, Att.Item, Slot, json.encode(Att.Info or {}), Att.CreateDate or os.time() * 1000,
    })
    Player.Functions.RefreshInvSlot(Slot)
    TriggerClientEvent('fw-inventory:Client:ShowActionBox', Player.PlayerData.source, 'Received', Att.Item, 1, "")
end)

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
    SaveAttachments(Player, Laptop)
end)
