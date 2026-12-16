# Ellis Root

## <a href="https://github.com/joeyfrogge-jpg/Ellis-Root/releases/latest/download/Ellis-Root.apk">⬇ Download Ellis-Root.apk</a>

[Download latest APK](https://github.com/joeyfrogge-jpg/Ellis-Root/releases/latest/download/Ellis-Root.apk) · [SHA-256 checksum](https://github.com/joeyfrogge-jpg/Ellis-Root/releases/latest/download/SHA256SUMS.txt) · [All releases](https://github.com/joeyfrogge-jpg/Ellis-Root/releases)


**Device:** Motorola moto g pure — codename `ellis`  
**Package:** `com.ellisroot.manager`  
**Android:** 12+ (API 31+)  
**Architecture:** ARM64-compatible (no device-specific native library)

Ellis Root is a diagnostics and guided rooting-preparation app. It does not exploit Android, bypass a carrier restriction, force an unlock, or flash an image without a separately verified manual process.

## Current functionality

- Reads the installed phone's manufacturer, model, product, codename, Android version and build fingerprint.
- Checks for the Magisk manager app separately from actual superuser access.
- Reports root only when `su -c id` successfully returns `uid=0`.
- Lets the user select a firmware image/package through Android's document picker and calculate SHA-256.
- Keeps a small local inspection history.
- Includes device-safety notes and a Windows ADB/Fastboot read-only inspection script.

## Build

GitHub Actions builds and tests the Android project on pushes to `main`. The debug APK is signed by the Android debug key and is installable for testing. A production-signed release APK is built only after repository secrets are configured.

### Optional release signing secrets

Set these repository Actions secrets to enable the release APK:

- `ANDROID_KEYSTORE_BASE64`: base64-encoded Java keystore
- `ANDROID_KEYSTORE_PASSWORD`
- `ANDROID_KEY_ALIAS`
- `ANDROID_KEY_PASSWORD`

Never commit a keystore or passwords to the repository. If these secrets are absent, the workflow creates only the debug APK.

## Install

Download `Ellis-Root.apk` from the latest successful Actions artifact or a tagged GitHub Release, verify its SHA-256 against `SHA256SUMS.txt`, then open it on the phone and approve installation from the browser/files app.

## Rooting limitations

A Moto G Pure being identified as `ellis` does not prove its exact XT2163 variant or carrier software is eligible for Motorola bootloader unlock. Unlocking is a separate, device-owner action and can erase user data. Check Motorola's current eligibility process before doing anything destructive. Do not use boot images from another model or build.

The official Magisk installation flow expects the bootloader to be unlocked and a matching image from the exact installed firmware. Ellis Root deliberately does not download random firmware, claim an image is compatible based on filename, or perform a silent flash.

See [device safety notes](docs/DEVICE-SAFETY.md) and the [Windows companion](windows-companion/README.md).
