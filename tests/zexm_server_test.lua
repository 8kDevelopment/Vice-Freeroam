-- Runs the server side of the ZexM edition against a pretend server: clock, database, players.
-- From the root of the repository: lua5.4 tests/zexm_server_test.lua
local ROOT = (arg and arg[1] or '.') .. '/zexm/vice_freeroam/'
local now, tasks, handlers, sent, ped = 0, {}, {}, {}, {}
local realPrint = print
print = function(...) local s = table.concat({ ... }, ' ') if s:find('%^1') then realPrint(s) end end
local function spawn(f, at) tasks[#tasks + 1] = { co = coroutine.create(f), at = at or now } end
local function step(t)
  for i = #tasks, 1, -1 do if coroutine.status(tasks[i].co) == 'dead' then table.remove(tasks, i) end end
  for _, k in ipairs({ table.unpack(tasks) }) do
    if coroutine.status(k.co) == 'suspended' and k.at <= now then
      local ok, w = coroutine.resume(k.co) ; assert(ok, w) ; k.at = now + (w or 0)
    end
  end
  now = now + (t or 50)
end
local function run(ms, each) local stop = now + ms while now < stop do if each then each() end step(50) end end

Wait = function(ms) coroutine.yield(ms) end
CreateThread = function(f) spawn(f) end
GetGameTimer = function() return now end
RegisterNetEvent = function(n, f) if f then handlers[n] = handlers[n] or {} table.insert(handlers[n], f) end end
AddEventHandler = RegisterNetEvent
TriggerEvent = function() end
TriggerClientEvent = function(n, src, ...) table.insert(sent, { n = n, src = src, ... }) end
local function fire(n, src, ...) local a = table.pack(...) for _, f in ipairs(handlers[n] or {}) do spawn(function() source = src f(table.unpack(a, 1, a.n)) end) end end
RegisterCommand = function() end
exports = function() end
GetCurrentResourceName = function() return 'vice_freeroam' end
GetResourceState = function() return 'missing' end
local names = { [1] = 'Ana', [2] = 'Ben' }
GetPlayerName = function(s) return names[s] end
GetPlayerIdentifiers = function(s) return { 'license:' .. s } end
IsPlayerAceAllowed = function(s) return s == 1 end
GetPlayerPed = function(s) return s end
GetEntityCoords = function(s) return ped[s] end
GetEntityHeading = function() return 0.0 end
-- Values cross "json" by copy.
local store = {}
json = { encode = function(v) local function c(x) if type(x) ~= 'table' then return x end local r = {} for k, y in pairs(x) do r[k] = c(y) end return r end store[#store + 1] = c(v) return '#' .. #store end,
  decode = function(s) return store[tonumber(s:sub(2))] end }
local db, places, records, down = {}, 0, {}, false
local function query(sql, v)
  Wait(20)
  if down then error('database down') end
  if sql:find('^INSERT IGNORE INTO vf_players') then db[v[1]] = db[v[1]] or { license = v[1], name = v[2], cash = v[3], level = 1, xp = 0, garage = v[4], stats = v[5], daily = '' }
  elseif sql:find('^SELECT %* FROM vf_players') then local r = db[v[1]] return { r } 
  elseif sql:find('^UPDATE vf_players') then local r = db[v[8]] r.name, r.cash, r.level, r.xp, r.garage, r.stats, r.daily = table.unpack(v, 1, 7)
  elseif sql:find('^INSERT INTO vf_records') then records[#records + 1] = v end
  return {}
end
MySQL = { ready = { await = function() end }, query = { await = query }, insert = { await = function() Wait(20) places = places + 1 return places end } }
local seat, deleted = {}, {}
ZexM = { GetNetworkVehicles = function() local l = {} for s in pairs(seat) do l[#l + 1] = { id = seat[s] } end return l end,
  GetVehicleOccupants = function(id) for s, v in pairs(seat) do if v == id then return { [0] = s } end end return {} end,
  DeleteNetworkEntity = function(id) deleted[id] = true return true end }
for _, f in ipairs({ 'config', 'data/vehicles', 'shared/shared', 'server/players', 'server/garage', 'server/places', 'server/races', 'server/admin' }) do dofile(ROOT .. f .. '.lua') end

local passed = 0
local function check(what, yes) if not yes then realPrint('FAILED: ' .. what) os.exit(1) end passed = passed + 1 end
local id = 0
local function ask(src, name, data)
  id = id + 1 local mine = id
  fire('vf:call', src, mine, name, data) run(6000)
  for _, m in ipairs(sent) do if m.n == 'vf:answer' and m.src == src and m[1] == mine then return m[2] end end
end
local function got(n, src) for i = #sent, 1, -1 do if sent[i].n == n and sent[i].src == src then return sent[i][1] or true end end end
local P = VF.Players

ped[1], ped[2] = { x = 100.0, y = 0.0, z = 0.0 }, { x = 105.0, y = 0.0, z = 0.0 }
run(500) fire('vf:ready', 1) fire('vf:ready', 2) run(500)
check('a new player starts with the cash of the config', P[1].cash == Config.StartCash)
check('they are told where to arrive', got('vf:arrive', 1).x == Config.DefaultSpawn.x)
check('a vehicle that is not sold', ask(1, 'buy', { model = 'nope' }).ok == false)
check('too expensive', ask(1, 'buy', { model = 'thrax' }).ok == false and P[1].cash == Config.StartCash)
check('buying', ask(1, 'buy', { model = 'futo' }).ok and P[1].cash == Config.StartCash - 14000 and #P[1].garage == 2)
check('selling another vehicle than the one shown', ask(1, 'sell', { slot = 2, model = 'thrax' }).ok == false)
check('selling', ask(1, 'sell', { slot = 2, model = 'futo' }).ok and #P[1].garage == 1)
check('never without a vehicle', ask(1, 'sell', { slot = 1, model = Config.StartVehicle }).ok == false)
check('a slot that does not exist', ask(1, 'spawn', { slot = 9 }).ok == false)
check('taking a vehicle out', ask(1, 'spawn', { slot = 1 }).ok and got('vf:vehicle', 1) == Config.StartVehicle)
seat[2] = 22 fire('vf:vehicleMade', 1, 22) run(6000) ask(1, 'store')
check('nobody can have the vehicle of someone else deleted', not deleted[22])
ask(1, 'spawn', { slot = 1 }) seat[1] = 11 fire('vf:vehicleMade', 1, 11) run(500)
check('storing deletes their own', ask(1, 'store').ok and deleted[11])
check('daily bonus once', ask(1, 'daily').ok and ask(1, 'daily').ok == false)
check('admin only', ask(2, 'admin:place', { kind = 'travel', name = 'X' }).ok == false)
check('saving a place', ask(1, 'admin:place', { kind = 'travel', name = 'Beach' }).ok)
local cash = P[2].cash
check('travelling costs', ask(2, 'travel', { id = 1 }).ok and P[2].cash == cash - Config.Travel.price)
check('and has a cooldown', ask(2, 'travel', { id = 1 }).ok == false)
ped[1] = { x = 5000.0, y = 0.0, z = 0.0 } ask(1, 'admin:place', { kind = 'trap', name = 'Bridge' })
ped[2] = { x = 4900.0, y = 0.0, z = 0.0 } run(1000) cash = P[2].cash
run(4000, function() ped[2] = { x = ped[2].x + 2.5, y = 0.0, z = 0.0 } end)   -- 50 m/s, 111 mph
check('a speed trap pays once', math.abs(P[2].cash - cash - 111 * Config.Trap.cashPerMph) < 40)

for i = 0, 3 do ped[1] = { x = i * 100.0, y = 50.0, z = 0.0 } check('checkpoint ' .. i, ask(1, 'admin:point').ok) end
check('two points in one place', ask(1, 'admin:point').ok == false)
check('saving a race', ask(1, 'admin:saveRace', { name = 'Sprint' }).ok)
ped[1], ped[2] = { x = 0.0, y = 50.0, z = 0.0 }, { x = 0.0, y = 55.0, z = 0.0 }
seat[1], seat[2] = 11, 22
check('starting a race', ask(1, 'race', { id = 3 }).ok)
check('joining it', ask(2, 'race', { id = 3 }).ok and VF.RaceOf(2) ~= nil)
check('no travel in a race', ask(2, 'travel', { id = 1 }).ok == false)
local limit = now + 40000 while VF.RaceOf(1).state ~= 'running' and now < limit do step(50) end
check('the race is on', VF.RaceOf(1).state == 'running')
ped[2] = { x = 300.0, y = 50.0, z = 0.0 } run(500)
check('jumping to the finish does not count', not VF.RaceOf(2).racers[2].place)
ped[2] = { x = 0.0, y = 55.0, z = 0.0 } run(500) cash = P[1].cash local other = P[2].cash
run(35000, function() if ped[1].x < 310 then ped[1] = { x = ped[1].x + 0.5, y = 50.0, z = 0.0 } end end)
local d = got('vf:raceDone', 1)
check('the winner', d and d.place == 1 and d.ms > 28000 and d.ms < 33000 and P[1].cash >= cash + Config.Race.rewards[1])
check('the record is kept', #records == 1 and records[1][4] == d.ms)
run(62000) check('the race ends for the others', VF.RaceOf(2) == nil and got('vf:raceEnd', 2) and P[2].stats.wins == nil)

local s, e = { x = 0.0, y = 0.0, z = 0.0 }, { x = 40.0, y = 0.0, z = 0.0 }
check('a checkpoint between two readings is seen', VF.Crosses(s, e, { x = 20.0, y = 3.0, z = 0.0 }, 5) and not VF.Crosses(s, e, { x = 20.0, y = 30.0, z = 0.0 }, 5))
local loop = { loop = true, points = { 'a', 'b', 'c' } }
check('a loop comes back to the start', VF.RacePoint(loop, 1) == 'b' and VF.RacePoint(loop, 3) == 'a' and VF.RacePoint(loop, 4) == 'b')
local level = P[1].level VF.AddXp(1, 5000) check('levels', P[1].level > level and P[1].xp < VF.XpFor(P[1].level))
check('wrong amounts', not VF.AddCash(1, -5) and not VF.RemoveCash(1, -5) and not VF.AddCash(1, 1.5))
cash = P[1].cash fire('playerDropped', 1) fire('vf:ready', 1) run(1000)
check('leaving and coming back at once keeps everything', P[1].cash == cash and db['license:1'].cash == cash)
fire('playerDropped', 1) run(500) down = true fire('vf:ready', 1) run(500)
check('database down: no blank profile', P[1] == nil and db['license:1'].cash == cash)
realPrint(passed .. ' checks passed')
