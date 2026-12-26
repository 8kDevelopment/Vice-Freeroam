-- Vice Freeroam: modified from StreetKings by 919DESIGN & Envi-Scripts (Apache-2.0). See NOTICE.
if VFConfig.DisableSpeedometer then return end

lib.callback.register('vice_freeroam:speedo:loadOdometer', function(source)
    local document = VFSaves.getDocument(source)
    if not document then return 0.0 end

    local vehicleId = document.garage.activeVehicleId
    if not vehicleId or vehicleId == '' then return 0.0 end

    local entry = document.garage.vehicles[vehicleId]
    if not entry then return 0.0 end

    return entry.data.odometer or 0.0
end)

RegisterNetEvent('vice_freeroam:speedo:saveOdometer', function(odometer)
    local src      = source
    local document = VFSaves.getDocument(src)
    if not document then return end

    local vehicleId = document.garage.activeVehicleId
    if not vehicleId or vehicleId == '' then return end

    local entry = document.garage.vehicles[vehicleId]
    if not entry then return end

    entry.data.odometer = odometer
    VFSaves.write(src, 'garage.vehicles.' .. vehicleId .. '.data', entry.data)
end)