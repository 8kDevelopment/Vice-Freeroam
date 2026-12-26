-- Vice Freeroam: modified from StreetKings by 919DESIGN & Envi-Scripts (Apache-2.0). See NOTICE.
local totalGameMinutes = VFEnvironment.START_HOUR * 60.0

local currentWeather   = 'CLEAR'
local prevWeather      = 'CLEAR'
local transitionStart  = 0
local weatherChangedAt = 0

---@return integer hour, integer minute, integer second
local function gameTime()
    local total   = math.floor(totalGameMinutes)
    local hours   = math.floor(total / 60) % 24
    local minutes = total % 60
    return hours, minutes, 0
end

---@param hour integer
---@return string
local function pickWeather(hour)
    local period   = VFEnvironment.getPeriod(hour)
    local weathers = period.weathers
    return weathers[math.random(#weathers)]
end

---@return number 0.0–1.0
local function transitionPct()
    local elapsed = (GetGameTimer() - transitionStart)
    return math.min(elapsed / VFEnvironment.WEATHER_TRANSITION_MS, 1.0)
end

---@return table
local function buildSyncPayload()
    local h, m, s = gameTime()
    return {
        h           = h,
        m           = m,
        s           = s,
        weather     = currentWeather,
        prevWeather = prevWeather,
        transitionPct = transitionPct(),
    }
end

RegisterNetEvent('vice_freeroam:environment:requestSync', function()
    local src = source --[[@as integer]]
    TriggerClientEvent('vice_freeroam:environment:sync', src, buildSyncPayload())
end)

---@param hour integer 0–23
function VFEnvironment.SetHour(hour)
    totalGameMinutes = (hour % 24) * 60.0
    TriggerClientEvent('vice_freeroam:environment:sync', -1, buildSyncPayload())
end

---@param weather string
function VFEnvironment.SetWeather(weather)
    prevWeather     = currentWeather
    currentWeather  = weather
    transitionStart = GetGameTimer()
    weatherChangedAt = GetGameTimer()
    TriggerClientEvent('vice_freeroam:environment:sync', -1, buildSyncPayload())
end

CreateThread(function()
    local lastBroadcast   = 0
    local tickInterval    = 1000

    while true do
        Wait(tickInterval)

        local now    = GetGameTimer()
        local h, _   = gameTime()
        local period = VFEnvironment.getPeriod(h)

        totalGameMinutes = totalGameMinutes + (tickInterval / period.msPerGameMinute)

        local newHour = gameTime()
        if now - weatherChangedAt >= VFEnvironment.WEATHER_CHANGE_SECS * 1000 then
            weatherChangedAt = now
            local nextWeather = pickWeather(newHour)
            if nextWeather ~= currentWeather then
                prevWeather     = currentWeather
                currentWeather  = nextWeather
                transitionStart = now
            end
        end

        if now - lastBroadcast >= VFEnvironment.SYNC_INTERVAL_MS then
            lastBroadcast = now
            local payload = buildSyncPayload()
            TriggerClientEvent('vice_freeroam:environment:sync', -1, payload)
        end
    end
end)

exports('SetTime', function(hour)
    if type(hour) ~= 'number' then return false end
    VFEnvironment.SetHour(hour)
    return true
end)
exports('SetWeather', function(weather)
    if type(weather) ~= 'string' or weather == '' then return false end
    VFEnvironment.SetWeather(weather)
    return true
end)