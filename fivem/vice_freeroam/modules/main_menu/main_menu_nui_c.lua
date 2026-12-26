-- Vice Freeroam: modified from StreetKings by 919DESIGN & Envi-Scripts (Apache-2.0). See NOTICE.
VFMainMenu = VFMainMenu or {}

local MAIN_MENU_RESOURCE_VERSION = GetResourceMetadata(GetCurrentResourceName(), 'version', 0)

local menuNuiOpen = false
local nuiReady    = false
local controllerModeEnabled = false
local controllerTracker = VFControllerFriendly.newTracker()

---@param nextEnabled boolean
local function setControllerModeEnabled(nextEnabled)
    nextEnabled = nextEnabled == true
    if controllerModeEnabled == nextEnabled then
        return
    end

    controllerModeEnabled = nextEnabled
    SendNUIMessage({
        type = 'mainMenu:controllerMode',
        enabled = nextEnabled,
    })
end

---@return nil
function VFMainMenu.open()
    if menuNuiOpen then
        return
    end

    menuNuiOpen = true
    VFControllerFriendly.resetTracker(controllerTracker)
    setControllerModeEnabled(false)
    SetNuiFocus(true, true)
    SendNUIMessage({
        action = 'vice_freeroam:mainMenu',
        visible = true,
        version = MAIN_MENU_RESOURCE_VERSION,
        saveSlotCount = VFSaves.SLOT_COUNT,
        slotsVersion = VFSaves.SLOTS_VERSION,
    })
end

---@return nil
function VFMainMenu.close()
    if not menuNuiOpen then
        return
    end

    menuNuiOpen = false
    VFControllerFriendly.resetTracker(controllerTracker)
    setControllerModeEnabled(false)
    SetNuiFocus(false, false)
    SendNUIMessage({
        action = 'vice_freeroam:mainMenu',
        visible = false,
    })
end

RegisterNUICallback('mainMenuReady', function(_, cb)
    nuiReady = true
    cb({ ok = true })
end)

---@return nil
function VFMainMenu.waitForNui()
    while not nuiReady do Wait(50) end
end

RegisterNUICallback('mainMenuRequestSaves', function(_, cb)
    cb(VFMainMenu.requestSaves())
end)

RegisterNUICallback('mainMenuRequestLastPlayed', function(_, cb)
    cb(VFMainMenu.requestLastPlayed())
end)

RegisterNUICallback('mainMenuSavePick', function(data, cb)
    if type(data) ~= 'table' then
        cb({ ok = false })
        return
    end

    cb(VFMainMenu.pickSave(data.slotIndex, data.isNew, data.saveId, data.saveName))
end)

RegisterNUICallback('mainMenuSaveDelete', function(data, cb)
    if type(data) ~= 'table' then
        cb({ ok = false })
        return
    end

    cb(VFMainMenu.deleteSave(data.slotIndex, data.saveId))
end)

RegisterNUICallback('mainMenuCustomizeAvatar', function(_, cb)
    cb({ ok = true })
    VFAvatar.enterFromMainMenu()
end)

CreateThread(function()
    while true do
        if menuNuiOpen then
            local controllerState = VFControllerFriendly.poll(controllerTracker)
            setControllerModeEnabled(controllerState.controllerEnabled)

            if controllerState.controllerEnabled then
                for _, action in ipairs(controllerState.pressedActions) do
                    SendNUIMessage({
                        type = 'mainMenu:controllerInput',
                        action = action,
                    })
                end

                if controllerState.hasAnalogInput then
                    SendNUIMessage({
                        type = 'mainMenu:controllerAnalog',
                        lookX = controllerState.lookX,
                        lookY = controllerState.lookY,
                    })
                end
            end

            Wait(0)
        else
            Wait(100)
        end
    end
end)