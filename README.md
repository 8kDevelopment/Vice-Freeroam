# Vice Freeroam

An open-world freeroam framework with a neon Vice look, in two editions:

| Folder | Platform | Game | What it is |
|---|---|---|---|
| [`zexm/vice_freeroam`](zexm/vice_freeroam) | ZexM | GTA VI | Freeroam rebuilt for ZexM: cash, levels, garage, races, speed traps, fast travel |
| [`fivem/vice_freeroam`](fivem/vice_freeroam) | FiveM | GTA V | The full framework, based on StreetKings |

**The FiveM framework works as well:** install the folder that matches your server. Both resources are called `vice_freeroam`, so use one per server.

> **Status:** the ZexM edition has not been run inside the game yet. Its server logic passes the tests in `tests/`. ZexM itself is in open beta and marks many of its functions as untried, so test on a private server first.

## Install on ZexM

1. Copy `zexm/vice_freeroam` into the `resources` folder of your server.
2. In `server.cfg`:

```cfg
set mysql_connection_string "mysql://user:password@127.0.0.1:3306/database"
ensure zex_sql
ensure vice_freeroam
add_ace group.admin vicefreeroam.admin allow
add_principal identifier.license:YOUR_LICENSE group.admin
```

The tables are created by themselves. Settings are in `config.lua`, vehicles and prices in `data/vehicles.lua`.

With `zexframework`, start it before `vice_freeroam`: ZEX keeps spawning and reviving players. Vice Freeroam cash is separate from ZEX money.

### First steps as an admin

GTA VI has its own map, so there are no ready-made places. Press **F5**, open **Admin**, and:

- save spawn points, fast travel destinations and speed traps where you stand;
- build races by driving them: `/vf_point` places a checkpoint without leaving the wheel.

`vfadmin cash <player id> <amount>` and `vfadmin xp <player id> <amount>` work in the chat and in the server console.

### For your scripts (server)

```lua
exports.vice_freeroam:GetPlayer(source)          -- { cash, level, xp, garage, stats, ... } or nil
exports.vice_freeroam:AddCash(source, 500)       -- true or false
exports.vice_freeroam:RemoveCash(source, 500)    -- false: they cannot pay, nothing was taken
exports.vice_freeroam:AddXp(source, 100)
AddEventHandler('vice_freeroam:playerLoaded', function(source) end)
AddEventHandler('vice_freeroam:levelUp', function(source, level) end)
AddEventHandler('vice_freeroam:raceFinished', function(source, raceId, place, ms) end)
```

## Install on FiveM

Needs [oxmysql](https://github.com/overextended/oxmysql) and [ox_lib](https://github.com/overextended/ox_lib).

1. Copy `fivem/vice_freeroam` and `fivem/vice_freeroam_audio` into `resources`.
2. In `server.cfg`:

```cfg
ensure oxmysql
ensure ox_lib
ensure vice_freeroam_audio
ensure vice_freeroam
```

The API is in [`fivem/vice_freeroam/API.md`](fivem/vice_freeroam/API.md).

**Coming from StreetKings:** the database tables have the same names, so saves are kept. Exports, events and globals changed: `exports['streetkings']` is `exports['vice_freeroam']`, `streetkings:` events are `vice_freeroam:`, and `SK` globals are `VF`.

## What moved to ZexM, and what could not

| StreetKings feature | ZexM edition |
|---|---|
| Cash, XP, levels, saving | Yes, one profile per player instead of save slots |
| Garage and dealership | Yes, 97 GTA VI vehicles |
| Visual shop | Factory looks of the game. ZexM cannot set colours or parts by number |
| Races, multiplayer lobbies, best times | Yes, with an in-game editor. Checkpoints and times are counted by the server |
| Speed cameras | Yes, as speed traps, measured by the server |
| Speedometer, HUD, notifications, menu | Yes, redesigned |
| Performance parts, nitrous, manual gearbox | No: ZexM gives scripts no handling or gear functions |
| Police chases, traffic racers, story missions | No: scripts cannot make characters that walk, drive or fight |
| Properties, phone, avatar, radio | Not in this version. `zex_phone` and `zex_character` cover two of them |

## Tests

```
lua5.4 tests/zexm_server_test.lua
```

## Credits and license

Based on [StreetKings](https://github.com/streetkings-fivem/streetkings) by 919DESIGN & Envi-Scripts. [Apache License 2.0](LICENSE); keep [NOTICE](NOTICE) with every copy.

Not affiliated with the StreetKings team, Rockstar Games, Take-Two Interactive, Cfx.re or ZexM.
