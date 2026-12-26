-- Vice Freeroam: modified from StreetKings by 919DESIGN & Envi-Scripts (Apache-2.0). See NOTICE.
--- source -> display alias for every player currently in freeroam
---@type table<integer, string>
local freeroamNames = {}

---@param src integer
---@return string
local function getAlias(src)
    local alias = VFSaves.read(src, 'profile.alias')
    if type(alias) == 'string' and #alias > 0 then
        return alias
    end
    return GetPlayerName(src)
end

AddEventHandler('vice_freeroam:freeroam:enter', function()
    local src = source --[[@as integer]]
    if not VFSaves.hasActiveSave(src) then return end

    local alias = getAlias(src)
    freeroamNames[src] = alias

    TriggerClientEvent('vice_freeroam:nametags:sync', src, freeroamNames)
    TriggerClientEvent('vice_freeroam:nametags:playerJoined', -1, src, alias)
end)

AddEventHandler('vice_freeroam:freeroam:exit', function()
    local src = source --[[@as integer]]
    if not freeroamNames[src] then return end
    freeroamNames[src] = nil
    TriggerClientEvent('vice_freeroam:nametags:playerLeft', -1, src)
end)

AddEventHandler('playerDropped', function()
    local src = source --[[@as integer]]
    if not freeroamNames[src] then return end
    freeroamNames[src] = nil
    TriggerClientEvent('vice_freeroam:nametags:playerLeft', -1, src)
end)

RegisterNetEvent('vice_freeroam:nametags:requestSync', function()
    local src = source --[[@as integer]]
    TriggerClientEvent('vice_freeroam:nametags:sync', src, freeroamNames)
end)