-- Vice Freeroam: modified from StreetKings by 919DESIGN & Envi-Scripts (Apache-2.0). See NOTICE.
-- Objective: cutscene / dialog - plays a scripted scene and auto-advances
VFObjectives = VFObjectives or {}
VFMissionShared = VFMissionShared or {}

local function spawnOpponent(missionDef)
    local spawn = missionDef and missionDef.opponentSpawn
    if not spawn or not spawn.coords then return nil, nil end

    local vehHash = VF.LoadModel(spawn.vehicleModel or 'elegy', 8000)
    if not vehHash then return nil, nil end

    local pedHash = VF.LoadModel(spawn.pedModel or 'a_m_y_hipster_02', 8000)
    if not pedHash then
        VF.UnloadModel(vehHash)
        return nil, nil
    end

    local c = spawn.coords
    local veh = CreateVehicle(vehHash, c.x, c.y, c.z, c.w, true, false)
    VF.UnloadModel(vehHash)
    if veh == 0 then return nil, nil end

    SetVehicleOnGroundProperly(veh)
    SetEntityAsMissionEntity(veh, true, true)
    SetVehicleDoorsLocked(veh, 2)
    SetEntityInvincible(veh, true)
    SetVehicleEngineOn(veh, true, true, false)

    local ped = CreatePed(4, pedHash, c.x, c.y, c.z, c.w, true, false)
    VF.UnloadModel(pedHash)
    if ped == 0 then
        DeleteEntity(veh)
        return nil, nil
    end
    SetPedDefaultComponentVariation(ped)

    SetEntityAsMissionEntity(ped, true, true)
    SetBlockingOfNonTemporaryEvents(ped, true)
    SetPedIntoVehicle(ped, veh, -1)
    SetEntityInvincible(ped, true)

    return veh, ped
end

local function deleteNPC()
    if VFMissionShared.preSpawnedPed and DoesEntityExist(VFMissionShared.preSpawnedPed) then
        SetEntityAsMissionEntity(VFMissionShared.preSpawnedPed, false, true)
        DeleteEntity(VFMissionShared.preSpawnedPed)
    end
    if VFMissionShared.preSpawnedVeh and DoesEntityExist(VFMissionShared.preSpawnedVeh) then
        SetEntityAsMissionEntity(VFMissionShared.preSpawnedVeh, false, true)
        DeleteEntity(VFMissionShared.preSpawnedVeh)
    end
    VFMissionShared.preSpawnedVeh = nil
    VFMissionShared.preSpawnedPed = nil
end

local burnoutThread = nil

local function startBurnout(ped, veh)
    if not ped or not veh then return end
    burnoutThread = CreateThread(function()
        while DoesEntityExist(veh) and DoesEntityExist(ped) do
            TaskVehicleTempAction(ped, veh, 30, 3500)
            Wait(3000)
        end
    end)
end

local function stopBurnout()
    burnoutThread = nil
end

local function runScene(ctx)
    local obj = ctx.objective
    local cutsceneId = obj.cutsceneId
    local hasOpponent = obj.preSpawnOpponent and ctx.missionDef and ctx.missionDef.opponentSpawn

    local npcVeh = VFMissionShared.preSpawnedVeh
    local npcPed = VFMissionShared.preSpawnedPed

    if hasOpponent then
        if not npcVeh or not DoesEntityExist(npcVeh) then
            npcVeh, npcPed = spawnOpponent(ctx.missionDef)
            if npcVeh then
                VFMissionShared.preSpawnedVeh = npcVeh
                VFMissionShared.preSpawnedPed = npcPed
            end
        end

        if npcVeh and DoesEntityExist(npcVeh) then
            startBurnout(npcPed, npcVeh)
        end
    end

    if type(cutsceneId) == 'string' and cutsceneId ~= '' then
        VFCutscene.play(cutsceneId, { missionId = ctx.missionId })
    end

    stopBurnout()

    if hasOpponent then
        DoScreenFadeOut(300)
        Wait(350)

        deleteNPC()

        local newVeh, newPed = spawnOpponent(ctx.missionDef)
        if newVeh then
            FreezeEntityPosition(newVeh, true)
            SetVehicleHandbrake(newVeh, true)
            VFMissionShared.preSpawnedVeh = newVeh
            VFMissionShared.preSpawnedPed = newPed
        end

        DoScreenFadeIn(300)
        Wait(320)
    end

    local result = lib.callback.await('vice_freeroam:missions:advanceObjective', false, { source = 'cutscene' })
    return result
end

local handler = {}

function handler.start(ctx)
    CreateThread(function()
        Wait(200)
        runScene(ctx)
    end)
    return nil
end

function handler.stop(ctx) end

VFObjectives[ObjectiveType.CUTSCENE] = handler
VFObjectives[ObjectiveType.DIALOG] = handler
