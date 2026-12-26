-- Vice Freeroam: modified from StreetKings by 919DESIGN & Envi-Scripts (Apache-2.0). See NOTICE.
---@class VFInputModule
VFInput = {}

local PAD_INDICES = { 0, 1, 2 }
local KEYBOARD_INTERACT_CONTROL = 38
local CONTROLLER_INTERACT_CONTROL = 70
local KEYBOARD_INTERACT_LABEL = 'E'
local CONTROLLER_INTERACT_LABEL = 'A'

---@return integer
function VFInput.getActivePadIndex()
    local bestPad = PAD_INDICES[1]
    local bestTime = GetTimeSinceLastInput(bestPad)

    for i = 2, #PAD_INDICES do
        local padIndex = PAD_INDICES[i]
        local inputAge = GetTimeSinceLastInput(padIndex)
        if inputAge < bestTime then
            bestPad = padIndex
            bestTime = inputAge
        end
    end

    return bestPad
end

---@param padIndex integer|nil
---@return integer
function VFInput.getTimeSinceLastInput(padIndex)
    return GetTimeSinceLastInput(padIndex or VFInput.getActivePadIndex())
end

---@param padIndex integer|nil
---@return boolean
function VFInput.isUsingKeyboard(padIndex)
    return IsUsingKeyboard(padIndex or VFInput.getActivePadIndex())
end

---@param timeoutMs integer
---@param padIndex integer|nil
---@return boolean
function VFInput.hasRecentPadInput(timeoutMs, padIndex)
    local resolvedPadIndex = padIndex or VFInput.getActivePadIndex()
    if VFInput.isUsingKeyboard(resolvedPadIndex) then
        return false
    end

    return VFInput.getTimeSinceLastInput(resolvedPadIndex) <= timeoutMs
end

---@param padIndex integer|nil
---@return integer
function VFInput.getInteractControl(padIndex)
    if VFInput.isUsingKeyboard(padIndex) then
        return KEYBOARD_INTERACT_CONTROL
    end

    return CONTROLLER_INTERACT_CONTROL
end

---@param padIndex integer|nil
---@return string
function VFInput.getInteractLabel(padIndex)
    if VFInput.isUsingKeyboard(padIndex) then
        return KEYBOARD_INTERACT_LABEL
    end

    return CONTROLLER_INTERACT_LABEL
end

---@return boolean
function VFInput.isInteractJustReleased()
    local padIndex = VFInput.getActivePadIndex()
    local control = VFInput.getInteractControl(padIndex)
    return IsControlJustReleased(padIndex, control)
        or IsDisabledControlJustReleased(padIndex, control)
end