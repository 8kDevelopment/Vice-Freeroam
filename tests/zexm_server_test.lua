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
local out = {}
exports = function(n, f) out[n] = f end
GetCurrentResourceName = function() return 'vice_freeroam' end
GetResourceState = function() return 'missing' end
local names = { [1] = 'Ana', [2] = 'Ben' }
-- A pretend ZEX, with the answers its README gives.
local zp, garage, plates, dead, commands = {}, {}, 0, {}, {}
local refuse = {}   -- name of a ZEX function → it says no
local function player(s)
  local meta, acc = {}, { money = 15000 }
  zp[s] = { source = s, characterId = s * 10, name = names[s], isOnline = function() return zp[s] ~= nil end,
    getAccountMoney = function(a) return acc[a] end,
    addAccountMoney = function(a, n) if math.type(n) ~= 'integer' or n <= 0 then return false, 'amount' end acc[a] = acc[a] + n fireNow('zex:accountChanged', s, a) return true end,
    removeAccountMoney = function(a, n) if math.type(n) ~= 'integer' or n <= 0 or acc[a] < n then return false, 'money' end acc[a] = acc[a] - n fireNow('zex:accountChanged', s, a) return true end,
    getMeta = function(k) return meta[k] end, setMeta = function(k, v) meta[k] = v return true end }
  return zp[s]
end
function fireNow(n, ...) for _, f in ipairs(handlers[n] or {}) do f(...) end end
ZEX = {
  GetPlayer = function(s) return zp[s] end, GetPlayers = function() local l = {} for _, p in pairs(zp) do l[#l + 1] = p end return l end,
  GetPlayerCoords = function(s) return ped[s], 0.0 end, HasAccess = function(s) return s == 1 end, Notify = function() end,
  FormatMoney = function(n) return '$' .. n end, GetStartPoint = function() return { x = -2152.2, y = -5613.62, z = 4.84, h = 186.0 } end,
  AddOwnedVehicle = function(s, m) Wait(20) if refuse.AddOwnedVehicle then return false, 'database' end plates = plates + 1 garage[#garage + 1] = { owner = s, plate = 'P' .. plates, model = m, props = {} } fireNow('zex:vehicleOwnerChanged', 'P' .. plates, s * 10, nil) return true, 'P' .. plates end,
  GetOwnedVehicles = function(s) Wait(20) local l = {} for _, v in ipairs(garage) do if v.owner == s then l[#l + 1] = v end end return l end,
  RemoveOwnedVehicle = function(p) Wait(20) for i, v in ipairs(garage) do if v.plate == p then table.remove(garage, i) return true end end return false, 'vehicle' end,
  SetVehicleProps = function(p, props) Wait(20) for _, v in ipairs(garage) do if v.plate == p then v.props = props return true end end return false end,
  SetVehicleStored = function(p, yes) Wait(20) for _, v in ipairs(garage) do if v.plate == p then v.stored = yes end end return true end,
  LinkVehicle = function(p, id) Wait(20) for _, v in ipairs(garage) do if v.plate == p then v.linked = id end end return true end,
  RepairVehicle = function() return not refuse.RepairVehicle end,
  IsDead = function(s) return dead[s] ~= nil end, GetDeath = function(s) return dead[s] end,
  Revive = function(s, at) if not dead[s] then return false, 'alive' end dead[s] = nil ped[s] = at return true end,
  RegisterCommand = function(n, _, f) commands[n] = f return true end,
}
GetPlayerName = function(s) return names[s] end
local store = {}
json = { encode = function(v) store[#store + 1] = v return '#' .. #store end, decode = function(s) return store[tonumber(s:sub(2))] end }
local places, records, scores = 0, {}, {}
local function query(sql, v)
  Wait(20)
  if sql:find('^INSERT INTO vf_records') then records[#records + 1] = v end
  if sql:find('^INSERT INTO vf_scores') then scores[v[1]] = v end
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
local function cashOf(s) return zp[s].getAccountMoney('money') end
local function join(s) player(s) fire('zex:playerLoaded', s, s, zp[s]) end

ped[1], ped[2] = { x = 100.0, y = 0.0, z = 0.0 }, { x = 105.0, y = 0.0, z = 0.0 }
join(1) run(1500) join(2) run(1500)   -- one before Vice Freeroam is ready, one after
check('both have a profile', P[1] and P[2] and P[1].level == 1)
check('a first vehicle, once', #P[1].garage == 1 and P[1].garage[1].model == Config.StartVehicle)
check('a vehicle that is not sold', ask(1, 'buy', { model = 'nope' }).ok == false)
check('too expensive', ask(1, 'buy', { model = 'thrax' }).ok == false and cashOf(1) == 15000)
check('buying', ask(1, 'buy', { model = 'futo' }).ok and cashOf(1) == 1000 and #P[1].garage == 2)
local futo = P[1].garage[2].plate
check('nobody sells the vehicle of someone else', ask(2, 'sell', { plate = futo }).ok == false)
fire('vf:call', 1, 9001, 'sell', { plate = futo }) fire('vf:call', 1, 9002, 'sell', { plate = futo }) run(2000)
check('two clicks sell once', #P[1].garage == 1 and cashOf(1) == 8000)
zp[1].addAccountMoney('money', 7000) refuse.AddOwnedVehicle = true
check('ZEX refuses the vehicle: refunded', ask(1, 'buy', { model = 'futo' }).ok == false and cashOf(1) == 15000) refuse.AddOwnedVehicle = nil
local first = P[1].garage[1].plate
check('never without a vehicle', ask(1, 'sell', { plate = first }).ok == false)
local look = VF.Models[Config.StartVehicle].looks[1][1]
check('a look of another vehicle', ask(1, 'look', { plate = first, look = 'thrax_x_preset1' }).ok == false)
check('a look', ask(1, 'look', { plate = first, look = look }).ok and P[1].garage[1].look == look and cashOf(1) == 15000 - Config.LookPrice)
check('taking a vehicle out, with its look', ask(1, 'spawn', { plate = first }).ok and got('vf:vehicle', 1) == look)
seat[2] = 22 fire('vf:vehicleMade', 1, 22) run(6000) ask(1, 'store')
check('nobody can have the vehicle of someone else deleted', not deleted[22] and not garage[1].linked)
ask(1, 'spawn', { plate = first }) seat[1] = 11 fire('vf:vehicleMade', 1, 11) run(500)
check('linked to ZEX: its trunk and keys follow', garage[1].linked == 11 and garage[1].stored == false)
refuse.RepairVehicle = true local before = cashOf(1)
check('no repair, no charge', ask(1, 'repair').ok == false and cashOf(1) == before) refuse.RepairVehicle = nil
check('storing deletes their own', ask(1, 'store').ok and deleted[11] and garage[1].stored == true)
check('daily bonus once', ask(1, 'daily').ok and ask(1, 'daily').ok == false)
check('admin only', ask(2, 'admin:place', { kind = 'travel', name = 'X' }).ok == false)
check('saving a place', ask(1, 'admin:place', { kind = 'travel', name = 'Beach' }).ok)
local cash = cashOf(2)
check('travelling costs', ask(2, 'travel', { id = 1 }).ok and cashOf(2) == cash - Config.Travel.price)
check('and has a cooldown', ask(2, 'travel', { id = 1 }).ok == false)
ped[1] = { x = 5000.0, y = 0.0, z = 0.0 } ask(1, 'admin:place', { kind = 'trap', name = 'Bridge' })
ped[2] = { x = 4900.0, y = 0.0, z = 0.0 } run(1000) cash = cashOf(2)
run(4000, function() ped[2] = { x = ped[2].x + 2.5, y = 0.0, z = 0.0 } end)   -- 50 m/s, 111 mph
check('a speed trap pays once', math.abs(cashOf(2) - cash - 111 * Config.Trap.cashPerMph) < 40)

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
ped[2] = { x = 0.0, y = 55.0, z = 0.0 } run(500) cash = cashOf(1) local other = cashOf(2)
run(35000, function() if ped[1].x < 310 then ped[1] = { x = ped[1].x + 0.5, y = 50.0, z = 0.0 } end end)
local d = got('vf:raceDone', 1)
check('the winner', d and d.place == 1 and d.ms > 28000 and d.ms < 33000 and cashOf(1) >= cash + Config.Race.rewards[1])
check('the record is kept', #records == 1 and records[1][4] == d.ms)
run(62000) check('the race ends for the others', VF.RaceOf(2) == nil and got('vf:raceEnd', 2) and not P[2].stats.wins)

local s, e = { x = 0.0, y = 0.0, z = 0.0 }, { x = 40.0, y = 0.0, z = 0.0 }
check('a checkpoint between two readings is seen', VF.Crosses(s, e, { x = 20.0, y = 3.0, z = 0.0 }, 5) and not VF.Crosses(s, e, { x = 20.0, y = 30.0, z = 0.0 }, 5))
local loop = { loop = true, points = { 'a', 'b', 'c' } }
check('a loop comes back to the start', VF.RacePoint(loop, 1) == 'b' and VF.RacePoint(loop, 3) == 'a' and VF.RacePoint(loop, 4) == 'b')
local level = P[1].level VF.AddXp(1, 5000) check('levels', P[1].level > level and P[1].xp < VF.XpFor(P[1].level))
check('wrong amounts', not VF.AddCash(1, -5) and not VF.RemoveCash(1, -5) and not VF.AddXp(1, -5))
check('death: a place is saved', ask(1, 'admin:place', { kind = 'spawn', name = 'Clinic' }).ok)
local clinic = ped[1] ped[1] = { x = 900.0, y = 900.0, z = 0.0 } dead[1] = { x = 900.0, y = 900.0, z = 0.0 } local had = cashOf(1)
fire('zex:playerDied', 1, 1, dead[1]) run(3000) check('still down', dead[1] and ask(1, 'spawn', { plate = first }).ok == false)
run(4000) check('up at the closest place, and billed', not dead[1] and ped[1].x == clinic.x and cashOf(1) == had - Config.HospitalBill)
level = P[1].level local meta = zp[1].getMeta('vice_freeroam') names[1] = 'Ana'
fire('playerDropped', 1) run(300) local back = zp[1] fire('zex:playerLoaded', 1, 1, back) run(500)
check('leaving and coming back keeps everything', P[1].level == level and #P[1].garage == 1 and scores[10][3] == level)
fire('zex:characterSwitched', 1, 1) run(500) check('another character is read again', P[1].level == level)
realPrint(passed .. ' checks passed')
