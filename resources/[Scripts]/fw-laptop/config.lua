Config = Config or {}

-- Market
Config.BlacklistedSaleItems = {
    ["phone"] = true,
    ["laptop"] = true,
}

-- Attachments are put in from the inventory (right-click laptop -> Attachments, see fw-inventory Config.ItemAttachments).
-- This says what each attached item unlocks; apps check it in web/src/config.js -> Requires.
Config.AttachmentGrants = {
    ["vpn"] = { VPN = true },
    ["advanced-vpn"] = { VPN = true, AdvancedVPN = true },
    ["racing-usb"] = { Racing = true },
}

-- Laptop groups (separate from the phone/job groups)
Config.GroupSize = 4
