# Lunar Books
- Windows and Android are equal targets. Keep domain logic independent of UI and platform APIs.
- Preserve original book/audio files; use isolated test profiles, synthetic fixtures, transactional migrations and explicit exports.
- Keep main stable; use feature branches for implementation. Never commit user libraries, credentials, backups or installers.
- Follow the approved MusicLocal [design system](https://github.com/Andreyfdfd/MusicLocal/blob/main/docs/lunar-flow/design-system.md) and [tokens](https://github.com/Andreyfdfd/MusicLocal/blob/main/musiclocal/design_tokens.json). Preserve original moon and Lunar Cat; verify asset provenance and license before copying. Do not substitute generated mascots.
- Respect reduced motion, accessibility, Russian and English localization, offline operation and platform file permissions.
- Protect the Danilka dedication Easter egg on both platforms; never remove without owner approval.
- Test parsers against malformed input, archive traversal, decompression limits and untrusted HTML. Disable remote content and scripts by default.
- Use only authorized provider interfaces; do not bypass DRM. No mandatory account or telemetry.
- Report actual test/build results, blockers and active processes. PowerShell scripts must show progress.
- Deliver Windows installer and Android APK only after platform smoke tests; keep checksums and release notes.

## Lunar Open Source — обязательный стандарт (решение владельца 2026-12-16)

- MIT утверждена для собственного кода и документации Lunar, на которые владелец вправе выдавать лицензию. Сохраняй корневой LICENSE и существующие авторские уведомления. Не перелицензируй сторонний код, ресурсы или чужие вклады без разрешения.
- При начале следующей задачи проверь LICENSE, README (RU/EN), метаданные пакетов и раздел «О приложении»: укажи MIT для собственного кода, ссылку на LICENSE и отдельные условия сторонних компонентов. Удали устаревшие сообщения об ожидании выбора лицензии.
- Перед публикацией сборок проведи аудит зависимостей, ресурсов и транзитивных лицензий. Соблюдай GPL/LGPL и иные применимые условия, предоставляй соответствующие исходники и уведомления, когда это требуется. MIT собственного кода не означает MIT всей сборки. Не объявляй релиз готовым до выполнения этих обязанностей.
- Lunar Live Validation: резервирование, изолированные тесты, прогресс PowerShell, откат при провале и автоматический запуск приложения после успешных проверок для визуальной приёмки (где применимо).
- Стандарт действует только для MusicLocal, LunarDownloader, LunarConverter, LunarShell, Lunar-Web, LunarBooks и будущих явно утверждённых продуктов Lunar; не распространяй его на независимые проекты.


## Product-specific launcher identity (owner requirement)
Lunar Books must use a distinct open-book launcher icon, not the Music Local moon. Use Lunar yellow #FFDF00 on dark #111114, simple recognizable geometry, no unnecessary detail. Android adaptive foreground/background and monochrome themed icon; verify circular and rounded-square masks and small sizes. Apply the same book identity to Windows packaging where applicable. Keep original moon inside the app as shared branding and preserve Lunar Cat and Danilka dedication. Do not modify Music Local assets or launcher. Verify installed icons on both platforms before marking complete.

## Lunar Cat — обязательный стандарт экосистемы (2026-12-17)

- Оригинальный Lunar Cat обязателен во всех приложениях Lunar, существующих и будущих. Использовать утверждённый оригинальный ресурс после проверки происхождения и лицензии, не заменять сгенерированным аналогом. Интегрировать в подходящий контекст без помех основной работе, с учётом доступности и reduced motion. Сохранять утверждённые пасхалки и уникальную иконку продукта. Для сайтов применять в рамках утверждённой визуальной концепции. Реализация при следующем подходящем этапе, не блокировать текущую разработку.
