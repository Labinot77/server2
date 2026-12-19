-- Stores and their items live in fw-inventory/config/sv_config.lua (Config.Stores).
-- An item entry there may set `Category = 'food'` to override the category below.
Config = {}

Config.Currency = '$'
Config.MaxPerItem = 99 -- used when a store item has no Amount
Config.ImagePath = 'nui://fw-inventory/html/img/items/%s'

-- Categories in display order
Config.Categories = {
    { id = 'general', label = 'General',  icon = 'fa-solid fa-box' },
    { id = 'food',    label = 'Food & Drinks', icon = 'fa-solid fa-burger' },
    { id = 'tools',   label = 'Tools',    icon = 'fa-solid fa-wrench' },
    { id = 'tech',    label = 'Electronics', icon = 'fa-solid fa-mobile-screen' },
    { id = 'weapons', label = 'Weapons',  icon = 'fa-solid fa-gun' },
}

-- Item -> category. Weapons are detected automatically, anything else unlisted is 'general'.
Config.ItemCategories = {
    water_bottle = 'food', kurkakola = 'food', sprunk = 'food', sandwich = 'food', chocolade = 'food',
    chips = 'food', macncheese = 'food', worstenbroodje = 'food', ['420-choco'] = 'food', fristi = 'food',
    fernandes = 'food', coffee = 'food', chocomelk = 'food', whiskey = 'food',
    ['cocktail-split'] = 'food', ['cocktail-pinacolada'] = 'food',
    lockpick = 'tools', trowel = 'tools', ['heavy-cutters'] = 'tools', repairkit = 'tools', tirekit = 'tools',
    scales = 'tools', binoculars = 'tools', fertilizer = 'tools',
    phone = 'tech', radio = 'tech', printer = 'tech', megaphone = 'tech',
}
