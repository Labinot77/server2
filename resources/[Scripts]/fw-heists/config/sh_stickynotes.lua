-- Sticky notes (client/cl_stickynotes.lua, server/sv_stickynotes.lua). Notes are placed in-game with /stickynotes
-- (admins) and stored in the database; nothing here lists notes. A note shows in the bank it's assigned to while a
-- player is inside that bank's area. Notes whose text has {code} take part in the advanced Fleeca robbery: one gets
-- the terminal password, the others decoys, {serviced} = how long ago it was "serviced" (newest = the real one).
Config.StickyNotes = {
    Models = { 'hei_prop_hei_post_note_01' }, -- note props the menu offers (each needs an fw-dui Config.Models entry)
    Scale = 1.6,                              -- notes are drawn this much bigger than the prop, so they're easy to spot
    MaxPerBank = 40,
    MaxTextLength = 300,
    Default = { text = 'Backdoor code\n{code}\n\nserviced {serviced} ago', font = 'hand', align = 'center', size = 64, color = '#1b2a6b', background = 'transparent' },

    -- Banks besides the Fleecas (those come from Config.Fleeca). More can be added in the menu (custom banks).
    Banks = {
        paleto = { Label = 'Paleto Bank', Center = vector3(-104.0, 6470.0, 31.6), Radius = 35.0 },
        pacific = { Label = 'Pacific Standard', Center = vector3(247.0, 222.0, 106.0), Radius = 45.0 },
    },
    FleecaLabels = { 'Legion Square', 'Pink Cage', 'Burton', 'Life Invader', 'Harmony', 'Great Ocean Hwy' },
}

-- All config banks: { [id] = { Id, Label, Center, Radius, Robbery } }. Fleeca i = 'fleeca_i' (Robbery = advanced: password notes).
function StickyNoteConfigBanks()
    local List = {}
    for i, Bank in ipairs(Config.Fleeca or {}) do
        local Name = Bank.Advanced and Bank.Advanced.Name or Config.StickyNotes.FleecaLabels[i] or ('#' .. i)
        List['fleeca_' .. i] = { Id = 'fleeca_' .. i, Label = 'Fleeca – ' .. Name, Center = Bank.Center, Radius = 50.0, Robbery = Bank.Advanced ~= nil }
    end
    for Id, Bank in pairs(Config.StickyNotes.Banks) do
        List[Id] = { Id = Id, Label = Bank.Label, Center = Bank.Center, Radius = Bank.Radius }
    end
    return List
end
