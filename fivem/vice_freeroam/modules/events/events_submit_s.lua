-- Vice Freeroam: modified from StreetKings by 919DESIGN & Envi-Scripts (Apache-2.0). See NOTICE.
VFEventsSubmit = {}

---@param source integer
---@param eventId string
---@param scoreValue integer
---@param vehicleModel string|nil
---@return table
function VFEventsSubmit.submitExEventScore(source, eventId, scoreValue, vehicleModel)
    local valid, reason = VFExEventValidation.validateScore(source, eventId, scoreValue)
    if not valid then
        return { ok = false, reason = reason }
    end

    local _, scoreType = VFEventsQuery.getActivityContext(eventId)
    local license = GetPlayerIdentifierByType(source --[[@as string]], 'license')
    if not license then
        return { ok = false, reason = 'no_license' }
    end

    local savedAlias = VFSaves.read(source, 'profile.alias')
    local alias = (savedAlias ~= '' and savedAlias) or GetPlayerName(source) or 'Unknown'
    local model = (type(vehicleModel) == 'string' and #vehicleModel <= 64) and vehicleModel or ''

    MySQL.insert.await(
        'INSERT INTO `event_leaderboards` (`license`, `alias`, `event_id`, `vehicle_class`, `score_value`, `vehicle_model`) VALUES (?, ?, ?, ?, ?, ?)',
        { license, alias, eventId, '', scoreValue, model }
    )

    local reward
    if scoreType == 'speed' then
        reward = VFEventsRewards.awardSpeedCameraXp(source, eventId, scoreValue)
        VFStats.increment(source, 'speedCameraFlashes', 1)
    elseif VFEventsQuery.isRampageEvent(eventId) then
        reward = VFEventsRewards.awardRampageXp(source, eventId, scoreValue)
        VFStats.increment(source, 'rampagesCompleted', 1)
    else
        reward = VFEventsRewards.awardStuntJumpXp(source, eventId, scoreValue)
        VFStats.increment(source, 'stuntJumpsCompleted', 1)
    end

    TriggerEvent('vice_freeroam:messages:trigger', source, 'activityCompleted', {
        eventId = eventId,
        scoreType = scoreType,
    })

    if reward.playerFirst then
        TriggerEvent('vice_freeroam:messages:trigger', source, 'firstActivityCompleted', {
            eventId = eventId,
            scoreType = scoreType,
        })
    end

    return {
        ok = true,
        reward = reward,
        scoreType = scoreType,
        vehicleClass = '',
        daily = false,
        rewardClaimed = false,
        claimAwarded = false,
    }
end

---@param source integer
---@param eventId string
---@param scoreValue integer
---@param vehicleModel string|nil
---@return table
function VFEventsSubmit.submitTimeTrialScore(source, eventId, scoreValue, vehicleModel)
    local activity = VFEvents[eventId]
    local eventState = VFEventsDaily.ensureEventState(source)
    local vehicleClass = VFEventsRewards.getActiveVehicleClass(source)
    if not vehicleClass then
        return { ok = false, reason = 'no_active_vehicle' }
    end

    local validRun, invalidReason = VFEventsValidation.validateTimedRun(source, eventId, scoreValue)
    if not validRun then
        return { ok = false, reason = invalidReason }
    end

    local license = GetPlayerIdentifierByType(source --[[@as string]], 'license')
    if not license then
        return { ok = false, reason = 'no_license' }
    end

    local savedAlias = VFSaves.read(source, 'profile.alias')
    local alias = (savedAlias ~= '' and savedAlias) or GetPlayerName(source) or 'Unknown'
    local model = (type(vehicleModel) == 'string' and #vehicleModel <= 64) and vehicleModel or ''
    local playlistSet = VFEventsDaily.buildDailyPlaylistSet()
    local isDaily = playlistSet[eventId] == true
    local claimAwarded = isDaily and eventState.claimedRewards[eventId] ~= true
    local alreadyClaimed = isDaily and eventState.claimedRewards[eventId] == true
    local goalMet = activity.goalTime ~= nil and scoreValue <= math.floor(activity.goalTime * 1000)

    MySQL.insert.await(
        'INSERT INTO `event_leaderboards` (`license`, `alias`, `event_id`, `vehicle_class`, `score_value`, `vehicle_model`) VALUES (?, ?, ?, ?, ?, ?)',
        { license, alias, eventId, vehicleClass, scoreValue, model }
    )

    VFStats.increment(source, 'racesCompleted', 1)
    if goalMet then
        VFStats.increment(source, 'racesWon', 1)
    end

    local rewardData, rewardContext = VFEventsRewards.awardTimeTrialRun(source, eventId, vehicleClass, scoreValue, goalMet, claimAwarded, alreadyClaimed)

    if claimAwarded then
        eventState.claimedRewards[eventId] = true
        VFSaves.write(source, 'meta.data.events.claimedRewards', eventState.claimedRewards)
    end

    VFEventsValidation.clearTimedRun(source, eventId)

    TriggerEvent('vice_freeroam:messages:trigger', source, 'activityCompleted', {
        eventId = eventId,
        scoreType = 'time',
    })
    VFEventsRewards.notifyEventReward(source, eventId, rewardData, rewardContext)

    return {
        ok = true,
        reward = rewardData,
        scoreType = 'time',
        vehicleClass = vehicleClass,
        daily = isDaily,
        rewardClaimed = alreadyClaimed,
        claimAwarded = claimAwarded,
    }
end

---@param source integer
---@param eventId string
---@param scoreValue number
---@param vehicleModel string|nil
---@return table
function VFEventsSubmit.submitActivityScore(source, eventId, scoreValue, vehicleModel)
    if not VFEventsServer.dbReady then return { ok = false, reason = 'db_not_ready' } end
    if not VFSaves.hasActiveSave(source) then return { ok = false, reason = 'no_active_save' } end
    if type(eventId) ~= 'string' or #eventId > 64 then return { ok = false, reason = 'invalid_event' } end
    if type(scoreValue) ~= 'number' then return { ok = false, reason = 'invalid_score' } end

    scoreValue = math.floor(scoreValue)
    if scoreValue <= 0 or scoreValue > 9999999 then return { ok = false, reason = 'invalid_score' } end

    local activity, scoreType = VFEventsQuery.getActivityContext(eventId)
    if not activity or not scoreType then return { ok = false, reason = 'unknown_event' } end

    local cfg = VFEventsConfig
    local now = GetGameTimer()
    if VFEventsServer.lastSubmit[source] and (now - VFEventsServer.lastSubmit[source]) < cfg.RATE_LIMIT_MS then
        return { ok = false, reason = 'rate_limited' }
    end
    VFEventsServer.lastSubmit[source] = now

    if scoreType ~= 'time' then
        return VFEventsSubmit.submitExEventScore(source, eventId, scoreValue, vehicleModel)
    end

    return VFEventsSubmit.submitTimeTrialScore(source, eventId, scoreValue, vehicleModel)
end

lib.callback.register('vice_freeroam:events:submitTime', function(source, eventId, scoreValue, vehicleModel)
    return VFEventsSubmit.submitActivityScore(source, eventId, scoreValue, vehicleModel)
end)