# Install guide

How to put Vice Freeroam on your server. Pick your case:

| Your server | Go to |
|---|---|
| ZexM / SixM, made with the launcher (**Host > Create my server**) | [Option A](#option-a-server-made-with-the-launcher) |
| ZexM / SixM, set up by hand, without ZEX | [Option B](#option-b-server-without-zex) |
| FiveM (GTA V) | [FiveM](#fivem-gta-v) |

**ZexM and SixM are the same platform.** SixM was renamed ZexM in December 2026, so some folders, files and messages still say SixM or `6m`.

> The ZexM edition has not been tested in the game yet. Try it on a private server first, and keep a copy of your files.

## Get the files

On the GitHub page of this project, click **Code > Download ZIP**, then unzip it. Or, with Git:

```
git clone https://github.com/8kDevelopment/Vice-Freeroam.git
```

ZexM servers use the `zexm` folder. FiveM servers use the `fivem` folder. Never mix the two.

## Find your server folder

It is the folder that holds `server.cfg` and `resources`. With the launcher, it is the `serveur` folder inside the folder you chose when you created the server:

```
MyServer\
  serveur\
    server.cfg          <- the list of scripts to start
    config.cfg          <- the settings of the world
    sixm-secrets.cfg    <- the database login. Never share this file
    resources\          <- the scripts go here
      [core]\
        zexframework\
          config.lua    <- the settings of ZEX
```

---

## Option A: server made with the launcher

The launcher already installed ZEX and a database. **Copy one folder only.**

### 1. Stop the server

Stop it from the **Host** page. Make a copy of `server.cfg` and of `resources\[core]\zexframework\config.lua`.

### 2. Copy Vice Freeroam

Copy `zexm\vice_freeroam` into `resources`:

```
resources\
  vice_freeroam\
    fxmanifest.lua      <- must be directly here, not in a second folder
    config.lua
```

Keep the name `vice_freeroam`. Do **not** copy `zexframework` and `zex_sql`: you already have them, and two folders with the same name do not work together.

### 3. Change `server.cfg`

Add this line at the end:

```cfg
ensure vice_freeroam
```

Vice Freeroam has its own notifications and death screen. If you see these two lines, put a `#` in front to turn them off:

```cfg
# ensure zex_notify
# ensure zex_death
```

### 4. Change the config of ZEX

Open `resources\[core]\zexframework\config.lua` and change these values. Leave the rest of the file as it is.

```lua
-- in Config.Death
Mode = 'script',

-- in Config.Resources
Notify = 'vice_freeroam',
Death = '',
```

Optional, for a freeroam server instead of a roleplay one:

```lua
Config.StartMoney = { money = 15000, bank = 0 }   -- for new players

-- in Config.Status
Hunger = { Enabled = false, PerMinute = 0.8, Damage = 5 },
Thirst = { Enabled = false, PerMinute = 1.2, Damage = 5 },
```

The file [`zexm/zexframework/config.lua`](zexm/zexframework/config.lua) of this project shows every value we use.

### 5. Start and check

Start the server and read its console. You should see:

```
Vice Freeroam is ready
```

Now go to [First start](#first-start).

---

## Option B: server without ZEX

### 1. Create a database

Install [MariaDB](https://mariadb.org/download/), then create an empty database and a user for it. Change the password:

```sql
CREATE DATABASE vicefreeroam CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
CREATE USER 'vice'@'127.0.0.1' IDENTIFIED BY 'CHANGE_THIS_PASSWORD';
CREATE USER 'vice'@'localhost' IDENTIFIED BY 'CHANGE_THIS_PASSWORD';
GRANT ALL PRIVILEGES ON vicefreeroam.* TO 'vice'@'127.0.0.1';
GRANT ALL PRIVILEGES ON vicefreeroam.* TO 'vice'@'localhost';
```

There is no `.sql` file to import: the tables are created by themselves. Use letters and digits only in the password, so that the next line stays simple.

### 2. Copy the three folders

Copy everything inside `zexm` into `resources`:

```
resources\
  zex_sql\
  zexframework\
  vice_freeroam\
```

### 3. Change `server.cfg`

Add these lines, in this order:

```cfg
set mysql_connection_string "mysql://vice:CHANGE_THIS_PASSWORD@127.0.0.1:3306/vicefreeroam"

ensure zex_sql
ensure zexframework
ensure vice_freeroam
```

ZEX is already set up for freeroam in this copy: there is nothing to change in its config.

### 4. Start and check

Restart the server and read its console. You should see these three messages:

```
connected to the database
database ready
Vice Freeroam is ready
```

---

## First start

### Become owner

1. Join your server.
2. In the **console of the server**, not in the game, type `setgroup 1 owner`. `1` is your player number: `/id` shows it in the game.

With a launcher server, you may already be the owner.

### Add the first places

The map starts without races or destinations. Press **F5** and open **Admin**:

| To add | Do this |
|---|---|
| A respawn point, a travel destination or a speed trap | stand there, write a name, choose the kind, **Save here** |
| A race | go to the start line and type `/vf_point`, drive the route and type it again at each checkpoint, then write a name and **Save the race** |

Add at least one respawn point. Until then, players get up at the arrival point of ZEX.

### Settings

| What | Where |
|---|---|
| Menu key, prices, rewards, races, speed traps | `vice_freeroam\config.lua` |
| Vehicles for sale | `vice_freeroam\data\vehicles.lua` |
| Where new players arrive, starting money | `zexframework\config.lua` |

Restart the server after a change.

### Let your friends in

- **Launcher server:** in **Settings**, set **Who can join?** to **Other PCs**, restart, then **Copy address** and send it. **Diagnostics** helps with the firewall and the router.
- **Your own machine or VPS:** open the port **TCP 30120**. Never open the database port, 3306, to the Internet.

---

## Update

1. Stop the server.
2. Keep a copy of `vice_freeroam\config.lua` and `vice_freeroam\data\vehicles.lua`.
3. Replace the `vice_freeroam` folder with the new one, then put your changes back.
4. Start the server. Players, vehicles, races and places are in the database: they stay.

## Problems

ZexM writes some messages in French. They are the same on every server.

| You see | What to do |
|---|---|
| `impossible de trouver la ressource vice_freeroam` (resource not found) | The folder has another name, or is inside a second folder. `resources\vice_freeroam\fxmanifest.lua` must exist |
| `dépendance zexframework introuvable` (missing dependency) | ZEX is not installed, or its `ensure` line is missing. It goes before `ensure vice_freeroam` |
| `the database cannot be reached` | MariaDB is stopped, or the name, user or password is wrong in `mysql_connection_string` |
| `Vice Freeroam is ready` never appears | Look for the first red line above it. It is often the database |
| F5 does nothing | Wait until your character is in the world. Press F8 and look for red lines. The key is `MenuKey` in `config.lua` |
| No Admin tab | You are not admin or owner: see [Become owner](#become-owner) |
| Notifications do not show | `Notify = 'vice_freeroam'` is missing in the config of ZEX |
| Players stay on the ground after dying | Check `Mode = 'script'` in the config of ZEX, and `Respawn = true` in `vice_freeroam\config.lua`. `/revive` gets a player up |
| Two death screens or two sets of notifications | Turn off `zex_death` and `zex_notify`: [step 3](#3-change-servercfg) |
| No web page or menu at all | Windows needs [WebView2](https://developer.microsoft.com/microsoft-edge/webview2/) on the PC of the player |

Still stuck? Open an issue with your version of ZexM, what you did, and the red lines of the server console and of F8. **Never post** `sixm-secrets.cfg`, your `server.cfg`, a password, an IP address or a license.

---

## FiveM (GTA V)

The FiveM framework works as well, with its own files.

1. Install [oxmysql](https://github.com/overextended/oxmysql), [ox_lib](https://github.com/overextended/ox_lib) and [bob74_ipl](https://github.com/Bob74/bob74_ipl) (the inside of the garage). For the first two, use the ready-made downloads of their **Releases** pages.
2. Create an empty MariaDB database, as in [Option B](#1-create-a-database).
3. Copy `fivem/vice_freeroam` and `fivem/vice_freeroam_audio` into `resources`.
4. In `server.cfg`:

```cfg
set onesync on
set mysql_connection_string "mysql://vice:CHANGE_THIS_PASSWORD@127.0.0.1:3306/vicefreeroam"

ensure oxmysql
ensure ox_lib
ensure bob74_ipl
ensure vice_freeroam_audio
ensure vice_freeroam
```

5. For the admin commands, add your own license in `server.cfg`:

```cfg
add_ace group.admin command allow
add_principal identifier.license:YOUR_LICENSE group.admin
```

6. Restart the server.

It manages spawning, money, vehicles and the interface by itself: do not run it next to ESX, QBCore or another framework.

---

Server steps checked against the [ZexM documentation](https://getzexm.com/docs/) on December 26, 2026. ZexM is in beta: if a screen has changed, their documentation is right.
