-- Vice Freeroam: modified from StreetKings by 919DESIGN & Envi-Scripts (Apache-2.0). See NOTICE.
VFC.RegisterGameState(GameState.MAIN_MENU, {
    onEnter = function()
        VFMainMenu.enterScene()
        CreateThread(function()
            VFMainMenu.waitForNui()
            VFMainMenu.open()
            while not VFMainMenu.isCameraReady() do Wait(100) end
            DoScreenFadeIn(500)
        end)
    end,

    onExit = function()
        VFMainMenu.close()
        VFMainMenu.leaveScene()
    end,

    onTick = function()
        VFMainMenu.tickScene()
        HideHudAndRadarThisFrame()
        DisableAllControlActions(0)
        DisableAllControlActions(1)
        DisableAllControlActions(2)
    end,
})