fx_version 'cerulean'
game 'gta5'
lua54 'yes'

description 'fw-dui - DUI screens drawn as world-space quads on props (ATMs, laptops, ...), synced between players'

shared_scripts { 'config/sh_config.lua', 'config/sh_text.lua' }

client_scripts {
    '@fw-assets/client/cl_errorlog.lua',
    'client/*.lua',
}

server_script 'server/*.lua'

ui_page 'html/editor/index.html' -- /duieditor panel

files {
    'html/desktop/index.html', -- shared computer desktop (apps in windows)
    'html/keys.js',            -- typing helper for pages (see cl_keys.lua)
    'html/editor/index.html',
    'html/editor/pattern.html',
    'html/text/index.html',    -- text surfaces (sticky notes, ...)
}
