-- The Admin tab: places are saved where the admin stands. Every action checks the right again.
local drafts = {}   -- src → { points }

local function admin(name, seconds, f)
  VF.On('admin:' .. name, seconds, function(src, data, p)
    if not VF.IsAdmin(src) then return false, 'Admins only' end
    return f(src, data, p)
  end)
end

local function here(src)
  local p, h = VF.Coords(src)
  if not p then return nil end
  local function r(n) return math.floor(n * 100 + 0.5) / 100 end
  return { x = r(p.x), y = r(p.y), z = r(p.z), h = r(h) }
end

local function nameOf(data)
  local n = type(data.name) == 'string' and data.name:gsub('[%c<>]', ''):gsub('^%s+', ''):gsub('%s+$', '') or ''
  if n == '' or (utf8.len(n) or 99) > 40 then return nil end
  return n
end

admin('place', 1, function(src, data)
  if data.kind ~= 'spawn' and data.kind ~= 'travel' and data.kind ~= 'trap' then return false, 'Unknown kind of place' end
  local name, at = nameOf(data), here(src)
  if not name then return false, 'Write a name, 40 letters at most' end
  if not at then return false, 'Your position is not known yet' end
  VF.AddPlace(data.kind, name, at)
  return true, name .. ' is saved here'
end)

admin('remove', 1, function(_, data)
  local id = math.tointeger(data.id)
  if not id then return false end
  VF.StopCourse(id)
  return VF.RemovePlace(id), 'Removed'
end)

admin('point', 0.3, function(src)
  local at = here(src)
  if not at then return false, 'Your position is not known yet' end
  local d = drafts[src] or {}
  if #d >= 60 then return false, '60 checkpoints at most' end
  if d[1] and VF.Distance(d[#d], at) < Config.Race.radius * 2 then return false, 'Too close to the last checkpoint' end
  d[#d + 1] = at
  drafts[src] = d
  TriggerClientEvent('vf:draft', src, d)
  return true, #d == 1 and 'Start line placed' or ('Checkpoint %d placed'):format(#d - 1)
end)

admin('undo', 0.3, function(src)
  local d = drafts[src]
  if not d or #d == 0 then return false, 'Nothing to undo' end
  d[#d] = nil
  TriggerClientEvent('vf:draft', src, d)
  return true, 'Last checkpoint removed'
end)

admin('saveRace', 1, function(src, data)
  local d, name = drafts[src], nameOf(data)
  if not d or #d < 3 then return false, 'Place a start line and at least 2 checkpoints' end
  if not name then return false, 'Write a name, 40 letters at most' end
  local laps = math.max(1, math.min(20, math.tointeger(tonumber(data.laps)) or 1))
  VF.AddPlace('race', name, { points = d, loop = data.loop == true, laps = data.loop == true and laps or 1 })
  drafts[src] = nil
  TriggerClientEvent('vf:draft', src, {})
  return true, name .. ' is ready to race'
end)

admin('weather', 1, function(_, data)
  for _, w in ipairs(Config.Weathers) do
    if w[2] == data.weather then
      if not Z.SetWorldWeather or Z.SetWorldWeather(w[2], 20) == false then return false, 'ZexM refused this weather' end
      return true, 'Weather: ' .. w[1]
    end
  end
  return false, 'Unknown weather'
end)

admin('time', 1, function(_, data)
  local h = math.tointeger(tonumber(data.hour))
  if not h or h < 0 or h > 23 then return false, 'An hour from 0 to 23' end
  if not Z.SetWorldTime then return false, 'Not available on this version of ZexM' end
  Z.SetWorldTime(h, 0)
  return true, ('Time: %02d:00'):format(h)
end)

AddEventHandler('playerDropped', function() drafts[tonumber(source)] = nil end)

-- /vfadmin cash <player> <amount>, /vfadmin xp <player> <amount>. Also from the console of the server.
RegisterCommand('vfadmin', function(src, args)
  if not VF.IsAdmin(src) then return VF.Notify(src, 'Admins only', 'error') end
  local who, n = tonumber(args[2]), math.tointeger(tonumber(args[3]))
  local f = ({ cash = VF.AddCash, xp = VF.AddXp })[args[1]]
  local ok = f and who and n and f(who, n)
  local text = ok and 'Done' or 'Usage: vfadmin cash|xp <player id> <amount>'
  if src == 0 then print(text) else VF.Notify(src, text, ok and 'info' or 'error') end
end, false)
