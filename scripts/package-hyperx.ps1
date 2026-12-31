# Makes OpenRGB.win.amd64.zip, for the vendor\OpenRGB folder of L-Advanced-Connect, from the result of build-windows.bat.
# The program is renamed because L-Connect 3 closes every OpenRGB.exe.
param([string]$Build = 'OpenRGB Windows 64-bit', [string]$Zip = 'OpenRGB.win.amd64.zip')
$ErrorActionPreference = 'Stop'
if (-not (Test-Path "$Build\OpenRGB.exe")) { throw "OpenRGB.exe is not in $Build" }
$work = Join-Path ([IO.Path]::GetTempPath()) ([Guid]::NewGuid())
try {
    Copy-Item $Build $work -Recurse
    Remove-Item "$work\*.qm"
    Move-Item "$work\OpenRGB.exe" "$work\OpenRGB-HyperX.exe" -Force
    Copy-Item "$PSScriptRoot\..\LICENSE" $work
    # The Visual C++ runtime, so that nothing else must be installed
    $vs = & "${env:ProgramFiles(x86)}\Microsoft Visual Studio\Installer\vswhere.exe" -latest -version '[17,18)' -products * -property installationPath
    $crt = Get-Item "$vs\VC\Redist\MSVC\*\x64\Microsoft.VC143.CRT" | Sort-Object { [version]$_.Parent.Parent.Name } | Select-Object -Last 1
    if (-not $crt) { throw 'The Visual C++ runtime was not found' }
    'msvcp140', 'msvcp140_1', 'msvcp140_2', 'msvcp140_codecvt_ids', 'vcruntime140', 'vcruntime140_1' | ForEach-Object { Copy-Item "$crt\$_.dll" $work }
    Compress-Archive "$work\*" $Zip -Force
    $hash = (Get-FileHash $Zip -Algorithm SHA256).Hash
    Set-Content "$Zip.sha256" $hash
    "$Zip $hash"
}
finally { if (Test-Path $work) { Remove-Item $work -Recurse -Force } }
