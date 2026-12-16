# Lunar Books — master roadmap
Status: Android preview in development on feature/offline-reader. Platform smoke tests and public release pending.

### Tested increments (Linux host, Flutter 3.50.3)
- [x] Build internal ARM64 Android debug APK, verify local signature and upload separate CI artifact. See [preview notes](docs/ANDROID_PREVIEW.md). Device tests pending.
- [x] Domain records and stable locators. SQLite profile, staged streaming imports, deduplication, cancellation, notes, metadata overrides and versioned personal-data restore for identical files.
- [x] TXT encodings and inert FB2 / EPUB text extraction with synthetic parser tests.
- [x] Widget tests for compact Russian and wide English layouts, opening a book, advancing a page, persisting a bookmark and revealing the protected Lunar Cat dedication.
- [ ] Verify file picking, reading, audio, PDF, lifecycle and accessibility on physical Android and Windows targets. Confirm rights before public distribution.

## Mission and constraints
Local-first book and audiobook library for Windows x64 and Android, equal first-class targets. Independent indie Lunar ecosystem product, no mandatory subscription, account, cloud or telemetry. Russian and English UI, system language default and manual override. Preserve user files and privacy. Prefer reliability, speed, simplicity and accessibility over decorative complexity.

## 0.1 Foundation
- [x] Inspect existing repository and sibling MusicLocal standards: AGENTS.md, docs/lunar-flow/design-system.md, musiclocal/design_tokens.json, Android contracts and approved assets. Check lowercase agents.md in other sibling repositories if useful.
- [ ] Validate Flutter/Dart as provisional stack against Windows/Android PDF, audio, file access, accessibility, packaging and dependency licenses. Document ADR and pin compatible versions; change stack only with evidence.
- [ ] Create shared pure Dart domain core, storage and format packages, adaptive app and platform adapters; keep platform code behind interfaces.
- [ ] Define Book, Edition, Author, Series, Locator, ReadingProgress, Bookmark, Annotation, AudioProgress, Collection and repository contracts. Stable IDs and format-specific locators independent of display pagination.
- [ ] SQLite transactional migrations, separate test profiles, fixture data, atomic writes, background tasks and cancellation. Explicit backup/restore with versioned manifest.
- [ ] Add README RU/EN, development instructions, gitignore, dependency lockfiles, license decision record, CI for Windows and Android, formatting/lint/unit/integration tests. Do not invent a license on owner's behalf.
- [x] Work on feature branch; keep main stable. PowerShell scripts show progress, counts or activity for long stages.

## 0.2 Library
- [ ] Import individual files and directories where platform permits; Android SAF persistent permissions, Windows file picker. Handle revoked permissions, moved/missing files and removable storage.
- [ ] EPUB, FB2, TXT, PDF; investigate MOBI support and document limitations. Support common audiobook files MP3, M4B, M4A, FLAC, OGG where platform codecs permit.
- [ ] Streaming hashes, duplicate detection, metadata and covers, author/series grouping, favorites, collections, history, recent books, continue reading, search and sorting.
- [ ] Background indexing, bounded thumbnail cache, virtualized lists, responsive progress and cancellation. Never alter original files.
- [ ] Empty/error/loading states, manual metadata overrides stored separately, safe removal from library without deleting source files by default.

## 0.3 Reader
- [ ] EPUB/FB2/TXT reflow and PDF fixed-layout reader, table of contents, chapter navigation, search within book, bookmarks, highlights, quotes and notes; export personal notes.
- [ ] Restore stable reading location across window resize, font changes and devices; persist progress reliably on suspend/close.
- [ ] Font size/family, line spacing, margins, light/sepia/dark reading themes independent of app shell, fullscreen distraction-free mode, keyboard and touch navigation, PDF zoom.
- [ ] Accessible semantics, focus, scalable text, contrast, screen-reader testing. Respect Android back behavior and Windows keyboard shortcuts.
- [ ] Handle Cyrillic, Unicode and common TXT encodings including UTF-8, UTF-16 BOM and Windows-1251. No remote HTML resources or scripts by default.

## 0.4 Audiobooks
- [ ] Chapter-aware playback, resume, seek, skip, speed, sleep timer, queue and bookmarks.
- [ ] Android background playback/media notification/audio focus and Windows media controls; handle interruption, headset disconnect, suspend and errors.
- [ ] Local cover/metadata; support folder-based multi-file books and embedded chapters where available. Do not require MusicLocal installation.
- [ ] Reading/listening history, time and completed books, yearly recap with accurate local statistics and no invented data.

## 0.5 Lunar identity and ecosystem
- [ ] Reuse original approved moon (MusicLocal assets/local_music_moon.png) and original Lunar Cat mascot; locate exact cat asset in source history/catalog, verify provenance/license before copying. No generated substitutes. Preserve original pixels/proportions.
- [ ] Import/adapt approved design tokens: deep #0C0C0F, background #111114, surface #19191D, accent #FFDF00, hover #FFE84A, pressed #E6C900, text #FFFFFF, muted #B8B8C0, dim #8C8C96. Use 24-unit icon grid, 1.65 stroke, rounded ends, spacing 8/16/24/32, radii 10/16/22. Adapt composition to books rather than copying music-specific dimensions.
- [ ] Home: moon hero, restrained procedural wave, continue reading/listening, history and quick routes. Adaptive desktop sidebar and mobile navigation, responsive layouts, no clipped text. Keep reading surface calm.
- [ ] Motion: full/reduced/off, local impulse decay 880 ms, max 3 impulses, navigation 200 ms, page 230 ms; stop offscreen/background animation; never rebuild library rows for wave frames. Yearly recap may share wave phase.
- [ ] About/settings ecosystem section with user-initiated links: https://lunar-web-lovat.vercel.app/ ; https://github.com/Andreyfdfd/MusicLocal ; https://github.com/Andreyfdfd/LunarDownloader ; https://github.com/Andreyfdfd/LunarConverter ; https://github.com/Andreyfdfd/LunarShell . Include LunarBooks repository and feedback link. Site integration via separate change to Lunar-Web after product status is accurate; no fake downloads.
- [ ] Versioned interoperability contracts for Converter (format conversion), Downloader (authorized imports), Music Local (optional audio interoperability), Shell (future CLI). No hard runtime dependencies. Optional future sync with explicit opt-in, conflict resolution and no mandatory server.
- [ ] Research Yandex Books authorized API, export, deep links and licensing; record findings. No DRM bypass, credential scraping or unsupported claims. If integration unavailable, keep local import fully functional.
- [ ] Protected Easter egg: repeated taps on original Lunar Cat in About reveal RU: “Посвящается Данилке. Это приложение создано по просьбе Данилки и специально для него. Но пользоваться им может каждый.” EN: “Dedicated to Danilka. This app was created at Danilka's request, especially for him. But everyone is welcome to use it.” Signed Lunar. Both platforms, reduced-motion support, dismissible, no additional personal data. Preserve without owner approval. Danilka Edition release label is provisional.

## 0.9 Security, performance and release candidate
- [ ] Bound archive sizes, decompression ratios, file counts and parser resources; reject traversal, unsafe XML entities and untrusted active content. Validate file signatures, sanitize metadata, use parameterized SQL and safe URL schemes.
- [ ] Test malformed/truncated files, huge libraries, duplicate imports, migrations, backup/restore, permission loss, cancellation, offline mode, lifecycle and audio interruptions. Use synthetic/public-domain fixtures only.
- [ ] Test Windows and Android with same fixtures; equivalent progress restoration, no source changes, no crashes. Measure startup, scrolling, memory and indexing with documented baseline. Real screenshots and device smoke tests, RU/EN, dark/light, reduced motion.
- [ ] Audit dependencies and licenses, document third-party notices, minimize permissions. No secrets, user profiles, books, backups or installers in Git.
- [ ] Build Windows x64 EXE installer and Android APK (AAB optional); verify install/uninstall/update and profile preservation. Signing only with authorized keys, never commit keys. SHA256, release notes, reproducible instructions and actual CI results.

## 1.0 Stable
- [ ] Owner acceptance, merge reviewed feature branch, tag release, publish verified binaries and website links. No release claim before platform builds and smoke tests.
- [ ] Document known limitations and future backlog: optional sync, additional formats, authorized provider integrations, richer interoperability.

## Agent execution protocol
Start by reading all three project documents and inspecting current files. Implement in dependency order; use parallel independent work only where safe. Do not stop at scaffolding if working implementation is feasible. Run checks after each milestone, fix regressions, commit coherent changes and update checkboxes only with evidence. Prioritize a working offline reader and both platforms over optional integrations. If environment cannot build a target, configure CI and explicitly report pending verification; never fabricate results. Do not publish binaries or merge unverified changes. At handoff report branch, commits, files, tests, build paths, blockers, decisions, remaining tasks and active processes. Avoid unnecessary questions; ask only for blocking owner decisions (e.g. licensing/signing).
