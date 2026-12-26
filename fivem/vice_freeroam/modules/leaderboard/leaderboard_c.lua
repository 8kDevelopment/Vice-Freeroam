-- Vice Freeroam: modified from StreetKings by 919DESIGN & Envi-Scripts (Apache-2.0). See NOTICE.
RegisterNUICallback('leaderboard:getCategories', function(_, cb)
    CreateThread(function()
        local cats = lib.callback.await('vice_freeroam:events:getCategories', false)
        cb(cats or {})
    end)
end)

RegisterNUICallback('leaderboard:getData', function(data, cb)
    local categoryId = data and data.categoryId
    local period = data and data.period
    if type(categoryId) ~= 'string' then cb({ entries = {}, personalBest = nil, scoreType = 'time' }) return end
    CreateThread(function()
        local result = lib.callback.await('vice_freeroam:events:getCategoryLeaderboard', false, categoryId, period)
        cb(result or { entries = {}, personalBest = nil, scoreType = 'time' })
    end)
end)
