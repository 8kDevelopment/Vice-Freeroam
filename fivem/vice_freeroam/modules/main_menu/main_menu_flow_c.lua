-- Vice Freeroam: modified from StreetKings by 919DESIGN & Envi-Scripts (Apache-2.0). See NOTICE.
VFMainMenu = VFMainMenu or {}

local isTransitioning = false

---@param slotIndex integer
---@param isNew boolean
---@param saveId string|nil
---@param saveName string|nil
---@return table
function VFMainMenu.pickSave(slotIndex, isNew, saveId, saveName)
    if isTransitioning then
        return { ok = false, error = 'already_transitioning' }
    end

    local result = lib.callback.await('vice_freeroam:saves:select', false, slotIndex, isNew, saveId, saveName)
    if not result or not result.ok then
        return { ok = false, error = result and result.error or nil }
    end

    isTransitioning = true

    CreateThread(function()
        DoScreenFadeOut(500)
        Wait(500)

        local document = lib.callback.await('vice_freeroam:saves:loadActive', false)
        if not document or not document.ok then
            isTransitioning = false
            DoScreenFadeIn(500)
            VFC.SetGameState(GameState.MAIN_MENU)
            return
        end

        local garage = document.document.garage

        if garage.activeVehicleId == '' and next(garage.vehicles) == nil then
            isTransitioning = false
            VFC.SetGameState(GameState.INITIATION)
        else
            isTransitioning = false
            VFGarage.enterFromMenu()
        end
    end)

    return { ok = true, saveId = result.saveId }
end

---@return table
function VFMainMenu.requestSaves()
    local data = lib.callback.await('vice_freeroam:saves:list', false)
    if not data or not data.ok then
        return {
            ok = false,
            error = data and data.error or nil,
            slots = VFSaves.emptySlots(),
            slotsVersion = VFSaves.SLOTS_VERSION,
            saveSlotCount = VFSaves.SLOT_COUNT,
        }
    end

    return {
        ok = true,
        slots = data.slots,
        slotsVersion = data.slotsVersion,
        saveSlotCount = VFSaves.SLOT_COUNT,
    }
end

---@return table
function VFMainMenu.requestLastPlayed()
    local data = lib.callback.await('vice_freeroam:saves:getLastPlayed', false)
    if not data or not data.ok then
        return {
            ok = false,
            error = data and data.error or nil,
        }
    end

    return {
        ok = true,
        save = data.save,
    }
end

---@param slotIndex integer
---@param saveId string
---@return table
function VFMainMenu.deleteSave(slotIndex, saveId)
    local result = lib.callback.await('vice_freeroam:saves:delete', false, slotIndex, saveId)
    if not result or not result.ok then
        return { ok = false, error = result and result.error or nil }
    end
    return { ok = true }
end