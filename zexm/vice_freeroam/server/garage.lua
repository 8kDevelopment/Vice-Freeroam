-- The shop and the garage. The game of the player creates the vehicle, once the server has said yes.
local out = {}      -- player → network id of the vehicle they have out
local wanted = {}   -- player → until when their game can tell which one it made

local function delete(id)
  if id and Z.DeleteNetworkEntity then Z.DeleteNetworkEntity(id) end
end

function VF.ForgetVehicle(src)
  delete(out[src])
  out[src], wanted[src] = nil, nil
end

local function aboard(src, id)
  for _, who in pairs(Z.GetVehicleOccupants and Z.GetVehicleOccupants(id) or {}) do
    if tonumber(who) == src then return true end
  end
  return false
end

function VF.VehicleOf(src)
  for _, v in pairs(Z.GetNetworkVehicles and Z.GetNetworkVehicles() or {}) do
    if aboard(src, v.id) then return v.id end
  end
end

local function mine(p, data)
  local slot = math.tointeger(data.slot)
  local v = slot and p.garage[slot]
  return v, slot, v and VF.Models[v.model]
end

VF.On('buy', 1, function(src, data, p)
  local v = VF.Models[data.model]
  if not v then return false, 'This vehicle is not for sale' end
  if #p.garage >= Config.MaxGarage then return false, 'Your garage is full' end
  if not VF.RemoveCash(src, v.price) then return false, 'Not enough cash' end
  p.garage[#p.garage + 1] = { model = v.model }
  p.dirty = true
  VF.Sync(src)
  return true, v.name .. ' is in your garage'
end)

VF.On('sell', 1, function(src, data, p)
  local v, slot, def = mine(p, data)
  if not v or v.model ~= data.model then return false, 'Choose a vehicle of your garage' end
  if #p.garage == 1 then return false, 'Keep at least one vehicle' end
  VF.ForgetVehicle(src)
  table.remove(p.garage, slot)
  p.dirty = true
  local price = math.floor((def and def.price or 0) * Config.SellShare)
  if price > 0 then VF.AddCash(src, price) else VF.Sync(src) end
  return true, ('Sold for $%d'):format(price)
end)

VF.On('look', 1, function(src, data, p)
  local v, _, def = mine(p, data)
  if not v or v.model ~= data.model then return false, 'Choose a vehicle of your garage' end
  if not data.look then
    v.look, p.dirty = nil, true
    VF.Sync(src)
    return true, 'Back to the standard look'
  end
  for _, l in ipairs(def and def.looks or {}) do
    if l[1] == data.look then
      if v.look == l[1] then return false, 'It already has this look' end
      if not VF.RemoveCash(src, Config.LookPrice) then return false, 'Not enough cash' end
      v.look, p.dirty = l[1], true
      VF.Sync(src)
      return true, l[2] .. ': take it out again to see it'
    end
  end
  return false, 'This look does not exist for this vehicle'
end)

VF.On('spawn', Config.SpawnCooldown, function(src, data, p)
  local v = mine(p, data)
  if not v then return false, 'Choose a vehicle of your garage' end
  if VF.RaceOf(src) then return false, 'Not during a race' end
  VF.ForgetVehicle(src)
  if Z.AllowCreation then Z.AllowCreation(src, not v.look and v.model or nil, 1, 40) end
  wanted[src] = GetGameTimer() + 40000
  TriggerClientEvent('vf:vehicle', src, v.look or v.model)
  return true
end)

-- Only a vehicle they sit in, so that nobody can have someone else's deleted.
RegisterNetEvent('vf:vehicleMade', function(id)
  local src = source
  id = math.tointeger(id)
  if not id or not wanted[src] or GetGameTimer() > wanted[src] then return end
  wanted[src] = nil
  for _ = 1, 20 do
    if aboard(src, id) then
      if VF.Players[src] then out[src] = id else delete(id) end
      return
    end
    Wait(250)
  end
end)

VF.On('store', 1, function(src)
  if VF.RaceOf(src) then return false, 'Not during a race' end
  if not out[src] then return false, 'You have no vehicle out' end
  VF.ForgetVehicle(src)
  return true, 'Vehicle stored'
end)

VF.On('repair', 3, function(src)
  if VF.RaceOf(src) then return false, 'Not during a race' end
  local id = VF.VehicleOf(src)
  if not id then return false, 'Get in a vehicle first' end
  if not VF.RemoveCash(src, Config.RepairPrice) then return false, 'Not enough cash' end
  if Z.RepairVehicle then Z.RepairVehicle(id) end
  if Z.CleanVehicle then Z.CleanVehicle(id) end
  TriggerClientEvent('vf:repair', src)
  return true, 'Repaired'
end)
