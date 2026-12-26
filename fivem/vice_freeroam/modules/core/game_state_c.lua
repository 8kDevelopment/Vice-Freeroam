-- Vice Freeroam: modified from StreetKings by 919DESIGN & Envi-Scripts (Apache-2.0). See NOTICE.
---@class GameStateDefinition
---@field onEnter fun(prevState: string|nil)|nil
---@field onExit fun(nextState: string)|nil
---@field onTick fun()|nil
---@field tickWait integer|nil wait ms after each onTick; default 0

--- Client framework table (short global `VFC`)
VFC = VFC or {}

local definitions = {}
local currentState = nil
local tickGeneration = 0

---@param id string
---@param def GameStateDefinition
function VFC.RegisterGameState(id, def)
    definitions[id] = def
end

---@return string|nil
function VFC.GetGameState()
    return currentState
end

---@param id string
function VFC.SetGameState(id)
    local def = definitions[id]
    if not def then
        error(('vice_freeroam: unknown game state %q'):format(id))
    end

    local prev = currentState
    local transition = lib.callback.await('vice_freeroam:core:requestStateTransition', false, prev, id)
    if not transition or transition.ok ~= true or type(transition.token) ~= 'string' then
        return false
    end

    TriggerServerEvent('vice_freeroam:core:stateTransitionWill', transition.token)
    if prev and definitions[prev] and definitions[prev].onExit then
        definitions[prev].onExit(id)
    end

    currentState = id
    TriggerServerEvent('vice_freeroam:core:stateTransitionDid', transition.token)
    tickGeneration = tickGeneration + 1
    local myGen = tickGeneration

    if def.onEnter then
        def.onEnter(prev)
    end

    if def.onTick then
        local tickWait = def.tickWait
        if tickWait == nil then
            tickWait = 0
        end
        CreateThread(function()
            while currentState == id and myGen == tickGeneration do
                def.onTick()
                Wait(tickWait)
            end
        end)
    end

    return true
end

exports('GetGameState', VFC.GetGameState)
exports('SetGameState', VFC.SetGameState)
exports('RegisterGameState', VFC.RegisterGameState)