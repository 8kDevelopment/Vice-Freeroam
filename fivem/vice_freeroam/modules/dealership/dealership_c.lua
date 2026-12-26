-- Vice Freeroam: modified from StreetKings by 919DESIGN & Envi-Scripts (Apache-2.0). See NOTICE.
VFDealership = {}

---@return string[]
local function getClassOrder()
    return assert(VFDealershipConfig and VFDealershipConfig.CLASS_ORDER, 'vice_freeroam: missing dealership class order config')
end

---@return table
local function getDealerTypes()
    return assert(VFDealershipConfig and VFDealershipConfig.DEALER_TYPES, 'vice_freeroam: missing dealership types config')
end

---@return table
local function getDealershipLocations()
    return assert(VFDealershipConfig and VFDealershipConfig.LOCATIONS, 'vice_freeroam: missing dealership locations config')
end

---@class VFDealershipLocation
---@field id string
---@field dealerType string
---@field coords vector3
---@field displayCoords vector3
---@field displayHeading number
---@field exitHeading number
---@field name string

---@class VFDealershipVehicleEntry
---@field model string
---@field name string
---@field brand string
---@field price integer
---@field class string
---@field customizability integer

-- Display config ------------------------------------------------------------

local CAM_DIST_DEFAULT    = 5.25
local CAM_DIST_MIN        = 2.75
local CAM_DIST_MAX        = 8.5
local CAM_ANGLE_H_DEFAULT = 160.0
local CAM_ANGLE_V_DEFAULT = 12.0
local CAMERA_ROTATE_SPEED = 2.5
local CAMERA_ZOOM_SPEED   = 0.12
local DEALERSHIP_BLIP_CATEGORY = 21
local dealershipBlipCategoryRegistered = false

-- State ---------------------------------------------------------------------

local activePoints          = {}
local dealershipWaypoints   = {}
local discoveredDealers     = {}
local blips                 = {}

local pendingLocation    = nil
local dealerVehicle      = nil
local dealerCam          = nil
local camDist            = CAM_DIST_DEFAULT
local camAngleH          = CAM_ANGLE_H_DEFAULT
local camAngleV          = CAM_ANGLE_V_DEFAULT
local customizabilityByModel = {}
local dealershipControllerModeEnabled = false
local dealershipControllerTracker = VFControllerFriendly.newTracker()

-- Helpers -------------------------------------------------------------------

---@param dealerId string
---@return boolean
local function isDiscovered(dealerId)
    for _, id in ipairs(discoveredDealers) do
        if id == dealerId then return true end
    end
    return false
end

local function registerDealershipBlipCategory()
    if dealershipBlipCategoryRegistered then return end
    dealershipBlipCategoryRegistered = true
    AddTextEntry(('BLIP_CAT_%d'):format(DEALERSHIP_BLIP_CATEGORY), 'Dealerships')
end

---@param location table
---@return integer
local function addBlip(location)
    registerDealershipBlipCategory()
    local blip = AddBlipForCoord(location.coords.x, location.coords.y, location.coords.z)
    SetBlipSprite(blip, 811)
    SetBlipColour(blip, 5)
    SetBlipScale(blip, 1.2)
    SetBlipAsShortRange(blip, false)
    SetBlipCategory(blip, DEALERSHIP_BLIP_CATEGORY)
    BeginTextCommandSetBlipName('STRING')
    AddTextComponentString(location.name)
    EndTextCommandSetBlipName(blip)
    return blip
end

local function updateDealerCamera()
    if not dealerCam or not dealerVehicle or not DoesEntityExist(dealerVehicle) then return end
    local pos  = GetEntityCoords(dealerVehicle)
    local radH = math.rad(camAngleH)
    local radV = math.rad(camAngleV)
    local cx   = pos.x + camDist * math.cos(radV) * math.sin(radH)
    local cy   = pos.y - camDist * math.cos(radV) * math.cos(radH)
    local cz   = pos.z + 1.2 + camDist * math.sin(radV)
    SetCamCoord(dealerCam, cx, cy, cz)
    PointCamAtCoord(dealerCam, pos.x, pos.y, pos.z + 0.8)
end

---@param controllerState VFControllerFriendlyPollResult
local function applyDealershipControllerCameraInput(controllerState)
    if math.abs(controllerState.lookX) >= dealershipControllerTracker.analogDeadzone then
        camAngleH = (camAngleH + controllerState.lookX * CAMERA_ROTATE_SPEED) % 360
    end
    if math.abs(controllerState.lookY) >= dealershipControllerTracker.analogDeadzone then
        camAngleV = math.max(-20.0, math.min(40.0, camAngleV + controllerState.lookY * CAMERA_ROTATE_SPEED))
    end

    local zoomDelta = (controllerState.triggerLeft - controllerState.triggerRight) * CAMERA_ZOOM_SPEED
    if math.abs(zoomDelta) >= 0.001 then
        camDist = math.max(CAM_DIST_MIN, math.min(CAM_DIST_MAX, camDist + zoomDelta))
    end
end

---@param enabled boolean
local function setDealershipControllerModeEnabled(enabled)
    if dealershipControllerModeEnabled == enabled then return end
    dealershipControllerModeEnabled = enabled
    SendNUIMessage({
        type = 'dealership:controllerMode',
        enabled = enabled,
    })
end

---@param modelName string
---@param coords vector3
---@param heading number
---@return integer
local function spawnDisplayVehicle(modelName, coords, heading)
    local model = VF.LoadModel(modelName)
    if not model then return 0 end
    local veh = CreateVehicle(model, coords.x, coords.y, coords.z, heading, false, false)
    SetVehicleModKit(veh, 0)
    SetVehicleDirtLevel(veh, 0.0)
    SetVehicleRadioEnabled(veh, false)
    SetVehRadioStation(veh, 'OFF')
    return veh
end

---@param visualOptionCount integer
---@return integer
local function getCustomizabilityStars(visualOptionCount)
    if visualOptionCount >= 150 then
        return 5
    end
    if visualOptionCount >= 120 then
        return 4
    end
    if visualOptionCount >= 80 then
        return 3
    end
    if visualOptionCount >= 50 then
        return 2
    end
    return 1
end

---@param modelName string
---@param coords vector3
---@param heading number
---@return integer
local function getVehicleCustomizability(modelName, coords, heading)
    if customizabilityByModel[modelName] then return customizabilityByModel[modelName] end

    local vehicle = spawnDisplayVehicle(modelName, coords, heading)
    local visualOptionCount = 0

    for modType = 0, 49 do
        if VFShopShared.isVisualModType(modType) then
            local optionCount = VFShopShared.getVehicleModOptionCount(vehicle, modType)
            if optionCount > 0 then
                visualOptionCount = visualOptionCount + optionCount
            end
        end
    end

    DeleteEntity(vehicle)
    VF.UnloadModel(modelName)

    local stars = getCustomizabilityStars(visualOptionCount)
    customizabilityByModel[modelName] = stars
    return stars
end

---@param dealerType string
---@param displayCoords vector3
---@param displayHeading number
---@return VFDealershipVehicleEntry[]
local function getSortedVehicles(dealerType, displayCoords, displayHeading)
    local all = VFGameVehicles[dealerType]
    local sorted = {}
    for _, cls in ipairs(getClassOrder()) do
        for _, v in ipairs(all) do
            if v.class == cls then
                ---@type { name: string, brand: string }
                local sharedVehicle = assert(VFVehicles[v.model], ('vice_freeroam: missing shared vehicle metadata for %s'):format(v.model))
                sorted[#sorted + 1] = {
                    model = v.model,
                    name = sharedVehicle.name,
                    brand = sharedVehicle.brand,
                    price = v.price,
                    class = v.class,
                    customizability = getVehicleCustomizability(v.model, displayCoords, displayHeading),
                }
            end
        end
    end
    return sorted
end

-- Public helpers ------------------------------------------------------------

---@param stateId string
---@return boolean
function VFDealership.isDealershipState(stateId)
    return stateId == GameState.DEALERSHIP
end

-- Enter dealership ----------------------------------------------------------

---@param location VFDealershipLocation
function VFDealership.enter(location)
    if VFPolice.hasWantedLevel() then
        VFPolice.notifyAccessBlockedByWantedLevel()
        return
    end

    local vehicle = VFFreeroam.getActiveVehicle()
    local vpos    = GetEntityCoords(vehicle)
    VFFreeroam.setReturnPosition(vector4(vpos.x, vpos.y, vpos.z, location.exitHeading))

    pendingLocation = location
    SendNUIMessage({ type = 'prompt:hide' })
    VFC.SetGameState(GameState.DEALERSHIP)
end

-- Game state ----------------------------------------------------------------

VFC.RegisterGameState(GameState.DEALERSHIP, {
    onEnter = function()
        CreateThread(function()
            DoScreenFadeOut(0)

            local location = assert(pendingLocation, 'vice_freeroam: missing dealership location')
            local ped      = PlayerPedId()
            SetEntityCoords(ped, location.displayCoords.x, location.displayCoords.y, location.displayCoords.z, false, false, false, false)

            local vehicles = getSortedVehicles(location.dealerType, location.displayCoords, location.displayHeading)
            local first    = assert(vehicles[1], ('vice_freeroam: no dealership vehicles for %s'):format(location.dealerType))

            dealerVehicle = spawnDisplayVehicle(first.model, location.displayCoords, location.displayHeading)

            TaskWarpPedIntoVehicle(ped, dealerVehicle, -1)
            while not IsPedInVehicle(ped, dealerVehicle, false) do Wait(0) end

            camDist = CAM_DIST_DEFAULT
            camAngleH = CAM_ANGLE_H_DEFAULT
            camAngleV = CAM_ANGLE_V_DEFAULT

            dealerCam = CreateCam('DEFAULT_SCRIPTED_CAMERA', true)
            updateDealerCamera()
            SetCamActive(dealerCam, true)
            RenderScriptCams(true, false, 0, true, true)

            local dealershipState = lib.callback.await('vice_freeroam:dealership:getState', false)

            local config  = assert(getDealerTypes()[location.dealerType], ('vice_freeroam: missing dealership config for %s'):format(location.dealerType))

            SetEntityVisible(ped, false, false)
            DisplayHud(false)
            DisplayRadar(false)
            VFSpeedo.setEnabled(false)
            VFSoundtrack.setBlocked(true)
            VFControllerFriendly.resetTracker(dealershipControllerTracker)
            setDealershipControllerModeEnabled(false)

            SetNuiFocus(true, true)
            SendNUIMessage({
                type       = 'dealership:open',
                dealerType = location.dealerType,
                label      = config.label,
                vehicles   = vehicles,
                balance    = dealershipState.balance,
                playerLevel = dealershipState.playerLevel,
                ownedModels = dealershipState.ownedModels,
            })

            SetVehicleRadioEnabled(dealerVehicle, false)
            SetVehRadioStation(dealerVehicle, 'OFF')
            DoScreenFadeIn(500)
        end)
    end,

    onTick = function()
        DisableAllControlActions(0)
        DisableAllControlActions(1)
        DisableAllControlActions(2)

        local controllerState = VFControllerFriendly.poll(dealershipControllerTracker)
        setDealershipControllerModeEnabled(controllerState.controllerEnabled)

        if controllerState.controllerEnabled then
            applyDealershipControllerCameraInput(controllerState)

            for _, action in ipairs(controllerState.pressedActions) do
                SendNUIMessage({
                    type = 'dealership:controllerInput',
                    action = action,
                })
            end

        end

        updateDealerCamera()
    end,

    onExit = function()
        local ped = PlayerPedId()
        SetEntityVisible(ped, true, false)
        DisplayHud(true)
        DisplayRadar(true)
        VFSpeedo.setEnabled(true)
        VFSoundtrack.setBlocked(false)
        VFControllerFriendly.resetTracker(dealershipControllerTracker)
        setDealershipControllerModeEnabled(false)

        SetNuiFocus(false, false)
        SendNUIMessage({ type = 'dealership:close' })

        if dealerCam then
            DestroyCam(dealerCam, false)
            dealerCam = nil
        end
        RenderScriptCams(false, false, 0, true, true)

        if dealerVehicle and DoesEntityExist(dealerVehicle) then
            FreezeEntityPosition(ped, true)
            DeleteEntity(dealerVehicle)
            dealerVehicle = nil
        end

        pendingLocation = nil
    end,

    tickWait = 0,
})

-- Discovery & points setup --------------------------------------------------

---@param location VFDealershipLocation
local function setupLocationPoints(location)
    local discovered = isDiscovered(location.id)
    local wpId = VFWaypoint.Create({
        coords       = location.coords,
        text         = discovered and location.name or '???',
        color        = discovered and '#ffd200' or '#888888',
        icon         = discovered and 'car' or 'question',
        showDist     = true,
        groundBeam   = true,
        maxRender    = 250.0,
        interactable = discovered,
    })
    dealershipWaypoints[#dealershipWaypoints + 1] = wpId

    local discoveryPoint = lib.points.new({
        coords   = location.coords,
        distance = 40.0,

        onEnter = function()
            if not isDiscovered(location.id) then
                discoveredDealers[#discoveredDealers + 1] = location.id
                blips[location.id] = addBlip(location)
                VFWaypoint.Update(wpId, {
                    text = location.name,
                    color = '#ffd200',
                    icon = 'car',
                    interactable = true,
                })
                lib.callback.await('vice_freeroam:dealership:discover', false, location.id)
                VFNotify({ type = 'success', title = location.name .. ' Discovered!' })
            end
        end,
    })

    local promptKey = nil
    local innerPoint = lib.points.new({
        coords   = location.coords,
        distance = 5.0,

        onEnter = function()
            promptKey = VFInput.getInteractLabel()
            SendNUIMessage({ type = 'prompt:show', key = promptKey, text = 'Enter ' .. location.name })
        end,

        onExit = function()
            promptKey = nil
            SendNUIMessage({ type = 'prompt:hide' })
        end,

        nearby = function()
            local nextPromptKey = VFInput.getInteractLabel()
            if nextPromptKey ~= promptKey then
                promptKey = nextPromptKey
                SendNUIMessage({ type = 'prompt:show', key = promptKey, text = 'Enter ' .. location.name })
            end
            if VFInput.isInteractJustReleased() then
                VFDealership.enter(location)
            end
        end,
    })

    activePoints[#activePoints + 1] = discoveryPoint
    activePoints[#activePoints + 1] = innerPoint
end

-- Freeroam lifecycle --------------------------------------------------------

AddEventHandler('vice_freeroam:dealership:freeroamEnter', function()
    for _, point in ipairs(activePoints) do point:remove() end
    activePoints = {}
    for _, blip in pairs(blips) do RemoveBlip(blip) end
    blips = {}

    discoveredDealers = lib.callback.await('vice_freeroam:dealership:loadDiscovered', false)

    for _, location in ipairs(getDealershipLocations()) do
        if isDiscovered(location.id) then
            blips[location.id] = addBlip(location)
        end
        setupLocationPoints(location)
    end
end)

AddEventHandler('vice_freeroam:dealership:freeroamExit', function()
    for _, point in ipairs(activePoints) do
        point:remove()
    end
    activePoints = {}

    for _, blip in pairs(blips) do
        RemoveBlip(blip)
    end
    blips = {}

    for _, wpId in ipairs(dealershipWaypoints) do
        VFWaypoint.Remove(wpId)
    end
    dealershipWaypoints = {}

    SendNUIMessage({ type = 'prompt:hide' })
end)

-- NUI callbacks -------------------------------------------------------------

RegisterNUICallback('dealership:cameraRotate', function(data, cb)
    camAngleH = (camAngleH - data.dx * 0.3) % 360
    camAngleV = math.max(-20.0, math.min(40.0, camAngleV + data.dy * 0.3))
    cb({})
end)

RegisterNUICallback('dealership:previewVehicle', function(data, cb)
    if not dealerVehicle or not DoesEntityExist(dealerVehicle) then cb({}); return end

    local location = assert(pendingLocation, 'vice_freeroam: missing dealership preview location')
    local ped      = PlayerPedId()

    CreateThread(function()
        FreezeEntityPosition(ped, true)
        DeleteEntity(dealerVehicle)

        dealerVehicle = spawnDisplayVehicle(data.model, location.displayCoords, location.displayHeading)
        TaskWarpPedIntoVehicle(ped, dealerVehicle, -1)
        while not IsPedInVehicle(ped, dealerVehicle, false) do Wait(0) end
        FreezeEntityPosition(ped, false)
    end)

    cb({})
end)

RegisterNUICallback('dealership:purchase', function(data, cb)
    local result = lib.callback.await('vice_freeroam:dealership:purchase', false, data.model, data.name, data.price)
    cb(result)
end)

RegisterNUICallback('dealership:exit', function(_, cb)
    cb({})
    VFC.SetGameState(GameState.FREEROAM)
end)