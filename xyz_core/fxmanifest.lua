fx_version 'cerulean'
game 'gta5'

author 'XYZ DEVELOPMENT'
description 'Framework bridge and server console'
version '1.0.0'

dependencies { 'ox_lib', 'oxmysql' }

shared_scripts {
    '@ox_lib/init.lua',
    'config.lua',
    'shared/runtime.lua'
}

server_scripts {
    'server/private.lua',
    'server/bridge.lua',
    'server/player.lua',
    'server/services.lua',
    'server/console.lua'
}

client_scripts {
    'client/bridge.lua',
    'client/console.lua'
}

nui_callback_strict_mode 'true'
ui_page 'web/index.html'
files {
    'web/index.html',
    'web/style.css',
    'web/console.js',
    'web/logo.webp',
    'web/los-angeles.jpg',
    'web/fonts/*.woff2',
    'web/fonts/*.txt'
}
