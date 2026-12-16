# Lunar Books — Foundation 0.1.0
Status: architecture proposal; implementation and platform builds pending.

## Stack decision
Provisional Flutter/Dart shared UI and pure Dart domain core for Windows x64 and Android. Validate SDK, native PDF/audio plugins, accessibility, licensing and release packaging on both targets before locking versions. SQLite behind repository interfaces; no cloud dependency.

## Modules
- packages/books_core: Book, Edition, Locator, ReadingProgress, Bookmark, Annotation, AudioProgress; use cases and repository ports.
- packages/books_storage: SQLite schema, transactional migrations, import staging, backup/export.
- packages/books_formats: TXT, EPUB, FB2, PDF adapters; MOBI feasibility later. Stable format-specific locators, not screen page numbers.
- apps/lunar_books: adaptive navigation, library, reader, audio, settings, about.
- Platform adapters: Android Storage Access Framework and media session; Windows file picker and media controls. Store persistent access handles separately from book identity.
- Import uses streaming hashes, bounded parsing, duplicate detection and cancellation. Never modify originals. Sanitize markup, prohibit archive traversal and external resource loading.
- Background indexing and thumbnail generation; virtualized library; no animation-driven list rebuilds.
- Offline profile, explicit backup/restore; sync is optional future work with conflict handling.
- Reader themes: light, sepia, dark; scalable typography, keyboard and touch navigation.

## Brand
Use approved MusicLocal moon and original Lunar Cat after provenance/license verification. Palette #0C0C0F #111114 #19191D #FFDF00 #FFFFFF; full/reduced/off motion, impulse 880ms, max 3. Russian/English. Reader theme independent of shell.

## Ecosystem
Website: https://lunar-web-lovat.vercel.app/
Music Local: https://github.com/Andreyfdfd/MusicLocal
Downloader: https://github.com/Andreyfdfd/LunarDownloader
Converter: https://github.com/Andreyfdfd/LunarConverter
Shell: https://github.com/Andreyfdfd/LunarShell
Use explicit user-initiated external links. Future versioned import/export contracts; no hard runtime dependency on sibling apps. Yandex Books: research authorized API/export only; availability not assumed.

## Roadmap
- 0.1 Foundation: SDK scaffold, core, fixtures, CI for Windows and Android.
- 0.2 Library: import, search, metadata, collections.
- 0.3 Reader: EPUB/FB2/TXT/PDF, progress, notes, accessibility.
- 0.4 Audiobooks: chapters, playback speed, background controls, sleep timer.
- 0.5 Ecosystem: links, interoperability, original assets, provider feasibility.
- Protected Easter egg: repeated taps on Lunar Cat in About reveal “Посвящается Данилке. Это приложение создано по просьбе Данилки и специально для него. Но пользоваться им может каждый.” English equivalent; preserve on both platforms. No personal data beyond nickname.
- 0.9 RC: security, performance, migration and device tests, signed release packaging where available.
- 1.0 stable: Windows installer and Android APK, checksums and release notes.

## Acceptance
Both platforms import identical fixtures and restore equivalent locators; corrupt inputs fail safely; no original files changed; offline reading works; accessibility and reduced motion verified. CI must report actual results. No release claims before builds and smoke tests.


## Product-specific launcher identity (owner requirement)
Lunar Books must use a distinct open-book launcher icon, not the Music Local moon. Use Lunar yellow #FFDF00 on dark #111114, simple recognizable geometry, no unnecessary detail. Android adaptive foreground/background and monochrome themed icon; verify circular and rounded-square masks and small sizes. Apply the same book identity to Windows packaging where applicable. Keep original moon inside the app as shared branding and preserve Lunar Cat and Danilka dedication. Do not modify Music Local assets or launcher. Verify installed icons on both platforms before marking complete.
