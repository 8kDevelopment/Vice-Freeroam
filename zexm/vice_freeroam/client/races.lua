-- What a racer sees. The checkpoints and the time are counted by the server.
local race, held
local draft = {}

local function hold(yes)
  if yes then
    local v = GetVehiclePedIsIn(PlayerPedId(), false)
    held = v and v ~= 0 and v or PlayerPedId()
    FreezeEntityPosition(held, true)
  elseif held then
    if DoesEntityExist(held) then FreezeEntityPosition(held, false) end
    held = nil
  end
end

local function point(n)
  if race.loop then return race.points[n % #race.points + 1] end
  return race.points[n + 1]
end

local function aim(p) SetNewWaypoint(p.x + 0.0, p.y + 0.0) end
local function ring(p, r, g, b, size)
  DrawMarker(1, p.x + 0.0, p.y + 0.0, p.z - 1.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, size, size, 5.0, r, g, b, 140, false, false, 2, false, nil, nil, false)
end

local drawing = false
local function draw()
  if drawing then return end
  drawing = true
  CreateThread(function()
    while race or #draft > 0 do
      if race then
        if not race.next then ring(race.points[1], 255, 138, 92, 8.0)
        else
          ring(point(race.next), 255, 62, 165, Config.Race.radius * 1.4)
          if race.next < race.total then ring(point(race.next + 1), 26, 229, 220, Config.Race.radius) end
        end
      end
      -- Only the last ones: ZexM draws 64 markers at most, for all the resources.
      for i = math.max(1, #draft - 9), #draft do ring(draft[i], 26, 229, 220, Config.Race.radius) end
      Wait(0)
    end
    drawing = false
  end)
end

RegisterNetEvent('vf:raceLobby', function(d)
  race = d
  aim(d.points[1])
  VF.Page('race', { state = 'lobby', name = d.name, seconds = d.seconds })
  draw()
end)

RegisterNetEvent('vf:raceCountdown', function(seconds)
  if not race then return end
  VF.Close()
  hold(true)
  VF.Page('race', { state = 'countdown', name = race.name, seconds = seconds })
  SetTimeout((seconds + 4) * 1000, function() hold(false) end)   -- never held if the start does not come
end)

RegisterNetEvent('vf:raceGo', function(d)
  hold(false)
  if not race then return end
  race.next, race.total = 1, d.total
  aim(point(1))
  VF.Page('race', { state = 'running', name = race.name, next = 1, total = d.total })
end)

RegisterNetEvent('vf:raceNext', function(n)
  if not race then return end
  race.next = n
  aim(point(n))
  VF.Page('race', { state = 'next', next = n, total = race.total })
end)

RegisterNetEvent('vf:raceDone', function(d)
  race = nil
  hold(false)
  SetWaypointOff()
  VF.Page('raceDone', d)
end)

RegisterNetEvent('vf:raceEnd', function()
  hold(false)
  if race then SetWaypointOff() end
  race = nil
  VF.Page('race', { state = 'none' })
end)

RegisterNetEvent('vf:draft', function(points)
  draft = points
  VF.Page('draft', #points)
  if #points > 0 then draw() end
end)

AddEventHandler('onClientResourceStop', function(name)
  if name == GetCurrentResourceName() then hold(false) end
end)

-- /vf_point: a checkpoint without leaving the wheel. The server checks the right.
RegisterCommand('vf_point', function()
  CreateThread(function()
    local a = VF.Ask('admin:point', {})
    if a.message then VF.Tell(a.message, a.ok and 'info' or 'error') end
  end)
end, false)
