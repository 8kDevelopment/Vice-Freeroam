-- Vice Freeroam: modified from StreetKings by 919DESIGN & Envi-Scripts (Apache-2.0). See NOTICE.
local runtimeTexture = "customPlates"
local vehShare = "vehshare"
local plateTxd = CreateRuntimeTxd(runtimeTexture)

for plateIndex, _ in pairs({ 1, 2, 3, 4, 5 }) do
	local plateName = "plate0" .. plateIndex
	local plateNormal = "plate0" .. plateIndex .. "_n"

	CreateRuntimeTextureFromImage(plateTxd, plateName, "customplates/vice_freeroam.png")
	AddReplaceTexture(vehShare, plateName, runtimeTexture, plateName)

    CreateRuntimeTextureFromImage(plateTxd, plateNormal, "customplates/customnormal.png")
    AddReplaceTexture(vehShare, plateNormal, runtimeTexture, plateNormal)
end