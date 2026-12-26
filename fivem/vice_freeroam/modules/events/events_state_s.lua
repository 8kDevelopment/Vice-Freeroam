-- Vice Freeroam: modified from StreetKings by 919DESIGN & Envi-Scripts (Apache-2.0). See NOTICE.
-- VFEvents server state machine
VFEventsServer = {
    dbReady = false,
    lastSubmit = {},
    openRaceLobbies = {},
    lobbyIdBySource = {},
    nextBucketOffset = 0,
    mpVehicleNetIdBySource = {},
}