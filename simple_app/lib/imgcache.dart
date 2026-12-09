import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';

/// Photos the seller has already seen on this phone, kept as bytes.
///
/// A photo he just uploaded is painted from these bytes instead of waiting for
/// the same picture to come back over the network, so opening the product again
/// shows it at once. The network copy still loads behind it and replaces it.
final Map<String, Uint8List> photoMem = <String, Uint8List>{};

String _key(String url) => sha1.convert(utf8.encode(url)).toString();

Future<Directory> _dir() async {
  final base = await getApplicationCacheDirectory();
  final d = Directory('${base.path}/photos');
  if (!await d.exists()) await d.create(recursive: true);
  return d;
}

/// Keeps the bytes of a photo that was just uploaded, in memory and on disk.
Future<void> rememberPhoto(String url, Uint8List bytes) async {
  if (url.isEmpty || bytes.isEmpty) return;
  photoMem[url] = bytes;
  try {
    final d = await _dir();
    await File('${d.path}/${_key(url)}').writeAsBytes(bytes, flush: false);
  } catch (_) {}
}

/// The photo list of a product, as this phone last saw it. Opening the product
/// again paints the whole strip from here instead of waiting for the server.
Future<void> rememberPhotoList(String pid, List images) async {
  try {
    final d = await _dir();
    final slim = [
      for (final im in images)
        if (im is Map)
          {
            'id': '${im['id']}',
            'url': '${im['url'] ?? ''}',
            'thumb_url': '${im['thumb_url'] ?? im['url'] ?? ''}',
          }
    ];
    await File('${d.path}/list_$pid.json').writeAsString(jsonEncode(slim), flush: false);
  } catch (_) {}
}

Future<List?> cachedPhotoList(String pid) async {
  try {
    final d = await _dir();
    final f = File('${d.path}/list_$pid.json');
    if (!await f.exists()) return null;
    final j = jsonDecode(await f.readAsString());
    return j is List ? j : null;
  } catch (_) {
    return null;
  }
}

/// Loads any of these photos that are already on this device into memory.
/// Fast (disk only), so it can run before the strip is painted.
Future<void> warmPhotos(Iterable<String> urls) async {
  final want = [for (final u in urls) if (u.isNotEmpty && !photoMem.containsKey(u)) u];
  if (want.isEmpty) return;
  Directory? d;
  try { d = await _dir(); } catch (_) { return; }
  for (final u in want) {
    try {
      final f = File('${d.path}/${_key(u)}');
      if (await f.exists()) photoMem[u] = await f.readAsBytes();
    } catch (_) {}
  }
}

/// The photo for a URL: the device copy when there is one, the network otherwise.
/// [cacheWidth] must match the size the same photo was decoded at elsewhere
/// (the product list decodes at 600), or the already-decoded copy is missed and
/// the picture is fetched again.
Widget photoImage(
  String url, {
  BoxFit fit = BoxFit.cover,
  FilterQuality quality = FilterQuality.high,
  ImageFrameBuilder? frameBuilder,
  int? cacheWidth,
  AlignmentGeometry alignment = Alignment.center,
  Color? errorColor,
}) {
  final bytes = photoMem[url];
  if (bytes != null) {
    return Image.memory(bytes, fit: fit, filterQuality: quality, gaplessPlayback: true, cacheWidth: cacheWidth, alignment: alignment);
  }
  return Image.network(
    url,
    fit: fit,
    alignment: alignment,
    filterQuality: quality,
    gaplessPlayback: true,
    frameBuilder: frameBuilder,
    cacheWidth: cacheWidth,
    errorBuilder: (_, _, _) => Icon(Icons.image_outlined, color: errorColor),
  );
}
