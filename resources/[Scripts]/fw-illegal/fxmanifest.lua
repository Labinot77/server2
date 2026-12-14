fx_version 'cerulean'
game 'gta5'

lua54 'yes'

client_scripts {
    '@fw-assets/client/cl_errorlog.lua',
    'config.lua',
    'config/sh_placeables.lua',
    'config/sh_labmodels.lua',
    'config/sh_lab.lua',
    'client/*.lua',
}

server_scripts {
    '@fw-assets/server/sv_errorlog.lua',
    'config.lua',
    'sv_config.lua',
    'config/sh_placeables.lua',
    'config/sh_labmodels.lua',
    'config/sh_lab.lua',
    'server/*.lua',
}

files {
    'html/lab/display.html',
}

-- Machine models (fw_lab_*.ydr + their .ytyp) go in stream/. Uncomment with the .ytyp's real file name:
-- data_file 'DLC_ITYP_REQUEST' 'stream/fw_lab_equipment.ytyp'
