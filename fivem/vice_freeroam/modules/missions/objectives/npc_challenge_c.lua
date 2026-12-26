-- Vice Freeroam: modified from StreetKings by 919DESIGN & Envi-Scripts (Apache-2.0). See NOTICE.
-- Objective: npcChallenge (advance on any win/lose result from street challenge)
VFObjectives = VFObjectives or {}

local handler = {}

local activeListener = nil

local function removeListener()
    if activeListener then
        RemoveEventHandler(activeListener)
        activeListener = nil
    end
end

function handler.start(ctx)
    local hint = (ctx and ctx.objective and ctx.objective.label)
        or 'Burnout next to a racer to challenge them'

    SendNUIMessage({ type = 'missions:objectiveHint', text = hint })

    removeListener()
    activeListener = AddEventHandler('vice_freeroam:npcchallenge:finished', function(_payload)
        removeListener()
        SendNUIMessage({ type = 'missions:objectiveHint', text = nil })
        -- Server-side advance is driven by vice_freeroam:server:recordNpcRace
    end)

    return {
        remove = function()
            removeListener()
            SendNUIMessage({ type = 'missions:objectiveHint', text = nil })
        end,
    }
end

function handler.stop(_ctx)
    removeListener()
    SendNUIMessage({ type = 'missions:objectiveHint', text = nil })
end

VFObjectives[ObjectiveType.NPC_CHALLENGE] = handler
