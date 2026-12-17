# Ellis Root

Ellis Root is a device-assistance project for the Motorola Moto G Pure (`ellis`). It checks the exact device variant, reports boot and firmware state, verifies downloads, helps prepare backups, and verifies root after installation.

It does **not** turn a locked stock phone into a one-tap LineageOS flasher. For the actual unlock and flash steps, a computer-side helper is still required.

## Downloads

- **[Download Ellis-Root.apk](https://github.com/joeyfrogge-jpg/Ellis-Root/releases/latest/download/Ellis-Root.apk)**
- **[Download Windows Root Assistant](https://github.com/joeyfrogge-jpg/Ellis-Root/releases/latest/download/Ellis-Root-Windows.zip)**
- [Latest GitHub Release and checksums](https://github.com/joeyfrogge-jpg/Ellis-Root/releases/latest)

**Target:** Motorola moto g pure — codename `ellis`  
**Supported exact variants in the current LineageOS guide:** XT2163-1, XT2163-2, XT2163-4, XT2163-6, XT2163-7 and XT2163DL  
**Android APK package:** `com.ellisroot.manager`  
**Android:** 12+ (API 31+)  
**Architecture:** ARM64-compatible

## What the Android app does

The APK is a phone-side dashboard and verifier. It can:

1. Detect the device family and compare the reported model against the supported `XT2163` variants.
2. Report Android version, build fingerprint, flash-lock state, Verified Boot state, and whether a superuser command actually returns `uid=0`.
3. Calculate SHA-256 hashes for user-selected images or ZIP files.
4. Open the official LineageOS ELLIS install guide, official downloads page, and official Magisk release page.
5. Keep a local history of inspected files and device snapshots.

## What still requires the computer helper

The repository keeps the Windows assistant because the stock, locked Moto G Pure cannot be reflashed by a normal APK on the same phone. The external helper performs the PC-side ADB/Fastboot workflow that Android itself cannot do from a locked device.

## Safety requirements

Unlocking can erase all user data. The shared-storage backup does not include app-private data, authenticator secrets, or cloud-only data. Remove Google accounts first to avoid Factory Reset Protection. Never mix firmware or images from different models or builds. Do not relock the bootloader after modifying partitions. Stop if the exact model, unlock state, partition layout, or command result is ambiguous.

The patched `lk.img` must come from the official LineageOS ELLIS downloads page, not a third-party unlock kit.

## Build and signing

GitHub Actions runs unit tests and lint, builds the APK, verifies its Android package ID and signature, computes SHA-256 checksums, and publishes both the APK and Windows companion in the latest release.

The debug APK is signed for installation and testing. A production release APK is produced only if the repository owner configures the optional Android signing secrets:
- `ANDROID_KEYSTORE_BASE64`
- `ANDROID_KEYSTORE_PASSWORD`
- `ANDROID_KEY_ALIAS`
- `ANDROID_KEY_PASSWORD`

Never commit a keystore or its passwords.
