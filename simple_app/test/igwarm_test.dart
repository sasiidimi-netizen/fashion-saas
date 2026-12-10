import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:shop_link/imgcache.dart';

import 'fake_device.dart';

void main() {
  test('seeded bytes are warmed into memory', () async {
    cacheRoot = '/tmp/pwarm';
    PathProviderPlatform.instance = FakePathProvider();
    final dir = Directory('$cacheRoot/photos');
    if (dir.existsSync()) dir.deleteSync(recursive: true);
    dir.createSync(recursive: true);
    const url = 'https://example.test/media/tg/296%3Aabc';
    final bytes = utf8.encode('hello-bytes');
    File('${dir.path}/${sha1.convert(utf8.encode(url))}').writeAsBytesSync(bytes);
    photoMem.clear();
    await warmPhotos([url]);
    // ignore: avoid_print
    print('photoMem has url: ${photoMem.containsKey(url)} size ${photoMem[url]?.length}');
    expect(photoMem[url]?.length, bytes.length);
  });
}
