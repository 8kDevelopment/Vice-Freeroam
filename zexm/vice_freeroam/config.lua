Config = {
  MenuKey = 'F5',            -- players can change it with `bind` in the F8 console
  Unit = 'mph',              -- 'mph' or 'km/h'
  Hud = true,                -- cash and level
  Speedometer = 'auto',      -- 'auto': off when zex_speedo runs. true or false to force it

  -- 'auto': off when zexframework runs, because it already places and revives players.
  Spawn = 'auto',
  -- Used until an admin saves a spawn in the menu. This one is the arrival point ZEX ships with.
  DefaultSpawn = { x = -2152.20, y = -5613.62, z = 4.84, h = 186.0 },
  RespawnSeconds = 6,
  HospitalBill = 250,        -- taken at each respawn, never below zero

  StartCash = 15000,
  StartVehicle = 'blista2',
  MaxGarage = 40,
  SellShare = 0.5,           -- part of the price given back
  LookPrice = 4500,          -- a factory look for a vehicle you own
  RepairPrice = 400,
  SpawnCooldown = 5,         -- seconds between two vehicles

  Daily = { cash = 5000, xp = 150 },
  Paycheck = { minutes = 10, cash = 1500, xp = 60 },

  Levels = { max = 50, base = 80, linear = 10, quadratic = 1, cash = 500 },   -- xp for the next level = base + linear*level + quadratic*level²

  Travel = { price = 200, cooldown = 30 },

  Trap = { radius = 25.0, cooldown = 60, minMph = 70, cashPerMph = 12, xp = 25 },

  Race = {
    lobbySeconds = 25,
    countdown = 5,
    radius = 14.0,           -- of a checkpoint, in metres
    joinDistance = 80.0,     -- how close to the start line to take part
    maxPlayers = 16,
    timeout = 900,           -- seconds before a race is stopped
    lastCall = 60,           -- seconds the others have once the winner is in
    rewards = { 6000, 4000, 2500 },   -- 1st, 2nd, 3rd
    finisher = 1000,
    soloShare = 0.35,        -- part of the reward when racing alone
    minSeconds = 20,         -- a shorter run pays nothing
    xp = 220,
  },

  -- /vfadmin and the Admin tab. In server.cfg: add_ace group.admin vicefreeroam.admin allow
  Ace = 'vicefreeroam.admin',

  Weathers = {
    { 'Clear', 'am_clear' }, { 'Sunny', 'am_sunny' }, { 'Fog', 'am_fog' }, { 'Rain', 'rain' },
    { 'Heavy rain', 'am_heavyrain' }, { 'Thunderstorm', 'thunderstorm' }, { 'Tropical storm', 'am_tropical_storm' },
  },
}
