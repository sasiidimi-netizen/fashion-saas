import 'dart:typed_data';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/rendering.dart';
import 'package:gal/gal.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:share_plus/share_plus.dart';
import 'theme.dart';

/// Where the PNG goes. Tests replace these two.
Future<void> Function(Uint8List png, String name) saveToGallery = (png, name) async {
  final f = File('${(await getTemporaryDirectory()).path}/$name.png');
  await f.writeAsBytes(png, flush: true);
  await Gal.putImage(f.path, album: 'Shopmate');
};
Future<void> Function(Uint8List png, String name) sharePng = (png, name) async {
  final f = File('${(await getTemporaryDirectory()).path}/$name.png');
  await f.writeAsBytes(png, flush: true);
  await SharePlus.instance.share(ShareParams(files: [XFile(f.path, mimeType: 'image/png')]));
};

/// The poster: logo (or first letter), shop name, QR, "Scan to shop".
class QrPoster extends StatelessWidget {
  const QrPoster({super.key, required this.name, required this.url, this.logo});
  final String name, url;
  final String? logo;
  @override
  Widget build(BuildContext context) => Container(
        width: 300,
        padding: const EdgeInsets.fromLTRB(22, 28, 22, 24),
        decoration: BoxDecoration(color: ink, borderRadius: BorderRadius.circular(16)),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(
            width: 72, height: 72,
            decoration: const BoxDecoration(color: brand, shape: BoxShape.circle),
            clipBehavior: Clip.antiAlias,
            alignment: Alignment.center,
            child: logo != null
                ? Image.network(filterQuality: FilterQuality.high, frameBuilder: fadeFrame, gaplessPlayback: true, logo!, width: 72, height: 72, fit: BoxFit.cover, errorBuilder: (_, _, _) => _letter())
                : _letter(),
          ),
          const SizedBox(height: 14),
          Text(name, textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w700, letterSpacing: -0.4)),
          const SizedBox(height: 20),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12)),
            child: QrImageView(data: url, size: 200, padding: EdgeInsets.zero, backgroundColor: Colors.white, eyeStyle: const QrEyeStyle(eyeShape: QrEyeShape.square, color: ink), dataModuleStyle: const QrDataModuleStyle(dataModuleShape: QrDataModuleShape.square, color: ink)),
          ),
          const SizedBox(height: 20),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 9),
            decoration: BoxDecoration(color: brand, borderRadius: BorderRadius.circular(12)),
            child: const Text('Scan to shop', style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w700)),
          ),
          const SizedBox(height: 12),
          Text(url.replaceFirst('https://', ''), textAlign: TextAlign.center, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white54, fontSize: 12)),
        ]),
      );
  Widget _letter() => Text(name.trim().isEmpty ? 'S' : name.trim().characters.first.toUpperCase(), style: const TextStyle(fontSize: 32, fontWeight: FontWeight.w700, color: ink));
}

/// Bottom sheet: the poster, a Download button and a Share button.
void showQrSheet(BuildContext context, {required String name, required String url, String? logo}) {
  showModalBottomSheet(
    context: context,
    backgroundColor: bg,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(16))),
    builder: (_) => _QrSheet(name: name, url: url, logo: logo),
  );
}

class _QrSheet extends StatefulWidget {
  const _QrSheet({required this.name, required this.url, this.logo});
  final String name, url;
  final String? logo;
  @override
  State<_QrSheet> createState() => _QrSheetState();
}

class _QrSheetState extends State<_QrSheet> {
  final key = GlobalKey();
  bool busy = false;

  Future<Uint8List> png() async {
    final b = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
    final img = await b.toImage(pixelRatio: 4);
    final d = await img.toByteData(format: ui.ImageByteFormat.png);
    return d!.buffer.asUint8List();
  }

  String get fileName => 'shop-link-qr-${widget.name.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '-')}';

  Future<void> run(Future<void> Function(Uint8List, String) go, String done) async {
    setState(() => busy = true);
    try {
      await go(await png(), fileName);
      if (mounted && done.isNotEmpty) toast(context, done);
    } catch (_) {
      if (mounted) toast(context, 'Could not save the image. Please try again.');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => SafeArea(child: SingleChildScrollView(child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 22, 20, 16),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Center(child: RepaintBoundary(key: key, child: QrPoster(name: widget.name, url: widget.url, logo: widget.logo))),
          const SizedBox(height: 18),
          Big('Download', () => run(saveToGallery, 'Saved to your gallery'), busy: busy, icon: Icons.download_outlined),
          const SizedBox(height: 10),
          Big('Share', () => run(sharePng, ''), busy: busy, color: Colors.white, border: true, icon: Icons.share_outlined),
        ]),
      )));
}
