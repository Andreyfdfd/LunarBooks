import 'dart:io';
import 'package:books_core/books_core.dart';
import 'package:books_storage/books_storage.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lunar_books/main.dart';

void main() {
  for (final ru in [true, false]) {
    testWidgets('Lunar Cat dedication, read and bookmark $ru', (tester) async {
      tester.view.physicalSize = Size(ru ? 360 : 1100, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      late Directory root;
      late Shelf db;
      await tester.runAsync(() async {
        root = await Directory.systemTemp.createTemp('reader');
        db = await Shelf.open(root);
        final file = await File(
          '${root.path}/example.txt',
        ).writeAsString('Луна и звёзды. ' * 600);
        await db.add(file, Cancellation());
      });
      Future<void> settle() async {
        for (int k = 0; k < 8; k++) {
          await tester.pump(const Duration(milliseconds: 100));
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 45)),
          );
        }
      }

      await tester.pumpWidget(
        Lunar(db, {'lang': ru ? 'ru' : 'en', 'motion': 'off'}),
      );
      await settle();
      await tester.tap(find.text(ru ? 'Настройки' : 'Settings'));
      await settle();
      for (int i = 0; i < 7; i++) {
        await tester.tap(find.byKey(const Key('lunar-cat')));
        await tester.pump();
      }
      await tester.pumpAndSettle();
      expect(
        find.textContaining(
          ru ? 'Посвящается Данилке' : 'Dedicated to Danilka',
        ),
        findsOneWidget,
      );
      await tester.tap(find.text(ru ? 'Закрыть' : 'Close'));
      await tester.pumpAndSettle();
      await tester.tap(find.text(ru ? 'Библиотека' : 'Library'));
      await settle();
      await tester.tap(find.text('example'));
      await settle();
      await settle();
      await tester.tap(find.byTooltip(ru ? 'Далее' : 'Next'));
      await settle();
      await tester.tap(find.byTooltip(ru ? 'Закладка' : 'Bookmark'));
      await settle();
      await tester.tap(find.text('OK'));
      await settle();
      await tester.tap(find.byType(BackButton));
      await settle();
      await tester.pumpWidget(const SizedBox());
      await tester.runAsync(() async {
        final b = (await db.list()).single;
        expect(b.position.offset, greaterThan(0));
        expect(
          (await db.marks(b.id)).single.bookmark.location.offset,
          b.position.offset,
        );
        await db.db.close();
        await root.delete(recursive: true);
      });
    });
  }
}
