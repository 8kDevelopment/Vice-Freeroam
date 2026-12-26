-- Vice Freeroam: modified from StreetKings by 919DESIGN & Envi-Scripts (Apache-2.0). See NOTICE.
local CONFIG = {
    slideDirection = 'bottom', -- 'bottom' | 'left' | 'right'
}

local INPUT_PHONE_OPEN = 27
local INPUT_PHONE_OPEN_DPAD_UP = 172

local isOpen = false
local controllerModeEnabled = false
local controllerTracker = VFControllerFriendly.newTracker()

local PHONE_OPENABLE_GAME_STATES = {
    [GameState.FREEROAM] = true,
    [GameState.EVENT] = true,
    [GameState.MULTIPLAYER_LOBBY] = true,
    [GameState.MULTIPLAYER_EVENT] = true,
    [GameState.MISSION] = true,
    [GameState.PROPERTY] = true,
}

---@param gameState string
---@return boolean
local function canOpenPhoneFromController(gameState)
    if IsPauseMenuActive() then
        return false
    end
    return PHONE_OPENABLE_GAME_STATES[gameState] == true
end

VFPhone = {}

---@return boolean
function VFPhone.isOpen()
    return isOpen
end

---@param payload table|nil
function VFPhone.open(payload)
    if isOpen then return end
    isOpen = true
    payload = payload or {}
    local openedWithController = payload.controller == true
    VFControllerFriendly.resetTracker(controllerTracker)
    if openedWithController then
        controllerTracker.lastPadInputAt = GetGameTimer()
    end
    controllerModeEnabled = openedWithController
    payload.type = 'phone:open'
    payload.slideDirection = CONFIG.slideDirection
    SendNUIMessage(payload)
    SetNuiFocus(true, true)
end

function VFPhone.close()
    if not isOpen then return end
    isOpen = false
    controllerModeEnabled = false
    VFControllerFriendly.resetTracker(controllerTracker)
    SendNUIMessage({ type = 'phone:close' })
    SetNuiFocus(false, false)
end

---@param payload table|nil
function VFPhone.toggle(payload)
    if isOpen then
        VFPhone.close()
    else
        VFPhone.open(payload)
    end
end

---@param nextEnabled boolean
local function setControllerModeEnabled(nextEnabled)
    nextEnabled = nextEnabled == true
    if controllerModeEnabled == nextEnabled then
        return
    end

    controllerModeEnabled = nextEnabled
    SendNUIMessage({
        type = 'phone:controllerMode',
        enabled = nextEnabled,
    })
end

---@param controller boolean
local function togglePhoneForCurrentState(controller)
    local payload = controller and { controller = true } or nil
    local gameState = VFC.GetGameState()
    if gameState == GameState.FREEROAM or gameState == GameState.PROPERTY then
        VFPhone.toggle(payload)
        return
    end

    if gameState == GameState.MULTIPLAYER_LOBBY then
        local lobbyPhoneState = VFMultiplayer.getLobbyPhoneState()
        if lobbyPhoneState then
            payload = payload or {}
            payload.mode = 'event'
            payload.eventPhone = lobbyPhoneState
            VFPhone.toggle(payload)
            return
        end
    end

    if gameState == GameState.EVENT then
        local eventPhoneState = VFEvents.getPhoneState()
        if not eventPhoneState then return end
        payload = payload or {}
        payload.mode = 'event'
        payload.eventPhone = eventPhoneState
        VFPhone.toggle(payload)
        return
    end

    if gameState == GameState.MULTIPLAYER_EVENT and VFMultiplayer and VFMultiplayer.getPhoneState then
        local eventPhoneState = VFMultiplayer.getPhoneState()
        if not eventPhoneState then return end
        payload = payload or {}
        payload.mode = 'event'
        payload.eventPhone = eventPhoneState
        VFPhone.toggle(payload)
    end

    if gameState == GameState.MISSION then
        payload = payload or {}
        payload.mode = 'mission'
        payload.missionPhone = VFMissionsClient.getPhoneState and VFMissionsClient.getPhoneState() or nil
        VFPhone.toggle(payload)
    end
end

exports('IsPhoneOpen', VFPhone.isOpen)
exports('OpenPhone', VFPhone.open)
exports('ClosePhone', VFPhone.close)

RegisterNUICallback('phone:close', function(_, cb)
    VFPhone.close()
    cb({})
end)

AddEventHandler('vice_freeroam:phone:toggle', function()
    togglePhoneForCurrentState(false)
end)

CreateThread(function()
    while true do
        if isOpen then
            DisableAllControlActions(0)
            DisableAllControlActions(1)
            DisableAllControlActions(2)

            local controllerState = VFControllerFriendly.poll(controllerTracker)
            setControllerModeEnabled(controllerState.controllerEnabled)

            if controllerState.controllerEnabled then
                for _, action in ipairs(controllerState.pressedActions) do
                    SendNUIMessage({
                        type = 'phone:controllerInput',
                        action = action,
                    })
                end

                if controllerState.hasAnalogInput then
                    SendNUIMessage({
                        type = 'phone:controllerAnalog',
                        lookX = controllerState.lookX,
                        lookY = controllerState.lookY,
                    })
                end
            end

            Wait(0)
        else
            local gameState = VFC.GetGameState()
            local padIndex = VFInput.getActivePadIndex()
            setControllerModeEnabled(VFControllerFriendly.hasRecentInput(controllerTracker, padIndex))
            local canOpenPhone = canOpenPhoneFromController(gameState)
            if canOpenPhone
                and not VFInput.isUsingKeyboard(padIndex)
                and (
                    IsControlJustPressed(padIndex, INPUT_PHONE_OPEN)
                    or IsControlJustPressed(padIndex, INPUT_PHONE_OPEN_DPAD_UP)
                )
            then
                togglePhoneForCurrentState(true)
                Wait(200)
            else
                Wait(canOpenPhone and 0 or 100)
            end
        end
    end
end)