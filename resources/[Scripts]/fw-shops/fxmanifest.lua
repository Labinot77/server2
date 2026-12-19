fx_version 'cerulean'
game 'gta5'
lua54 'yes'

description 'Shops (UI based on codera_shops)'

shared_script 'config.lua'

client_scripts {
    '@fw-assets/client/cl_errorlog.lua',
    'client/cl_main.lua',
}

server_scripts {
    '@fw-assets/server/sv_errorlog.lua',
    'server/sv_main.lua',
}

ui_page 'web/index.html'
files { 'web/*' }
