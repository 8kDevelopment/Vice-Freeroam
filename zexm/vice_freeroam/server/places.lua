-- Places saved in the game by the admins: spawns, fast travel, speed traps, race courses. And arriving, dying, travelling.
VF.Places = {}   -- id → { id, kind, name, data }

function VF.LoadPlaces()
  VF.Places = {}
  for _, r in ipairs(VF.Query('SELECT id, kind, name, data FROM vf_places')) do
    local data = json.decode(r.data)
    if data then VF.Places[r.id] = { id = r.id, kind = r.kind, name = r.name, data = data } end
  end
end

function VF.PublicPlaces()
  local list = {}
  for _, p in pairs(VF.Places) do list[#list + 1] = p end
  table.sort(list, function(a, b) return a.id < b.id end)
  return list
end

function VF.TellPlaces() TriggerClientEvent('vf:places', -1, VF.PublicPlaces()) end

function VF.AddPlace(kind, name, data)
  local id = MySQL.insert.await('INSERT INTO vf_places (kind, name, data) VALUES (?, ?, ?)', { kind, name, json.encode(data) })
  VF.Places[id] = { id = id, kind = kind, name = name, data = data }
  VF.TellPlaces()
  return id
end

function VF.RemovePlace(id)
  if not VF.Places[id] then return false end
  VF.Query('DELETE FROM vf_places WHERE id = ?', { id })
  VF.Query('DELETE FROM vf_records WHERE course = ?', { id })
  VF.Places[id] = nil
  VF.TellPlaces()
  return true
end

-- The closest saved spawn, or any of them when they have no position yet.
function VF.SpawnPoint(at)
  local all = {}
  for _, p in pairs(VF.Places) do if p.kind == 'spawn' then all[#all + 1] = p.data end end
  if #all == 0 then return Config.DefaultSpawn end
  if not at then return all[math.random(#all)] end
  table.sort(all, function(a, b) return VF.Distance(a, at) < VF.Distance(b, at) end)
  return all[1]
end

function VF.SendArrival(src)
  local s = VF.SpawnPoint()
  if Z.AllowPlayerTeleport then Z.AllowPlayerTeleport(src, s.x, s.y, s.z) end
  TriggerClientEvent('vf:arrive', src, s)
end

local respawned = {}
RegisterNetEvent('vf:dead', function()
  local src = source
  if not VF.OwnsSpawn() or respawned[src] and GetGameTimer() - respawned[src] < Config.RespawnSeconds * 1000 then return end
  respawned[src] = GetGameTimer()
  Wait(Config.RespawnSeconds * 1000)
  local p = VF.Players[src]
  if not GetPlayerName(src) then return end
  local s = VF.SpawnPoint(VF.Coords(src))
  if p then
    local bill = math.min(p.cash, Config.HospitalBill)
    if bill > 0 and VF.RemoveCash(src, bill) then VF.Notify(src, ('Hospital: -$%d'):format(bill), 'cash') end
    if VF.RaceLeave then VF.RaceLeave(src) end
  end
  if Z.AllowPlayerTeleport then Z.AllowPlayerTeleport(src, s.x, s.y, s.z) end
  if Z.AllowHealing then Z.AllowHealing(src, 10) end
  TriggerClientEvent('vf:respawn', src, s)
end)
AddEventHandler('playerDropped', function() respawned[tonumber(source)] = nil end)

local travelled = {}
VF.On('travel', 1, function(src, data, p)
  local place = VF.Places[math.tointeger(data.id)]
  if not place or place.kind ~= 'travel' then return false, 'This place does not exist' end
  if VF.RaceOf(src) then return false, 'Not during a race' end
  local left = travelled[p.license] and Config.Travel.cooldown - (os.time() - travelled[p.license]) or 0
  if left > 0 then return false, ('Wait %d seconds'):format(left) end
  if not VF.RemoveCash(src, Config.Travel.price) then return false, 'Not enough cash' end
  travelled[p.license] = os.time()
  if Z.SetPlayerAuthority then Z.SetPlayerAuthority(src, 'teleport', 20) end   -- their game moves them, with their vehicle
  TriggerClientEvent('vf:travel', src, place.data)
  return true, 'Welcome to ' .. place.name
end)

-- Speed traps: the speed is measured by the server between two positions, never sent by the player.
local seen, paid = {}, {}
CreateThread(function()
  while true do
    Wait(500)
    local traps = {}
    for _, p in pairs(VF.Places) do if p.kind == 'trap' then traps[#traps + 1] = p end end
    if #traps == 0 then seen = {} end
    for src, player in pairs(#traps > 0 and VF.Players or {}) do
      local at, now, old = VF.Coords(src), GetGameTimer(), seen[src]
      seen[src] = at and { at = at, t = now } or nil
      if at and old and now > old.t then
        local mph = VF.Distance(at, old.at) / ((now - old.t) / 1000) * 2.23694
        for _, t in ipairs(traps) do
          local key = player.license .. t.id
          -- Above 300 mph, they were moved: it is not driving.
          if mph >= Config.Trap.minMph and mph < 300 and VF.Distance(at, t.data) <= Config.Trap.radius + 10.0
            and (not paid[key] or os.time() - paid[key] >= Config.Trap.cooldown) then
            paid[key] = os.time()
            mph = math.floor(mph)
            local best = mph > (player.stats.trap or 0)
            if best then player.stats.trap, player.dirty = mph, true end
            VF.AddCash(src, mph * Config.Trap.cashPerMph)
            VF.AddXp(src, Config.Trap.xp)
            local shown = Config.Unit == 'mph' and ('%d mph'):format(mph) or ('%d km/h'):format(math.floor(mph * 1.60934))
            VF.Notify(src, ('%s: %s, +$%d%s'):format(t.name, shown, mph * Config.Trap.cashPerMph, best and ' (your best)' or ''), 'cash')
          end
        end
      end
    end
  end
end)
AddEventHandler('playerDropped', function() seen[tonumber(source)] = nil end)
