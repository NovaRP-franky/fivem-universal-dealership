fx_version 'cerulean'
game 'gta5'
lua54 'yes'

name 'universal_dealership'
description 'Framework-agnostic car dealership with in-game vehicle manager (QBCore / QBox / ESX / standalone)'
version '1.0.0'

shared_script 'config.lua'
client_script 'client.lua'
server_scripts {
    'server.lua',
    'updater.lua'
}

ui_page 'html/index.html'
files {
    'html/index.html',
    'html/style.css',
    'html/script.js',
    'html/img/*'
}
