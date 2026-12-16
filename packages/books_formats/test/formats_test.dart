import 'dart:convert';
import 'dart:typed_data';
import 'package:archive/archive.dart';
import 'package:books_core/books_core.dart';
import 'package:books_formats/books_formats.dart';
import 'package:test/test.dart';

Uint8List epub([String? extra]) {
  final a = Archive();
  void add(String name, String value) =>
      a.addFile(ArchiveFile.string(name, value));
  add('mimetype', 'application/epub+zip');
  add(
    'META-INF/container.xml',
    '<container><rootfile full-path="OPS/book.opf"/></container>',
  );
  add(
    'OPS/book.opf',
    '<package><title>Луна</title><item id="a" href="a.xhtml"/><item id="b" href="b.xhtml"/><itemref idref="b"/><itemref idref="a"/></package>',
  );
  add('OPS/a.xhtml', '<html><body><p>Second</p></body></html>');
  add(
    'OPS/b.xhtml',
    '<html><body><h1>First</h1><script>danger</script><img src="https://invalid.test"/></body></html>',
  );
  if (extra != null) add(extra, extra == 'large' ? 'x' * 100000 : 'ok');
  return Uint8List.fromList(ZipEncoder().encode(a));
}

void main() {
  test('Windows-1251 and BOM', () {
    expect(
      decodeText(Uint8List.fromList([207, 240, 232, 226, 229, 242])),
      'Привет',
    );
    for (final b in [
      [255, 254, 16, 4],
      [254, 255, 4, 16],
    ]) {
      expect(decodeText(Uint8List.fromList(b)), 'А');
    }
    expect(
      () => decodeText(Uint8List.fromList([255, 254, 1])),
      throwsFormatException,
    );
  });
  test('FB2', () {
    final c = parse(
      Format.fb2,
      utf8.encode(
        '<FictionBook><book-title>Тест</book-title><body><p>Я</p></body></FictionBook>',
      ),
    );
    expect(c.title, 'Тест');
    expect(c.text, contains('Я'));
  });
  test(
    'external entity rejected',
    () => expect(
      () => parse(
        Format.fb2,
        utf8.encode(
          '<!DOCTYPE x [<!ENTITY x SYSTEM "file:///x">]><FictionBook/>',
        ),
      ),
      throwsFormatException,
    ),
  );
  test('spine, chapters and inert markup', () {
    final c = parse(Format.epub, epub());
    expect(c.title, 'Луна');
    expect(c.text.indexOf('First'), lessThan(c.text.indexOf('Second')));
    expect(c.chapters.single.title, 'First');
    expect(c.text, isNot(contains('danger')));
    expect(c.text, isNot(contains('https')));
  });
  test('reject traversal, excessive inflation and truncation', () {
    for (final b in [epub('../x'), epub('large'), epub().sublist(0, 40)]) {
      expect(() => parse(Format.epub, b), throwsFormatException);
    }
  });
}
