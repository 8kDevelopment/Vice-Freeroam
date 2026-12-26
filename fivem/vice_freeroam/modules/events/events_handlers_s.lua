-- Vice Freeroam: modified from StreetKings by 919DESIGN & Envi-Scripts (Apache-2.0). See NOTICE.
AddEventHandler('playerDropped', function()
    local src = source --[[@as integer]]
    VFEventsServer.lastSubmit[src] = nil
    VFEventsServer.mpVehicleNetIdBySource[src] = nil
end)

AddEventHandler('vice_freeroam:server:recordNpcRace', function(source, isWin, vehicleModel)
    if not VFEventsServer.dbReady then return end
    if not source or not VFSaves.hasActiveSave(source) then return end

    local license = GetPlayerIdentifierByType(source --[[@as string]], 'license')
    if not license then return end

    local savedAlias = VFSaves.read(source, 'profile.alias')
    local alias = (savedAlias ~= '' and savedAlias) or GetPlayerName(source) or 'Unknown'
    local eventId = isWin and 'npc_street_wins' or 'npc_street_losses'
    local model = (type(vehicleModel) == 'string' and #vehicleModel <= 64) and vehicleModel or ''

    MySQL.insert.await(
        'INSERT INTO `event_leaderboards` (`license`, `alias`, `event_id`, `vehicle_class`, `score_value`, `vehicle_model`) VALUES (?, ?, ?, ?, ?, ?)',
        { license, alias, eventId, '', 1, model }
    )
end)

AddEventHandler('vice_freeroam:freeroam:enter', function()
    local source = source --[[@as integer]]
    if not VFSaves.hasActiveSave(source) then
        return
    end

    VFEventsDaily.maybeSendDailyPlaylistMessage(source, VFEventsDaily.buildDailyPlaylistPayload(source))
end)