[CmdletBinding()]
param()
$ErrorActionPreference = 'Stop'
$adb = Get-Command adb -ErrorAction SilentlyContinue
$fastboot = Get-Command fastboot -ErrorAction SilentlyContinue
if (-not $adb) { throw 'adb.exe not found. Install Android SDK Platform Tools and add it to PATH.' }
Write-Host 'Connected ADB devices:' -ForegroundColor Cyan
& $adb.Source devices -l
if ($LASTEXITCODE -ne 0) { throw 'adb devices failed.' }
Write-Host ([Environment]::NewLine + 'Device properties:') -ForegroundColor Cyan
& $adb.Source shell getprop ro.product.model
& $adb.Source shell getprop ro.product.device
& $adb.Source shell getprop ro.build.fingerprint
if ($fastboot) { Write-Host 'Fastboot installed. This script runs no unlock or flash command.' -ForegroundColor Yellow } else { Write-Warning 'fastboot.exe not found.' }
