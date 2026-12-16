[CmdletBinding()]
param()
$ErrorActionPreference = 'Stop'
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing

$script:RootDir = Join-Path $env:LOCALAPPDATA 'EllisRoot'
$script:WorkDir = Join-Path $script:RootDir 'Work'
$script:LogDir = Join-Path $script:RootDir 'Logs'
$script:LogPath = Join-Path $script:LogDir ('session-' + (Get-Date -Format 'yyyyMMdd-HHmmss') + '.log')
$script:Adb = Join-Path (Join-Path $script:RootDir 'platform-tools') 'adb.exe'
$script:Fastboot = Join-Path (Join-Path $script:RootDir 'platform-tools') 'fastboot.exe'
$script:Device = $null
$script:SupportedVariant = $false
$script:BackupComplete = $false
$script:BootloaderUnlocked = $false
$script:LkImage = $null
$script:StockBoot = $null
$script:PatchedBoot = $null
$script:LogBox = $null
$script:StatusLabel = $null
$script:BackupConsent = $null
$script:FirmwareConsent = $null
New-Item -ItemType Directory -Force -Path $script:RootDir,$script:WorkDir,$script:LogDir | Out-Null

function Write-Log([string]$Message) {
    $line = '[' + (Get-Date -Format 'HH:mm:ss') + '] ' + $Message
    Add-Content -LiteralPath $script:LogPath -Value $line
    if ($script:LogBox) {
        $script:LogBox.AppendText($line + [Environment]::NewLine)
        $script:LogBox.SelectionStart = $script:LogBox.TextLength
        $script:LogBox.ScrollToCaret()
        [System.Windows.Forms.Application]::DoEvents()
    }
}
function Set-Status([string]$Message) {
    if ($script:StatusLabel) { $script:StatusLabel.Text = $Message; [System.Windows.Forms.Application]::DoEvents() }
    Write-Log $Message
}
function Invoke-Tool([string]$Executable,[string[]]$ToolArgs) {
    if (-not (Test-Path -LiteralPath $Executable)) { throw "Missing executable: $Executable" }
    $output = & $Executable @ToolArgs 2>&1
    $code = $LASTEXITCODE
    $text = (@($output) | ForEach-Object { $_.ToString() }) -join [Environment]::NewLine
    if ($text) { Write-Log ($Executable + ' ' + ($ToolArgs -join ' ') + ' => ' + $text) }
    else { Write-Log ($Executable + ' ' + ($ToolArgs -join ' ') + ' => exit ' + $code) }
    return [pscustomobject]@{ ExitCode=$code; Output=$text }
}
function Ensure-PlatformTools {
    if ((Test-Path $script:Adb) -and (Test-Path $script:Fastboot)) { return }
    Set-Status 'Downloading the latest official Google Android Platform-Tools…'
    $zip = Join-Path $script:RootDir 'platform-tools-latest-windows.zip'
    Invoke-WebRequest 'https://dl.google.com/android/repository/platform-tools-latest-windows.zip' -OutFile $zip -UseBasicParsing
    Expand-Archive -LiteralPath $zip -DestinationPath $script:RootDir -Force
    if (-not (Test-Path $script:Adb) -or -not (Test-Path $script:Fastboot)) { throw 'Google Platform-Tools did not extract correctly.' }
    $null = Invoke-Tool $script:Adb @('version')
    Set-Status 'Google ADB and Fastboot are ready.'
}
function Get-AdbSerial {
    $null = Invoke-Tool $script:Adb @('start-server')
    $r = Invoke-Tool $script:Adb @('devices')
    if ($r.ExitCode -ne 0) { throw 'ADB could not list devices.' }
    $found = @()
    foreach ($line in ($r.Output -split '\r?\n')) {
        if ($line -match '^\s*(\S+)\s+device\s*$' -and $Matches[1] -ne 'List') { $found += $Matches[1] }
    }
    if ($found.Count -eq 0) { throw 'No authorized phone found. Enable USB debugging and approve the RSA prompt.' }
    if ($found.Count -gt 1) { throw 'More than one phone is connected. Disconnect other devices first.' }
    return $found[0]
}
function Get-DeviceProp([string]$Serial,[string]$Name) {
    $r = Invoke-Tool $script:Adb @('-s',$Serial,'shell','getprop',$Name)
    if ($r.ExitCode -ne 0) { return '' }
    return $r.Output.Trim()
}
function Detect-Ellis {
    Ensure-PlatformTools
    Set-Status 'Detecting the connected phone…'
    $serial = Get-AdbSerial
    $props = @{}
    foreach ($name in @('ro.product.device','ro.product.model','ro.product.vendor.model','ro.product.odm.model','ro.product.bootimage.model','ro.product.name','ro.boot.hardware.sku','ro.build.fingerprint','ro.build.version.release','ro.build.version.security_patch')) {
        $props[$name] = Get-DeviceProp $serial $name
    }
    $modelText = ($props.Values -join ' ').ToUpperInvariant()
    $variant = [regex]::Match($modelText,'XT2163-(1|2|4|6|7)|XT2163DL')
    $isEllis = ($props['ro.product.device'] -eq 'ellis') -or ($props['ro.product.name'] -match 'ellis')
    $script:SupportedVariant = $variant.Success -and $isEllis
    $script:Device = [pscustomobject]@{
        Serial=$serial
        Codename=$props['ro.product.device']
        Model=$(if ($variant.Success) { $variant.Value } else { $props['ro.product.model'] })
        Fingerprint=$props['ro.build.fingerprint']
        Android=$props['ro.build.version.release']
        SecurityPatch=$props['ro.build.version.security_patch']
        Props=$props
    }
    Write-Log ('Codename: ' + $script:Device.Codename)
    Write-Log ('Model: ' + $script:Device.Model)
    Write-Log ('Build fingerprint: ' + $script:Device.Fingerprint)
    if (-not $script:SupportedVariant) {
        Set-Status 'STOP: ELLIS plus a listed XT2163 variant could not both be confirmed.'
        throw 'Supported exact models in the current LineageOS ELLIS guide: XT2163-1, XT2163-2, XT2163-4, XT2163-6, XT2163-7 and XT2163DL. No writes were performed.'
    }
    Set-Status ('Confirmed ' + $script:Device.Model + ' / ELLIS / Android ' + $script:Device.Android)
    return $script:Device
}
function Backup-SharedStorage {
    if (-not $script:Device) { $null = Detect-Ellis }
    Set-Status 'Copying user-accessible shared storage from /sdcard…'
    $destination = Join-Path $script:RootDir ('Backup-' + (Get-Date -Format 'yyyyMMdd-HHmmss'))
    New-Item -ItemType Directory -Force -Path $destination | Out-Null
    $r = Invoke-Tool $script:Adb @('-s',$script:Device.Serial,'pull','/sdcard/',$destination)
    if ($r.ExitCode -ne 0) { $script:BackupComplete = $false; throw 'Shared-storage backup failed. Do not unlock until a separate verified backup exists.' }
    $script:BackupComplete = $true
    Set-Status ('Shared-storage backup copied to ' + $destination + '. App-private data and authenticator/cloud data are not included.')
}
function Select-LkImage {
    $dialog = New-Object System.Windows.Forms.OpenFileDialog
    $dialog.Title = 'Select lk.img from the official LineageOS ELLIS downloads page'
    $dialog.Filter = 'LK image (lk.img)|lk.img|Android image (*.img)|*.img'
    $dialog.FileName = 'lk.img'
    if ($dialog.ShowDialog() -eq [System.Windows.Forms.DialogResult]::OK) {
        $item = Get-Item -LiteralPath $dialog.FileName
        if ($item.Length -lt 100KB -or $item.Length -gt 8MB) { throw 'Image size is outside the expected range. Get lk.img from the official ELLIS page.' }
        $script:LkImage = Join-Path $script:WorkDir 'lk.img'
        Copy-Item -LiteralPath $dialog.FileName -Destination $script:LkImage -Force
        $hash = (Get-FileHash $script:LkImage -Algorithm SHA256).Hash
        Set-Status ('LK image selected. SHA-256: ' + $hash + '. Use only the linked official ELLIS file.')
    }
}
function Wait-ForFastboot([int]$TimeoutSeconds=45) {
    Set-Status 'Waiting for Fastboot device…'
    $until = (Get-Date).AddSeconds($TimeoutSeconds)
    while ((Get-Date) -lt $until) {
        $r = Invoke-Tool $script:Fastboot @('devices')
        if ($r.ExitCode -eq 0 -and $r.Output -match '(?m)^\S+\s+fastboot\s*$') { Set-Status 'Fastboot device detected.'; return }
        Start-Sleep -Seconds 2
    }
    throw 'Fastboot did not detect the phone. Check its bootloader screen, USB cable and Windows driver.'
}
function Get-FastbootVar([string]$Name) {
    $r = Invoke-Tool $script:Fastboot @('getvar',$Name)
    $escaped = [regex]::Escape($Name)
    if ($r.Output -match ('(?im)(?:\(bootloader\)\s*)?' + $escaped + '\s*:\s*([^\r\n]+)')) { return $Matches[1].Trim() }
    return ''
}
function Test-Unlocked {
    $v = Get-FastbootVar 'unlocked'
    if ($v -match '^(yes|true|1)$') { return $true }
    $r = Invoke-Tool $script:Fastboot @('oem','device-info')
    return ($r.Output -match '(?im)Device unlocked\s*:\s*true')
}
function Unlock-Ellis {
    Ensure-PlatformTools
    if (-not $script:Device -or -not $script:SupportedVariant) { $null = Detect-Ellis }
    if (-not $script:BackupComplete) { throw 'Back up shared storage first. Also verify contacts, messages, app-private data, authenticator recovery codes and cloud backups separately.' }
    if (-not $script:BackupConsent.Checked) { throw 'Tick the backup and data-erasure acknowledgement first.' }
    if (-not $script:LkImage -or -not (Test-Path $script:LkImage)) { throw 'Select lk.img from the official LineageOS ELLIS downloads page first.' }
    $message = 'Current LineageOS ELLIS instructions say to flash patched lk.img to lk_a and lk_b. Unlocking may erase all data. A wrong LK image can brick the phone.' + [Environment]::NewLine + [Environment]::NewLine + 'Device: ' + $script:Device.Model + [Environment]::NewLine + 'Codename: ' + $script:Device.Codename + [Environment]::NewLine + 'Build: ' + $script:Device.Fingerprint + [Environment]::NewLine + [Environment]::NewLine + 'Continue only if this file came from the official ELLIS page and the backup is verified.'
    $answer = [System.Windows.Forms.MessageBox]::Show($message,'DESTRUCTIVE BOOTLOADER OPERATION',[System.Windows.Forms.MessageBoxButtons]::YesNo,[System.Windows.Forms.MessageBoxIcon]::Warning)
    if ($answer -ne [System.Windows.Forms.DialogResult]::Yes) { return }
    $null = Invoke-Tool $script:Adb @('-s',$script:Device.Serial,'reboot','bootloader')
    Wait-ForFastboot
    $product = Get-FastbootVar 'product'
    if ($product -ne 'ellis') { throw "Fastboot product is '$product', not 'ellis'. No partition was flashed." }
    if (Test-Unlocked) { $script:BootloaderUnlocked = $true; Set-Status 'Bootloader already reports unlocked. Skipping LK writes.'; return }
    Set-Status 'Flashing LK to lk_a…'
    $a = Invoke-Tool $script:Fastboot @('flash','lk_a',$script:LkImage)
    if ($a.ExitCode -ne 0 -or $a.Output -notmatch 'OKAY') { throw 'lk_a did not return OKAY. Stopped; lk_b was not touched.' }
    Set-Status 'lk_a succeeded. Flashing LK to lk_b…'
    $b = Invoke-Tool $script:Fastboot @('flash','lk_b',$script:LkImage)
    if ($b.ExitCode -ne 0 -or $b.Output -notmatch 'OKAY') { throw 'lk_b failed after lk_a succeeded. Stop here and seek ELLIS recovery help. No further writes were run.' }
    $null = Invoke-Tool $script:Fastboot @('reboot','bootloader')
    Wait-ForFastboot
    if (Test-Unlocked) {
        $script:BootloaderUnlocked = $true
        Set-Status 'Fastboot reports that the bootloader is unlocked.'
    } else {
        $choice = [System.Windows.Forms.MessageBox]::Show('The LK writes succeeded, but Fastboot did not report an unlocked flag. Look at the phone bootloader screen. Does it explicitly say the bootloader is unlocked?','Confirm ELLIS unlock state',[System.Windows.Forms.MessageBoxButtons]::YesNo,[System.Windows.Forms.MessageBoxIcon]::Question)
        if ($choice -eq [System.Windows.Forms.DialogResult]::Yes) { $script:BootloaderUnlocked = $true; Set-Status 'User confirmed the phone bootloader screen reports unlocked.' }
        else { $script:BootloaderUnlocked = $false; throw 'Unlock state not confirmed. No boot image will be flashed.' }
    }
    $null = Invoke-Tool $script:Fastboot @('reboot')
    Set-Status 'Phone reboot requested. It may factory-reset. Finish Android setup, enable USB debugging again and reconnect before continuing.'
}
function Download-And-InstallMagisk {
    Ensure-PlatformTools
    if (-not $script:Device) { $null = Detect-Ellis }
    Set-Status 'Fetching the latest official Magisk APK…'
    $headers = @{ 'User-Agent'='Ellis-Root-Assistant'; 'Accept'='application/vnd.github+json' }
    $release = Invoke-RestMethod -Uri 'https://api.github.com/repos/topjohnwu/Magisk/releases/latest' -Headers $headers
    $asset = @($release.assets | Where-Object { $_.name -match '\.apk$' } | Select-Object -First 1)
    if ($asset.Count -eq 0) { throw 'No APK found in official Magisk release. Download it from the official releases page instead.' }
    $magiskFile = Join-Path $script:WorkDir $asset[0].name
    Invoke-WebRequest -Uri $asset[0].browser_download_url -OutFile $magiskFile -UseBasicParsing -Headers @{ 'User-Agent'='Ellis-Root-Assistant' }
    $hash = (Get-FileHash $magiskFile -Algorithm SHA256).Hash
    Set-Status ('Installing official Magisk ' + $release.tag_name + ' - SHA-256: ' + $hash)
    $r = Invoke-Tool $script:Adb @('-s',$script:Device.Serial,'install','-r',$magiskFile)
    if ($r.ExitCode -ne 0 -or $r.Output -notmatch 'Success') { throw 'Magisk installation failed. Complete initial Android setup and authorize USB debugging again.' }
    Set-Status 'Magisk installed. Next, patch the exact stock boot image on this same phone using the Magisk app.'
}
function Push-StockBootImage {
    Ensure-PlatformTools
    if (-not $script:Device) { $null = Detect-Ellis }
    if (-not $script:BootloaderUnlocked) { throw 'Bootloader unlock has not been verified.' }
    if (-not $script:FirmwareConsent.Checked) { throw 'Confirm the selected boot.img matches the installed build fingerprint.' }
    $dialog = New-Object System.Windows.Forms.OpenFileDialog
    $dialog.Title = 'Select boot.img extracted from the exact stock firmware currently installed'
    $dialog.Filter = 'Android image (*.img)|*.img|All files (*.*)|*.*'
    if ($dialog.ShowDialog() -ne [System.Windows.Forms.DialogResult]::OK) { return }
    $item = Get-Item -LiteralPath $dialog.FileName
    if ($item.Length -lt 1MB -or $item.Length -gt 128MB) { throw 'Image size is not plausible for boot.img. Select the raw boot image from the matching firmware package.' }
    $script:StockBoot = Join-Path $script:WorkDir 'stock-boot.img'
    Copy-Item -LiteralPath $dialog.FileName -Destination $script:StockBoot -Force
    $hash = (Get-FileHash $script:StockBoot -Algorithm SHA256).Hash
    Set-Status ('Stock image SHA-256: ' + $hash + ' | Device build: ' + $script:Device.Fingerprint)
    $r = Invoke-Tool $script:Adb @('-s',$script:Device.Serial,'push',$script:StockBoot,'/sdcard/Download/boot.img')
    if ($r.ExitCode -ne 0) { throw 'Could not copy boot.img to the phone.' }
    Set-Status 'boot.img copied. In Magisk, tap Install > Select and Patch a File > Download/boot.img.'
}
function Open-Magisk {
    Ensure-PlatformTools
    if (-not $script:Device) { $null = Detect-Ellis }
    $r = Invoke-Tool $script:Adb @('-s',$script:Device.Serial,'shell','monkey','-p','com.topjohnwu.magisk','1')
    if ($r.ExitCode -ne 0) { throw 'Could not open Magisk. Install the official app first.' }
    Set-Status 'Magisk opened. Tap Install > Select and Patch a File > Download/boot.img. Wait until Magisk confirms the patched image was saved.'
}
function Retrieve-PatchedBoot {
    Ensure-PlatformTools
    if (-not $script:Device) { $null = Detect-Ellis }
    $r = Invoke-Tool $script:Adb @('-s',$script:Device.Serial,'shell','ls','-1t','/sdcard/Download')
    if ($r.ExitCode -ne 0) { throw 'Could not list phone Download folder.' }
    $names = @($r.Output -split '\r?\n' | Where-Object { $_ -match '^magisk_patched.*\.img$' } | Select-Object -First 1)
    if ($names.Count -eq 0) { throw 'No magisk_patched*.img found. Finish the patch operation inside Magisk first.' }
    $remote = '/sdcard/Download/' + $names[0].Trim()
    $script:PatchedBoot = Join-Path $script:WorkDir 'magisk_patched.img'
    $pull = Invoke-Tool $script:Adb @('-s',$script:Device.Serial,'pull',$remote,$script:PatchedBoot)
    if ($pull.ExitCode -ne 0 -or -not (Test-Path $script:PatchedBoot)) { throw 'Could not retrieve the patched image.' }
    $hash = (Get-FileHash $script:PatchedBoot -Algorithm SHA256).Hash
    Set-Status ('Patched image retrieved. SHA-256: ' + $hash)
}
function Flash-PatchedBoot {
    Ensure-PlatformTools
    if (-not $script:BootloaderUnlocked) { throw 'Bootloader unlock has not been verified.' }
    if (-not $script:PatchedBoot -or -not (Test-Path $script:PatchedBoot)) { throw 'Retrieve the Magisk-patched image first.' }
    $answer = [System.Windows.Forms.MessageBox]::Show('This writes the Magisk-patched boot image to the active boot partition. Only continue if it was patched on this exact phone from the exact installed stock build.','Confirm boot image flash',[System.Windows.Forms.MessageBoxButtons]::YesNo,[System.Windows.Forms.MessageBoxIcon]::Warning)
    if ($answer -ne [System.Windows.Forms.DialogResult]::Yes) { return }
    if (-not $script:Device) { $null = Detect-Ellis }
    $null = Invoke-Tool $script:Adb @('-s',$script:Device.Serial,'reboot','bootloader')
    Wait-ForFastboot
    if ((Get-FastbootVar 'product') -ne 'ellis') { throw 'Fastboot product mismatch. No image was flashed.' }
    if (-not (Test-Unlocked)) { throw 'Bootloader no longer reports unlocked. Refusing to flash.' }
    $hasSlot = Get-FastbootVar 'has-slot:boot'
    $slot = Get-FastbootVar 'current-slot'
    if ($hasSlot -match '^(yes|true|1)$') {
        if ($slot -notmatch '^(a|b)$') { throw 'Slotted boot partition found but active slot could not be identified. No flash performed.' }
        $partition = 'boot_' + $slot
    } elseif ($hasSlot -match '^(no|false|0)$') {
        $partition = 'boot'
    } else { throw 'Could not determine boot partition layout. No flash performed.' }
    Set-Status ('Flashing detected active partition ' + $partition)
    $r = Invoke-Tool $script:Fastboot @('flash',$partition,$script:PatchedBoot)
    if ($r.ExitCode -ne 0 -or $r.Output -notmatch 'OKAY') { throw 'Patched boot flash did not report success. Stop; do not run more flash commands.' }
    $null = Invoke-Tool $script:Fastboot @('reboot')
    Set-Status 'Reboot requested. Wait for Android, unlock the screen, open Magisk, then press Verify root.'
}
function Verify-Root {
    Ensure-PlatformTools
    $serial = Get-AdbSerial
    $null = Invoke-Tool $script:Adb @('-s',$serial,'shell','monkey','-p','com.topjohnwu.magisk','1')
    Start-Sleep -Seconds 2
    $r = Invoke-Tool $script:Adb @('-s',$serial,'shell','su','-c','id')
    if ($r.Output -match 'uid=0') { Set-Status 'ROOT CONFIRMED: su returned uid=0.' }
    else { Set-Status 'Root not confirmed. Open Magisk, approve the Superuser request if it appears, then press Verify root again.' }
}
function Run-Safe([scriptblock]$Action) {
    try { & $Action }
    catch {
        Write-Log ('ERROR: ' + $_.Exception.Message)
        [System.Windows.Forms.MessageBox]::Show($_.Exception.Message,'Ellis Root Assistant',[System.Windows.Forms.MessageBoxButtons]::OK,[System.Windows.Forms.MessageBoxIcon]::Error) | Out-Null
        Set-Status 'Stopped. No later operations were run.'
    }
}

$form = New-Object System.Windows.Forms.Form
$form.Text = 'ELLIS ROOT - Windows Assistant'
$form.Size = New-Object System.Drawing.Size(1000,850)
$form.MinimumSize = New-Object System.Drawing.Size(900,760)
$form.StartPosition = 'CenterScreen'
$form.BackColor = [System.Drawing.Color]::FromArgb(24,26,31)
$form.ForeColor = [System.Drawing.Color]::White
$title = New-Object System.Windows.Forms.Label
$title.Text = 'ELLIS ROOT'
$title.Font = New-Object System.Drawing.Font('Segoe UI',22,[System.Drawing.FontStyle]::Bold)
$title.ForeColor = [System.Drawing.Color]::FromArgb(255,155,66)
$title.Location = New-Object System.Drawing.Point(20,14)
$title.Size = New-Object System.Drawing.Size(420,42)
$form.Controls.Add($title)
$subtitle = New-Object System.Windows.Forms.Label
$subtitle.Text = 'Moto G Pure device-specific rooting assistant - Windows 10/11'
$subtitle.Location = New-Object System.Drawing.Point(22,58)
$subtitle.Size = New-Object System.Drawing.Size(880,24)
$form.Controls.Add($subtitle)
$script:StatusLabel = New-Object System.Windows.Forms.Label
$script:StatusLabel.Text = 'Download Google ADB/Fastboot, then connect the phone with USB debugging enabled.'
$script:StatusLabel.Location = New-Object System.Drawing.Point(22,86)
$script:StatusLabel.Size = New-Object System.Drawing.Size(930,38)
$script:StatusLabel.ForeColor = [System.Drawing.Color]::FromArgb(255,198,130)
$form.Controls.Add($script:StatusLabel)
$flow = New-Object System.Windows.Forms.FlowLayoutPanel
$flow.Location = New-Object System.Drawing.Point(20,132)
$flow.Size = New-Object System.Drawing.Size(940,300)
$flow.WrapContents = $true
$flow.AutoScroll = $true
$flow.BackColor = [System.Drawing.Color]::FromArgb(30,32,38)
$form.Controls.Add($flow)
function New-ActionButton([string]$Text,[scriptblock]$Action) {
    $b = New-Object System.Windows.Forms.Button
    $b.Text = $Text
    $b.Width = 220
    $b.Height = 48
    $b.Margin = New-Object System.Windows.Forms.Padding(8)
    $b.FlatStyle = 'Flat'
    $b.BackColor = [System.Drawing.Color]::FromArgb(53,57,66)
    $b.ForeColor = [System.Drawing.Color]::White
    $b.Add_Click({ Run-Safe $Action }.GetNewClosure())
    $flow.Controls.Add($b)
}
New-ActionButton '1. Download Google ADB/Fastboot' { Ensure-PlatformTools; Set-Status 'Platform-Tools ready.' }
New-ActionButton '2. Detect exact ELLIS variant' { $null = Detect-Ellis }
New-ActionButton '3. Back up shared phone storage' { Backup-SharedStorage }
New-ActionButton '4. Select official LineageOS lk.img' { Select-LkImage }
New-ActionButton '5. Unlock ELLIS bootloader' { Unlock-Ellis }
New-ActionButton '6. Install official Magisk APK' { Download-And-InstallMagisk }
New-ActionButton '7. Select/push matching stock boot.img' { Push-StockBootImage }
New-ActionButton '8. Open Magisk to patch boot.img' { Open-Magisk }
New-ActionButton '9. Retrieve Magisk-patched image' { Retrieve-PatchedBoot }
New-ActionButton '10. Flash patched boot image' { Flash-PatchedBoot }
New-ActionButton '11. Verify actual root access' { Verify-Root }
New-ActionButton 'Open official ELLIS instructions' { Start-Process 'https://lineageos.github.io/lineage_wiki/devices/ellis/install/' }
New-ActionButton 'Open official ELLIS downloads' { Start-Process 'https://download.lineageos.org/devices/ellis' }
New-ActionButton 'Open official Magisk releases' { Start-Process 'https://github.com/topjohnwu/Magisk/releases/latest' }
$script:BackupConsent = New-Object System.Windows.Forms.CheckBox
$script:BackupConsent.Text = 'I backed up important data, removed Google accounts to avoid FRP, and understand unlocking may erase the phone.'
$script:BackupConsent.Location = New-Object System.Drawing.Point(24,444)
$script:BackupConsent.Size = New-Object System.Drawing.Size(920,36)
$script:BackupConsent.ForeColor = [System.Drawing.Color]::White
$form.Controls.Add($script:BackupConsent)
$script:FirmwareConsent = New-Object System.Windows.Forms.CheckBox
$script:FirmwareConsent.Text = 'I verified the selected stock boot.img comes from the exact installed build fingerprint shown in Device Check.'
$script:FirmwareConsent.Location = New-Object System.Drawing.Point(24,478)
$script:FirmwareConsent.Size = New-Object System.Drawing.Size(920,30)
$script:FirmwareConsent.ForeColor = [System.Drawing.Color]::White
$form.Controls.Add($script:FirmwareConsent)
$warning = New-Object System.Windows.Forms.Label
$warning.Text = 'SAFETY: This helper refuses unknown models, unknown LK images, unknown boot layouts and unverified unlock state. The patched lk.img must come from the official LineageOS ELLIS downloads page.'
$warning.Location = New-Object System.Drawing.Point(24,516)
$warning.Size = New-Object System.Drawing.Size(920,46)
$warning.ForeColor = [System.Drawing.Color]::FromArgb(255,190,115)
$form.Controls.Add($warning)
$script:LogBox = New-Object System.Windows.Forms.TextBox
$script:LogBox.Location = New-Object System.Drawing.Point(22,570)
$script:LogBox.Size = New-Object System.Drawing.Size(938,220)
$script:LogBox.Multiline = $true
$script:LogBox.ScrollBars = 'Vertical'
$script:LogBox.ReadOnly = $true
$script:LogBox.BackColor = [System.Drawing.Color]::FromArgb(12,13,16)
$script:LogBox.ForeColor = [System.Drawing.Color]::FromArgb(220,224,230)
$script:LogBox.Font = New-Object System.Drawing.Font('Consolas',9)
$form.Controls.Add($script:LogBox)
Write-Log 'Ellis Root Windows Assistant started.'
Write-Log 'ELLIS unlock instructions are based on the current LineageOS device guide.'
Write-Log 'No partition writes occur until model, backup, selected LK image and confirmation checks pass.'
[void]$form.ShowDialog()
