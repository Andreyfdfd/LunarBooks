# Lunar Books • Android preview

Тестовая версия для Android ARM64. Нужны Flutter 3.50.3, JDK 21, Android SDK 36, Python 3 и доступ к оригиналам MusicLocal. Из корня репозитория выполните команды ниже. Импорт сохраняет копию в закрытом каталоге приложения. Удаление приложения удалит копии и заметки. Экспорт JSON переносит заметки, полки, закладки и прогресс, без самих книг. Сначала импортируйте те же файлы, затем восстановите профиль.

Internal Android arm64 preview. Use Flutter 3.50.3, JDK 21, Android SDK 36, Python 3 and access to MusicLocal. Run from repository root. Imports are private copies. Uninstalling clears them. Profile JSON carries reading progress, shelves, bookmarks and notes only. Reimport identical files before restoring.

```sh
python tool/brand.py ../MusicLocal
cd apps/lunar_books
flutter pub get --enforce-lockfile
flutter test --no-pub
flutter build apk --debug --target-platform android-arm64 --no-pub
```

Omit the MusicLocal path to fetch the pinned originals. See tool/brand.py for source revision and digests. Owner-directed internal use only. No public asset license or distribution clearance is assumed. Do not publish this debug build. Android debug signing is local to the build machine.

For core tests run dart pub get --enforce-lockfile and dart test in each packages/books_* directory. Storage tests need a host SQLite shared library. Tests use synthetic data.

Current limits include strict XML EPUB, no DRM, text up to 32 MiB before parsing, PDF up to 256 MiB and audio up to 2 GiB. Foreground audio only. PDF, audio and Android file picker need device validation. The Windows runner is pending.
