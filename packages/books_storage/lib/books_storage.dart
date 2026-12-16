import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'package:books_core/books_core.dart';
import 'package:books_formats/books_formats.dart';
import 'package:crypto/crypto.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

String clean(String value) {
  final s = value
      .replaceAll(RegExp(r'[\x00-\x1f\u202a-\u202e\u2066-\u2069]'), ' ')
      .trim();
  return s.substring(0, s.length.clamp(0, 512));
}

Future<Content> loadText(String path, Format f) => Isolate.run(() {
  final file = File(path);
  if (file.lengthSync() > 33554432) bad();
  return parse(f, file.readAsBytesSync());
});

class Shelf implements Library {
  final Database db;
  final Directory root;
  Shelf._(this.db, this.root);
  static Future<Shelf> open(Directory dir, {DatabaseFactory? factory}) async {
    await dir.create(recursive: true);
    if (factory == null) {
      sqfliteFfiInit();
      factory = databaseFactoryFfi;
    }
    final db = await factory.openDatabase(
      p.join(dir.path, 'library.db'),
      options: OpenDatabaseOptions(
        version: 1,
        onConfigure: (d) => d.execute('PRAGMA foreign_keys=ON'),
        onCreate: (d, v) async {
          await d.execute(
            "CREATE TABLE books(id TEXT PRIMARY KEY, format TEXT NOT NULL,title TEXT,author TEXT,location TEXT,updated INTEGER DEFAULT 0,favorite INTEGER DEFAULT 0,shelf TEXT DEFAULT '', customTitle TEXT,customAuthor TEXT)",
          );
          await d.execute(
            'CREATE TABLE marks(id TEXT REFERENCES books(id) ON DELETE CASCADE, location TEXT,note TEXT,PRIMARY KEY(id,location))',
          );
          await d.execute(
            'CREATE TABLE settings(name TEXT PRIMARY KEY,value TEXT)',
          );
        },
      ),
    );
    return Shelf._(db, dir);
  }

  File file(String id, Format f) {
    if (!RegExp(r'^[0-9a-f]{64}$').hasMatch(id)) throw ArgumentError('id');
    return File(p.join(root.path, '$id.' + f.name));
  }

  Future<bool> add(
    File source,
    Cancellation token, {
    void Function(double)? progress,
    String? name,
  }) async {
    token.check();
    final filename = name ?? source.path;
    final f = Format.values.byName(
      p.extension(filename).substring(1).toLowerCase(),
    );
    final size = await source.length();
    final limit = f.audio
        ? 2147483648
        : f == Format.pdf
        ? 268435456
        : 33554432;
    if (size < 1 || size > limit) bad();
    final stage = await root.createTemp('import-');
    try {
      final temp = File(p.join(stage.path, 'copy'));
      final sink = temp.openWrite();
      int count = 0;
      Stream<List<int>> chunks() async* {
        await for (final bytes in source.openRead()) {
          token.check();
          count += bytes.length;
          if (count > size) bad();
          sink.add(bytes);
          await sink.flush();
          progress?.call(count / size);
          yield bytes;
        }
      }

      final String id;
      try {
        id = (await sha256.bind(chunks()).first).toString();
      } finally {
        await sink.close();
      }
      if (count != size) bad();
      token.check();
      final dest = file(id, f);
      final existing = await db.query('books', where: 'id=?', whereArgs: [id]);
      if (existing.isNotEmpty) {
        if (existing.first['format'] == f.name && !await dest.exists())
          await temp.rename(dest.path);
        return false;
      }
      Content info = const Content('');
      if (!f.audio && f != Format.pdf) {
        info = await loadText(temp.path, f);
      } else {
        final header = await temp.open();
        try {
          final s = latin1.decode(await header.read(16));
          final valid = switch (f) {
            Format.pdf => s.startsWith('%PDF-'),
            Format.mp3 =>
              s.startsWith('ID3') ||
                  s.length >= 2 &&
                      s.codeUnitAt(0) == 255 &&
                      (s.codeUnitAt(1) & 224) == 224,
            Format.m4a ||
            Format.m4b => s.length >= 8 && s.startsWith('ftyp', 4),
            Format.flac => s.startsWith('fLaC'),
            Format.ogg => s.startsWith('OggS'),
            _ => false,
          };
          if (!valid) bad();
        } finally {
          await header.close();
        }
      }
      token.check();
      await db.transaction((tx) async {
        await tx.insert('books', {
          'id': id,
          'format': f.name,
          'title': clean(
            info.title.isEmpty
                ? p.basenameWithoutExtension(filename)
                : info.title,
          ),
          'author': clean(info.author),
          'location': Locator(f, f == Format.pdf ? 1 : 0).toString(),
        });
        await temp.rename(dest.path);
      });
      return true;
    } finally {
      await stage.delete(recursive: true);
    }
  }

  @override
  Future<List<Book>> list() async => [
    for (final row in await db.query(
      'books',
      orderBy: 'updated DESC,rowid DESC',
    ))
      Book(
        (
          id: row['id'] as String,
          format: Format.values.byName(row['format'] as String),
        ),
        (row['customTitle'] ?? row['title']) as String,
        (name: (row['customAuthor'] ?? row['author']) as String),
        Locator.parse(row['location'] as String),
        updated: row['updated'] as int,
        favorite: row['favorite'] == 1,
        shelf: row['shelf'] as String,
      ),
  ];
  Future<void> edit(
    String id, {
    String? title,
    String? author,
    String? shelf,
    bool? favorite,
  }) async {
    await db.update(
      'books',
      {
        if (title != null)
          'customTitle': clean(title).isEmpty ? null : clean(title),
        if (author != null)
          'customAuthor': clean(author).isEmpty ? null : clean(author),
        if (shelf != null) 'shelf': clean(shelf),
        if (favorite != null) 'favorite': favorite ? 1 : 0,
      },
      where: 'id=?',
      whereArgs: [id],
    );
  }

  @override
  Future<void> save(ReadingProgress progress) async {
    await db.update(
      'books',
      {
        'location': progress.location.toString(),
        'updated': progress.updated.millisecondsSinceEpoch,
      },
      where: 'id=? AND format=? AND updated<=?',
      whereArgs: [
        progress.id,
        progress.location.format.name,
        progress.updated.millisecondsSinceEpoch,
      ],
    );
  }

  @override
  Future<void> remove(String id) async {
    await db.transaction((tx) async {
      final row = (await tx.query(
        'books',
        where: 'id=?',
        whereArgs: [id],
      )).single;
      final copy = file(id, Format.values.byName(row['format'] as String));
      await tx.delete('books', where: 'id=?', whereArgs: [id]);
      if (await copy.exists()) await copy.delete();
    });
  }

  @override
  Future<void> mark(Annotation a) async {
    await db.insert('marks', {
      'id': a.bookmark.id,
      'location': a.bookmark.location.toString(),
      'note': a.note,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<void> unmark(Bookmark b) async {
    await db.delete(
      'marks',
      where: 'id=? AND location=?',
      whereArgs: [b.id, b.location.toString()],
    );
  }

  @override
  Future<List<Annotation>> marks(String id) async => [
    for (final row in await db.query('marks', where: 'id=?', whereArgs: [id]))
      (
        bookmark: (id: id, location: Locator.parse(row['location'] as String)),
        note: row['note'] as String,
      ),
  ];
  Future<void> setting(String key, String value) async {
    await db.insert('settings', {
      'name': key,
      'value': value,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<Map<String, String>> settings() async => {
    for (final r in await db.query('settings'))
      r['name'] as String: r['value'] as String,
  };
  Future<String> exportProfile() => db.transaction(
    (t) async => jsonEncode({
      'version': 1,
      'books': await t.query('books'),
      'marks': await t.query('marks'),
    }),
  );
  Future<int> restore(String data) async {
    if (data.length > 8000000) bad();
    final obj = jsonDecode(data) as Map;
    if (obj['version'] != 1) bad();
    return db.transaction((tx) async {
      final known = {
        for (final row in await tx.query('books')) row['id']: row['format'],
      };
      int n = 0;
      for (final b in obj['books'] as List) {
        if (!known.containsKey(b['id'])) continue;
        final loc = Locator.parse(b['location'] as String);
        if (known[b['id']] != loc.format.name) bad();
        final updated = b['updated'] as int;
        if (updated < 0) bad();
        await tx.update(
          'books',
          {
            'updated': updated.clamp(0, DateTime.now().millisecondsSinceEpoch),
            'location': loc.toString(),
            'favorite': b['favorite'] == 1 ? 1 : 0,
            'shelf': clean(b['shelf'] as String),
            for (final k in ['customTitle', 'customAuthor'])
              k: b[k] == null ? null : clean(b[k] as String),
          },
          where: 'id=?',
          whereArgs: [b['id']],
        );
        n++;
      }
      for (final m in obj['marks'] as List) {
        if (!known.containsKey(m['id'])) continue;
        final loc = Locator.parse(m['location'] as String);
        if (known[m['id']] != loc.format.name) bad();
        await tx.insert('marks', {
          'id': m['id'],
          'location': loc.toString(),
          'note': m['note'] as String,
        }, conflictAlgorithm: ConflictAlgorithm.replace);
      }
      return n;
    });
  }
}
