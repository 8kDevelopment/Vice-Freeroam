-- Vice Freeroam, ZexM edition: an open-world freeroam framework for ZexM (GTA VI) servers.
-- Design based on StreetKings by 919DESIGN & Envi-Scripts (Apache-2.0). See NOTICE at the root of the repository.
fx_version 'cerulean'
game 'gta6'
lua54 'yes'

name 'vice_freeroam'
author '8kDevelopment'
description 'Vice Freeroam: cash, levels, garage, races, speed traps and fast travel'
version '1.0.0'

dependency 'zex_sql'

shared_scripts { 'config.lua', 'data/vehicles.lua', 'shared/shared.lua' }

server_scripts {
  '@zex_sql/lib/MySQL.lua',
  'server/players.lua',
  'server/garage.lua',
  'server/places.lua',
  'server/races.lua',
  'server/admin.lua',
}

client_scripts { 'client/main.lua', 'client/vehicles.lua', 'client/races.lua' }

ui_page 'html/index.html'
files { 'html/index.html', 'html/style.css', 'html/app.js', 'html/scene.svg', 'html/fonts/*' }
