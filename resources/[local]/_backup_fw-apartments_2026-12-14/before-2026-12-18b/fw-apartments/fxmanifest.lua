fx_version 'cerulean'
game 'gta5'
lua54 'yes'

description 'fw-apartments: random furnished unit per player in np_4.0_housing_apartments_encrypted (furniture via fw-housing), moving elevators'

shared_scripts {
    'config/sh_config.lua',
    'config/sh_apartments.lua',
    'shared/sh_shared.lua',
}

client_scripts {
    '@fw-assets/client/cl_errorlog.lua',
    '@PolyZone/client.lua',
    '@PolyZone/ComboZone.lua',
    'client/cl_main.lua',
    'client/cl_elevator.lua',
    'client/cl_rooms.lua',
    'client/cl_paint.lua',
    'client/cl_tablet.lua',
}

server_scripts {
    '@fw-assets/server/sv_errorlog.lua',
    '@oxmysql/lib/MySQL.lua',
    'server/sv_db.lua',
    'server/sv_main.lua',
    'server/sv_elevator.lua',
}

files { 'html/panel.html', 'html/tablet.html', 'sql/fw-apartments.sql' }

dependencies { 'oxmysql', 'fw-core', 'fw-housing', 'fw-doors', 'fw-dui', 'interact', 'PolyZone', 'np_4.0_housing_apartments_encrypted' }
