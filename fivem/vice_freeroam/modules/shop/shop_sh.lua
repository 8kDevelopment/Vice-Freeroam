-- Vice Freeroam: modified from StreetKings by 919DESIGN & Envi-Scripts (Apache-2.0). See NOTICE.
VFShopShared = VFShopShared or {}

---@param modType integer
---@return boolean
function VFShopShared.isExcludedModType(modType)
    return modType == 14 or modType == 16 or modType == 21 -- Horn, armour and hydraulics respectively
end

---@param modType integer
---@return boolean
function VFShopShared.isToggleModType(modType)
    return modType == 18 or modType == 22 -- Turbo, Xenon Lights
end

---@param vehicle integer
---@param modType integer
---@return boolean
function VFShopShared.vehicleSupportsToggleMod(vehicle, modType)
    if not VFShopShared.isToggleModType(modType) then
        return false
    end

    local wasEnabled = IsToggleModOn(vehicle, modType)
    if wasEnabled then
        return true
    end

    ToggleVehicleMod(vehicle, modType, true)
    local supported = IsToggleModOn(vehicle, modType)
    if supported then
        ToggleVehicleMod(vehicle, modType, false)
    end

    return supported
end

---@param vehicle integer
---@param modType integer
---@return integer
function VFShopShared.getVehicleModOptionCount(vehicle, modType)
    if VFShopShared.isExcludedModType(modType) then
        return 0
    end

    if VFShopShared.isToggleModType(modType) then
        return VFShopShared.vehicleSupportsToggleMod(vehicle, modType) and 1 or 0
    end

    return GetNumVehicleMods(vehicle, modType)
end

---@param vehicle integer
---@param modType integer
---@return integer
function VFShopShared.getInstalledModIndex(vehicle, modType)
    if VFShopShared.isToggleModType(modType) then
        return IsToggleModOn(vehicle, modType) and 0 or -1
    end

    return GetVehicleMod(vehicle, modType)
end

---@param vehicle integer
---@param modType integer
---@param modIndex integer
function VFShopShared.applyVehicleMod(vehicle, modType, modIndex)
    if VFShopShared.isToggleModType(modType) then
        ToggleVehicleMod(vehicle, modType, modIndex >= 0)
        return
    end

    SetVehicleMod(vehicle, modType, modIndex, false)
end

---@param modType integer
---@return boolean
function VFShopShared.isPerformanceModType(modType)
    return VFShopShared.PERFORMANCE_MOD_PRICES[modType] ~= nil
        or modType == VFShopShared.NITROUS_UNLOCK_MOD_TYPE
end

---@param modType integer
---@return boolean
function VFShopShared.isVisualModType(modType)
    return not VFShopShared.isExcludedModType(modType) and not VFShopShared.isPerformanceModType(modType)
end

---@param shopTypeKey string|nil
---@param modType integer
---@return boolean
function VFShopShared.isShopModType(shopTypeKey, modType)
    if VFShopShared.isExcludedModType(modType) then
        return false
    end

    if shopTypeKey == 'visual' then
        return VFShopShared.isVisualModType(modType)
    end

    if shopTypeKey == 'performance' then
        return VFShopShared.isPerformanceModType(modType)
    end

    return false
end

---@param modType integer
---@param modIndex integer|nil
---@return integer|nil
local function getPerformanceModPrice(modType, modIndex)
    local basePrice = VFShopShared.PERFORMANCE_MOD_PRICES[modType]
    if not basePrice then
        return nil
    end

    if modIndex == nil or modIndex < 0 then
        return basePrice
    end

    return basePrice * (modIndex + 1)
end

---@param shopTypeKey string
---@param modType integer
---@param modIndex integer|nil
---@return integer|nil
function VFShopShared.getModPrice(shopTypeKey, modType, modIndex)
    if shopTypeKey == 'visual' and VFShopShared.isVisualModType(modType) then
        return VFShopShared.VISUAL_MOD_PRICE
    end

    if shopTypeKey == 'performance' then
        return getPerformanceModPrice(modType, modIndex)
    end
end

---@param shopTypeKey string
---@return table|nil
function VFShopShared.getShopType(shopTypeKey)
    return VFShopShared.TYPES[shopTypeKey]
end

---@param stateId string|nil
---@return string|nil
function VFShopShared.getShopTypeByState(stateId)
    for shopTypeKey, config in pairs(VFShopShared.TYPES) do
        if config.gameState == stateId then
            return shopTypeKey
        end
    end
end

---@param shopTypeKey string
---@return table|nil
function VFShopShared.getShopLocation(shopTypeKey)
    for _, location in ipairs(VFShopShared.LOCATIONS) do
        if location.shopType == shopTypeKey then
            return location
        end
    end
end

---@param shopTypeKey string
---@return vector4|nil
function VFShopShared.getShopTeleportTarget(shopTypeKey)
    local location = VFShopShared.getShopLocation(shopTypeKey)
    if not location then
        return nil
    end

    return vector4(location.coords.x, location.coords.y, location.coords.z, location.entryHeading)
end