# Vice Freeroam

An open-world freeroam framework with a neon Vice look, in two editions:

| Folder | Platform | Game | What it is |
|---|---|---|---|
| [`zexm/`](zexm) | ZexM | GTA VI | Vice Freeroam built on the [ZEX](https://github.com/getsixm/zex) framework |
| [`fivem/`](fivem) | FiveM | GTA V | The full framework, based on StreetKings |

**The FiveM framework works as well:** install the folder that matches your server.

**New here? Start with the [install guide](INSTALL.md).**

> **Status:** the ZexM edition has not been run inside the game yet. Its server logic passes the tests in `tests/`, against a simulated ZEX. ZexM and ZEX are both in beta, so test on a private server first.

## ZexM edition

| Resource | What it does |
|---|---|
| `zex_sql`, `zexframework` | ZEX 0.9.0 (MIT): players, money, ranks, bans, owned vehicles, spawn, commands. Only its `config.lua` was changed, for freeroam |
| `vice_freeroam` | garage and shop, races, levels, speed traps, fast travel, respawn, and the whole Vice interface |

ZEX is the single source for money, ranks and vehicles, so other ZEX scripts work with Vice Freeroam: they share the same cash, the same owned vehicles and the same ranks. Vice Freeroam also draws the notifications and the menus (amounts, choices) of those scripts, in the same look.

### Install

**[Follow the install guide](INSTALL.md)**, step by step. In short:

- **Server made with the ZexM / SixM launcher:** it already has ZEX. Copy only `zexm/vice_freeroam`, add `ensure vice_freeroam`, and change three values in the config of ZEX.
- **Server without ZEX:** copy the three folders of `zexm/`, set `mysql_connection_string`, and ensure `zex_sql`, `zexframework`, `vice_freeroam` in this order.

**The other official resources** (`zex_character`, `zex_inventory`, `zex_hud`...) are not in this repository: their license does not allow sharing copies. A server made with the ZexM launcher already has them, and they work next to this one. The cash HUD and speedometer here turn off when `zex_hud` and `zex_speedo` run.

### First steps as an admin

GTA VI has its own map, so there are no ready-made places. Press **F5**, open **Admin** (ranks admin, superadmin and owner), and:

- save respawn points, fast travel destinations and speed traps where you stand;
- build races by driving them: `/vf_point` places a checkpoint without leaving the wheel.

New players arrive at `Config.Start` of `zexframework`. Money: `/givemoney`. XP: `/vfadmin xp <player> <amount>`.

### For your scripts (server)

```lua
ZEX.GetPlayer(source).addMoney(500, 'reason')    -- the money is the one of ZEX
exports.vice_freeroam:GetProfile(source)         -- { cash, level, xp, garage, stats, ... } or nil
exports.vice_freeroam:AddXp(source, 100)         -- true or false
AddEventHandler('vice_freeroam:levelUp', function(source, level) end)
AddEventHandler('vice_freeroam:raceFinished', function(source, raceId, place, ms) end)
```

## Install on FiveM

Needs [oxmysql](https://github.com/overextended/oxmysql), [ox_lib](https://github.com/overextended/ox_lib) and [bob74_ipl](https://github.com/Bob74/bob74_ipl). The steps are in the [install guide](INSTALL.md#fivem-gta-v).

The API is in [`fivem/vice_freeroam/API.md`](fivem/vice_freeroam/API.md).

**Coming from StreetKings:** the database tables have the same names, so saves are kept. Exports, events and globals changed: `exports['streetkings']` is `exports['vice_freeroam']`, `streetkings:` events are `vice_freeroam:`, and `SK` globals are `VF`.

## What moved to ZexM, and what could not

| StreetKings feature | ZexM edition |
|---|---|
| Cash, XP, levels, saving | Yes: cash in ZEX, levels per character instead of save slots |
| Garage and dealership | Yes, 97 GTA VI vehicles, kept as ZEX owned vehicles |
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

The ZexM edition is built on [ZEX](https://github.com/getsixm/zex) by ZexM, [MIT License](licenses/ZEX-MIT.txt).

Based on [StreetKings](https://github.com/streetkings-fivem/streetkings) by 919DESIGN & Envi-Scripts. [Apache License 2.0](LICENSE); keep [NOTICE](NOTICE) with every copy.

Not affiliated with the StreetKings team, Rockstar Games, Take-Two Interactive, Cfx.re or ZexM.
