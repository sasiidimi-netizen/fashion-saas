import 'dart:js_interop';
import 'dart:typed_data';
import 'package:web/web.dart' as web;

/// Browser/desktop: the poster is handed to the browser as a file download.
void _download(Uint8List png, String name) {
  final blob = web.Blob([png.toJS].toJS, web.BlobPropertyBag(type: 'image/png'));
  final url = web.URL.createObjectURL(blob);
  (web.HTMLAnchorElement()
        ..href = url
        ..download = '$name.png'
        ..style.display = 'none')
      .click();
  web.URL.revokeObjectURL(url);
}

Future<void> saveToGallery(Uint8List png, String name) async => _download(png, name);

Future<void> sharePng(Uint8List png, String name) async => _download(png, name);
