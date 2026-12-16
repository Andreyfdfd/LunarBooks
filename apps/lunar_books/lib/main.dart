import 'dart:async';
import 'dart:io';
import 'package:books_core/books_core.dart';
import 'package:books_storage/books_storage.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart' as mobile;
import 'package:url_launcher/url_launcher.dart';
import 'reader.dart';
import 'common.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    final dir = await getApplicationSupportDirectory();
    final db = await Shelf.open(
      Directory('${dir.path}/books'),
      factory: Platform.isAndroid ? mobile.databaseFactory : null,
    );
    runApp(Lunar(db, await db.settings()));
  } catch (_) {
    runApp(
      const MaterialApp(
        home: Scaffold(
          body: Center(
            child: Text(
              'Не удалось открыть библиотеку\nCould not open library',
            ),
          ),
        ),
      ),
    );
  }
}

class Lunar extends StatefulWidget {
  final Shelf db;
  final Map<String, String> prefs;
  const Lunar(this.db, this.prefs, {super.key});
  @override
  State<Lunar> createState() => _LunarState();
}

class _LunarState extends State<Lunar> {
  @override
  Widget build(BuildContext context) {
    final lang = widget.prefs['lang'] ?? '';
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Lunar Books',
      supportedLocales: const [Locale('en'), Locale('ru')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      locale: lang.isEmpty ? null : Locale(lang),
      theme: ThemeData(
        brightness: Brightness.dark,
        colorScheme: const ColorScheme.dark(
          primary: gold,
          onPrimary: Colors.black,
          surface: surface,
          onSurface: Colors.white,
          secondary: gold,
        ),
        scaffoldBackgroundColor: deep,
        canvasColor: bg,
        fontFamily: Platform.isWindows ? 'Segoe UI' : null,
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: surface,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: BorderSide.none,
          ),
        ),
        navigationBarTheme: const NavigationBarThemeData(
          backgroundColor: bg,
          indicatorColor: Color(0xff544b15),
        ),
      ),
      builder: (c, child) => MediaQuery(
        data: MediaQuery.of(c).copyWith(
          disableAnimations:
              MediaQuery.disableAnimationsOf(c) ||
              widget.prefs['motion'] == 'off',
        ),
        child: child!,
      ),
      home: Home(widget.db, widget.prefs, () => setState(() {})),
    );
  }
}

class Home extends StatefulWidget {
  final Shelf db;
  final Map<String, String> prefs;
  final VoidCallback changed;
  const Home(this.db, this.prefs, this.changed, {super.key});
  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> {
  Shelf get db => widget.db;
  String t(String ru, String en) => tr(context, ru, en);
  int tab = 0, taps = 0;
  List<Book>? books;
  String query = '', filter = 'all', sort = 'recent';
  Cancellation? token;
  double progress = 0;
  @override
  void initState() {
    super.initState();
    refresh();
  }

  Future<void> refresh() async {
    final rows = await db.list();
    if (mounted) setState(() => books = rows);
  }

  void say(String s) {
    if (mounted) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(s)));
    }
  }

  Future<void> guard(Future<void> Function() task) async {
    try {
      await task();
    } catch (_) {
      if (mounted) {
        say(
          t(
            'Не удалось выполнить операцию. Проверьте файл и доступ.',
            'Operation failed. Check the file and permissions.',
          ),
        );
      }
    }
  }

  Future<void> importFiles([bool folder = false]) => guard(() async {
    if (token != null) return;
    final cancel = Cancellation();
    setState(() {
      token = cancel;
      progress = 0;
    });
    int added = 0, skipped = 0, errors = 0;
    try {
      final files = <({File file, String name})>[];
      if (folder) {
        final path = await FilePicker.platform.getDirectoryPath();
        if (path == null) return;
        await for (final file in Directory(
          path,
        ).list(recursive: true, followLinks: false)) {
          if (cancel.cancelled) break;
          if (file is File &&
              Format.values.any(
                (f) => file.path.toLowerCase().endsWith('.${f.name}'),
              )) {
            files.add((file: file, name: file.path));
          }
        }
      } else {
        final picked = await FilePicker.platform.pickFiles(
          type: FileType.any,
          allowMultiple: true,
          withData: false,
        );
        if (picked == null) return;
        for (final item in picked.files) {
          if (item.path != null) {
            files.add((file: File(item.path!), name: item.name));
          } else {
            errors++;
          }
        }
      }
      for (int i = 0; i < files.length && !cancel.cancelled; i++) {
        try {
          final ok = await db.add(
            files[i].file,
            cancel,
            name: files[i].name,
            progress: (p) {
              final value = (i + p) / files.length;
              if (mounted && value - progress > .01) {
                setState(() => progress = value);
              }
            },
          );
          if (ok) {
            added++;
          } else {
            skipped++;
          }
        } on Cancelled {
          break;
        } catch (_) {
          errors++;
        }
      }
      if (mounted) {
        say(
          cancel.cancelled
              ? t('Импорт остановлен', 'Import stopped')
              : t(
                  'Добавлено $added · Повторов $skipped · Ошибок $errors',
                  'Added $added · Duplicates $skipped · Errors $errors',
                ),
        );
      }
    } finally {
      if (mounted) setState(() => token = null);
      await refresh();
    }
  });
  Future<void> open(Book b) => guard(() async {
    final copy = db.file(b.id, b.format);
    if (!await copy.exists()) {
      if (mounted) {
        say(
          t(
            'Файл недоступен. Импортируйте его повторно.',
            'File missing. Import it again.',
          ),
        );
      }
      return;
    }
    if (!mounted) return;
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => Reader(db, b, widget.prefs)),
    );
    await refresh();
  });
  Future<void> manage(Book b, String action) => guard(() async {
    if (action == 'remove') {
      if (await ask(
            context,
            t(
              'Удалить копию, закладки и заметки? Оригинал сохранится.',
              'Remove the copy, bookmarks and notes? The original is kept.',
            ),
          ) ==
          true) {
        await db.remove(b.id);
      }
    } else if (action == 'favorite') {
      await db.edit(b.id, favorite: !b.favorite);
    } else {
      final values = [b.title, b.author.name, b.shelf];
      final labels = [
        t('Название', 'Title'),
        t('Автор', 'Author'),
        t('Полка', 'Shelf'),
      ];
      if (await showDialog<bool>(
            context: context,
            builder: (c) => AlertDialog(
              title: Text(t('Карточка книги', 'Book details')),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (int i = 0; i < 3; i++)
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: TextFormField(
                          initialValue: values[i],
                          decoration: InputDecoration(labelText: labels[i]),
                          onChanged: (v) => values[i] = v,
                        ),
                      ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(c, true),
                  child: Text(t('Сохранить', 'Save')),
                ),
              ],
            ),
          ) ==
          true) {
        await db.edit(
          b.id,
          title: values[0],
          author: values[1],
          shelf: values[2],
        );
      }
    }
    await refresh();
  });
  Widget row(Book b) => Card(
    color: surface,
    margin: const EdgeInsets.only(bottom: 8),
    child: ListTile(
      onTap: () => open(b),
      leading: Icon(
        b.format.audio ? Icons.headphones_outlined : Icons.menu_book_outlined,
        color: b.favorite ? gold : muted,
      ),
      title: Text(b.title, maxLines: 2, overflow: TextOverflow.ellipsis),
      subtitle: Text(
        [
          b.author.name,
          b.shelf,
          b.format.name.toUpperCase(),
        ].where((v) => v.isNotEmpty).join('  ·  '),
        style: const TextStyle(color: muted),
      ),
      trailing: PopupMenuButton<String>(
        onSelected: (v) => manage(b, v),
        itemBuilder: (_) => [
          PopupMenuItem(
            value: 'favorite',
            child: Text(
              b.favorite
                  ? t('Из избранного', 'Unfavorite')
                  : t('В избранное', 'Favorite'),
            ),
          ),
          PopupMenuItem(value: 'edit', child: Text(t('Изменить', 'Edit'))),
          PopupMenuItem(value: 'remove', child: Text(t('Удалить', 'Remove'))),
        ],
      ),
    ),
  );
  void pref(String k, String v) {
    widget.prefs[k] = v;
    widget.changed();
    guard(() => db.setting(k, v));
  }

  Future<void> profile(bool restore) => guard(() async {
    if (!restore) {
      await saveJson('lunar-profile.json', await db.exportProfile());
      return;
    }
    final path = (await FilePicker.platform.pickFiles())?.files.single.path;
    if (path == null || !mounted) return;
    if (await ask(
          context,
          t(
            'Заменить прогресс и данные совпадающих книг, добавить заметки?',
            'Replace matching book progress and details and merge notes?',
          ),
        ) !=
        true) {
      return;
    }
    final file = File(path);
    if (await file.length() > 8000000) throw const FormatException();
    final n = await db.restore(await file.readAsString());
    await refresh();
    if (mounted) say(t('Восстановлено книг: $n', 'Books restored: $n'));
  });
  Widget settings() {
    const base = 'https://github.com/Andreyfdfd/';
    final links = {
      t('Сайт Lunar', 'Lunar website'): 'https://lunar-web-lovat.vercel.app/',
      for (final name in [
        'MusicLocal',
        'LunarDownloader',
        'LunarConverter',
        'LunarShell',
        'LunarBooks',
      ])
        name: '$base$name',
      t('Обратная связь', 'Feedback'): '${base}LunarBooks/issues',
    };
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        Text('Lunar Books', style: Theme.of(context).textTheme.headlineMedium),
        Text(
          t('Независимый проект • 0.3 dev', 'Indie project • 0.3 dev'),
          style: const TextStyle(color: muted),
        ),
        Center(
          child: TextButton(
            key: const Key('lunar-cat'),
            onPressed: () {
              if (++taps < 7) return;
              taps = 0;
              showDialog<void>(
                context: context,
                builder: (c) => AlertDialog(
                  title: const Text('Lunar'),
                  content: Text(
                    t(
                      'Посвящается Данилке. Это приложение создано по просьбе Данилки и специально для него. Но пользоваться им может каждый.',
                      "Dedicated to Danilka. This app was created at Danilka's request, especially for him. But everyone is welcome to use it.",
                    ),
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(c),
                      child: Text(t('Закрыть', 'Close')),
                    ),
                  ],
                ),
              );
            },
            child: SvgPicture.asset(
              'assets/lunar-cat.svg',
              width: 144,
              semanticsLabel: 'Lunar Cat',
            ),
          ),
        ),
        for (final pair in [
          (
            'lang',
            t('Язык', 'Language'),
            {'': t('Системный', 'System'), 'ru': 'Русский', 'en': 'English'},
          ),
          (
            'motion',
            t('Анимация', 'Motion'),
            {
              'full': t('Полная', 'Full'),
              'reduced': t('Минимум', 'Reduced'),
              'off': t('Выкл.', 'Off'),
            },
          ),
        ])
          ListTile(
            title: Text(pair.$2),
            trailing: DropdownButton<String>(
              value: widget.prefs[pair.$1] ?? pair.$3.keys.first,
              items: [
                for (final e in pair.$3.entries)
                  DropdownMenuItem(value: e.key, child: Text(e.value)),
              ],
              onChanged: (v) => pref(pair.$1, v!),
            ),
          ),
        ListTile(
          leading: const Icon(Icons.upload_outlined),
          title: Text(
            t('Экспорт профиля и заметок', 'Export profile and notes'),
          ),
          subtitle: Text(t('JSON без файлов книг', 'JSON without book files')),
          onTap: () => profile(false),
        ),
        ListTile(
          leading: const Icon(Icons.download_outlined),
          title: Text(t('Восстановить профиль', 'Restore profile')),
          onTap: () => profile(true),
        ),
        const Divider(),
        for (final e in links.entries)
          ListTile(
            title: Text(e.key),
            trailing: const Icon(Icons.open_in_new, size: 20),
            onTap: () => guard(() async {
              if (!await launchUrl(
                Uri.parse(e.value),
                mode: LaunchMode.externalApplication,
              )) {
                throw StateError('link');
              }
            }),
          ),
        ListTile(
          title: Text(t('Лицензии компонентов', 'Component licenses')),
          onTap: () =>
              showLicensePage(context: context, applicationName: 'Lunar Books'),
        ),
      ],
    );
  }

  Widget library() {
    if (books == null) return const Center(child: CircularProgressIndicator());
    final home = tab == 0;
    final recent = books!.where((b) => b.updated > 0).toList();
    final list = home
        ? recent.take(12).toList()
        : books!
              .where(
                (b) =>
                    (filter == 'all' ||
                        filter == 'fav' && b.favorite ||
                        filter == 'audio' && b.format.audio ||
                        filter == 'text' && !b.format.audio) &&
                    [
                      b.title,
                      b.author.name,
                      b.shelf,
                    ].join(' ').toLowerCase().contains(query.toLowerCase()),
              )
              .toList();
    if (!home && sort != 'recent') {
      list.sort(
        (a, b) => (sort == 'author' ? a.author.name : a.title)
            .toLowerCase()
            .compareTo(
              (sort == 'author' ? b.author.name : b.title).toLowerCase(),
            ),
      );
    }
    final add = FilledButton.icon(
      onPressed: token == null ? () => importFiles() : null,
      icon: const Icon(Icons.add),
      label: Text(t('Добавить книги', 'Add books')),
    );
    return CustomScrollView(
      key: PageStorageKey(tab),
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.all(16),
          sliver: SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (home) ...[
                  MoonHeader(
                    active:
                        widget.prefs['motion'] == null ||
                        widget.prefs['motion'] == 'full',
                  ),
                  const SizedBox(height: 16),
                  if (recent.isNotEmpty) ...[
                    Text(
                      t('Продолжить', 'Continue'),
                      style: const TextStyle(color: gold),
                    ),
                    const SizedBox(height: 8),
                    row(recent.first),
                  ],
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      add,
                      OutlinedButton(
                        onPressed: () => setState(() => tab = 1),
                        child: Text(t('Все книги', 'All books')),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),
                  Text(
                    t('История', 'History'),
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ] else ...[
                  Wrap(
                    spacing: 8,
                    children: [
                      add,
                      if (Platform.isWindows)
                        IconButton(
                          tooltip: t('Папка', 'Folder'),
                          onPressed: () => importFiles(true),
                          icon: const Icon(Icons.create_new_folder_outlined),
                        ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    initialValue: query,
                    onChanged: (s) => setState(() => query = s),
                    decoration: InputDecoration(
                      prefixIcon: const Icon(Icons.search),
                      hintText: t('Книга, автор, полка', 'Book, author, shelf'),
                    ),
                  ),
                  Wrap(
                    spacing: 16,
                    children: [
                      for (final options in [
                        {
                          'all': t('Все', 'All'),
                          'fav': t('Избранное', 'Favorites'),
                          'text': t('Книги', 'Books'),
                          'audio': t('Аудио', 'Audio'),
                        },
                        {
                          'recent': t('Недавние', 'Recent'),
                          'title': t('Название', 'Title'),
                          'author': t('Автор', 'Author'),
                        },
                      ])
                        DropdownButton<String>(
                          value: options.containsKey('all') ? filter : sort,
                          items: [
                            for (final e in options.entries)
                              DropdownMenuItem(
                                value: e.key,
                                child: Text(e.value),
                              ),
                          ],
                          onChanged: (v) => setState(() {
                            if (options.containsKey('all')) {
                              filter = v!;
                            } else {
                              sort = v!;
                            }
                          }),
                        ),
                    ],
                  ),
                ],
                if (list.isEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 16),
                    child: Text(
                      books!.isEmpty
                          ? t(
                              'Добавьте EPUB, FB2, TXT, PDF или аудиокнигу. В библиотеке сохранится копия.',
                              'Add EPUB, FB2, TXT, PDF or audio. A copy stays in your library.',
                            )
                          : home
                          ? t(
                              'Откройте книгу в библиотеке.',
                              'Open a book in the library.',
                            )
                          : t('Ничего не найдено', 'No matches'),
                      style: const TextStyle(color: muted),
                    ),
                  ),
              ],
            ),
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          sliver: SliverList.builder(
            itemCount: list.length,
            itemBuilder: (_, i) => row(list[i]),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 760;
    final labels = [
      t('Главная', 'Home'),
      t('Библиотека', 'Library'),
      t('Настройки', 'Settings'),
    ];
    const icons = [
      Icons.home_outlined,
      Icons.library_books_outlined,
      Icons.settings_outlined,
    ];
    void change(int i) => setState(() {
      tab = i;
      taps = 0;
    });
    return Scaffold(
      bottomNavigationBar: wide
          ? null
          : NavigationBar(
              selectedIndex: tab,
              onDestinationSelected: change,
              destinations: [
                for (int i = 0; i < 3; i++)
                  NavigationDestination(icon: Icon(icons[i]), label: labels[i]),
              ],
            ),
      body: SafeArea(
        child: Row(
          children: [
            if (wide)
              NavigationRail(
                extended: true,
                minExtendedWidth: 194,
                backgroundColor: bg,
                selectedIndex: tab,
                onDestinationSelected: change,
                destinations: [
                  for (int i = 0; i < 3; i++)
                    NavigationRailDestination(
                      icon: Icon(icons[i]),
                      label: Text(labels[i]),
                    ),
                ],
              ),
            Expanded(
              child: Column(
                children: [
                  if (token != null)
                    Row(
                      children: [
                        Expanded(
                          child: LinearProgressIndicator(
                            value: progress == 0 ? null : progress,
                          ),
                        ),
                        IconButton(
                          tooltip: t('Отмена', 'Cancel'),
                          onPressed: () => token?.cancelled = true,
                          icon: const Icon(Icons.close),
                        ),
                      ],
                    ),
                  Expanded(child: tab == 2 ? settings() : library()),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
