import 'dart:io';
import 'dart:typed_data';
import 'package:gal/gal.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

/// Phone: write the PNG to the cache, then hand it to the gallery or the share sheet.
Future<void> saveToGallery(Uint8List png, String name) async {
  final f = File('${(await getTemporaryDirectory()).path}/$name.png');
  await f.writeAsBytes(png, flush: true);
  await Gal.putImage(f.path, album: 'Shopmate');
}

Future<void> sharePng(Uint8List png, String name) async {
  final f = File('${(await getTemporaryDirectory()).path}/$name.png');
  await f.writeAsBytes(png, flush: true);
  await SharePlus.instance.share(ShareParams(files: [XFile(f.path, mimeType: 'image/png')]));
}
