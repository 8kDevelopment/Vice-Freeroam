-- Vice Freeroam for ZexM (GTA VI): open-world freeroam, built on the ZEX framework.
-- Design based on StreetKings by 919DESIGN & Envi-Scripts (Apache-2.0). See NOTICE.
fx_version 'cerulean'
game 'gta6'
lua54 'yes'

name 'vice_freeroam'
author '8kDevelopment'
description 'Vice Freeroam on ZEX: garage, shop, races, levels, speed traps and fast travel'
version '2.0.0'

dependencies { 'zex_sql', 'zexframework' }
zex_version '0.9'

shared_scripts { '@zexframework/import.lua', 'config.lua', 'data/vehicles.lua', 'shared/shared.lua' }

server_scripts {
  '@zex_sql/lib/MySQL.lua',
  'server/players.lua',
  'server/garage.lua',
  'server/places.lua',
  'server/races.lua',
  'server/admin.lua',
}

client_scripts { 'client/main.lua', 'client/zex.lua', 'client/vehicles.lua', 'client/races.lua' }

ui_page 'html/index.html'
files { 'html/index.html', 'html/style.css', 'html/app.js', 'html/scene.svg', 'html/fonts/*' }
