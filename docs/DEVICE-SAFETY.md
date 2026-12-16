# Device safety and compatibility

The app targets Android API 31+ and uses no native ABI-specific code, so it can run on ARM64 Android devices. This does not establish that a specific Moto G Pure variant can be bootloader-unlocked.

Confirm exact model number, carrier SKU, software build and unlock eligibility directly with Motorola. Carrier and DISH Wireless software channels and bootloader policy may vary. The Android public SDK does not provide a trustworthy universal API for carrier channel or unlock permission; Ellis Root intentionally does not guess.

Magisk's official process requires patching the boot image from the exact firmware currently installed. Never use an image from another build. Unlocking typically erases user data. Preserve untouched original firmware and verify hashes before manual operations.

This initial version provides device diagnostics, a file picker, SHA-256 hashing, local history and root checks. It does not unlock, exploit, flash, patch images or claim firmware compatibility. The Windows companion is inspection-only.
