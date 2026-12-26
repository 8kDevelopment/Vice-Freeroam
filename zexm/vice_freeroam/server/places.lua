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

-- The closest respawn point, or the arrival point of ZEX (Config.Start) while none is saved.
function VF.SpawnPoint(src, at)
  local best, closest = nil, math.huge
  for _, p in pairs(VF.Places) do
    if p.kind == 'spawn' then
      local d = at and VF.Distance(p.data, at) or 0
      if d < closest then best, closest = p.data, d end
    end
  end
  return best or ZEX.GetStartPoint(src)
end

-- Death: ZEX says it and gets them up (Config.Death.Mode = 'script' in its config.lua), we choose when and where.
local dying = {}
local function died(src, death)
  if not Config.Respawn then return end
  local mine = {}
  dying[src] = mine
  VF.RaceLeave(src)
  TriggerClientEvent('vf:dead', src, Config.RespawnSeconds)
  Wait(Config.RespawnSeconds * 1000)
  if dying[src] ~= mine then return end   -- they left, or died again since
  dying[src] = nil
  if not ZEX.IsDead(src) then return end   -- someone got them up
  local at = death and death.x and death or VF.Coords(src)
  if not ZEX.Revive(src, VF.SpawnPoint(src, at)) then return end
  local bill = math.min(VF.Cash(src), Config.HospitalBill)
  if bill > 0 and VF.RemoveCash(src, bill, 'hospital') then ZEX.Notify(src, 'You are back on your feet', 'money', 5, 'Hospital', '-' .. ZEX.FormatMoney(bill)) end
end
AddEventHandler('zex:playerDied', function(src, death) died(src, death) end)
AddEventHandler('playerDropped', function() dying[tonumber(source)] = nil end)
CreateThread(function()   -- after a restart of this resource: who was waiting
  Wait(2000)
  for _, p in ipairs(ZEX.GetPlayers()) do
    if ZEX.IsDead(p.source) and not dying[p.source] then CreateThread(function() died(p.source, ZEX.GetDeath(p.source)) end) end
  end
end)

local travelled = {}
VF.On('travel', 1, function(src, data, p)
  local place = VF.Places[math.tointeger(data.id)]
  if not place or place.kind ~= 'travel' then return false, 'This place does not exist' end
  if VF.RaceOf(src) or ZEX.IsDead(src) then return false, 'Not now' end
  local left = travelled[p.character] and Config.Travel.cooldown - (os.time() - travelled[p.character]) or 0
  if left > 0 then return false, ('Wait %d seconds'):format(left) end
  if not VF.RemoveCash(src, Config.Travel.price, 'travel') then return false, 'Not enough cash' end
  travelled[p.character] = os.time()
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
          local key = player.character .. ':' .. t.id
          -- Above 300 mph, they were moved: it is not driving.
          if mph >= Config.Trap.minMph and mph < 300 and VF.Distance(at, t.data) <= Config.Trap.radius + 10.0
            and (not paid[key] or os.time() - paid[key] >= Config.Trap.cooldown) then
            paid[key] = os.time()
            mph = math.floor(mph)
            local best = mph > (player.stats.trap or 0)
            if best then player.stats.trap = mph VF.Keep(player) end
            VF.AddCash(src, mph * Config.Trap.cashPerMph, 'speed trap')
            VF.AddXp(src, Config.Trap.xp)
            local shown = Config.Unit == 'mph' and ('%d mph'):format(mph) or ('%d km/h'):format(math.floor(mph * 1.60934))
            ZEX.Notify(src, shown .. (best and ', your best' or ''), 'money', 5, t.name, '+' .. ZEX.FormatMoney(mph * Config.Trap.cashPerMph))
          end
        end
      end
    end
  end
end)
AddEventHandler('playerDropped', function() seen[tonumber(source)] = nil end)
