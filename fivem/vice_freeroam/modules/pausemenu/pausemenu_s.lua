-- Vice Freeroam: modified from StreetKings by 919DESIGN & Envi-Scripts (Apache-2.0). See NOTICE.
if VFConfig.DisablePauseMenu then return end

RegisterNetEvent('vice_freeroam:pausemenu:exitGame', function()
    local src = source
    DropPlayer(src, 'Thank you for playing Vice Freeroam!')
end)