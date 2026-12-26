-- Vice Freeroam: modified from StreetKings by 919DESIGN & Envi-Scripts (Apache-2.0). See NOTICE.
VFStats = {}

local MAX_MILES_PER_SYNC  = 5.0
local MAX_TOP_SPEED_MPH   = 350.0
local SYNC_COOLDOWN_MS    = 25000
local REPAIR_COOLDOWN_MS  = 4000
local ESCAPE_COOLDOWN_MS  = 10000

local lastSync   = {}
local lastRepair = {}
local lastEscape = {}

local VALID_KEYS = {}
CreateThread(function()
    for k in pairs(VFSaves.defaultStats()) do VALID_KEYS[k] = true end
end)

---@param source integer
---@param key string
---@param amount number
function VFStats.increment(source, key, amount)
    if not VALID_KEYS[key] then return end
    if not VFSaves.hasActiveSave(source) then return end
    local stats = VFSaves.read(source, 'stats') or VFSaves.defaultStats()
    stats[key] = (stats[key] or 0) + (amount or 1)
    VFSaves.write(source, 'stats', stats)
end

---@param source integer
---@param key string
---@param value number
function VFStats.setMax(source, key, value)
    if not VALID_KEYS[key] then return end
    if not VFSaves.hasActiveSave(source) then return end
    local stats = VFSaves.read(source, 'stats') or VFSaves.defaultStats()
    if value > (stats[key] or 0) then
        stats[key] = value
        VFSaves.write(source, 'stats', stats)
    end
end

---@param source integer
---@param miles number
function VFStats.addMiles(source, miles)
    VFStats.increment(source, 'totalMilesDriven', miles)
end

---@param doc VFSaveDocument
---@return integer
function VFStats.countVehicles(doc)
    local count = 0
    if doc.garage and doc.garage.vehicles then
        for _ in pairs(doc.garage.vehicles) do count = count + 1 end
    end
    return count
end

---@param doc VFSaveDocument
---@return integer
function VFStats.countProperties(doc)
    local count = 0
    if doc.properties and doc.properties.owned then
        for _, owned in pairs(doc.properties.owned) do
            if owned then count = count + 1 end
        end
    end
    return count
end

-- Callbacks -----------------------------------------------------------------

lib.callback.register('vice_freeroam:stats:getData', function(source)
    local doc = VFSaves.getDocument(source)
    if not doc then return nil end
    local progression = doc.progression or {}
    local level = progression.level or 1
    local xp = progression.playerXp or 0
    local nextLevelXp = VFProgression.getXpForNextLevel(level, VFProgression.PLAYER_LEVEL_THRESHOLDS, VFProgression.PLAYER_MAX_LEVEL)
    local currentLevelXp = level > 1 and VFProgression.PLAYER_LEVEL_THRESHOLDS[level - 1] or 0
    local xpInLevel = xp - currentLevelXp
    local xpNeeded = nextLevelXp and (nextLevelXp - currentLevelXp) or 1
    local nextLevel = level < VFProgression.PLAYER_MAX_LEVEL and level + 1 or nil
    local xpRemainingToNext = nextLevelXp and math.max(0, nextLevelXp - xp) or 0

    return {
        cash            = doc.economy.cash,
        level           = level,
        maxLevel        = VFProgression.PLAYER_MAX_LEVEL,
        nextLevel       = nextLevel,
        xpInLevel       = xpInLevel,
        xpNeeded        = xpNeeded,
        xpRemainingToNext = xpRemainingToNext,
        stats           = doc.stats or VFSaves.defaultStats(),
        vehiclesOwned   = VFStats.countVehicles(doc),
        propertiesOwned = VFStats.countProperties(doc),
    }
end)

RegisterNetEvent('vice_freeroam:stats:syncDriving', function(miles, topSpeed)
    local src = source
    if not VFSaves.hasActiveSave(src) then return end

    local now = GetGameTimer()
    if lastSync[src] and (now - lastSync[src]) < SYNC_COOLDOWN_MS then return end
    lastSync[src] = now

    if type(miles) == 'number' and miles > 0 then
        VFStats.addMiles(src, math.min(miles, MAX_MILES_PER_SYNC))
    end
    if type(topSpeed) == 'number' and topSpeed > 0 then
        VFStats.setMax(src, 'topSpeedMph', math.min(topSpeed, MAX_TOP_SPEED_MPH))
    end
end)

RegisterNetEvent('vice_freeroam:stats:repair', function()
    local src = source
    if not VFSaves.hasActiveSave(src) then return end

    local now = GetGameTimer()
    if lastRepair[src] and (now - lastRepair[src]) < REPAIR_COOLDOWN_MS then return end
    lastRepair[src] = now

    VFStats.increment(src, 'totalRepairs', 1)
end)

RegisterNetEvent('vice_freeroam:stats:policeEscape', function()
    local src = source
    if not VFSaves.hasActiveSave(src) then return end

    local now = GetGameTimer()
    if lastEscape[src] and (now - lastEscape[src]) < ESCAPE_COOLDOWN_MS then return end
    lastEscape[src] = now

    VFStats.increment(src, 'policeEscapes', 1)
end)

AddEventHandler('playerDropped', function()
    local src = source
    lastSync[src]   = nil
    lastRepair[src] = nil
    lastEscape[src] = nil
end)

exports('RegisterStat', function(key)
    if type(key) ~= 'string' or key == '' then return false end
    if VALID_KEYS[key] then return false end
    VALID_KEYS[key] = true
    return true
end)
exports('IncrementStat', function(source, key, amount)
    if type(key) ~= 'string' then return false end
    if amount ~= nil and type(amount) ~= 'number' then return false end
    if not VFSaves.hasActiveSave(source) then return false end
    VFStats.increment(source, key, amount)
    return true
end)
exports('SetStatMax', function(source, key, value)
    if type(key) ~= 'string' or type(value) ~= 'number' then return false end
    if not VFSaves.hasActiveSave(source) then return false end
    VFStats.setMax(source, key, value)
    return true
end)