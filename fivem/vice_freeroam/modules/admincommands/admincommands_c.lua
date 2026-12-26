-- Vice Freeroam: modified from StreetKings by 919DESIGN & Envi-Scripts (Apache-2.0). See NOTICE.
RegisterNetEvent('vice_freeroam:admin:teleport', function(x, y, z)
    VFC.Warp(vector3(x, y, z), GetEntityHeading(PlayerPedId()))
end)

RegisterNetEvent('vice_freeroam:admin:teleportMarker', function()
    local ok, message = VFC.WarpToWaypoint()
    if not ok and message then
        VFNotify({ type = 'error', title = message })
    end
end)

RegisterNetEvent('vice_freeroam:admin:logout', function()
    DoScreenFadeOut(500)
    while not IsScreenFadedOut() do Wait(0) end
    VFC.SetGameState(GameState.MAIN_MENU)
    DoScreenFadeIn(500)
end)

RegisterNetEvent('vice_freeroam:admin:copyCoords', function(coords)
    lib.setClipboard(('vector3(%.4f, %.4f, %.4f)'):format(coords.x, coords.y, coords.z))
end)

RegisterNetEvent('vice_freeroam:admin:copyCoords4', function(coords, heading)
    lib.setClipboard(('vector4(%.4f, %.4f, %.4f, %.4f)'):format(coords.x, coords.y, coords.z, heading))
end)