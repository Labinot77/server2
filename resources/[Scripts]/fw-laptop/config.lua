Config = Config or {}

-- Market
Config.BlacklistedSaleItems = {
    ["phone"] = true,
    ["laptop"] = true,
}

-- Attachments: items that can be inserted into a laptop.
-- Slot = which port it occupies, Grants = what it unlocks (apps check these in web/src/config.js -> Requires).
Config.AttachmentSlots = {
    { Id = "Network", Label = "Network Adapter", Icon = "wifi" },
    { Id = "USB", Label = "USB Port", Icon = "usb" },
}

Config.Attachments = {
    ["vpn"] = { Slot = "Network", Grants = { VPN = true } },
    ["advanced-vpn"] = { Slot = "Network", Grants = { VPN = true, AdvancedVPN = true } },
    ["racing-usb"] = { Slot = "USB", Grants = { Racing = true } },
}
