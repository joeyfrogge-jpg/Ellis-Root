# Ellis Root Windows Assistant

This is the computer-side rooting assistant for the Motorola moto g pure (codename ELLIS). The Android APK cannot reflash its own locked bootloader; ADB/Fastboot operations must run from a connected PC.

## Start

1. Download the **Ellis-Root-Windows.zip** asset from the [latest GitHub Release](https://github.com/joeyfrogge-jpg/Ellis-Root/releases/latest).
2. Extract the ZIP to a folder.
3. Double-click `Run-Ellis-Root.cmd`.
4. Connect the phone using a data USB cable. Enable Developer options and USB debugging, then approve the computer authorization prompt.
5. Use the assistant buttons in order. It downloads Google's official Platform-Tools and the official Magisk release when needed.

## Device-specific unlock path

The current [LineageOS ELLIS installation guide](https://lineageos.github.io/lineage_wiki/devices/ellis/install/) says this device is unlocked by flashing its patched `lk.img` to both `lk_a` and `lk_b`. It specifically says not to request an OEM unlock code or use another unlock method for ELLIS.

Get `lk.img` only through the [official LineageOS ELLIS downloads page](https://download.lineageos.org/devices/ellis), then choose that file in the assistant. The assistant refuses to write unless Android reports codename `ellis` and one of these exact model numbers is detected:

- XT2163-1
- XT2163-2
- XT2163-4
- XT2163-6
- XT2163-7
- XT2163DL

Do not continue if the phone model cannot be confirmed. Do not use an LK file from another model or a third-party unlock package.

## Root flow

The helper backs up user-accessible shared storage, flashes the ELLIS-specific LK file to both LK slots, checks the unlock state, obtains the official Magisk APK, transfers the matching stock `boot.img` to the phone, opens Magisk for its supported image-patching operation, retrieves the patched image, determines the boot partition layout from Fastboot, flashes the active boot partition, and checks whether `su -c id` returns `uid=0`.

**One required phone-side action:** Magisk's official procedure requires the user to select the stock boot image and tap the patch/install operation inside the Magisk app. The helper does the PC-side transfer and flash work around that action. It does not silently control the Magisk screen.

## Before unlocking

- Bootloader unlocking can factory-reset the phone. Back up photos, downloads and other shared files, and separately verify contacts, messages, app-private data, authenticator recovery codes and cloud backups.
- Remove Google accounts first to avoid Factory Reset Protection after a reset.
- The included shared-storage backup does not include private app data.
- Confirm the stock `boot.img` came from the exact build fingerprint shown by the device check. A mismatched boot image can cause a boot loop or prevent the phone from starting.
- Do not relock the bootloader after installing modified partitions.
- Stop on any error. The helper stops after failed or ambiguous operations rather than trying random commands.

The latest Google Platform-Tools are downloaded from Google's official Android Developers link. Magisk is downloaded from the official `topjohnwu/Magisk` GitHub release endpoint.

Logs and backups are stored under `%LOCALAPPDATA%\EllisRoot`.
