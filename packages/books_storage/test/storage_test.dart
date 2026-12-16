import 'dart:io';
import 'package:books_core/books_core.dart';
import 'package:books_storage/books_storage.dart';
import 'package:test/test.dart';

void main() {
  late Directory dir;
  late Shelf db;
  late File source;
  setUp(() async {
    dir = await Directory.systemTemp.createTemp('lunar-');
    source = await File('${dir.path}/book.txt').writeAsString('Привет, Луна!');
    db = await Shelf.open(Directory('${dir.path}/profile'));
  });
  tearDown(() async {
    await db.db.close();
    await dir.delete(recursive: true);
  });
  test(
    'import, duplicate, reopen, restore, remove without touching original',
    () async {
      expect(await db.add(source, Cancellation()), isTrue);
      expect(await db.add(source, Cancellation()), isFalse);
      final b = (await db.list()).single;
      final loc = Locator(Format.txt, 5);
      await db.edit(b.id, title: 'Тест', shelf: 'А', favorite: true);
      await db.save((id: b.id, location: loc, updated: DateTime.now()));
      await db.mark((bookmark: (id: b.id, location: loc), note: 'Луна'));
      final data = await db.exportProfile();
      await db.db.close();
      db = await Shelf.open(db.root);
      expect((await db.list()).single.position.offset, 5);
      await db.remove(b.id);
      expect(await db.marks(b.id), isEmpty);
      expect(await source.readAsString(), 'Привет, Луна!');
      await db.add(source, Cancellation());
      expect(await db.restore(data), 1);
      expect((await db.list()).single.title, 'Тест');
      expect((await db.marks(b.id)).single.note, 'Луна');
      await db.edit(b.id, title: 'edited');
      await expectLater(
        db.restore(data.replaceFirst('"note":"Луна"', '"note":false')),
        throwsA(anything),
      );
      expect((await db.list()).single.title, 'edited');
    },
  );
  test('cancellation and malformed input clean staging', () async {
    final token = Cancellation();
    await expectLater(
      db.add(source, token, progress: (_) => token.cancelled = true),
      throwsA(isA<Cancelled>()),
    );
    await expectLater(
      db.add(source, Cancellation(), name: 'broken.pdf'),
      throwsFormatException,
    );
    expect(await db.list(), isEmpty);
    expect(db.root.listSync().whereType<Directory>(), isEmpty);
  });
}
