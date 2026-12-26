-- Vice Freeroam: modified from StreetKings by 919DESIGN & Envi-Scripts (Apache-2.0). See NOTICE.
RegisterNUICallback('phone:stats:getData', function(_, cb)
    local data = lib.callback.await('vice_freeroam:stats:getData', false)
    cb(data)
end)