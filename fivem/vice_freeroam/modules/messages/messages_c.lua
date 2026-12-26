-- Vice Freeroam: modified from StreetKings by 919DESIGN & Envi-Scripts (Apache-2.0). See NOTICE.
local hectorPhoneHintShown = false

RegisterNetEvent('vice_freeroam:messages:newMessage', function(msg)
    VFSettings.playSelectedMessageNotificationSound()
    SendNUIMessage({ type = 'messages:newMessage', msg = msg })
    SetTimeout(7500, function()
        if type(msg) == 'table' and msg.sender == 'Hector' and not hectorPhoneHintShown then
            hectorPhoneHintShown = true
            local phoneKey = VFInput.isUsingKeyboard() and 'TAB' or 'DPAD UP'
            SendNUIMessage({
                type = 'missions:subtitle',
                speaker = '',
                body = ('Use [%s] to open your phone!'):format(phoneKey),
                duration = 5000,
            })
        end
    end)
end)

---@return boolean
local function canDeliverQueuedMessages()
    local state = VFC.GetGameState()
    local deliverable = state == GameState.FREEROAM or state == GameState.MULTIPLAYER_LOBBY or state == GameState.MISSION
    return deliverable and not VFPhone.isOpen()
end

CreateThread(function()
    while true do
        if canDeliverQueuedMessages() then
            lib.callback.await('vice_freeroam:messages:deliverQueued', false)
            Wait(2500)
        else
            Wait(1000)
        end
    end
end)

RegisterNUICallback('phone:messages:getData', function(_, cb)
    local data = lib.callback.await('vice_freeroam:messages:getData', false)
    cb(data)
end)

RegisterNUICallback('phone:messages:markRead', function(payload, cb)
    lib.callback.await('vice_freeroam:messages:markRead', false, payload.sender)
    cb({})
end)

RegisterNUICallback('phone:messages:action', function(payload, cb)
    cb({})
    if type(payload) ~= 'table' or type(payload.kind) ~= 'string' then return end

    if payload.kind == 'joinLobby' and type(payload.lobbyId) == 'string' then
        VFMultiplayer.joinLobbyFromMessage(payload.lobbyId)
    end

    if payload.kind == 'propertyInvite' then
        VFPropertyInvite.handleMessageAction(payload)
    end
end)