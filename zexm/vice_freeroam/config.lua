Config = {
  MenuKey = 'F5',            -- players can change it with `bind` in the F8 console
  Unit = 'mph',              -- 'mph' or 'km/h'
  Hud = 'auto',              -- cash and level. 'auto': off when zex_hud runs. true or false to force it
  Speedometer = 'auto',      -- 'auto': off when zex_speedo runs. true or false to force it

  -- The money is the one of ZEX (Config.StartMoney of zexframework is what a new player owns).
  Account = 'money',         -- 'money': the cash. 'bank': the bank

  Respawn = true,            -- gets the players up at the closest respawn point. false: another script does it
  RespawnSeconds = 6,
  HospitalBill = 250,        -- taken at each respawn, never below zero

  StartVehicle = 'blista2',  -- given once to each new character. false: none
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

  -- The ranks of ZEX that see the Admin tab and use /vfadmin.
  Admins = { 'admin', 'superadmin', 'owner' },

  Weathers = {
    { 'Clear', 'am_clear' }, { 'Sunny', 'am_sunny' }, { 'Fog', 'am_fog' }, { 'Rain', 'rain' },
    { 'Heavy rain', 'am_heavyrain' }, { 'Thunderstorm', 'thunderstorm' }, { 'Tropical storm', 'am_tropical_storm' },
  },
}
