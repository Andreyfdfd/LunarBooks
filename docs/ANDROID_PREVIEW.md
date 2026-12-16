# Lunar Books 0.3.0-dev.1 • internal Android preview

[GitHub Actions build and checks](https://github.com/Andreyfdfd/LunarBooks/actions/runs/49717348977) · [Temporary artifact](https://github.com/Andreyfdfd/LunarBooks/actions/runs/49717348977/artifacts/16962312273)

The artifact includes the independently built debug APK and SHA256SUMS. Retention is seven days. The local APK uses a separate ephemeral debug certificate. Stick to one source for testing. Switching signatures may require uninstalling, clearing local copies and annotations. Export the profile first and keep all original books.

Local file LunarBooks-0.3.0-dev.1-arm64-debug.apk (118483546 bytes)
SHA256 e2b8a337eebbf7993f5359c44b6b603790846c848aebb4ef48e98183a51ca62a

Local Gradle assembleDebug passed. Android apksigner verified v2, ZIP integrity passed and both packaged assets matched the pinned originals byte for byte. Flutter engine ABI arm64-v8a. Package dev.lunar.lunar_books. Android API 24 minimum. No physical device or emulator run yet.

Try importing a disposable book twice, opening it offline, changing type size, adding a bookmark, closing and reopening. Test PDF zoom and audio seek separately. Current limitations include foreground audio, no DRM, strict XML parsing and app-private copies. See apps/lunar_books/README.md for reproduction. No stable release or public distribution clearance.
