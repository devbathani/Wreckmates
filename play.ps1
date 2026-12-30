# Wreckmates on Windows: fetch the right Godot once, import the game, then play.
#   powershell -ExecutionPolicy Bypass -File play.ps1          set up if needed, then start
#   powershell -ExecutionPolicy Bypass -File play.ps1 -Setup   set up only
param([switch]$Setup)
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
Set-Location -LiteralPath $PSScriptRoot
$release = 'https://github.com/godotengine/godot/releases/download/4.8-stable'

$cpu = $env:PROCESSOR_ARCHITECTURE
if ($env:PROCESSOR_ARCHITEW6432) { $cpu = $env:PROCESSOR_ARCHITEW6432 }
if ($cpu -eq 'ARM64') {
    $name = 'Godot_v4.8-stable_windows_arm64'
    $sum = '3fa3b3305fc8b419947a8e08a9cba71dd373ad1787434cc4999577090b633af5'
} else {
    $name = 'Godot_v4.8-stable_win64'
    $sum = 'a7e86c1dcbf8a1846f5f26c3d35a2bdd222459b5fc74c52f13f4422941e38001'
}
$tools = Join-Path $PSScriptRoot '.tools'
$godot = Join-Path $tools "$name.exe"
$console = Join-Path $tools "${name}_console.exe"

if (-not (Test-Path -LiteralPath $godot) -or -not (Test-Path -LiteralPath $console)) {
    New-Item -ItemType Directory -Force -Path $tools | Out-Null
    $zip = Join-Path $tools 'godot.zip'
    Write-Host 'Downloading Godot 4.8 (about 70 MB, first run only)...'
    [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
    Invoke-WebRequest -UseBasicParsing -Uri "$release/$name.exe.zip" -OutFile $zip
    if ((Get-FileHash -LiteralPath $zip -Algorithm SHA256).Hash -ne $sum) {
        Remove-Item -LiteralPath $zip
        throw 'The Godot download did not match its published checksum, so it was removed. Try again.'
    }
    Expand-Archive -LiteralPath $zip -DestinationPath $tools -Force
    Remove-Item -LiteralPath $zip
}

$game = Join-Path $PSScriptRoot 'game'
Write-Host 'Preparing the arenas. The first time can take a minute...'
& $console --headless --path $game --import
if ($LASTEXITCODE -ne 0) { throw "Godot could not import the game (exit code $LASTEXITCODE)." }
if ($Setup) {
    Write-Host 'Ready. Start the game with: powershell -ExecutionPolicy Bypass -File play.ps1'
    exit 0
}
& $godot --path $game
