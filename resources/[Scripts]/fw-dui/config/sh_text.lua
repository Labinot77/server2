-- Text surfaces (sticky notes, signs, ...): their content, cleaned the same way everywhere (editor preview, server
-- before syncing, other resources via exports['fw-dui']:CleanText). The page (html/text) shows it as plain text.
--   { text, align = 'left' | 'center' | 'right', size = px on a 512 px high page, bold, italic,
--     font = 'hand' | 'sans' | 'serif' | 'mono', color = '#rrggbb', background = '#rrggbb' | 'transparent' }
Config.TextMaxLength = 600

local Fonts = { hand = true, sans = true, serif = true, mono = true }
local Aligns = { left = true, center = true, right = true }

local function Color(C, Default, Transparent)
    if type(C) ~= 'string' then return Default end
    if Transparent and C == 'transparent' then return C end
    return C:match('^#%x%x%x%x%x%x$') or Default
end

function CleanText(C)
    C = type(C) == 'table' and C or {}
    local Text = type(C.text) == 'string' and (C.text:gsub('\r', '')):sub(1, Config.TextMaxLength) or ''
    return {
        text = Text,
        align = Aligns[C.align] and C.align or 'center',
        size = math.floor(math.max(8, math.min(160, tonumber(C.size) or 48))),
        bold = C.bold == true,
        italic = C.italic == true,
        font = Fonts[C.font] and C.font or 'hand',
        color = Color(C.color, '#1b2a6b'),
        background = Color(C.background, 'transparent', true),
    }
end
