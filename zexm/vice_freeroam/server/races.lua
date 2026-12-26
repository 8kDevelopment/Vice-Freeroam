-- Races. The server follows the positions, counts the checkpoints and keeps the time: the game of the player only shows them.
local races = {}   -- course id → { course, state, laps, points, racers = { src → racer }, ... }
local inRace = {}  -- src → course id

function VF.RaceOf(src) return inRace[src] and races[inRace[src]] or nil end

local function count(r) local n = 0 for _ in pairs(r.racers) do n = n + 1 end return n end
local function tell(r, name, ...) for src in pairs(r.racers) do TriggerClientEvent(name, src, ...) end end

local function finish(r)
  if races[r.course.id] ~= r then return end
  races[r.course.id] = nil
  for src in pairs(r.racers) do
    if inRace[src] == r.course.id then inRace[src] = nil end
    TriggerClientEvent('vf:raceEnd', src)
  end
end

function VF.RaceLeave(src)
  local r = VF.RaceOf(src)
  inRace[src] = nil
  if not r then return end
  r.racers[src] = nil
  TriggerClientEvent('vf:raceEnd', src)
  if count(r) == 0 then finish(r) end
end

-- Did the way from a to b come within `radius` of the checkpoint? And where on that way, from 0 to 1.
function VF.Crosses(a, b, c, radius)
  local dx, dy, dz = b.x - a.x, b.y - a.y, b.z - a.z
  local l2 = dx * dx + dy * dy + dz * dz
  local t = l2 > 0 and math.max(0, math.min(1, ((c.x - a.x) * dx + (c.y - a.y) * dy + (c.z - a.z) * dz) / l2)) or 1
  return VF.Distance({ x = a.x + dx * t, y = a.y + dy * t, z = a.z + dz * t }, c) <= radius, t
end

local function arrived(r, src, ms)
  local a, p = r.racers[src], VF.Players[src]
  r.done = r.done + 1
  a.place, a.ms = r.done, ms
  inRace[src] = nil
  if not r.stopAt or r.done == 1 then r.stopAt = GetGameTimer() + Config.Race.lastCall * 1000 end
  local cash, xp = 0, 0
  if ms >= Config.Race.minSeconds * 1000 then
    local share = r.starters > 1 and 1 or Config.Race.soloShare
    cash = math.floor((Config.Race.rewards[a.place] or Config.Race.finisher) * share)
    xp = math.floor(Config.Race.xp * share)
  end
  TriggerClientEvent('vf:raceDone', src, { place = a.place, of = r.starters, ms = ms, cash = cash, name = r.course.name })
  if not p then return end
  p.stats.races = (p.stats.races or 0) + 1
  if a.place == 1 and r.starters > 1 then p.stats.wins = (p.stats.wins or 0) + 1 end
  VF.Keep(p)
  if cash > 0 then VF.AddCash(src, cash, 'race') end
  if xp > 0 then VF.AddXp(src, xp) end
  CreateThread(function()
    pcall(VF.Query, [[INSERT INTO vf_records (course, character_id, name, ms) VALUES (?, ?, ?, ?)
      ON DUPLICATE KEY UPDATE ms = LEAST(ms, VALUES(ms)), name = VALUES(name)]], { r.course.id, p.character, p.name, ms })
  end)
  TriggerEvent('vice_freeroam:raceFinished', src, r.course.id, a.place, ms)
end

local function run(r)
  local C = Config.Race
  while races[r.course.id] == r and GetGameTimer() < r.goAt do Wait(200) end
  if races[r.course.id] ~= r then return end
  r.state = 'countdown'
  -- Those who left the start line do not take part.
  for src in pairs(r.racers) do
    local at = VF.Coords(src)
    if not at or VF.Distance(at, r.points[1]) > C.joinDistance or not VF.VehicleOf(src) then
      VF.Notify(src, 'You were not at the start line in a vehicle', 'error')
      VF.RaceLeave(src)
    end
  end
  if races[r.course.id] ~= r then return end
  r.starters, r.done = count(r), 0
  tell(r, 'vf:raceCountdown', C.countdown)
  Wait(C.countdown * 1000)
  r.state = 'running'
  local began = GetGameTimer()
  r.stopAt = nil
  local total = (#r.points - 1) * r.laps + (r.loop and r.laps or 0)
  for src, a in pairs(r.racers) do a.next, a.at, a.t = 1, VF.Coords(src), began end
  tell(r, 'vf:raceGo', { total = total })
  while races[r.course.id] == r do
    Wait(100)
    local now, driving = GetGameTimer(), 0
    for src, a in pairs(r.racers) do
      if not a.place then
        driving = driving + 1
        local at = VF.Coords(src)
        if at and a.at then
          -- More than 150 m/s: they were moved, the way between the two places does not count.
          local from = VF.Distance(at, a.at) <= 0.150 * (now - a.t) + 5 and a.at or at
          local yes, t = VF.Crosses(from, at, VF.RacePoint(r, a.next), C.radius)
          if yes then
            a.next = a.next + 1
            if a.next > total then
              arrived(r, src, math.floor(a.t + (now - a.t) * t - began))
              driving = driving - 1
            else TriggerClientEvent('vf:raceNext', src, a.next) end
          end
        end
        if at then a.at, a.t = at, now end
      end
    end
    if driving <= 0 or now - began > C.timeout * 1000 or r.stopAt and now > r.stopAt then break end
  end
  finish(r)
end

-- The n-th checkpoint after the start line. A loop comes back to the start line at the end of each lap.
function VF.RacePoint(r, n)
  if r.loop then return r.points[n % #r.points + 1] end
  return r.points[n + 1]
end

local function join(src, r)
  if VF.RaceOf(src) then return false, 'You are already in a race' end
  if ZEX.IsDead(src) then return false, 'Not now' end
  if r.state ~= 'lobby' then return false, 'This race has already started' end
  if count(r) >= Config.Race.maxPlayers then return false, 'This race is full' end
  local at = VF.Coords(src)
  local near = at and VF.Distance(at, r.points[1]) <= Config.Race.joinDistance
  r.racers[src] = {}
  inRace[src] = r.course.id
  TriggerClientEvent('vf:raceLobby', src, { name = r.course.name, points = r.points, loop = r.loop, laps = r.laps, seconds = math.max(0, (r.goAt - GetGameTimer()) // 1000) })
  return true, near and 'You are in. Stay at the start line.' or 'You are in. Drive to the start line: it is on your map.'
end

VF.On('race', 2, function(src, data)
  local course = VF.Places[math.tointeger(data.id)]
  if not course or course.kind ~= 'race' then return false, 'This race does not exist' end
  local r = races[course.id]
  if r then return join(src, r) end
  if VF.RaceOf(src) then return false, 'You are already in a race' end
  r = { course = course, state = 'lobby', points = course.data.points, loop = course.data.loop == true, laps = course.data.loop and course.data.laps or 1,
    racers = {}, goAt = GetGameTimer() + Config.Race.lobbySeconds * 1000 }
  races[course.id] = r
  local ok, message = join(src, r)
  if not ok then races[course.id] = nil return false, message end
  for other in pairs(VF.Players) do
    if other ~= src then VF.Notify(other, ('%s starts in %d s. Join it in the menu, under Races.'):format(course.name, Config.Race.lobbySeconds), 'announce') end
  end
  CreateThread(function()
    local fine, err = pcall(run, r)
    if not fine then print('^1Vice Freeroam: race stopped: ' .. tostring(err) .. '^7') finish(r) end
  end)
  return ok, message
end)

VF.On('leaveRace', 1, function(src)
  if not VF.RaceOf(src) then return false, 'You are not in a race' end
  VF.RaceLeave(src)
  return true, 'You left the race'
end)

VF.On('records', 1, function(_, data)
  local id = math.tointeger(data.id)
  if not id then return false end
  return true, nil, VF.Query('SELECT name, ms FROM vf_records WHERE course = ? ORDER BY ms LIMIT 10', { id })
end)

VF.StopCourse = function(id) if races[id] then finish(races[id]) end end
