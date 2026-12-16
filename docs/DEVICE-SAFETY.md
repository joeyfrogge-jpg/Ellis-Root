# Device safety and compatibility

The Motorola moto g pure is identified by codename `ellis`. The LineageOS device page lists supported model numbers XT2163-1, XT2163-2, XT2163-4, XT2163-6, XT2163-7 and XT2163DL. A model-number match still does not prove that a carrier SKU is eligible for Motorola bootloader unlocking.

## Root prerequisites

1. Confirm the exact model/SKU and installed build fingerprint on the phone.
2. Check the OEM unlocking option and Motorola's official bootloader eligibility process.
3. Back up all personal data before unlocking; bootloader unlocking commonly performs a factory reset.
4. Use stock firmware that matches the exact model and installed build.
5. Follow the official Magisk installation guide. It expects the bootloader to be unlocked and the correct boot-related image from the matching firmware.
6. Preserve the untouched original image as a recovery copy and verify hashes before manual flashing.

## Carrier limitation

Motorola's bootloader process is a separate eligibility check. Carrier-sold variants may be excluded or restricted even when an otherwise similar retail model can unlock. Ellis Root cannot change Motorola's or a carrier's decision.

## App behavior

The app provides diagnostics, a firmware file picker, SHA-256 hashing, local history and a root check. It does not unlock, exploit, patch, flash, or claim firmware compatibility. The Windows helper queries ADB/Fastboot information only and does not write partitions.
