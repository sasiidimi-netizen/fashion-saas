import 'package:flutter_test/flutter_test.dart';
import 'package:seller_app/screens/branding.dart';

void main() {
  test('cover photo hint is gentle and only for tall or screenshot-like pictures', () {
    expect(brandPhotoHint('hero', 1600, 900), isNull);
    expect(brandPhotoHint('hero', 800, 1000)?.contains('tall'), isTrue);
    expect(brandPhotoHint('hero', 700, 1515)?.contains('screenshot'), isTrue);
    expect(brandPhotoHint('hero', 0, 0), isNull);
  });
  test('logo hint only when far from square', () {
    expect(brandPhotoHint('logo', 600, 600), isNull);
    expect(brandPhotoHint('logo', 1200, 600)?.contains('square'), isTrue);
  });
}
