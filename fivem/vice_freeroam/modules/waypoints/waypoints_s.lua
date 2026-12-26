-- Vice Freeroam: modified from StreetKings by 919DESIGN & Envi-Scripts (Apache-2.0). See NOTICE.
VFServerWaypoint = VFServerWaypoint or {}

local serverWaypoints = {}
local nextServerId    = 1

local function getTargetPlayers(target)
    if target == -1 then
        return GetPlayers()
    elseif type(target) == 'table' then
        return target
    else
        return { tostring(target) }
    end
end

function VFServerWaypoint.Create(target, data)
    local sid = nextServerId
    nextServerId = nextServerId + 1
    data._serverId = sid

    local entry = {
        target    = target,
        data      = data,
        clientMap = {},
    }
    serverWaypoints[sid] = entry

    local players = getTargetPlayers(target)
    for _, pid in ipairs(players) do
        TriggerClientEvent('vice_freeroam:waypoints:client:create', tonumber(pid), data)
    end

    return sid
end

function VFServerWaypoint.Remove(sid)
    local entry = serverWaypoints[sid]
    if not entry then return end

    for pid, cid in pairs(entry.clientMap) do
        TriggerClientEvent('vice_freeroam:waypoints:client:remove', tonumber(pid), cid)
    end

    local players = getTargetPlayers(entry.target)
    for _, pid in ipairs(players) do
        TriggerClientEvent('vice_freeroam:waypoints:client:remove', tonumber(pid), sid)
    end

    serverWaypoints[sid] = nil
end

function VFServerWaypoint.Update(sid, data)
    local entry = serverWaypoints[sid]
    if not entry then return end

    for k, v in pairs(data) do
        entry.data[k] = v
    end

    for pid, cid in pairs(entry.clientMap) do
        TriggerClientEvent('vice_freeroam:waypoints:client:update', tonumber(pid), cid, data)
    end
end

function VFServerWaypoint.RemoveAll(playerId)
    if playerId then
        for _, entry in pairs(serverWaypoints) do
            if entry.clientMap[playerId] then
                TriggerClientEvent('vice_freeroam:waypoints:client:remove', playerId, entry.clientMap[playerId])
                entry.clientMap[playerId] = nil
            end
        end
    else
        for sid in pairs(serverWaypoints) do
            VFServerWaypoint.Remove(sid)
        end
    end
end

function VFServerWaypoint.Get(sid)
    return serverWaypoints[sid]
end

function VFServerWaypoint.GetAll()
    return serverWaypoints
end

RegisterNetEvent('vice_freeroam:waypoints:server:ack', function(serverId, clientId)
    local src = source
    local entry = serverWaypoints[serverId]
    if entry then
        entry.clientMap[src] = clientId
    end
end)

AddEventHandler('playerDropped', function()
    local src = source
    for _, entry in pairs(serverWaypoints) do
        entry.clientMap[src] = nil
    end
end)

RegisterNetEvent('vice_freeroam:waypoints:server:requestSync', function()
    local src = source
    for _, entry in pairs(serverWaypoints) do
        if entry.target == -1 then
            TriggerClientEvent('vice_freeroam:waypoints:client:create', src, entry.data)
        end
    end
end)

AddEventHandler('playerJoining', function()
    local src = source
    SetTimeout(2000, function()
        TriggerClientEvent('vice_freeroam:waypoints:client:requestSync', src)
    end)
end)

exports('CreateServerWaypoint', function(target, data)
    if not target or type(data) ~= 'table' then return nil end
    return VFServerWaypoint.Create(target, data)
end)
exports('RemoveServerWaypoint', function(sid)
    if type(sid) ~= 'number' then return false end
    VFServerWaypoint.Remove(sid)
    return true
end)
exports('GetServerWaypoints', VFServerWaypoint.GetAll)