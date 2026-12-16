import 'package:books_core/books_core.dart';
import 'package:test/test.dart';

void main() {
  test('stable locators', () {
    for (final f in Format.values) {
      expect(Locator.parse(Locator(f, 42).toString()).offset, 42);
    }
    expect(() => Locator.parse('pdf:page:0'), throwsRangeError);
    expect(() => Locator.parse('txt:ms:1'), throwsFormatException);
  });
}
