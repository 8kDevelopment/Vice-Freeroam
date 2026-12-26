-- Vice Freeroam: modified from StreetKings by 919DESIGN & Envi-Scripts (Apache-2.0). See NOTICE.
VFEventsLeaderboards = {}

---@param source integer
---@param eventId string
---@param period string
---@return table
function VFEventsLeaderboards.getTimeTrialLeaderboardPayload(source, eventId, period)
    local vehicleClass = VFEventsRewards.getActiveVehicleClass(source)
    if not vehicleClass then
        return { entries = {}, personalBest = nil, scoreType = 'time', vehicleClass = '' }
    end

    local license = GetPlayerIdentifierByType(source --[[@as string]], 'license')
    if not license then
        return { entries = {}, personalBest = nil, scoreType = 'time', vehicleClass = vehicleClass }
    end

    local rows = VFEventsQuery.fetchTimeTrialRows(eventId, vehicleClass, period)
    local entries, personalBest = VFEventsQuery.buildTimeTrialLeaderboardData(rows, license, 10)

    return {
        entries = entries,
        personalBest = personalBest,
        scoreType = 'time',
        vehicleClass = vehicleClass,
    }
end

lib.callback.register('vice_freeroam:events:getLeaderboard', function(source, eventId, period)
    if not VFEventsServer.dbReady then return {} end
    if type(eventId) ~= 'string' then return {} end
    if type(period) ~= 'string' then period = LeaderboardPeriod.ALL end

    if VFEventsQuery.isTimeTrialEvent(eventId) then
        return VFEventsLeaderboards.getTimeTrialLeaderboardPayload(source, eventId, period).entries
    end

    local orderDir, agg = VFEventsQuery.getOrderAndAgg(eventId)
    local vmSub = VFEventsQuery.vehicleModelSubquery(orderDir)
    local query = string.format(
        'SELECT `license`, MAX(`alias`) AS `alias`, %s(`score_value`) AS `score_value`, %s FROM `event_leaderboards` AS `a` WHERE `event_id` = ? %s GROUP BY `license` ORDER BY `score_value` %s LIMIT 10',
        agg,
        vmSub,
        VFEventsQuery.getPeriodFilter(period),
        orderDir
    )
    local playerLicense = GetPlayerIdentifierByType(source --[[@as string]], 'license')
    local rows = MySQL.query.await(query, { eventId }) or {}
    local entries = {}

    for i, row in ipairs(rows) do
        entries[i] = {
            rank = i,
            alias = row.alias,
            score = row.score_value,
            isSelf = playerLicense ~= nil and row.license == playerLicense,
            vehicleModel = row.vehicle_model or '',
        }
    end

    return entries
end)

lib.callback.register('vice_freeroam:events:getPersonalBest', function(source, eventId)
    if not VFEventsServer.dbReady then return nil end
    if type(eventId) ~= 'string' then return nil end

    if VFEventsQuery.isTimeTrialEvent(eventId) then
        local payload = VFEventsLeaderboards.getTimeTrialLeaderboardPayload(source, eventId, LeaderboardPeriod.ALL)
        return payload.personalBest
    end

    local license = GetPlayerIdentifierByType(source --[[@as string]], 'license')
    if not license then return nil end

    local _, agg = VFEventsQuery.getOrderAndAgg(eventId)
    local query = string.format(
        'SELECT %s(`score_value`) AS `best` FROM `event_leaderboards` WHERE `event_id` = ? AND `license` = ?',
        agg
    )
    local row = MySQL.single.await(query, { eventId, license })

    if not row or row.best == nil then
        return nil
    end

    return row.best
end)

lib.callback.register('vice_freeroam:events:getNpcLeaderboard', function(source, period)
    return VFEventsQuery.fetchNpcLeaderboard(source, period)
end)

lib.callback.register('vice_freeroam:events:getNpcPersonalBest', function(source, period)
    return VFEventsQuery.fetchNpcPersonalBest(source, period)
end)

lib.callback.register('vice_freeroam:events:getCategories', function(source)
    return VFEventsDaily.buildCategories(source)
end)

lib.callback.register('vice_freeroam:events:getCategoryLeaderboard', function(source, categoryId, period)
    if not VFEventsServer.dbReady then return { entries = {}, personalBest = nil, scoreType = 'time', vehicleClass = '' } end
    if type(categoryId) ~= 'string' then return { entries = {}, personalBest = nil, scoreType = 'time', vehicleClass = '' } end
    if type(period) ~= 'string' then period = LeaderboardPeriod.ALL end

    if categoryId == 'npc_street' then
        return {
            entries = VFEventsQuery.fetchNpcLeaderboard(source, period),
            personalBest = VFEventsQuery.fetchNpcPersonalBest(source, period),
            scoreType = 'wl',
            vehicleClass = '',
        }
    end

    if VFEventsQuery.isTimeTrialEvent(categoryId) then
        return VFEventsLeaderboards.getTimeTrialLeaderboardPayload(source, categoryId, period)
    end

    local scoreType = 'time'
    if VFEventsQuery.isSpeedCamEvent(categoryId) then
        scoreType = 'speed'
    elseif VFEventsQuery.isStuntJumpEvent(categoryId) then
        scoreType = 'points'
    elseif VFEventsQuery.isRampageEvent(categoryId) then
        scoreType = 'points'
    end
    local orderDir, agg = VFEventsQuery.getOrderAndAgg(categoryId)
    local playerLicense = GetPlayerIdentifierByType(source --[[@as string]], 'license')
    local vmSub = VFEventsQuery.vehicleModelSubquery(orderDir)
    local query = string.format(
        'SELECT `license`, MAX(`alias`) AS `alias`, %s(`score_value`) AS `score_value`, %s FROM `event_leaderboards` AS `a` WHERE `event_id` = ? %s GROUP BY `license` ORDER BY `score_value` %s LIMIT 10',
        agg,
        vmSub,
        VFEventsQuery.getPeriodFilter(period),
        orderDir
    )
    local rows = MySQL.query.await(query, { categoryId }) or {}
    local entries = {}

    for i, row in ipairs(rows) do
        entries[i] = {
            rank = i,
            alias = row.alias,
            score = row.score_value,
            isSelf = playerLicense ~= nil and row.license == playerLicense,
            vehicleModel = row.vehicle_model or '',
        }
    end

    local personalBest = nil
    if playerLicense then
        local personalBestQuery = string.format(
            'SELECT %s(`score_value`) AS `best` FROM `event_leaderboards` WHERE `event_id` = ? AND `license` = ? %s',
            agg,
            VFEventsQuery.getPeriodFilter(period)
        )
        local row = MySQL.single.await(personalBestQuery, { categoryId, playerLicense })
        if row and row.best ~= nil then
            personalBest = row.best
        end
    end

    return {
        entries = entries,
        personalBest = personalBest,
        scoreType = scoreType,
        vehicleClass = '',
    }
end)

lib.callback.register('vice_freeroam:events:getDailyPlaylist', function(source)
    if not VFEventsServer.dbReady then
        return { dayKey = '', vehicleClass = '', entries = {} }
    end

    return VFEventsDaily.buildDailyPlaylistPayload(source)
end)

lib.callback.register('vice_freeroam:events:getDailyEventState', function(source, eventId)
    if not VFEventsServer.dbReady then return nil end
    if type(eventId) ~= 'string' then return nil end
    if not VFEventsQuery.isTimeTrialEvent(eventId) then return nil end

    return VFEventsDaily.getTimeTrialEventState(source, VFEvents[eventId], eventId)
end)

lib.callback.register('vice_freeroam:events:getEventRewardPreview', function(source, eventId)
    if not VFEventsServer.dbReady then return nil end
    if type(eventId) ~= 'string' then return nil end
    if not VFEventsQuery.isTimeTrialEvent(eventId) then return nil end

    local state = VFEventsDaily.getTimeTrialEventState(source, VFEvents[eventId], eventId)
    return state and state.rewardPreview or nil
end)