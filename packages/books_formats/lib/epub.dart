part of 'books_formats.dart';

class _Limit implements Sink<List<int>> {
  final int limit;
  final bytes = BytesBuilder();
  _Limit(this.limit);
  @override
  void add(List<int> data) {
    if (bytes.length + data.length > limit) bad();
    bytes.add(data);
  }

  @override
  void close() {}
}

// Only read referenced XML. Never unpack paths to disk or render active markup.
Content _epub(Uint8List data) {
  final view = ByteData.sublistView(data);
  int u16(int i) => view.getUint16(i, Endian.little);
  int u32(int i) => view.getUint32(i, Endian.little);
  if (data.length < 22 || u32(0) != 0x04034b50) bad();
  int end = data.length - 22;
  while (end >= 0 && end >= data.length - 65557 && u32(end) != 0x06054b50) {
    end--;
  }
  if (end < 0 ||
      u32(end) != 0x06054b50 ||
      u16(end + 10) > 2048 ||
      u32(end + 4) != 0)
    bad();
  int cursor = u32(end + 16), total = 0;
  final files = <String, int>{};
  for (int i = 0; i < u16(end + 10); i++) {
    if (cursor + 46 > end || u32(cursor) != 0x02014b50) bad();
    final size = u32(cursor + 24);
    total += size;
    if (total > 96000000 ||
        size > 24000000 ||
        size > u32(cursor + 20) * 200 ||
        u16(cursor + 8) & 1 != 0)
      bad();
    final name = utf8.decode(
      data.sublist(cursor + 46, cursor + 46 + u16(cursor + 28)),
    );
    if (name.contains('\\') ||
        name.contains(':') ||
        name.startsWith('/') ||
        name.split('/').contains('..') ||
        name.contains('\x00') ||
        files.containsKey(name))
      bad();
    files[name] = cursor;
    cursor += 46 + u16(cursor + 28) + u16(cursor + 30) + u16(cursor + 32);
  }
  int decoded = 0;
  String read(String name) {
    final c = files[name] ?? bad();
    final start = u32(c + 42), size = u32(c + 24), method = u16(c + 10);
    decoded += size;
    if (size > 8000000 ||
        decoded > 24000000 ||
        u32(start) != 0x04034b50 ||
        u16(start + 8) != method)
      bad();
    final off = start + 30 + u16(start + 26) + u16(start + 28);
    final bytes = Uint8List.sublistView(data, off, off + u32(c + 20));
    final sink = _Limit(size);
    if (method == 0) {
      sink.add(bytes);
    } else if (method == 8) {
      final decoder = ZLibDecoder(raw: true).startChunkedConversion(sink);
      for (int i = 0; i < bytes.length; i += 4096) {
        decoder.add(
          Uint8List.sublistView(bytes, i, (i + 4096).clamp(0, bytes.length)),
        );
      }
      decoder.close();
    } else {
      bad();
    }
    final result = sink.bytes.takeBytes();
    if (result.length != size || getCrc32(result) != u32(c + 16)) bad();
    return utf8.decode(result);
  }

  if (read('mimetype').trim() != 'application/epub+zip') bad();
  final container = _xml(read('META-INF/container.xml'));
  final root =
      _all(container, 'rootfile').first.getAttribute('full-path') ?? bad();
  final doc = _xml(read(root));
  final items = {
    for (final e in _all(doc, 'item'))
      e.getAttribute('id'): e.getAttribute('href'),
  };
  final body = _Body();
  for (final ref in _all(doc, 'itemref')) {
    final href = Uri.decodeComponent(items[ref.getAttribute('idref')] ?? bad());
    if (href.contains(':') || href.startsWith('/')) bad();
    final file = p.posix.normalize(p.posix.join(p.posix.dirname(root), href));
    final page = _xml(read(file).replaceAll('&nbsp;', ' '));
    body.add(_all(page, 'body').first);
  }
  return body.finish(_field(doc, 'title'), _field(doc, 'creator'));
}
