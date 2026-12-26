-- The freeroam profile of each character: level, xp, statistics, garage. ZEX keeps the players, their money and their
-- vehicles; the profile is in the free data of ZEX (setMeta), saved with the character.
VF.Players = {}   -- player id → { src, zex, character, name, level, xp, stats, daily, garage }
local KEY = 'vice_freeroam'
local calls, last, busy = {}, {}, {}

function VF.Query(sql, values) return MySQL.query.await(sql, values or {}) end

function VF.Notify(src, text, kind) ZEX.Notify(src, text, kind or 'info') end

function VF.Coords(src)
  local p, h = ZEX.GetPlayerCoords(src)
  return p, h or 0.0
end

function VF.IsAdmin(src) return src == 0 or ZEX.HasAccess(src, Config.Admins) == true end

function VF.Cash(src)
  local p = VF.Players[src]
  return p and p.zex.getAccountMoney(Config.Account) or 0
end

function VF.View(p)
  return { cash = VF.Cash(p.src), level = p.level, xp = p.xp, need = VF.XpFor(p.level), max = p.level >= Config.Levels.max,
    garage = p.garage, stats = p.stats, daily = p.daily ~= os.date('%Y-%m-%d') }
end

function VF.Sync(src)
  local p = VF.Players[src]
  if p then TriggerClientEvent('vf:player', src, VF.View(p)) end
end

-- Gives the profile to ZEX, which writes it with the character.
function VF.Keep(p)
  p.unlisted = true
  p.zex.setMeta(KEY, { level = p.level, xp = p.xp, stats = p.stats, daily = p.daily, started = p.started })
end

function VF.AddCash(src, amount, reason)
  local p = VF.Players[src]
  return p ~= nil and p.zex.addAccountMoney(Config.Account, amount, reason or 'freeroam') == true
end

-- false: they cannot pay, and nothing was taken.
function VF.RemoveCash(src, amount, reason)
  local p = VF.Players[src]
  if not p then return false end
  return amount == 0 or p.zex.removeAccountMoney(Config.Account, amount, reason or 'freeroam') == true
end

function VF.AddXp(src, amount)
  local p = VF.Players[src]
  amount = math.tointeger(amount)
  if not p or not amount or amount <= 0 or p.level >= Config.Levels.max then return false end
  p.xp = p.xp + amount
  local up = 0
  while p.level < Config.Levels.max and p.xp >= VF.XpFor(p.level) do
    p.xp = p.xp - VF.XpFor(p.level)
    p.level, up = p.level + 1, up + 1
  end
  if p.level >= Config.Levels.max then p.xp = 0 end
  VF.Keep(p)
  if up > 0 then
    VF.AddCash(src, up * Config.Levels.cash, 'level')
    ZEX.Notify(src, ('You reached level %d'):format(p.level), 'success', 6, 'Level up', '+' .. ZEX.FormatMoney(up * Config.Levels.cash))
    TriggerEvent('vice_freeroam:levelUp', src, p.level)
  end
  VF.Sync(src)
  return true
end

-- The list of the best players: its own table, the data of ZEX cannot be sorted.
local function list(p)
  if not p.unlisted then return end
  p.unlisted = false
  local ok = pcall(VF.Query, [[INSERT INTO vf_scores (character_id, name, level, xp, wins) VALUES (?, ?, ?, ?, ?)
    ON DUPLICATE KEY UPDATE name = VALUES(name), level = VALUES(level), xp = VALUES(xp), wins = VALUES(wins)]],
    { p.character, p.name, p.level, p.xp, p.stats.wins or 0 })
  if not ok then p.unlisted = true end
end

-- A copy: players may come and go while the database answers.
local function everyone()
  local l = {}
  for _, p in pairs(VF.Players) do l[#l + 1] = p end
  return l
end

-- Joining -------------------------------------------------------------------------------------------

function VF.Welcome(src)
  TriggerClientEvent('vf:start', src, { admin = VF.IsAdmin(src), places = VF.PublicPlaces() })
  VF.Sync(src)
end

local loading = {}
function VF.Load(src)
  src = tonumber(src)
  if loading[src] or not VF.Ready then return end
  local zex = ZEX.GetPlayer(src)
  if not zex or VF.Players[src] and VF.Players[src].character == zex.characterId then return end
  loading[src] = true
  local ok, err = pcall(function()
    local m = zex.getMeta(KEY) or {}
    local p = { src = src, zex = zex, character = zex.characterId, name = zex.name, level = m.level or 1, xp = m.xp or 0,
      stats = m.stats or {}, daily = m.daily or '', started = m.started, garage = {} }
    if not p.started and Config.StartVehicle then
      p.started = ZEX.AddOwnedVehicle(src, Config.StartVehicle) == true   -- refused: tried again next time
    end
    p.garage = VF.ReadGarage(src)
    if not zex.isOnline() then return end
    VF.Players[src] = p
    VF.Keep(p)
    VF.Welcome(src)
  end)
  loading[src] = nil
  if not ok then print(('^1Vice Freeroam: the profile of %d could not be read: %s^7'):format(src, tostring(err))) end
end

local function leave(src)
  local p = VF.Players[src]
  if VF.RaceLeave then VF.RaceLeave(src) end
  VF.ForgetVehicle(src)
  VF.Players[src], last[src], busy[src] = nil, nil, nil
  if p then list(p) end
end

AddEventHandler('zex:playerLoaded', function(src) VF.Load(src) end)
AddEventHandler('zex:characterSwitched', function(src) leave(tonumber(src)) VF.Load(src) end)
AddEventHandler('zex:groupChanged', function(src) if VF.Players[src] then VF.Welcome(src) end end)
AddEventHandler('zex:accountChanged', function(src, account) if account == Config.Account then VF.Sync(src) end end)
AddEventHandler('playerDropped', function() leave(tonumber(source)) end)

-- The page of the player is ready: it is told what it missed.
RegisterNetEvent('vf:ready', function()
  if VF.Players[source] then VF.Welcome(source) else VF.Load(source) end
end, { debit = 2 })

CreateThread(function()
  MySQL.ready.await()
  VF.Query([[CREATE TABLE IF NOT EXISTS vf_places (
    id INT NOT NULL AUTO_INCREMENT PRIMARY KEY, kind VARCHAR(12) NOT NULL, name VARCHAR(48) NOT NULL, data LONGTEXT NOT NULL
  ) DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci]])
  VF.Query([[CREATE TABLE IF NOT EXISTS vf_records (
    course INT NOT NULL, character_id INT NOT NULL, name VARCHAR(64) NOT NULL, ms INT NOT NULL,
    PRIMARY KEY (course, character_id), KEY vf_best (course, ms)
  ) DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci]])
  VF.Query([[CREATE TABLE IF NOT EXISTS vf_scores (
    character_id INT NOT NULL PRIMARY KEY, name VARCHAR(64) NOT NULL, level INT NOT NULL, xp INT NOT NULL, wins INT NOT NULL, KEY vf_level (level, xp)
  ) DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci]])
  VF.LoadPlaces()
  VF.Ready = true
  print('^5Vice Freeroam^7 is ready')
  for _, zex in ipairs(ZEX.GetPlayers()) do VF.Load(zex.source) end   -- after a restart: who is already here
  while true do
    Wait(60000)
    for _, p in ipairs(everyone()) do
      p.minutes = (p.minutes or 0) + 1
      if p.minutes >= Config.Paycheck.minutes and VF.Players[p.src] == p then
        p.minutes = 0
        VF.AddCash(p.src, Config.Paycheck.cash, 'paycheck')
        VF.AddXp(p.src, Config.Paycheck.xp)
        ZEX.Notify(p.src, 'Thanks for playing', 'money', 5, 'Paycheck', '+' .. ZEX.FormatMoney(Config.Paycheck.cash))
      end
      list(p)
    end
  end
end)

-- Questions of the menu -----------------------------------------------------------------------------
-- VF.On('name', seconds, f): f(src, data, player) returns true, or false and the reason. One at a time for each player:
-- two clicks never buy or sell twice.

function VF.On(name, seconds, f) calls[name] = { f = f, ms = seconds * 1000 } end

RegisterNetEvent('vf:call', function(id, name, data)
  local src = source
  local c, p = calls[name], VF.Players[src]
  if math.type(id) ~= 'integer' or not c then return end
  local function answer(ok, message, extra) TriggerClientEvent('vf:answer', src, id, { ok = ok == true, message = message, data = extra }) end
  if not p then return answer(false, 'Your profile is still loading') end
  last[src] = last[src] or {}
  local now = GetGameTimer()
  if busy[src] or last[src][name] and now - last[src][name] < c.ms then return answer(false, 'Wait a moment') end
  last[src][name], busy[src] = now, true
  local ok, yes, message, extra = pcall(c.f, src, type(data) == 'table' and data or {}, p)
  busy[src] = nil
  if not ok then
    print(('^1Vice Freeroam: %s: %s^7'):format(name, tostring(yes)))
    return answer(false, 'Something went wrong. It is written in the server console.')
  end
  answer(yes, message, extra)
end, { debit = 10 })

VF.On('daily', 2, function(src, _, p)
  local today = os.date('%Y-%m-%d')
  if p.daily == today then return false, 'Already claimed today' end
  p.daily = today
  VF.Keep(p)
  VF.AddCash(src, Config.Daily.cash, 'daily bonus')
  VF.AddXp(src, Config.Daily.xp)
  VF.Sync(src)
  return true, 'Daily bonus: +' .. ZEX.FormatMoney(Config.Daily.cash)
end)

VF.On('leaders', 2, function()
  for _, p in ipairs(everyone()) do list(p) end
  return true, nil, VF.Query('SELECT name, level, wins FROM vf_scores ORDER BY level DESC, xp DESC LIMIT 20')
end)

-- For your other resources. The money is the one of ZEX: ZEX.GetPlayer(source).addMoney(500).
exports('GetProfile', function(src) local p = VF.Players[src] return p and VF.View(p) or nil end)
exports('AddXp', function(src, n) return VF.AddXp(src, n) end)
