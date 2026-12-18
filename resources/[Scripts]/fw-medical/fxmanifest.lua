fx_version 'cerulean'
game 'gta5'

author 'Robijn'
description 'Medical: injuries, bleeding, down states and treatment'

ui_page 'ui/index.html'

files {
    'ui/index.html',
    'ui/style.css',
    'ui/fonts/*.woff2',
    'dist/ui.js',
    'locales/*.json',
}

client_scripts {
    '@fw-assets/client/cl_errorlog.lua',
    'dist/client.js',
}

server_scripts {
    '@fw-assets/server/sv_errorlog.lua',
    'dist/server.js',
}

dependencies {
    'oxmysql',
    'fw-core',
    'fw-ui',
}
