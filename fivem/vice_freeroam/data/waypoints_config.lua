-- Vice Freeroam: modified from StreetKings by 919DESIGN & Envi-Scripts (Apache-2.0). See NOTICE.
VFWaypointConfig = {}

VFWaypointConfig.TickRate = 100
VFWaypointConfig.DistanceRefreshRate = 150
VFWaypointConfig.PreAllocPool = 5

VFWaypointConfig.PanelWidth = 512
VFWaypointConfig.PanelHeight = 1024

VFWaypointConfig.ReplaceMapWaypoint = true

VFWaypointConfig.MapWaypoint = {
    text        = 'WAYPOINT',
    color       = '#ffd147',
    icon        = 'location-dot',
    size        = 1.0,
    maxRender   = 1000.0,
    fadeStart   = 800.0,
    showDist    = true,
    groundBeam  = true,
    beamHeight  = 60.0,
    guideLines  = false,
}

VFWaypointConfig.Defaults = {
    text        = 'WAYPOINT',
    color       = '#ffd147',
    icon        = nil,
    imageUrl    = nil,
    size        = 1.0,
    maxRender   = 500.0,
    fadeStart   = 400.0,
    showDist    = true,
    groundBeam  = true,
    beamHeight  = 60.0,
    guideLines  = false,
}

VFWaypointConfig.GuideLines = {
    sampleStep      = 6.0,
    maxDistance     = 500.0,
    drawRange       = 120.0,
    routeHeight     = 0.22,
    updateInterval  = 2500,
    drawOnFoot      = false,
    arrowColor      = { r = 255, g = 230, b = 120, a = 220 },
    arrowSpacing    = 1.0,
    arrowLength     = 1.5,
    arrowWidth      = 0.8,
    smoothJunctions = true,
    junctionPadding = 1,
    curveStrength   = 0.55,
    curveMaxHandle  = 6.0,
}
