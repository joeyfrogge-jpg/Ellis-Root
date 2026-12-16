# Ellis Root

## Downloads

- **[Download Ellis-Root.apk](https://github.com/joeyfrogge-jpg/Ellis-Root/releases/latest/download/Ellis-Root.apk)**
- **[Download Windows Root Assistant](https://github.com/joeyfrogge-jpg/Ellis-Root/releases/latest/download/Ellis-Root-Windows.zip)**
- [Latest GitHub Release and checksums](https://github.com/joeyfrogge-jpg/Ellis-Root/releases/latest)

**Target:** Motorola moto g pure — codename `ellis`  
**Supported exact variants in the current LineageOS guide:** XT2163-1, XT2163-2, XT2163-4, XT2163-6, XT2163-7 and XT2163DL  
**Android APK package:** `com.ellisroot.manager`  
**Android:** 12+ (API 31+)  
**Architecture:** ARM64-compatible

Ellis Root is a phone-side dashboard plus a Windows USB assistant. The APK alone cannot reflash the locked bootloader on the same phone. The Windows companion performs the PC-side ADB/Fastboot work.

## What the complete assistant does

1. Downloads Google's official Android Platform-Tools.
2. Detects the connected device and stops unless it reports ELLIS and an exact supported XT2163 variant.
3. Backs up user-accessible shared storage to the PC.
4. Follows the current ELLIS-specific [LineageOS unlock instructions](https://lineageos.github.io/lineage_wiki/devices/ellis/install/), which specify the patched `lk.img` written to `lk_a` and `lk_b`. That guide says not to use the ordinary Motorola unlock-code method for ELLIS.
5. Downloads and installs the official Magisk APK.
6. Transfers the stock boot image that matches the installed firmware, opens Magisk for its on-device patch step, and retrieves the patched image.
7. Detects the boot partition layout, flashes the active boot partition, reboots, and verifies actual superuser access by checking for `uid=0`.

The one necessary phone-side action is selecting the matching stock boot image and tapping Magisk's patch operation. Magisk's official process requires the image to be patched for the same device. See the [official Magisk installation guide](https://github.com/topjohnwu/Magisk/blob/master/docs/install.md).

## Critical safety requirements

Unlocking can erase all user data. The shared-storage backup does not include app-private data, authenticator secrets or cloud-only data. Remove Google accounts first to avoid Factory Reset Protection. Never mix firmware or images from different models/builds. Do not relock the bootloader after modifying partitions. The helper stops if the exact model, unlock state, partition layout or command result is ambiguous.

The patched `lk.img` must be obtained from the [official LineageOS ELLIS downloads page](https://download.lineageos.org/devices/ellis), not a third-party unlock kit.

## Build and signing

GitHub Actions runs unit tests and lint, builds the APK, verifies its Android package ID and signature, computes SHA-256 checksums, and publishes both the APK and Windows companion in the latest release.

The debug APK is signed for installation/testing. A production release APK is produced only if the repository owner configures the optional Android signing secrets:
- `ANDROID_KEYSTORE_BASE64`
- `ANDROID_KEYSTORE_PASSWORD`
- `ANDROID_KEY_ALIAS`
- `ANDROID_KEY_PASSWORD`

Never commit a keystore or its passwords.
