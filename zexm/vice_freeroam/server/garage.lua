-- The shop and the garage. The vehicles are the owned vehicles of ZEX (zex_vehicles): any other ZEX garage sees them too.
-- The game of the player creates the vehicle, once the server has said yes.
local out = {}      -- player → { id = network id, plate }: the vehicle they have out
local wanted = {}   -- player → { plate, stop }: their game is creating it

function VF.ReadGarage(src)
  local l = {}
  for _, v in ipairs(ZEX.GetOwnedVehicles(src) or {}) do
    l[#l + 1] = { plate = v.plate, model = v.model, look = type(v.props) == 'table' and v.props.look or nil }
  end
  return l
end

local function refresh(src)
  local p = VF.Players[src]
  if not p then return end
  local l = VF.ReadGarage(src)
  if VF.Players[src] == p then p.garage = l VF.Sync(src) end
end

function VF.ForgetVehicle(src)
  local v = out[src]
  out[src], wanted[src] = nil, nil
  if not v then return end
  if Z.DeleteNetworkEntity then Z.DeleteNetworkEntity(v.id) end
  CreateThread(function() ZEX.SetVehicleStored(v.plate, true) end)
end

-- Another script gave, sold or removed a vehicle.
AddEventHandler('zex:vehicleOwnerChanged', function(_, new, old)
  for src, p in pairs(VF.Players) do
    if p.character == new or p.character == old then CreateThread(function() refresh(src) end) end
  end
end)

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

-- Read again from ZEX: it may have been given to someone else since the menu was drawn.
local function mine(src, plate)
  for _, v in ipairs(VF.ReadGarage(src)) do
    if v.plate == plate then return v, VF.Models[v.model] end
  end
end

VF.On('buy', 1, function(src, data)
  local v = VF.Models[data.model]
  if not v then return false, 'This vehicle is not for sale' end
  if #VF.ReadGarage(src) >= Config.MaxGarage then return false, 'Your garage is full' end
  if not VF.RemoveCash(src, v.price, 'vehicle ' .. v.model) then return false, 'Not enough cash' end
  local ok, why = ZEX.AddOwnedVehicle(src, v.model)   -- ZEX writes the payment and the vehicle together
  if not ok then
    VF.AddCash(src, v.price, 'refund ' .. v.model)
    return false, ('The vehicle could not be registered (%s). You were not charged.'):format(tostring(why))
  end
  refresh(src)
  return true, v.name .. ' is in your garage'
end)

VF.On('sell', 1, function(src, data, p)
  local v, def = mine(src, data.plate)
  if not v then return false, 'This vehicle is not yours' end
  if #p.garage <= 1 then return false, 'Keep at least one vehicle' end
  if out[src] and out[src].plate == v.plate then VF.ForgetVehicle(src) end
  if not ZEX.RemoveOwnedVehicle(v.plate) then return false, 'It could not be sold. Try again.' end
  local price = math.floor((def and def.price or 0) * Config.SellShare)
  if price > 0 then VF.AddCash(src, price, 'sold ' .. v.model) end
  refresh(src)
  return true, 'Sold for ' .. ZEX.FormatMoney(price)
end)

VF.On('look', 1, function(src, data)
  local v, def = mine(src, data.plate)
  if not v then return false, 'This vehicle is not yours' end
  if not data.look then
    if not ZEX.SetVehicleProps(v.plate, {}) then return false, 'Not saved. Try again.' end
    refresh(src)
    return true, 'Back to the standard look'
  end
  for _, l in ipairs(def and def.looks or {}) do
    if l[1] == data.look then
      if v.look == l[1] then return false, 'It already has this look' end
      if not VF.RemoveCash(src, Config.LookPrice, 'look ' .. l[1]) then return false, 'Not enough cash' end
      if not ZEX.SetVehicleProps(v.plate, { look = l[1] }) then
        VF.AddCash(src, Config.LookPrice, 'refund ' .. l[1])
        return false, 'Not saved. You were not charged.'
      end
      refresh(src)
      return true, l[2] .. ': take it out again to see it'
    end
  end
  return false, 'This look does not exist for this vehicle'
end)

VF.On('spawn', Config.SpawnCooldown, function(src, data)
  local v = mine(src, data.plate)
  if not v then return false, 'This vehicle is not yours' end
  if VF.RaceOf(src) then return false, 'Not during a race' end
  if ZEX.IsDead(src) then return false, 'Not now' end
  VF.ForgetVehicle(src)
  if Z.AllowCreation then Z.AllowCreation(src, not v.look and v.model or nil, 1, 40) end
  wanted[src] = { plate = v.plate, stop = GetGameTimer() + 40000 }
  TriggerClientEvent('vf:vehicle', src, v.look or v.model, v.plate)
  return true
end)

-- Only a vehicle they sit in, so that nobody can have someone else's deleted or linked.
RegisterNetEvent('vf:vehicleMade', function(id)
  local src = source
  id = math.tointeger(id)
  local w = wanted[src]
  if not id or not w or GetGameTimer() > w.stop then return end
  wanted[src] = nil
  for _ = 1, 20 do
    if aboard(src, id) then
      if not VF.Players[src] then return Z.DeleteNetworkEntity and Z.DeleteNetworkEntity(id) end
      out[src] = { id = id, plate = w.plate }
      ZEX.LinkVehicle(w.plate, id)   -- its trunk and its keys follow it
      ZEX.SetVehicleStored(w.plate, false)
      return
    end
    Wait(250)
  end
end, { debit = 2 })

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
  if not VF.RemoveCash(src, Config.RepairPrice, 'repair') then return false, 'Not enough cash' end
  if not ZEX.RepairVehicle(id) then
    VF.AddCash(src, Config.RepairPrice, 'refund repair')
    return false, 'It could not be repaired. You were not charged.'
  end
  if Z.CleanVehicle then Z.CleanVehicle(id) end
  TriggerClientEvent('vf:repair', src)
  return true, 'Repaired'
end)
