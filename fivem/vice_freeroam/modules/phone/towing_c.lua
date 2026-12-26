-- Vice Freeroam: modified from StreetKings by 919DESIGN & Envi-Scripts (Apache-2.0). See NOTICE.
---@param result table
local function notifyGarageTowFailure(result)
    if result.reason == 'insufficient_funds' then
        VFNotify({ type = 'error', title = 'Need More Cash' })
        return
    end

    VFNotify({ type = 'error', title = 'Tow Failed' })
end

RegisterNUICallback('phone:towing:lastGarage', function(_, cb)
    local gs = VFC.GetGameState()
    if gs ~= GameState.FREEROAM and gs ~= GameState.MISSION then
        cb({ ok = false, reason = 'invalid_state' })
        return
    end

    local result = lib.callback.await('vice_freeroam:garage:requestTowToLastGarage', false, VFGarage.getDefaultId())
    cb(result)

    if not result.ok then
        notifyGarageTowFailure(result)
        return
    end

    if not VFGarage.getLocationById(result.garageId) then
        VFNotify({ type = 'error', title = 'Garage Unavailable' })
        return
    end

    if VFPhone.isOpen() then
        VFPhone.close()
    end

    if not VFGarage.enterById(result.garageId, false) then
        VFNotify({ type = 'error', title = 'Garage Unavailable' })
        return
    end
end)

RegisterNUICallback('phone:towing:recover', function(_, cb)
    local gs = VFC.GetGameState()
    if gs ~= GameState.FREEROAM and gs ~= GameState.MISSION then
        cb({ ok = false, reason = 'invalid_state' })
        return
    end

    local ped = PlayerPedId()
    local pos = GetEntityCoords(ped)
    local found, roadPos, roadHeading = GetClosestVehicleNodeWithHeading(pos.x, pos.y, pos.z, 0, 3.0, 0)
    if not found then
        cb({ ok = false, reason = 'no_road' })
        VFNotify({ type = 'error', title = 'No Road Found' })
        return
    end

    local vehicle = GetVehiclePedIsIn(ped, false)

    cb({ ok = true })
    if VFPhone.isOpen() then
        VFPhone.close()
    end

    CreateThread(function()
        Wait(250)
        VFC.Warp(roadPos, roadHeading)
        if vehicle ~= 0 and DoesEntityExist(vehicle) then
            SetVehicleOnGroundProperly(vehicle)
        end
    end)
end)