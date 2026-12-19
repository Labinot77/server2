FW = FW or exports['fw-core']:GetCoreObject()

local INV = exports['fw-inventory']
local OpenShops = {} -- [Source] = store name; checkout is only allowed for the store the player opened

local function Result(Source, Success, Message)
    TriggerClientEvent('fw-shops:Client:Result', Source, Success, Message)
end

local function Category(Entry, Data)
    return Entry.Category or Config.ItemCategories[Entry.Item] or (Data.Weapon and 'weapons') or 'general'
end

FW.Functions.CreateCallback('fw-shops:Server:Open', function(Source, Cb, Name)
    local Store = INV:GetStore(Name)
    if not Store then return Cb(false) end

    local Items = {}
    for Id, Entry in ipairs(Store.Items) do
        local Data = INV:GetItemData(Entry.Item, Entry.CustomType)
        if Data then
            local Cat = Category(Entry, Data)
            Items[Cat] = Items[Cat] or {}
            table.insert(Items[Cat], {
                id = Id,
                label = Data.Label,
                price = Data.Price,
                max = Entry.Amount or Config.MaxPerItem,
                image = Data.IsExternImage and Data.Image or Config.ImagePath:format(Data.Image),
            })
        end
    end

    local Categories = {}
    for _, Cat in ipairs(Config.Categories) do
        if Items[Cat.id] then
            Categories[#Categories + 1] = { id = Cat.id, label = Cat.label, icon = Cat.icon, items = Items[Cat.id] }
        end
    end

    if #Categories == 0 then return Cb(false) end

    OpenShops[Source] = Name
    Cb({ label = Store.Label, categories = Categories, tax = (FW.Shared.Tax['Goods'] or 0) / 100 })
end)

FW.RegisterServer('fw-shops:Server:Close', function(Source)
    OpenShops[Source] = nil
end)

FW.RegisterServer('fw-shops:Server:Checkout', function(Source, Cart, Method)
    local Player = FW.Functions.GetPlayer(Source)
    local Name = OpenShops[Source]
    local Store = Name and INV:GetStore(Name)
    if not Player or not Store or type(Cart) ~= 'table' or (Method ~= 'cash' and Method ~= 'bank') then return end

    -- Merge lines and validate against the config; prices are never taken from the client.
    local Counts, Lines, Total = {}, {}, 0
    for _, Line in ipairs(Cart) do
        local Id = tonumber(Line.id)
        if Store.Items[Id] then Counts[Id] = (Counts[Id] or 0) + math.floor(tonumber(Line.count) or 0) end
    end

    for Id, Count in pairs(Counts) do
        local Entry = Store.Items[Id]
        if Count < 1 or Count > (Entry.Amount or Config.MaxPerItem) then return Result(Source, false, 'Invalid quantity.') end

        Total = Total + INV:GetItemData(Entry.Item, Entry.CustomType).Price * Count
        Lines[#Lines + 1] = { Entry = Entry, Count = Count }
    end
    if #Lines == 0 then return end

    if not Player.Functions.RemoveMoney(Method, Total, 'store-purchase') then
        return Result(Source, false, "You don't have enough money.")
    end

    for I, Line in ipairs(Lines) do
        if not Player.Functions.AddItem(Line.Entry.Item, Line.Count, false, false, false, Line.Entry.CustomType) then
            for J = 1, I - 1 do
                Player.Functions.RemoveItemByName(Lines[J].Entry.Item, Lines[J].Count, false, Lines[J].Entry.CustomType)
            end
            Player.Functions.AddMoney(Method, Total, 'store-refund')
            return Result(Source, false, "You can't carry that much.")
        end
    end

    local Char = Player.PlayerData.charinfo
    for _, Line in ipairs(Lines) do
        TriggerEvent('fw-logs:Server:Log', 'store', 'Item Purchased', ('User: [%s] - %s - %s %s\nItem: %s\nAmount: %sx\nStore: %s\nMethod: %s'):format(Source, Player.PlayerData.citizenid, Char.firstname, Char.lastname, Line.Entry.Item, Line.Count, Name, Method), 'green')
        if Name == 'Ammunation' and INV:GetItemData(Line.Entry.Item).Weapon then INV:SetWeaponBuyer(Player.PlayerData.citizenid) end
    end

    local _, Deduction = FW.Shared.DeductTax('Goods', Total)
    exports['fw-financials']:AddMoneyToAccount('1001', '1', '1', Deduction, '', '', true) -- tax to the state

    Result(Source, true, ('Purchase complete: %s%s'):format(Config.Currency, Total))
end)

AddEventHandler('playerDropped', function()
    OpenShops[source] = nil
end)
