# Copies the built addon into the MO2 mod folder. Run only while the game is closed.
param([string]$Mod = "C:\Games\CSVO\mods\houseCARL - BindingRideAlong")
$ErrorActionPreference = "Stop"
if (Get-Process SkyrimSE -ErrorAction SilentlyContinue) { throw "Skyrim is running - close it first" }
$r = $PSScriptRoot
New-Item -ItemType Directory -Force "$Mod\SKSE\Plugins", "$Mod\Scripts", "$Mod\Source\Scripts" | Out-Null
Copy-Item "$r\build\release\BindingRideAlong.dll" "$Mod\SKSE\Plugins\" -Force
Copy-Item "$r\Scripts\*.pex" "$Mod\Scripts\" -Force
Copy-Item "$r\Source\Scripts\*.psc" "$Mod\Source\Scripts\" -Force
Copy-Item "$r\BindingRideAlong.esp" "$Mod\" -Force
Copy-Item "$r\meshes" "$Mod\" -Recurse -Force
Get-ChildItem "$Mod\SKSE\Plugins", "$Mod\Scripts" -File | ForEach-Object { "{0}  {1}" -f $_.LastWriteTime, $_.Name }