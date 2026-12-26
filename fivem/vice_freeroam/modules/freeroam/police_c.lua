-- Vice Freeroam: modified from StreetKings by 919DESIGN & Envi-Scripts (Apache-2.0). See NOTICE.
VFPolice = {}

-- Config --------------------------------------------------------------------

VFPolice.PoliceVehicles = {
    `police`,
    `police2`,
    `police3`,
    `police4`,
    `sheriff`,
    `sheriff2`,
    `policet`,
    `policeb`,
    `pranger`,
}

VFPolice.RadarDetector = {
    enabled          = true,
    maxDetectDistance = 150.0,
    minIntervalMs    = 180,
    maxIntervalMs    = 1600,
}

VFPolice.TrapConfig = {
    triggerSpeedMph  = 60.0,
    spawnDistance    = 250.0,
    detectDistance   = 45.0,
    defaultCopPed    = 's_m_y_hwaycop_01',
    blips = {
        enabled    = false,
        showStatic = false,
        sprite     = 56,
        color      = 3,
        scale      = 1.0,
        shortRange = true,
        name       = 'Trap Cop',
    },
}

-- State ---------------------------------------------------------------------

VFPolice.TrapPoints      = {}
VFPolice.TrapCopVehicles = {}
VFPolice.TrapCopPeds     = {}

local pursuit = {
    active  = false,
    started = nil,
    running = false,
}
local crimeCooldown     = 0
local CRIME_COOLDOWN    = 30000
local TRAFFIC_COLLISION_REPORT_CHANCE = 0.08
local incidents         = {}
local INCIDENT_LIFETIME = 120000
local policeDisabled    = false

-- Helpers -------------------------------------------------------------------

---@return boolean
function VFPolice.isInFreeroam()
    local gs = VFC.GetGameState()
    return gs == GameState.FREEROAM or gs == GameState.MISSION
end

---@return boolean
function VFPolice.isChasing()
    return GetPlayerWantedLevel(PlayerId()) > 0 or pursuit.active or pursuit.running
end

---@return boolean
function VFPolice.hasWantedLevel()
    return GetPlayerWantedLevel(PlayerId()) > 0
end

function VFPolice.notifyAccessBlockedByWantedLevel()
    VFNotify({ type = 'error', title = 'Lose Your Wanted Level First' })
end

---@param distance number
---@return integer|nil entity, boolean isNear
function VFPolice.IsNearPolice(distance)
    local playerPos = GetEntityCoords(PlayerPedId())
    for _, vehicle in ipairs(GetGamePool('CVehicle')) do
        if DoesEntityExist(vehicle) then
            local model = GetEntityModel(vehicle)
            for _, copModel in ipairs(VFPolice.PoliceVehicles) do
                if copModel == model then
                    if #(playerPos - GetEntityCoords(vehicle)) < distance then
                        return vehicle, true
                    end
                end
            end
        end
    end
    for _, ped in ipairs(GetGamePool('CPed')) do
        if DoesEntityExist(ped) and not IsPedAPlayer(ped) and not IsPedInAnyVehicle(ped, false) then
            if VFPolice.TrapCopPeds[ped] or GetPedRelationshipGroupHash(ped) == GetHashKey('COP') then
                if #(playerPos - GetEntityCoords(ped)) < distance then
                    return ped, true
                end
            end
        end
    end
    return nil, false
end

---@param maxDistance number
---@return number
local function getNearestTrapCopDistance(maxDistance)
    local playerPos = GetEntityCoords(PlayerPedId())
    local nearest   = maxDistance + 1.0
    for _, pt in ipairs(VFPolice.TrapPoints) do
        if pt.spawnedVehicle and DoesEntityExist(pt.spawnedVehicle) then
            local dist = #(playerPos - GetEntityCoords(pt.spawnedVehicle))
            if dist < nearest then nearest = dist end
        end
    end
    return nearest
end

---@param show boolean
---@param seconds number|nil
local function BustCountdownUI(show, seconds)
    if show then
        SendNUIMessage({ type = 'police:bustCountdown', show = true, seconds = seconds or 0 })
    else
        SendNUIMessage({ type = 'police:bustCountdown', show = false })
    end
end

-- Police disable toggle -----------------------------------------------------

---@param disabled boolean
function VFPolice.setPoliceDisabled(disabled)
    policeDisabled = disabled
    if not disabled then return end
    ClearPlayerWantedLevel(PlayerId())
    VFPolice.resetPursuit()
    for _, pt in ipairs(VFPolice.TrapPoints) do
        if pt.spawnedVehicle or pt.spawnedPed then
            deleteTrap(pt)
            pt._triggered      = false
            pt._pendingCleanup = false
        end
    end
    for _, entry in ipairs(incidents) do
        DeleteIncident(entry.handle)
    end
    incidents = {}
end

-- Pursuit state reset -------------------------------------------------------

function VFPolice.resetPursuit()
    pursuit.active  = false
    pursuit.started = nil
    pursuit.running = false
    bustedTimer     = 0
    BustCountdownUI(false)

    for _, pt in ipairs(VFPolice.TrapPoints) do
        if pt._triggered then
            pt._triggered       = false
            pt._pendingCleanup  = false
            deleteTrap(pt)
        end
    end
end

-- Outcome functions ---------------------------------------------------------

---@return boolean
function VFPolice.busted()
    if VFMissionsClient.isFinaleActive() then
        BustCountdownUI(false)
        ClearPlayerWantedLevel(PlayerId())
        lib.callback.await('vice_freeroam:missions:resetMission', false)
        SetPlayerWantedLevel(PlayerId(), 0, false)
        SetPlayerWantedLevelNow(PlayerId(), false)
        SendNUIMessage({ type = 'missions:hide' })
        VFC.Wasted()
        return true
    end

    local confirmed = lib.callback.await('vice_freeroam:police:confirmBust', false)
    if not confirmed or not confirmed.ok then
        return false
    end

    BustCountdownUI(false)
    bustedTimer = GetGameTimer()
    ClearPlayerWantedLevel(PlayerId())
    DoScreenFadeOut(500)
    Wait(600)
    SendNUIMessage({ type = 'arrested', show = true })
    Wait(5000)
    DoScreenFadeOut(400)
    Wait(500)
    SendNUIMessage({ type = 'arrested', show = false })
    if VFPhone.isOpen() then
        VFPhone.close()
    end
    VFGarage.enterFromMenu()
    return true
end

---@param entity integer  the cop vehicle that caught the player
function VFPolice.caughtSpeeding(entity)
    caughtSpeedingTime = GetGameTimer()

    VFCamera.disable()

    for i = 10, 1, -1 do
        SetTimeScale(i / 10)
        Wait(35)
    end
    Cinematic = true
    local cinCam = CreateCam('DEFAULT_SCRIPTED_CAMERA', true)
    local playerVehicle = GetVehiclePedIsIn(PlayerPedId(), false)
    AttachCamToEntity(cinCam, playerVehicle, 0.0, 20.0, 4.0, true)
    PointCamAtEntity(cinCam, entity, 0.0, 0.0, 0.0, true)
    SetCamActive(cinCam, true)
    RenderScriptCams(true, true, 0, true, true)

    SetPlayerWantedLevel(PlayerId(), 2, false)
    SetPlayerWantedLevelNow(PlayerId(), false)
    SetVehicleIsWanted(playerVehicle, true)
    ReportPoliceSpottedPlayer(PlayerId())

    Wait(5000)

    SetCamActive(cinCam, false)
    DestroyCam(cinCam, false)
    RenderScriptCams(false, true, 0, true, true)

    for i = 1, 10 do
        SetTimeScale(i / 10)
        Wait(35)
    end
    Cinematic = false
    local veh = GetVehiclePedIsIn(PlayerPedId(), false)
    if veh ~= 0 then
        VFCamera.disable()
        VFCamera.enable(veh)
    end
end

-- Trap management -----------------------------------------------------------

---@param point table
local function createTrapVehicleAndCop(point)
    if point.spawnedVehicle and DoesEntityExist(point.spawnedVehicle) then return end
    if VFPolice.isChasing() then return end

    local vehicleHash = VF.LoadModel(point.vehicle or VFPolice.TrapConfig.defaultCopPed)
    local copHash     = VF.LoadModel(point.cop or VFPolice.TrapConfig.defaultCopPed)
    if not vehicleHash or not copHash then return end

    local v = CreateVehicle(vehicleHash, point.coords.x, point.coords.y, point.coords.z, point.heading or 0.0, false, true)
    if not DoesEntityExist(v) then return end

    SetEntityAsMissionEntity(v, true, true)
    SetVehicleOnGroundProperly(v)
    SetVehicleDoorsLocked(v, 4)
    SetVehicleSiren(v, false)
    SetVehicleHasMutedSirens(v, false)
    SetVehicleEngineOn(v, true, true, false)

    local ped = CreatePedInsideVehicle(v, 4, copHash, -1, false, true)
    if not DoesEntityExist(ped) then
        DeleteEntity(v)
        return
    end

    SetEntityAsMissionEntity(ped, true, true)
    SetBlockingOfNonTemporaryEvents(ped, true)
    SetPedCanBeDraggedOut(ped, false)
    SetPedFleeAttributes(ped, 0, false)
    SetPedCombatAttributes(ped, 46, true)
    SetPedKeepTask(ped, true)

    VFPolice.TrapCopVehicles[v]   = true
    VFPolice.TrapCopPeds[ped]     = true
    point.spawnedVehicle          = v
    point.spawnedPed              = ped

    if VFPolice.TrapConfig.blips.enabled then
        local blip = AddBlipForEntity(v)
        SetBlipSprite(blip, VFPolice.TrapConfig.blips.sprite)
        SetBlipColour(blip, VFPolice.TrapConfig.blips.color)
        SetBlipScale(blip, VFPolice.TrapConfig.blips.scale)
        SetBlipAsShortRange(blip, VFPolice.TrapConfig.blips.shortRange)
        BeginTextCommandSetBlipName('STRING')
        AddTextComponentString(VFPolice.TrapConfig.blips.name)
        EndTextCommandSetBlipName(blip)
        point.spawnedBlip = blip
    end
end

---@param point table
function deleteTrap(point)
    if point.spawnedPed and DoesEntityExist(point.spawnedPed) then
        VFPolice.TrapCopPeds[point.spawnedPed] = nil
        DeleteEntity(point.spawnedPed)
        point.spawnedPed = nil
    end
    if point.spawnedVehicle and DoesEntityExist(point.spawnedVehicle) then
        VFPolice.TrapCopVehicles[point.spawnedVehicle] = nil
        DeleteEntity(point.spawnedVehicle)
        point.spawnedVehicle = nil
    end
    if point.spawnedBlip and DoesBlipExist(point.spawnedBlip) then
        RemoveBlip(point.spawnedBlip)
        point.spawnedBlip = nil
    end
end

---@param point table
local function startTrapChase(point)
    if not point.spawnedPed or not DoesEntityExist(point.spawnedPed) then return end
    SetVehicleSiren(point.spawnedVehicle, true)
    TaskVehicleChase(point.spawnedPed, PlayerPedId())
    SetTaskVehicleChaseBehaviorFlag(point.spawnedPed, 32, true)
    SetTaskVehicleChaseIdealPursuitDistance(point.spawnedPed, 30.0)
    point._triggered = true
    CreateThread(function()
        VFPolice.caughtSpeeding(point.spawnedVehicle)
    end)
    CreateThread(function()
        while point._triggered and point.spawnedVehicle and DoesEntityExist(point.spawnedVehicle) do
            Wait(1000)
            if not VFPolice.isInFreeroam() then break end
            local playerPed = PlayerPedId()
            local dist = #(GetEntityCoords(point.spawnedVehicle) - GetEntityCoords(playerPed))
            if dist <= 50.0 and HasEntityClearLosToEntity(point.spawnedVehicle, playerPed, 17) then
                ReportPoliceSpottedPlayer(PlayerId())
            end
        end
    end)
end

---@param locations table
function VFPolice.InitTrapPoints(locations)
    for _, cfg in ipairs(locations) do
        local pt = lib.points.new({
            coords   = cfg.coords,
            distance = VFPolice.TrapConfig.spawnDistance,
        })
        pt.vehicle       = cfg.vehicle
        pt.cop           = cfg.cop
        pt.heading       = cfg.heading
        pt._triggered     = false
        pt._pendingCleanup = false
        pt.spawnedVehicle = nil
        pt.spawnedPed    = nil
        pt.spawnedBlip   = nil

        function pt:onEnter()
            createTrapVehicleAndCop(self)
        end

        function pt:onExit()
            if self._triggered then
                self._pendingCleanup = true
                return
            end
            deleteTrap(self)
        end

        function pt:nearby()
            if not VFPolice.isInFreeroam() then return end
            if policeDisabled then return end
            if not self.spawnedVehicle or not DoesEntityExist(self.spawnedVehicle) then return end
            if self._triggered then return end
            if not IsPedInAnyVehicle(PlayerPedId(), false) then return end
            if GetPlayerWantedLevel(PlayerId()) > 0 then return end

            local veh      = GetVehiclePedIsIn(PlayerPedId(), false)
            local speedMph = GetEntitySpeed(veh) * 2.236936
            if speedMph < VFPolice.TrapConfig.triggerSpeedMph then return end

            if self.currentDistance <= VFPolice.TrapConfig.detectDistance then
                if HasEntityClearLosToEntityInFront(self.spawnedPed, PlayerPedId()) then
                    startTrapChase(self)
                end
            end
        end

        if VFPolice.TrapConfig.blips.showStatic then
            local staticBlip = AddBlipForCoord(cfg.coords.x, cfg.coords.y, cfg.coords.z)
            SetBlipSprite(staticBlip, VFPolice.TrapConfig.blips.sprite)
            SetBlipColour(staticBlip, VFPolice.TrapConfig.blips.color)
            SetBlipScale(staticBlip, VFPolice.TrapConfig.blips.scale)
            SetBlipAsShortRange(staticBlip, false)
            BeginTextCommandSetBlipName('STRING')
            AddTextComponentString(VFPolice.TrapConfig.blips.name)
            EndTextCommandSetBlipName(staticBlip)
            pt.staticBlip = staticBlip
        end

        table.insert(VFPolice.TrapPoints, pt)
    end
end

-- Crime dispatch (entityDamaged) --------------------------------------------

---@param victim integer
---@return boolean
local function hasWitness(victim)
    local playerPed = PlayerPedId()
    local victimCoords = GetEntityCoords(victim)
    for _, ped in ipairs(GetGamePool('CPed')) do
        if DoesEntityExist(ped) and ped ~= playerPed and not IsPedAPlayer(ped) and not IsPedInAnyVehicle(ped, false) then
            if #(GetEntityCoords(ped) - victimCoords) <= 50.0 then
                if HasEntityClearLosToEntity(ped, victim, 17) then
                    return true
                end
            end
        end
    end
    return false
end

AddEventHandler('entityDamaged', function(victim, culprit, _weaponHash, _baseDamage)
    if not VFPolice.isInFreeroam() then return end
    if policeDisabled then return end
    if VFPolice.isChasing() then return end
    if GetGameTimer() - crimeCooldown < CRIME_COOLDOWN then return end

    local playerPed     = PlayerPedId()
    local playerVehicle = GetVehiclePedIsIn(playerPed, false)
    if playerVehicle == 0 then return end
    if culprit ~= playerVehicle then return end

    local victimIsPed     = IsEntityAPed(victim) and victim ~= playerPed and not IsPedAPlayer(victim)
    local victimIsVehicle = IsEntityAVehicle(victim) and not VFPolice.TrapCopVehicles[victim]

    if victimIsPed then
        if not hasWitness(victim) then return end
        local _, incident = CreateIncidentWithEntity(7, PlayerPedId(), 4, 20.0)
        table.insert(incidents, { handle = incident, expiresAt = GetGameTimer() + INCIDENT_LIFETIME })
        SetDispatchCopsForPlayer(PlayerId(), true)
    elseif victimIsVehicle then
        local model = GetEntityModel(victim)
        for _, copModel in ipairs(VFPolice.PoliceVehicles) do
            if copModel == model then return end
        end
        if not hasWitness(victim) then return end
        if math.random() > TRAFFIC_COLLISION_REPORT_CHANCE then return end
    else
        return
    end

    crimeCooldown = GetGameTimer()
    SetPlayerWantedLevel(PlayerId(), 1, false)
    SetPlayerWantedLevelNow(PlayerId(), false)
end)

-- Thread: incident cleanup --------------------------------------------------

CreateThread(function()
    while true do
        Wait(5000)
        if VFPolice.isInFreeroam() and #incidents > 0 then
            local now = GetGameTimer()
            for i = #incidents, 1, -1 do
                if now >= incidents[i].expiresAt then
                    DeleteIncident(incidents[i].handle)
                    table.remove(incidents, i)
                end
            end
        end
    end
end)

-- Resource stop cleanup -----------------------------------------------------

AddEventHandler('onResourceStop', function(resourceName)
    if resourceName ~= GetCurrentResourceName() then return end
    for _, entry in ipairs(incidents) do
        DeleteIncident(entry.handle)
    end
    incidents = {}
    for _, pt in ipairs(VFPolice.TrapPoints) do
        deleteTrap(pt)
        if pt.staticBlip and DoesBlipExist(pt.staticBlip) then
            RemoveBlip(pt.staticBlip)
        end
        if pt.remove then pt:remove() end
    end
    VFPolice.TrapPoints      = {}
    VFPolice.TrapCopVehicles = {}
    VFPolice.TrapCopPeds     = {}
end)

-- Thread: radar detector ----------------------------------------------------

CreateThread(function()
    while not RequestScriptAudioBank('audiodirectory/custom_sounds', false) do
        Wait(0)
    end
end)

CreateThread(function()
    local lastBeep = 0
    while true do
        Wait(50)
        if not VFPolice.isInFreeroam() then
            Wait(1000)
        elseif VFPolice.isChasing() then
            Wait(500)
        elseif not policeDisabled and VFPolice.RadarDetector.enabled and IsPedInAnyVehicle(PlayerPedId(), false) then
            local maxD = VFPolice.RadarDetector.maxDetectDistance
            local d    = getNearestTrapCopDistance(maxD)
            if d <= maxD then
                local t        = math.max(0.0, math.min(1.0, d / maxD))
                local interval = math.floor(
                    VFPolice.RadarDetector.minIntervalMs
                    + (VFPolice.RadarDetector.maxIntervalMs - VFPolice.RadarDetector.minIntervalMs) * t
                )
                if GetGameTimer() - lastBeep >= interval then
                    PlaySoundFrontend(-1, 'radar_detector', 'sk_soundset', true)
                    lastBeep = GetGameTimer()
                end
            else
                Wait(250)
            end
        else
            Wait(200)
        end
    end
end)

-- Thread: pursuit state machine --------------------------------------------

CreateThread(function()
    local bustedTime = 4

    while true do
        Wait(250)
        if not VFPolice.isInFreeroam() then
            Wait(1000)
        elseif policeDisabled then
            if GetPlayerWantedLevel(PlayerId()) > 0 then
                ClearPlayerWantedLevel(PlayerId())
            end
        else
            if IsPedInAnyVehicle(PlayerPedId(), false) and GetPlayerWantedLevel(PlayerId()) > 0 then
                if not pursuit.active then
                    pursuit.active  = true
                    pursuit.started = GetGameTimer()
                end

                local _, isNear = VFPolice.IsNearPolice(12.0)
                if Cinematic then
                    bustedTime = 4
                    BustCountdownUI(false)
                elseif isNear and GetEntitySpeed(PlayerPedId()) < 3.0 then
                    Wait(750)
                    bustedTime = bustedTime - 1
                    if bustedTime >= 0 then
                        BustCountdownUI(true, bustedTime)
                    end
                    if bustedTime == 0 then
                        if not VFPolice.busted() then
                            bustedTime = 4
                            BustCountdownUI(false)
                        end
                    end
                else
                    bustedTime = 4
                    BustCountdownUI(false)
                end
            else
                bustedTime = 4
                BustCountdownUI(false)

                if pursuit.active or pursuit.running then
                    TriggerServerEvent('vice_freeroam:stats:policeEscape')
                    pursuit.active  = false
                    pursuit.running = false
                    pursuit.started = nil
                    for _, pt in ipairs(VFPolice.TrapPoints) do
                        if pt._pendingCleanup then
                            deleteTrap(pt)
                            pt._triggered      = false
                            pt._pendingCleanup = false
                        end
                    end
                end
            end
        end
    end
end)

-- Lifecycle hooks (called by freeroam_c.lua) --------------------------------

local trapPointsInitialized = false

function VFPolice.onFreeroamEnter()
    if not trapPointsInitialized then
        trapPointsInitialized = true
        CreateThread(function()
            local locations = lib.callback.await('vice_freeroam:police:getActiveTraps', false)
            VFPolice.InitTrapPoints(locations)
        end)
    end
end

function VFPolice.onFreeroamExit()
    VFPolice.resetPursuit()

    for _, pt in ipairs(VFPolice.TrapPoints) do
        deleteTrap(pt)
        if pt.staticBlip and DoesBlipExist(pt.staticBlip) then
            RemoveBlip(pt.staticBlip)
        end
        if pt.remove then pt:remove() end
    end
    VFPolice.TrapPoints      = {}
    VFPolice.TrapCopVehicles = {}
    VFPolice.TrapCopPeds     = {}
    trapPointsInitialized    = false
end

exports('IsPoliceChasing', VFPolice.isChasing)
exports('GetWantedLevel', function() return GetPlayerWantedLevel(PlayerId()) end)
exports('IsNearPolice', VFPolice.IsNearPolice)