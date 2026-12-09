import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';

String cacheRoot = '/tmp/pcache';

class FakePathProvider extends PathProviderPlatform {
  @override
  Future<String?> getApplicationCachePath() async => cacheRoot;
  @override
  Future<String?> getTemporaryPath() async => cacheRoot;
  @override
  Future<String?> getApplicationSupportPath() async => cacheRoot;
  @override
  Future<String?> getApplicationDocumentsPath() async => cacheRoot;
}

/// Puts on this fake device what a previous visit would have left: the photo list
/// of the product and the photo bytes themselves.
void seedDeviceCache(String pid, String imagesJsonPath, String shotDir) {
  final dir = Directory('$cacheRoot/photos')..createSync(recursive: true);
  final j = jsonDecode(File(imagesJsonPath).readAsStringSync()) as Map;
  final list = (j['images'] as List);
  final slim = [
    for (final im in list)
      {
        'id': '${(im as Map)['id']}',
        'url': '${im['url']}',
        'thumb_url': '${im['thumb_url'] ?? im['url']}',
      }
  ];
  File('${dir.path}/list_$pid.json').writeAsStringSync(jsonEncode(slim));
  for (final im in slim) {
    final url = im['thumb_url']!;
    final name = url.split('/').last.split('?').first;
    final src = File('$shotDir/$name');
    if (!src.existsSync()) continue;
    final key = sha1.convert(utf8.encode(url)).toString();
    src.copySync('${dir.path}/$key');
  }
}
