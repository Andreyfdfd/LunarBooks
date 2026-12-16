enum Format {
  txt,
  fb2,
  epub,
  pdf,
  mp3,
  m4b,
  m4a,
  flac,
  ogg;

  bool get audio => index >= mp3.index;
}

typedef Author = ({String name});
typedef Series = ({String name, int? number});
typedef Collection = ({String name, List<String> ids});
typedef Edition = ({String id, Format format});
typedef ReadingProgress = ({String id, Locator location, DateTime updated});
typedef AudioProgress = ({String id, Duration elapsed, double rate});
typedef Bookmark = ({String id, Locator location});
typedef Annotation = ({Bookmark bookmark, String note});

/// Text offsets are UTF-16 indices in normalized spine order. Pages start at 1.
class Locator {
  final Format format;
  final int offset;
  Locator(this.format, this.offset) {
    if (offset < (format == Format.pdf ? 1 : 0)) throw RangeError.value(offset);
  }
  String get unit => format.audio
      ? 'ms'
      : format == Format.pdf
      ? 'page'
      : 'utf16';
  @override
  String toString() => '${format.name}:$unit:$offset';
  factory Locator.parse(String value) {
    final parts = value.split(':');
    final result = Locator(
      Format.values.byName(parts.first),
      int.parse(parts.last),
    );
    if (result.toString() != value) throw FormatException('locator');
    return result;
  }
}

class Book {
  final Edition edition;
  final String title;
  final Author author;
  final Series? series;
  final bool favorite;
  final String shelf;
  final Locator position;
  final int updated;
  String get id => edition.id;
  Format get format => edition.format;
  Book(
    this.edition,
    this.title,
    this.author,
    this.position, {
    this.series,
    this.favorite = false,
    this.shelf = '',
    this.updated = 0,
  }) {
    if (position.format != format) throw ArgumentError('format');
  }
}

abstract interface class Library {
  Future<List<Book>> list();
  Future<void> save(ReadingProgress progress);
  Future<void> remove(String id);
  Future<void> mark(Annotation annotation);
  Future<List<Annotation>> marks(String id);
}

class Cancelled implements Exception {}

class Cancellation {
  bool cancelled = false;
  void check() {
    if (cancelled) throw Cancelled();
  }
}
