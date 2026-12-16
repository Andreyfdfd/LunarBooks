import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'package:books_core/books_core.dart';
import 'package:books_formats/books_formats.dart';
import 'package:books_storage/books_storage.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:media_kit/media_kit.dart';
import 'package:pdfx/pdfx.dart';
import 'common.dart';

class Reader extends StatefulWidget {
  final Shelf db;
  final Book book;
  final Map<String, String> prefs;
  const Reader(this.db, this.book, this.prefs, {super.key});
  @override
  State<Reader> createState() => _ReaderState();
}

class _ReaderState extends State<Reader> with WidgetsBindingObserver {
  Book get b => widget.book;
  Shelf get db => widget.db;
  String t(String ru, String en) => tr(context, ru, en);
  late int pos = b.position.offset;
  int next = 0, total = 0;
  late int theme = int.tryParse(widget.prefs['paper'] ?? '') ?? 0;
  late double size = double.tryParse(widget.prefs['size'] ?? '') ?? 21;
  late double margin = double.tryParse(widget.prefs['margin'] ?? '') ?? 20;
  late double spacing = double.tryParse(widget.prefs['spacing'] ?? '') ?? 1.55;
  late bool serif = widget.prefs['serif'] != 'false';
  bool focus = false, error = false, ready = false, playing = false;
  Content? content;
  PdfControllerPinch? pdf;
  Player? player;
  Timer? sleep;
  double rate = 1;
  final back = <int>[];
  final subscriptions = <StreamSubscription>[];
  int lastSaved = 0;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    load();
  }

  Future<void> load() async {
    try {
      final path = db.file(b.id, b.format).path;
      if (b.format == Format.pdf) {
        pdf = PdfControllerPinch(
          document: PdfDocument.openFile(path),
          initialPage: pos,
        );
      } else if (b.format.audio) {
        MediaKit.ensureInitialized();
        final p = player = Player();
        subscriptions.add(p.stream.error.listen((_) => fail()));
        await p.open(Media(Uri.file(path).toString()), play: false);
        if (!mounted) return;
        await p.seek(Duration(milliseconds: pos));
        if (!mounted) return;
        total = p.state.duration.inMilliseconds;
        subscriptions.addAll([
          p.stream.duration.listen((v) {
            if (mounted) setState(() => total = v.inMilliseconds);
          }),
          p.stream.playing.listen((v) {
            if (mounted) setState(() => playing = v);
          }),
          p.stream.position.listen((v) {
            if (!mounted || !ready) return;
            setState(() => pos = v.inMilliseconds);
            if ((lastSaved - pos).abs() >= 3000) persist();
          }),
        ]);
      } else {
        content = await loadText(path, b.format);
        total = content!.text.length;
        if (pos >= total) pos = 0;
      }
      if (!mounted) return;
      setState(() => ready = true);
      persist();
    } catch (_) {
      fail();
    }
  }

  void fail() {
    if (mounted) setState(() => error = true);
  }

  void persist() {
    if (!ready || error) return;
    lastSaved = pos;
    db
        .save((
          id: b.id,
          location: Locator(b.format, pos),
          updated: DateTime.now(),
        ))
        .catchError((Object e) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  t('Позиция не сохранена', 'Could not save position'),
                ),
              ),
            );
          }
        });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) {
      persist();
      player?.pause();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    persist();
    sleep?.cancel();
    for (final s in subscriptions) {
      s.cancel();
    }
    player?.dispose();
    pdf?.dispose();
    super.dispose();
  }

  void go(int target, {bool remember = true}) {
    if (!ready) return;
    if (pdf != null) {
      if (total > 0) pdf!.jumpToPage(target.clamp(1, total));
      return;
    }
    if (player != null) {
      if (total > 0) {
        player!.seek(Duration(milliseconds: target.clamp(0, total)));
      }
      return;
    }
    final text = content!.text;
    if (target >= total) return;
    target = math.max(0, target);
    if (target > 0 && text.codeUnitAt(target) & 0xfc00 == 0xdc00) target--;
    if (remember && target > pos) {
      back.add(pos);
    } else if (remember) {
      back.clear();
    }
    setState(() => pos = target);
    persist();
  }

  void flip(bool forward) {
    if (player != null) {
      go(pos + (forward ? 15000 : -15000));
      return;
    }
    if (pdf != null) {
      go(pos + (forward ? 1 : -1));
      return;
    }
    if (content == null) return;
    if (forward) {
      go(next);
      return;
    }
    if (back.isNotEmpty) {
      go(back.removeLast(), remember: false);
      return;
    }
    go(math.max(0, pos - math.max(1, next - pos)), remember: false);
  }

  Future<String?> prompt(String label, {String initial = ''}) async {
    String value = initial;
    return showDialog<String>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(label),
        content: TextFormField(
          initialValue: value,
          autofocus: true,
          maxLength: 2000,
          onChanged: (s) => value = s,
          onFieldSubmitted: (s) => Navigator.pop(c, s),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, value),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  Future<void> addNote() async {
    final location = Locator(b.format, pos);
    final marks = await db.marks(b.id);
    if (!mounted) return;
    final note = await prompt(
      t('Закладка с заметкой', 'Bookmark with note'),
      initial:
          marks
              .where((m) => m.bookmark.location.offset == location.offset)
              .firstOrNull
              ?.note ??
          '',
    );
    if (note != null) {
      await db.mark((bookmark: (id: b.id, location: location), note: note));
    }
  }

  Future<void> entries(String type) async {
    final items = <({String label, int offset, Bookmark? mark})>[];
    if (type == 'notes') {
      for (final m in await db.marks(b.id)) {
        items.add((
          label: m.note.isEmpty ? m.bookmark.location.toString() : m.note,
          offset: m.bookmark.location.offset,
          mark: m.bookmark,
        ));
      }
    } else if (type == 'chapters') {
      for (final ch in content!.chapters) {
        items.add((label: ch.title, offset: ch.offset, mark: null));
      }
    } else {
      final term = await prompt(t('Найти в книге', 'Find in book'));
      if (term == null || term.trim().isEmpty) return;
      final text = content!.text;
      for (final m in RegExp(
        RegExp.escape(term),
        caseSensitive: false,
      ).allMatches(text).take(200)) {
        items.add((
          label: text.substring(m.start, math.min(text.length, m.end + 70)),
          offset: m.start,
          mark: null,
        ));
      }
    }
    if (!mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (c) => SafeArea(
        child: items.isEmpty
            ? Center(child: Text(t('Нет записей', 'No entries')))
            : ListView.builder(
                itemCount: items.length,
                itemBuilder: (_, i) {
                  final item = items[i];
                  return ListTile(
                    title: Text(
                      item.label,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                    ),
                    onTap: () {
                      Navigator.pop(c);
                      go(item.offset);
                    },
                    trailing: item.mark == null
                        ? null
                        : IconButton(
                            tooltip: t('Удалить', 'Delete'),
                            onPressed: () {
                              db.unmark(item.mark!);
                              Navigator.pop(c);
                            },
                            icon: const Icon(Icons.delete_outline),
                          ),
                  );
                },
              ),
      ),
    );
  }

  void pref(String k, Object v) {
    widget.prefs[k] = v.toString();
    db.setting(k, v.toString());
  }

  void typography() {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (c) => StatefulBuilder(
        builder: (c, update) {
          void change(VoidCallback fn) {
            setState(fn);
            update(() {});
          }

          return SafeArea(
            child: ListView(
              shrinkWrap: true,
              padding: const EdgeInsets.all(16),
              children: [
                Wrap(
                  spacing: 8,
                  children: [
                    for (int i = 0; i < 3; i++)
                      ChoiceChip(
                        label: Text(
                          [
                            t('Ночь', 'Night'),
                            t('Бумага', 'Sepia'),
                            t('Свет', 'Light'),
                          ][i],
                        ),
                        selected: i == theme,
                        onSelected: (_) =>
                            change(() => pref('paper', theme = i)),
                      ),
                  ],
                ),
                SwitchListTile(
                  title: Text(t('Шрифт с засечками', 'Serif')),
                  value: serif,
                  onChanged: (v) => change(() => pref('serif', serif = v)),
                ),
                Text(t('Размер шрифта', 'Font size')),
                Slider(
                  value: size,
                  min: 14,
                  max: 38,
                  divisions: 24,
                  onChanged: (v) => change(() => pref('size', size = v)),
                ),
                Text(t('Межстрочный интервал', 'Line height')),
                Slider(
                  value: spacing,
                  min: 1.15,
                  max: 2,
                  onChanged: (v) => change(() => pref('spacing', spacing = v)),
                ),
                Text(t('Поля', 'Margins')),
                Slider(
                  value: margin,
                  min: 8,
                  max: 48,
                  onChanged: (v) => change(() => pref('margin', margin = v)),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget page() {
    final text = content!.text;
    final style = TextStyle(
      fontSize: size,
      height: spacing,
      fontFamily: serif ? 'serif' : null,
      color: theme == 0 ? const Color(0xffe6e5df) : const Color(0xff26221c),
    );
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onHorizontalDragEnd: (e) {
        if ((e.primaryVelocity ?? 0).abs() > 100) flip(e.primaryVelocity! < 0);
      },
      onTap: () => setState(() => focus = !focus),
      child: ColoredBox(
        color: const [bg, Color(0xffefe3cb), Color(0xfffafafa)][theme],
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 840),
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: margin, vertical: 12),
              child: LayoutBuilder(
                builder: (c, box) {
                  final sample = text.substring(
                    pos,
                    math.min(total, pos + 12000),
                  );
                  final painter = TextPainter(
                    text: TextSpan(text: sample, style: style),
                    textDirection: TextDirection.ltr,
                    textScaler: MediaQuery.textScalerOf(c),
                  )..layout(maxWidth: box.maxWidth);
                  final lines = painter.computeLineMetrics();
                  final last = lines
                      .where(
                        (line) => line.baseline + line.descent <= box.maxHeight,
                      )
                      .lastOrNull;
                  next = pos + sample.length;
                  if (last != null && last != lines.last) {
                    final point = painter.getPositionForOffset(
                      Offset(0, lines[last.lineNumber + 1].baseline - 1),
                    );
                    next = pos + point.offset;
                  } else if (last == null && lines.length > 1) {
                    next =
                        pos +
                        painter
                            .getPositionForOffset(
                              Offset(0, lines[1].baseline - 1),
                            )
                            .offset;
                  }
                  painter.dispose();
                  if (next <= pos) next = math.min(total, pos + 1);
                  return Align(
                    alignment: Alignment.topLeft,
                    child: SingleChildScrollView(
                      key: ValueKey(pos),
                      child: SelectableText(
                        text.substring(pos, next),
                        style: style,
                        onTap: () => setState(() => focus = !focus),
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }

  String stamp(int ms) =>
      Duration(milliseconds: ms).toString().split('.').first;
  Widget audio() => Center(
    child: SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        children: [
          Image.asset('assets/local_music_moon.png', height: 140),
          Text(
            b.title,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleLarge,
          ),
          Slider(
            value: pos.clamp(0, total).toDouble(),
            max: math.max(1, total).toDouble(),
            onChanged: (v) => go(v.round()),
          ),
          Text('${stamp(pos)} / ${stamp(total)}'),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              IconButton(
                onPressed: () => flip(false),
                icon: const Icon(Icons.fast_rewind),
              ),
              IconButton.filled(
                iconSize: 40,
                onPressed: () => player!.playOrPause(),
                icon: Icon(playing ? Icons.pause : Icons.play_arrow),
              ),
              IconButton(
                onPressed: () => flip(true),
                icon: const Icon(Icons.fast_forward),
              ),
            ],
          ),
          Wrap(
            spacing: 24,
            children: [
              DropdownButton<double>(
                value: rate,
                items: [
                  for (final v in [.75, 1.0, 1.25, 1.5, 2.0])
                    DropdownMenuItem(value: v, child: Text('$v×')),
                ],
                onChanged: (v) {
                  player!.setRate(v!);
                  setState(() => rate = v);
                },
              ),
              PopupMenuButton<int>(
                icon: Icon(
                  Icons.bedtime_outlined,
                  color: sleep == null ? muted : gold,
                ),
                tooltip: t('Таймер сна', 'Sleep timer'),
                onSelected: (n) {
                  sleep?.cancel();
                  setState(
                    () => sleep = n == 0
                        ? null
                        : Timer(Duration(minutes: n), () {
                            player?.pause();
                            if (mounted) setState(() => sleep = null);
                          }),
                  );
                },
                itemBuilder: (_) => [
                  for (final n in [0, 15, 30, 60])
                    PopupMenuItem(
                      value: n,
                      child: Text(n == 0 ? t('Выкл.', 'Off') : '$n min'),
                    ),
                ],
              ),
            ],
          ),
        ],
      ),
    ),
  );
  @override
  Widget build(BuildContext context) {
    final body = error
        ? Center(child: Text(t('Не удалось открыть файл', 'Cannot open file')))
        : !ready
        ? const Center(child: CircularProgressIndicator())
        : pdf != null
        ? PdfViewPinch(
            controller: pdf!,
            onDocumentLoaded: (d) => setState(() => total = d.pagesCount),
            onPageChanged: (v) {
              setState(() => pos = v);
              persist();
            },
            onDocumentError: (_) => fail(),
          )
        : player != null
        ? audio()
        : page();
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.arrowRight): () => flip(true),
        const SingleActivator(LogicalKeyboardKey.arrowLeft): () => flip(false),
        const SingleActivator(LogicalKeyboardKey.escape): () {
          if (focus) {
            setState(() => focus = false);
          } else {
            Navigator.maybePop(context);
          }
        },
      },
      child: Focus(
        autofocus: true,
        child: Scaffold(
          appBar: focus
              ? null
              : AppBar(
                  title: Text(b.title, overflow: TextOverflow.ellipsis),
                  actions: ready && !error
                      ? [
                          IconButton(
                            tooltip: t('Закладка', 'Bookmark'),
                            icon: const Icon(Icons.bookmark_add_outlined),
                            onPressed: addNote,
                          ),
                          if (content != null)
                            IconButton(
                              tooltip: t('Вид', 'Appearance'),
                              icon: const Icon(Icons.text_fields),
                              onPressed: typography,
                            ),
                          PopupMenuButton<String>(
                            onSelected: (v) async {
                              if (v == 'export') {
                                final marks = await db.marks(b.id);
                                await saveJson(
                                  'notes.json',
                                  jsonEncode([
                                    for (final m in marks)
                                      {
                                        'id': b.id,
                                        'locator': m.bookmark.location
                                            .toString(),
                                        'note': m.note,
                                      },
                                  ]),
                                );
                              } else {
                                await entries(v);
                              }
                            },
                            itemBuilder: (_) => [
                              PopupMenuItem(
                                value: 'notes',
                                child: Text(t('Закладки', 'Bookmarks')),
                              ),
                              if (content != null) ...[
                                PopupMenuItem(
                                  value: 'search',
                                  child: Text(t('Поиск', 'Search')),
                                ),
                                PopupMenuItem(
                                  value: 'chapters',
                                  child: Text(t('Оглавление', 'Contents')),
                                ),
                              ],
                              PopupMenuItem(
                                value: 'export',
                                child: Text(
                                  t('Экспорт заметок', 'Export notes'),
                                ),
                              ),
                            ],
                          ),
                        ]
                      : null,
                ),
          body: SafeArea(
            child: Column(
              children: [
                Expanded(child: body),
                if (!focus && ready && !error && player == null)
                  Row(
                    children: [
                      IconButton(
                        tooltip: t('Назад', 'Previous'),
                        onPressed: () => flip(false),
                        icon: const Icon(Icons.chevron_left),
                      ),
                      Expanded(
                        child: Slider(
                          value: pos.clamp(0, total).toDouble(),
                          max: math.max(1, total).toDouble(),
                          onChanged: (v) => go(
                            math.min(
                              v.round(),
                              pdf != null ? total : total - 1,
                            ),
                          ),
                        ),
                      ),
                      Text(
                        pdf != null
                            ? '$pos / $total'
                            : '${(pos * 100 / math.max(1, total)).floor()}%',
                      ),
                      IconButton(
                        tooltip: t('Далее', 'Next'),
                        onPressed: () => flip(true),
                        icon: const Icon(Icons.chevron_right),
                      ),
                    ],
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
