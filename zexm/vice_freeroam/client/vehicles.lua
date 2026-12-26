-- Creates the vehicle the server agreed to, puts the player in it, and tells the server which one it is.
local busy = false

local function make(name, plate)
  local look = name:find('_preset%d*$') ~= nil
  local model = look and name or GetHashKey(name)   -- ZexM finds the vehicle of a look by itself
  RequestModel(model)
  if not look then
    local stop = GetGameTimer() + 25000
    while not HasModelLoaded(model) do
      if GetGameTimer() > stop then return nil, 'The vehicle took too long to load. Try again.' end
      Wait(50)
    end
  end
  local ped = PlayerPedId()
  local p, h = GetEntityCoords(ped), GetEntityHeading(ped)
  local found, z = GetGroundZFor_3dCoord(p.x, p.y, p.z + 3.0, false)
  if not found or math.abs(z - p.z) > 20.0 then z = p.z - 1.0 end
  local v, why = CreateVehicle(model, p.x, p.y, z, h, true, false)
  SetModelAsNoLongerNeeded(model)
  if not v or v == 0 then return nil, type(why) == 'string' and why or 'ZexM did not create this vehicle' end
  SetVehicleOnGroundProperly(v)
  if plate and Z.SetVehiclePlateText then Z.SetVehiclePlateText(v, plate) end
  SetPedIntoVehicle(ped, v, -1)
  return v
end

RegisterNetEvent('vf:vehicle', function(name, plate)
  if busy then return end
  busy = true
  local ok, v, why = pcall(make, name, plate)
  busy = false
  if not ok or not v then
    if not ok then print('Vice Freeroam: ' .. tostring(v)) end
    return VF.Tell(ok and why or 'The vehicle could not be created. See F8.', 'error')
  end
  -- The server needs a moment to know a new vehicle.
  for _ = 1, 40 do
    local id = Z.GetVehicleNetworkId and Z.GetVehicleNetworkId(v) or 0
    if id ~= 0 then return TriggerServerEvent('vf:vehicleMade', id) end
    Wait(250)
  end
end)

RegisterNetEvent('vf:repair', function()
  local v = GetVehiclePedIsIn(PlayerPedId(), false)
  if v and v ~= 0 then SetVehicleFixed(v) end
end)
