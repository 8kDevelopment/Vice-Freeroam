-- Players: cash, xp, levels, saving. Everything here is decided by the server.
VF.Players = {}
local calls, last = {}, {}
local writing = {}   -- license → a save is on its way

-- A copy of the list: players may come and go while the database answers.
local function everyone()
  local l = {}
  for src, p in pairs(VF.Players) do l[#l + 1] = { src, p } end
  return l
end

function VF.Query(sql, values) return MySQL.query.await(sql, values or {}) end

CreateThread(function()
  MySQL.ready.await()
  VF.Query([[CREATE TABLE IF NOT EXISTS vf_players (
    license VARCHAR(80) NOT NULL PRIMARY KEY, name VARCHAR(64) NOT NULL, cash BIGINT NOT NULL, level INT NOT NULL, xp INT NOT NULL,
    garage LONGTEXT NOT NULL, stats LONGTEXT NOT NULL, daily VARCHAR(10) NOT NULL DEFAULT '', KEY vf_level (level, xp)
  ) DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci]])
  VF.Query([[CREATE TABLE IF NOT EXISTS vf_places (
    id INT NOT NULL AUTO_INCREMENT PRIMARY KEY, kind VARCHAR(12) NOT NULL, name VARCHAR(48) NOT NULL, data LONGTEXT NOT NULL
  ) DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci]])
  VF.Query([[CREATE TABLE IF NOT EXISTS vf_records (
    course INT NOT NULL, license VARCHAR(80) NOT NULL, name VARCHAR(64) NOT NULL, ms INT NOT NULL, vehicle VARCHAR(80) NOT NULL DEFAULT '',
    PRIMARY KEY (course, license), KEY vf_best (course, ms)
  ) DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci]])
  VF.LoadPlaces()
  VF.Ready = true
  print('^5Vice Freeroam^7 is ready')
end)

function VF.Notify(src, text, kind) TriggerClientEvent('vf:notify', src, text, kind or 'info') end

function VF.Coords(src)
  local ped = GetPlayerPed(src)
  if not ped or ped == 0 then return nil end
  local p = GetEntityCoords(ped)
  if not p or (math.abs(p.x) < 1.0 and math.abs(p.y) < 1.0) then return nil end
  return p, GetEntityHeading(ped) or 0.0
end

local function license(src)
  for _, id in ipairs(GetPlayerIdentifiers(src) or {}) do
    if id:sub(1, 8) == 'license:' then return id end
  end
end

function VF.IsAdmin(src) return src == 0 or IsPlayerAceAllowed(src, Config.Ace) == true end

function VF.View(p)
  return { cash = p.cash, level = p.level, xp = p.xp, need = VF.XpFor(p.level), max = p.level >= Config.Levels.max,
    garage = p.garage, stats = p.stats, daily = p.daily ~= os.date('%Y-%m-%d') }
end

function VF.Sync(src)
  local p = VF.Players[src]
  if p then TriggerClientEvent('vf:player', src, VF.View(p)) end
end

function VF.Save(p)
  if not p.dirty then return true end
  p.dirty = false
  writing[p.license] = (writing[p.license] or 0) + 1
  local ok, err = pcall(VF.Query, 'UPDATE vf_players SET name = ?, cash = ?, level = ?, xp = ?, garage = ?, stats = ?, daily = ? WHERE license = ?',
    { p.name, p.cash, p.level, p.xp, json.encode(p.garage), json.encode(p.stats), p.daily, p.license })
  writing[p.license] = writing[p.license] > 1 and writing[p.license] - 1 or nil
  if not ok then
    p.dirty = true
    print(('^1Vice Freeroam: %s was not saved: %s^7'):format(p.name, tostring(err)))
  end
  return ok
end

function VF.AddCash(src, amount)
  local p = VF.Players[src]
  amount = math.tointeger(amount)
  if not p or not amount or amount <= 0 then return false end
  p.cash, p.dirty = p.cash + amount, true
  VF.Sync(src)
  return true
end

-- false: they cannot pay, and nothing was taken.
function VF.RemoveCash(src, amount)
  local p = VF.Players[src]
  amount = math.tointeger(amount)
  if not p or not amount or amount < 0 or p.cash < amount then return false end
  p.cash, p.dirty = p.cash - amount, true
  VF.Sync(src)
  return true
end

function VF.AddXp(src, amount)
  local p = VF.Players[src]
  amount = math.tointeger(amount)
  if not p or not amount or amount <= 0 or p.level >= Config.Levels.max then return false end
  p.xp, p.dirty = p.xp + amount, true
  local up = 0
  while p.level < Config.Levels.max and p.xp >= VF.XpFor(p.level) do
    p.xp = p.xp - VF.XpFor(p.level)
    p.level, up = p.level + 1, up + 1
  end
  if p.level >= Config.Levels.max then p.xp = 0 end
  if up > 0 then
    p.cash = p.cash + up * Config.Levels.cash
    VF.Notify(src, ('Level %d! +$%d'):format(p.level, up * Config.Levels.cash), 'level')
    TriggerEvent('vice_freeroam:levelUp', src, p.level)
  end
  VF.Sync(src)
  return true
end

-- Joining -------------------------------------------------------------------------------------------

local loading = {}
RegisterNetEvent('vf:ready', function()
  local src = source
  if VF.Players[src] then return VF.Welcome(src) end   -- the resource restarted in their game
  if loading[src] then return end
  loading[src] = true
  local stop = GetGameTimer() + 60000
  while not VF.Ready and GetGameTimer() < stop do Wait(250) end
  local id = license(src)
  -- They came back at once: what they had is written first.
  while id and writing[id] and GetGameTimer() < stop do Wait(50) end
  local ok, row = false, nil
  if VF.Ready and id then
    ok, row = pcall(function()
      VF.Query('INSERT IGNORE INTO vf_players (license, name, cash, level, xp, garage, stats) VALUES (?, ?, ?, 1, 0, ?, ?)',
        { id, GetPlayerName(src) or 'Player', Config.StartCash, json.encode({ { model = Config.StartVehicle } }), '{}' })
      return VF.Query('SELECT * FROM vf_players WHERE license = ?', { id })[1]
    end)
  end
  loading[src] = nil
  if not GetPlayerName(src) then return end   -- they left meanwhile
  if not ok or not row then
    -- Never a blank profile in place of a real one.
    if VF.OwnsSpawn() then VF.SendArrival(src) end
    return VF.Notify(src, 'Your progress could not be loaded. It is not lost: join again in a moment.', 'error')
  end
  for other, p in pairs(VF.Players) do
    if p.license == id and other ~= src then   -- the same account twice: one profile only
      if VF.OwnsSpawn() then VF.SendArrival(src) end
      return VF.Notify(src, 'This account is already playing here.', 'error')
    end
  end
  VF.Players[src] = { src = src, license = id, name = GetPlayerName(src), cash = tonumber(row.cash), level = tonumber(row.level), xp = tonumber(row.xp),
    garage = json.decode(row.garage) or {}, stats = json.decode(row.stats) or {}, daily = row.daily or '', since = os.time() }
  VF.Welcome(src)
  TriggerEvent('vice_freeroam:playerLoaded', src)
end)

function VF.Welcome(src)
  TriggerClientEvent('vf:start', src, { admin = VF.IsAdmin(src), places = VF.PublicPlaces() })
  VF.Sync(src)
  if VF.OwnsSpawn() then VF.SendArrival(src) end
end

local function leave(src)
  local p = VF.Players[src]
  if VF.RaceLeave then VF.RaceLeave(src) end
  if VF.ForgetVehicle then VF.ForgetVehicle(src) end
  VF.Players[src], last[src], loading[src] = nil, nil, nil
  if p then VF.Save(p) end
end
AddEventHandler('playerDropped', function() leave(tonumber(source)) end)

AddEventHandler('onResourceStop', function(name)
  if name ~= GetCurrentResourceName() then return end
  for _, e in ipairs(everyone()) do VF.Save(e[2]) end
end)

CreateThread(function()
  while true do
    Wait(60000)
    for _, e in ipairs(everyone()) do
      local src, p = e[1], e[2]
      p.minutes = (p.minutes or 0) + 1
      if p.minutes >= Config.Paycheck.minutes then
        p.minutes = 0
        VF.AddCash(src, Config.Paycheck.cash)
        VF.AddXp(src, Config.Paycheck.xp)
        VF.Notify(src, ('Paycheck: +$%d'):format(Config.Paycheck.cash), 'cash')
      end
      VF.Save(p)
    end
  end
end)

-- Questions of the menu -----------------------------------------------------------------------------
-- VF.On('name', seconds, f): f(src, data, player) returns true, or false and the reason.

function VF.On(name, seconds, f) calls[name] = { f = f, ms = seconds * 1000 } end

RegisterNetEvent('vf:call', function(id, name, data)
  local src = source
  local c, p = calls[name], VF.Players[src]
  if math.type(id) ~= 'integer' or not c then return end
  local function answer(ok, message, extra) TriggerClientEvent('vf:answer', src, id, { ok = ok == true, message = message, data = extra }) end
  if not p then return answer(false, 'Your progress is still loading') end
  last[src] = last[src] or {}
  local now = GetGameTimer()
  if last[src][name] and now - last[src][name] < c.ms then return answer(false, 'Wait a moment') end
  last[src][name] = now
  local ok, yes, message, extra = pcall(c.f, src, type(data) == 'table' and data or {}, p)
  if not ok then
    print(('^1Vice Freeroam: %s: %s^7'):format(name, tostring(yes)))
    return answer(false, 'Something went wrong. It is written in the server console.')
  end
  answer(yes, message, extra)
end)

VF.On('daily', 2, function(src, _, p)
  local today = os.date('%Y-%m-%d')
  if p.daily == today then return false, 'Already claimed today' end
  p.daily, p.dirty = today, true
  VF.AddCash(src, Config.Daily.cash)
  VF.AddXp(src, Config.Daily.xp)
  return true, ('Daily bonus: +$%d'):format(Config.Daily.cash)
end)

VF.On('leaders', 2, function()
  for _, e in ipairs(everyone()) do VF.Save(e[2]) end
  return true, nil, VF.Query('SELECT name, level, cash FROM vf_players ORDER BY level DESC, xp DESC LIMIT 20')
end)

-- For your other resources: exports.vice_freeroam:AddCash(source, 500)
exports('GetPlayer', function(src) local p = VF.Players[src] return p and VF.View(p) or nil end)
exports('AddCash', function(src, n) return VF.AddCash(src, n) end)
exports('RemoveCash', function(src, n) return VF.RemoveCash(src, n) end)
exports('AddXp', function(src, n) return VF.AddXp(src, n) end)
