import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:archive/archive.dart' show getCrc32;
import 'package:books_core/books_core.dart';
import 'package:enough_convert/enough_convert.dart';
import 'package:path/path.dart' as p;
import 'package:xml/xml.dart';
part 'epub.dart';

typedef Chapter = ({String title, int offset});

class Content {
  final String text, title, author;
  final List<Chapter> chapters;
  const Content(
    this.text, {
    this.title = '',
    this.author = '',
    this.chapters = const [],
  });
}

Never bad() => throw const FormatException('Unsupported or damaged book');
String decodeText(Uint8List data) {
  if (data.isEmpty) bad();
  String result;
  if (data.length >= 2 &&
      ((data[0] == 255 && data[1] == 254) ||
          (data[0] == 254 && data[1] == 255))) {
    if (data.length.isOdd) bad();
    final bytes = ByteData.sublistView(data);
    final endian = data.first == 255 ? Endian.little : Endian.big;
    result = String.fromCharCodes([
      for (int i = 2; i < data.length; i += 2) bytes.getUint16(i, endian),
    ]);
  } else {
    try {
      result = utf8.decode(data);
    } on FormatException {
      result = Windows1251Codec().decode(data);
    }
  }
  if (result.contains('\x00') || result.trim().isEmpty) bad();
  return result.replaceAll('\r\n', '\n').replaceAll('\r', '\n');
}

XmlDocument _xml(String s) {
  if (s.length > 8 * 1024 * 1024 ||
      RegExp(
        r'<!\s*ENTITY|<!DOCTYPE[^>]*[\[\]]',
        caseSensitive: false,
      ).hasMatch(s))
    bad();
  int depth = 0, nodes = 0;
  for (final m in RegExp(r'<([^>]+)>').allMatches(s)) {
    final tag = m[1]!;
    if (++nodes > 150000) bad();
    if (tag.startsWith('/')) {
      depth--;
    } else if (!tag.startsWith('!') &&
        !tag.startsWith('?') &&
        !tag.endsWith('/')) {
      depth++;
    }
    if (depth > 128) bad();
  }
  return XmlDocument.parse(s);
}

Iterable<XmlElement> _all(XmlNode x, String name) =>
    x.descendantElements.where((e) => e.name.local == name);
String _field(XmlNode x, String name) =>
    _all(x, name).firstOrNull?.innerText.trim() ?? '';

class _Body {
  final out = StringBuffer();
  final chapters = <Chapter>[];
  void add(XmlNode node, [int depth = 0]) {
    if (depth > 128 || out.length > 16000000) bad();
    if (node is XmlText || node is XmlCDATA) {
      out.write(node.value);
      return;
    }
    if (node is! XmlElement) return;
    final tag = node.name.local.toLowerCase();
    if (const {
      'script',
      'style',
      'iframe',
      'object',
      'binary',
      'svg',
      'head',
      'form',
      'embed',
    }.contains(tag))
      return;
    final heading = const {'title', 'h1', 'h2', 'h3'}.contains(tag);
    final block =
        heading ||
        const {
          'p',
          'div',
          'li',
          'br',
          'v',
          'section',
          'empty-line',
          'tr',
        }.contains(tag);
    if (block) out.writeln();
    if (heading && chapters.length < 3000) {
      final start = out.length;
      for (final child in node.children) {
        add(child, depth + 1);
      }
      final title = node.innerText.trim();
      if (title.isNotEmpty)
        chapters.add((
          title: title.substring(0, title.length.clamp(0, 200)),
          offset: start,
        ));
    } else {
      for (final child in node.children) {
        add(child, depth + 1);
      }
    }
    if (block) out.writeln();
  }

  Content finish(String title, String author) {
    final text = out.toString();
    if (text.trim().isEmpty || text.length > 16000000) bad();
    return Content(text, title: title, author: author, chapters: chapters);
  }
}

Content parse(Format format, Uint8List bytes) {
  if (bytes.length > 32 * 1024 * 1024) bad();
  if (format == Format.epub) return _epub(bytes);
  final text = decodeText(bytes);
  if (format == Format.txt) return Content(text);
  if (format != Format.fb2) bad();
  final doc = _xml(text);
  if (doc.rootElement.name.local != 'FictionBook') bad();
  final body = _Body();
  for (final e in _all(doc, 'body')) {
    body.add(e);
  }
  final a = _all(doc, 'author').firstOrNull;
  return body.finish(
    _field(doc, 'book-title'),
    a == null ? '' : a.childElements.map((e) => e.innerText).join(' '),
  );
}
