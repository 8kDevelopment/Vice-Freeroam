-- The menu, the HUD, arriving, dying and travelling.
local open, pageReady, hud = false, false, true
local player, places, isAdmin = nil, {}, false
local waiting, last = {}, 0

function VF.Page(action, data) SendNUIMessage({ action = action, data = data }) end
function VF.Tell(text, kind) VF.Page('notify', { text = text, kind = kind or 'info' }) end
RegisterNetEvent('vf:notify', VF.Tell)

-- A question to the server. In a thread. Returns { ok, message, data }.
function VF.Ask(name, data)
  last = last + 1
  local id, p = last, promise.new()
  waiting[id] = p
  SetTimeout(10000, function()
    if waiting[id] then waiting[id] = nil p:resolve({ ok = false, message = 'The server does not answer' }) end
  end)
  TriggerServerEvent('vf:call', id, name, data)
  return Citizen.Await(p)
end
RegisterNetEvent('vf:answer', function(id, answer)
  local p = waiting[id]
  waiting[id] = nil
  if p then p:resolve(answer) end
end)

-- Menu ----------------------------------------------------------------------------------------------

function VF.Close()
  if not open then return end
  open = false
  SetNuiFocus(false, false)
  VF.Page('close')
end

RegisterCommand('vf_menu', function()
  if open then return VF.Close() end
  if not pageReady or IsNuiFocused() or IsPauseMenuActive() then return end
  if not player then return VF.Tell('Your progress is still loading') end
  open = true
  SetNuiFocus(true, true)
  VF.Page('open')
end, false)
RegisterKeyMapping('vf_menu', 'Vice Freeroam: open the menu', 'keyboard', Config.MenuKey)

RegisterNUICallback('ready', function(_, cb)
  pageReady = true
  cb({ vehicles = Vehicles, unit = Config.Unit, key = Config.MenuKey, weathers = Config.Weathers, hud = Config.Hud,
    prices = { look = Config.LookPrice, repair = Config.RepairPrice, travel = Config.Travel.price, share = Config.SellShare },
    player = player, places = places, admin = isAdmin })
end)
RegisterNUICallback('close', function(_, cb) VF.Close() cb({}) end)
RegisterNUICallback('ask', function(d, cb)
  CreateThread(function()
    local a = VF.Ask(tostring(d.name), d.data)
    if a.ok and (d.name == 'spawn' or d.name == 'travel') then VF.Close() end
    cb(a)
  end)
end)
RegisterNUICallback('mark', function(d, cb)   -- a place on the map of the game
  if tonumber(d.x) and tonumber(d.y) then SetNewWaypoint(d.x + 0.0, d.y + 0.0) end
  cb({})
end)
RegisterNUICallback('hud', function(d, cb) hud = d.on == true cb({}) end)

-- Blips ---------------------------------------------------------------------------------------------

local blips = {}
local function clearBlips() for _, b in ipairs(blips) do RemoveBlip(b) end blips = {} end
local function drawBlips()
  clearBlips()
  for _, p in ipairs(places) do
    local at = p.kind == 'race' and p.data.points[1] or p.kind ~= 'spawn' and p.data
    if at then
      local b = AddBlipForCoord(at.x + 0.0, at.y + 0.0, at.z + 0.0)
      if b and b ~= 0 then
        BeginTextCommandSetBlipName('STRING')
        AddTextComponentSubstringPlayerName(({ race = 'Race: ', trap = 'Speed trap: ', travel = '' })[p.kind] .. p.name)
        EndTextCommandSetBlipName(b)
        blips[#blips + 1] = b
      end
    end
  end
end

RegisterNetEvent('vf:places', function(list) places = list VF.Page('places', list) drawBlips() end)
RegisterNetEvent('vf:player', function(p) player = p VF.Page('player', p) end)
RegisterNetEvent('vf:start', function(d)
  isAdmin, places = d.admin, d.places
  VF.Page('start', d)
  drawBlips()
end)

-- Arriving, travelling, dying -----------------------------------------------------------------------

local function loadingScreen()
  return GetIsLoadingScreenActive() or Z.IsLoadingScreenShown and Z.IsLoadingScreenShown() or false
end

-- Held until the ground is there, 15 s at most, so that nobody falls under the map.
function VF.Move(to)
  local ped = PlayerPedId()
  local v = GetVehiclePedIsIn(ped, false)
  local who = v and v ~= 0 and GetPedInVehicleSeat(v, -1) == ped and v or ped
  DoScreenFadeOut(300)
  Wait(350)
  FreezeEntityPosition(who, true)
  SetEntityCoords(who, to.x + 0.0, to.y + 0.0, to.z + 0.0, false, false, false, false)
  SetEntityHeading(who, (to.h or 0) + 0.0)
  local stop = GetGameTimer() + 15000
  repeat Wait(100) until HasCollisionLoadedAroundEntity(who) or GetGameTimer() > stop
  local found, z = GetGroundZFor_3dCoord(to.x + 0.0, to.y + 0.0, to.z + 2.0, false)
  if found and math.abs(z - to.z) < 5.0 then SetEntityCoords(who, to.x + 0.0, to.y + 0.0, z + 1.0, false, false, false, false) end
  FreezeEntityPosition(who, false)
  DoScreenFadeIn(500)
end

RegisterNetEvent('vf:arrive', function(s)
  local arrive = Z.SetArrivalPoint or SixMSetArrivalPoint or ZexMSetArrivalPoint
  if loadingScreen() and arrive then
    arrive(s.x + 0.0, s.y + 0.0, s.z + 0.0, (s.h or 0) + 0.0, s.x + 0.0, s.y + 0.0, s.z + 0.0, (s.h or 0) + 0.0)
  elseif loadingScreen() then
    while loadingScreen() do Wait(100) end
    VF.Move(s)
  end   -- already in the world, the resource was restarted: they stay where they are
end)
RegisterNetEvent('vf:travel', function(p) VF.Move(p) end)

RegisterNetEvent('vf:respawn', function(s)
  DoScreenFadeOut(400)
  Wait(450)
  NetworkResurrectLocalPlayer(s.x + 0.0, s.y + 0.0, s.z + 0.0, (s.h or 0) + 0.0, true, false)
  local ped = PlayerPedId()
  ClearPedTasksImmediately(ped)
  local max = GetEntityMaxHealth(ped)
  SetEntityHealth(ped, max and max > 0 and max or 200)
  VF.Page('dead', false)
  VF.Move(s)
end)

CreateThread(function()
  local told = 0
  while true do
    Wait(500)
    if VF.OwnsSpawn() and not loadingScreen() then
      local ped = PlayerPedId()
      if ped and ped ~= 0 and IsEntityDead(ped) then
        if GetGameTimer() - told > (Config.RespawnSeconds + 6) * 1000 then   -- asked again if nothing came
          told = GetGameTimer()
          VF.Close()
          VF.Page('dead', Config.RespawnSeconds)
          TriggerServerEvent('vf:dead')
        end
      elseif told > 0 then told = 0 VF.Page('dead', false) end
    end
  end
end)

-- HUD -----------------------------------------------------------------------------------------------

CreateThread(function()
  while not pageReady do Wait(200) end
  local factor = Config.Unit == 'mph' and 2.23694 or 3.6
  local shown
  while true do
    local ped = PlayerPedId()
    local v = GetVehiclePedIsIn(ped, false)
    local meter = Config.Speedometer == true or Config.Speedometer == 'auto' and GetResourceState('zex_speedo') ~= 'started'
    local visible = player ~= nil and hud and not IsPauseMenuActive() and not loadingScreen()
    local speed = visible and meter and v and v ~= 0 and math.floor(GetEntitySpeed(v) * factor + 0.5) or nil
    local now = tostring(visible) .. tostring(speed)
    if now ~= shown then
      shown = now
      VF.Page('hud', { on = visible, speed = speed })
    end
    Wait(speed and 100 or 400)
  end
end)

AddEventHandler('onClientResourceStop', function(name)
  if name ~= GetCurrentResourceName() then return end
  clearBlips()
  if open then SetNuiFocus(false, false) end
end)

CreateThread(function()
  while not PlayerPedId() or PlayerPedId() == 0 do Wait(100) end
  TriggerServerEvent('vf:ready')
end)
