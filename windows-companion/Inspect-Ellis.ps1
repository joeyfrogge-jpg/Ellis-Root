[CmdletBinding()]
param()

$ErrorActionPreference = 'Stop'
$adb = Get-Command adb -ErrorAction SilentlyContinue
$fastboot = Get-Command fastboot -ErrorAction SilentlyContinue

Write-Host 'ELLIS ROOT - SAFE DEVICE INSPECTION' -ForegroundColor Cyan
Write-Host 'This script only reads device properties. It does not unlock, erase, patch, or flash.' -ForegroundColor Yellow

if ($adb) {
    Write-Host "`nADB devices:" -ForegroundColor Cyan
    $deviceLines = & $adb.Source devices
    $deviceLines | ForEach-Object { Write-Host $_ }
    $serial = ''
    foreach ($line in $deviceLines) {
        $columns = $line.Trim().Split(' ', [System.StringSplitOptions]::RemoveEmptyEntries)
        if ($columns.Count -ge 2 -and $columns[1] -eq 'device' -and $columns[0] -ne 'List') {
            $serial = $columns[0]
            break
        }
    }
    if ($serial) {
        Write-Host "`nAndroid properties:" -ForegroundColor Cyan
        foreach ($prop in @('ro.product.model','ro.product.device','ro.product.name','ro.build.fingerprint','ro.build.version.release','ro.boot.flash.locked','ro.boot.verifiedbootstate')) {
            $value = & $adb.Source -s $serial shell getprop $prop
            Write-Host ("{0}: {1}" -f $prop,$value)
        }
    } else {
        Write-Warning 'No authorized ADB device. Enable USB debugging and approve the RSA prompt.'
    }
} else {
    Write-Warning 'adb.exe not found. Install Android SDK Platform Tools and add them to PATH.'
}

if ($fastboot) {
    Write-Host "`nFastboot inspection (only works while the phone is manually in bootloader mode):" -ForegroundColor Cyan
    foreach ($arg in @('product','unlocked','current-slot','version-bootloader','secure')) {
        $result = & $fastboot.Source getvar $arg 2>&1
        Write-Host ($result -join [Environment]::NewLine)
    }
    $ability = & $fastboot.Source flashing get_unlock_ability 2>&1
    Write-Host ($ability -join [Environment]::NewLine)
} else {
    Write-Warning 'fastboot.exe not found. Install Android SDK Platform Tools and add them to PATH.'
}

Write-Host "`nIMPORTANT: An unlock-ability value is not a guarantee that Motorola will issue an unlock code. Check the exact model and carrier through Motorola's official bootloader portal." -ForegroundColor Yellow
