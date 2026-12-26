-- Vice Freeroam: modified from StreetKings by 919DESIGN & Envi-Scripts (Apache-2.0). See NOTICE.
VFInitiation = VFInitiation or {}

VFInitiation.isConfirming = false
local confirmingModel = nil

---@return nil
function VFInitiation.open()
    SetNuiFocus(true, true)
    SendNUIMessage({
        action  = 'vice_freeroam:initiation',
        visible = true,
    })
end

---@return nil
function VFInitiation.close()
    SetNuiFocus(false, false)
    SendNUIMessage({
        action  = 'vice_freeroam:initiation',
        visible = false,
    })
    confirmingModel = nil
end

local function beginConfirm()
    local idx = VFInitiation.hoveredIndex
    if not idx then return false end
    SendNUIMessage({
        action      = 'vice_freeroam:initiation',
        showConfirm = true,
    })
    confirmingModel           = idx
    VFInitiation.isConfirming = true
    VFInitiation.hoveredIndex = nil
    return true
end

RegisterNUICallback('initiationVehicleClick', function(_, cb)
    cb({ ok = beginConfirm() })
end)

AddEventHandler('vice_freeroam:initiation:controllerSelect', function()
    beginConfirm()
end)

RegisterNUICallback('initiationConfirm', function(data, cb)
    cb({ ok = true })

    if not data.confirmed then
        confirmingModel           = nil
        VFInitiation.isConfirming = false
        SendNUIMessage({
            action      = 'vice_freeroam:initiation',
            showConfirm = false,
        })
        VFInitiation.resetHover()
        return
    end

    if not confirmingModel then return end

    local starterVehicle = VFInitiation.STARTER_VEHICLES[confirmingModel]
    local modelName = starterVehicle.model
    local starterColors = VFInitiation.getStarterVehicleColors(confirmingModel)

    local result = lib.callback.await('vice_freeroam:initiation:selectStarterVehicle', false, modelName, starterColors)
    if result and result.ok then
        VFC.SetGameState(GameState.TUTORIAL)
        return
    end

    confirmingModel = nil
    VFInitiation.isConfirming = false
    SendNUIMessage({
        action = 'vice_freeroam:initiation',
        showConfirm = false,
    })
    VFInitiation.resetHover()
end)