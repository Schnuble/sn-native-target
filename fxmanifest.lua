fx_version 'cerulean'
game 'common'
lua54 'yes'

name 'sn-native-target'
description 'Standalone VI:MP raycast inspector and local object editor'
version '1.1.0'

shared_scripts {
    'locales/locale.lua',
    'locales/en.lua',
    'config.lua'
}

server_scripts { 'config/permissions.lua', 'server.lua' }

client_scripts {
    'client/models.lua',
    'client/billboards.lua',
    'client/variants.lua',
    'client/windows.lua',
    'client/entity.lua',
    'client/doors.lua',
    'client/cash.lua',
    'client/highlight.lua',
    'client/probe.lua',
    'client/objects.lua',
    'client/editor.lua',
    'client/main.lua'
}

ui_page 'web/target.html'
files {
    'web/target.html',
    'web/target.css',
    'web/target.js'
}
