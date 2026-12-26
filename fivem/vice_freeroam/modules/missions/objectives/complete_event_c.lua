-- Vice Freeroam: modified from StreetKings by 919DESIGN & Envi-Scripts (Apache-2.0). See NOTICE.
-- Objective: completeEvent (server-driven advance via event submission hook)
VFObjectives = VFObjectives or {}

local handler = {}

handler.requiresFreeroam = true

function handler.start(ctx)
    SendNUIMessage({
        type = 'missions:objectiveHint',
        text = 'Enter a race from the phone to continue.',
    })
    return {
        remove = function()
            SendNUIMessage({ type = 'missions:objectiveHint', text = nil })
        end,
    }
end

function handler.stop(ctx)
    SendNUIMessage({ type = 'missions:objectiveHint', text = nil })
end

VFObjectives[ObjectiveType.COMPLETE_EVENT] = handler
