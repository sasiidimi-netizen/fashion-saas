import 'dart:async';
import 'dart:io';
import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'theme.dart';

/// Test hooks.
http.Client Function() updateHttp = http.Client.new;
Future<Directory> Function() updateDir = getTemporaryDirectory;
const updateChannel = MethodChannel('shopmate/update');

class UpdateInfo {
  const UpdateInfo({required this.page, required this.apk, required this.sha256, required this.name, required this.force});
  /// Download page, the fallback when the in-app download cannot work.
  final Uri page;
  final Uri? apk;
  final String sha256;
  final String name;
  final bool force;
}

class UpdateFailed implements Exception {
  UpdateFailed(this.why);
  final String why;
  @override
  String toString() => why;
}

/// Downloads the APK into the app cache with progress. The file only counts when it is complete, looks like an APK and (if the server gave a hash) matches it.
Future<File> downloadApk(Uri url, {String sha256Hex = '', void Function(double)? onProgress, http.Client? client}) async {
  final c = client ?? updateHttp();
  final dir = Directory('${(await updateDir()).path}/update');
  if (dir.existsSync()) dir.deleteSync(recursive: true);
  dir.createSync(recursive: true);
  final part = File('${dir.path}/Shopmate.apk.part');
  final sink = part.openWrite();
  var got = 0;
  try {
    final res = await c.send(http.Request('GET', url)).timeout(const Duration(seconds: 30));
    if (res.statusCode != 200) throw UpdateFailed('The download is not available right now.');
    final total = res.contentLength ?? 0;
    await for (final chunk in res.stream.timeout(const Duration(seconds: 30))) {
      sink.add(chunk);
      got += chunk.length;
      if (total > 0) onProgress?.call((got / total).clamp(0, 1).toDouble());
    }
    await sink.flush();
    await sink.close();
    if ((res.contentLength ?? got) != got) throw UpdateFailed('The download stopped early. Try again.');
  } on UpdateFailed {
    await sink.close().catchError((_) {});
    rethrow;
  } catch (_) {
    await sink.close().catchError((_) {});
    throw UpdateFailed('The download stopped. Check your internet and try again.');
  } finally {
    if (client == null) c.close();
  }
  final head = await part.openRead(0, 4).expand((b) => b).toList();
  if (got < 1000000 || head.length < 4 || head[0] != 0x50 || head[1] != 0x4B) throw UpdateFailed('The downloaded file is not a valid update.');
  if (sha256Hex.isNotEmpty) {
    final d = await sha256.bind(part.openRead()).first;
    if (d.toString() != sha256Hex.toLowerCase()) throw UpdateFailed('The downloaded file did not match. Try again.');
  }
  final apk = await part.rename('${dir.path}/Shopmate.apk');
  onProgress?.call(1);
  return apk;
}

enum _Step { idle, downloading, allow, failed }

/// The update box. Optional updates have Later; a required one cannot be closed.
class UpdateDialog extends StatefulWidget {
  const UpdateDialog(this.info, {super.key});
  final UpdateInfo info;
  @override
  State<UpdateDialog> createState() => _UpdateDialogState();
}

class _UpdateDialogState extends State<UpdateDialog> with WidgetsBindingObserver {
  _Step step = _Step.idle;
  double progress = 0;
  String? msg;
  File? apk;

  @override
  void initState() { super.initState(); WidgetsBinding.instance.addObserver(this); }
  @override
  void dispose() { WidgetsBinding.instance.removeObserver(this); super.dispose(); }

  /// Back from the Android permission screen: carry on with the install.
  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    if (s == AppLifecycleState.resumed && step == _Step.allow && apk != null) _install();
  }

  Future<void> _fallback() async {
    final ok = await launchPage(widget.info.page);
    if (!ok && mounted) setState(() => msg = 'Could not open the download page.');
  }

  Future<void> _start() async {
    final u = widget.info.apk;
    if (u == null) { await _fallback(); return; }
    setState(() { step = _Step.downloading; progress = 0; msg = null; });
    try {
      apk = await downloadApk(u, sha256Hex: widget.info.sha256, onProgress: (p) { if (mounted) setState(() => progress = p); });
    } on UpdateFailed catch (e) {
      if (mounted) setState(() { step = _Step.failed; msg = e.why; });
      return;
    }
    if (mounted) await _install();
  }

  Future<void> _install() async {
    final f = apk;
    if (f == null || !mounted) return;
    try {
      final can = await updateChannel.invokeMethod<bool>('canInstall') ?? false;
      if (!can) {
        setState(() { step = _Step.allow; msg = 'Allow Shopmate to install updates on the next screen, then come back.'; });
        final opened = await updateChannel.invokeMethod<bool>('openAllowSettings') ?? false;
        if (!opened && mounted) { setState(() => step = _Step.failed); await _fallback(); }
        return;
      }
      final ok = await updateChannel.invokeMethod<bool>('install', {'path': f.path}) ?? false;
      if (!ok) throw UpdateFailed('x');
      if (mounted) setState(() { step = _Step.idle; msg = 'Tap Update on the Android screen to finish.'; });
    } catch (_) {
      if (mounted) setState(() { step = _Step.failed; msg = 'Could not start the install. Opening the download page instead.'; });
      await _fallback();
    }
  }

  @override
  Widget build(BuildContext context) {
    final force = widget.info.force;
    final busy = step == _Step.downloading;
    final allow = step == _Step.allow;
    final head = force ? 'Update required' : 'Update available';
    final body = busy
        ? 'Downloading version ${widget.info.name}'
        : force
            ? 'This version can no longer be used. Install the new version to carry on. Your shop and orders are safe.'
            : 'Version ${widget.info.name} is ready. Your shop and orders stay exactly as they are.';
    return PopScope(
      canPop: !force && !busy,
      child: Dialog(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(22, 26, 22, 18),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Center(
              child: Container(
                width: 60, height: 60,
                decoration: const BoxDecoration(color: Color(0xFFF1F1F1), shape: BoxShape.circle),
                child: Icon(busy ? Icons.downloading_outlined : Icons.system_update_outlined, size: 30, color: brand),
              ),
            ),
            const SizedBox(height: 16),
            Text(head, textAlign: TextAlign.center, style: const TextStyle(fontSize: Tx.dlg, fontWeight: FontWeight.w700, color: ink)),
            const SizedBox(height: 8),
            Text(body, textAlign: TextAlign.center, style: const TextStyle(fontSize: Tx.body, height: 1.35, color: mut)),
            if (busy) ...[
              const SizedBox(height: 16),
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: LinearProgressIndicator(key: const Key('update_progress'), minHeight: 8, value: progress == 0 ? null : progress, color: brand, backgroundColor: const Color(0xFFF1F1F1)),
              ),
              const SizedBox(height: 8),
              Text('${(progress * 100).round()}%', textAlign: TextAlign.center, style: const TextStyle(fontSize: Tx.body, fontWeight: FontWeight.w700, color: ink)),
            ],
            if (msg != null) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(color: const Color(0xFFF7F7F7), borderRadius: BorderRadius.circular(8)),
                child: Text(msg!, key: const Key('update_msg'), textAlign: TextAlign.center, style: const TextStyle(fontSize: Tx.body, height: 1.3, color: ink)),
              ),
            ],
            if (!busy) ...[
              const SizedBox(height: 20),
              SizedBox(
                height: 50,
                child: FilledButton(
                  key: const Key('update_go'),
                  style: FilledButton.styleFrom(backgroundColor: acc, foregroundColor: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
                  onPressed: allow ? _install : _start,
                  child: Text(allow ? 'Install' : step == _Step.failed ? 'Try again' : 'Update now', style: const TextStyle(fontSize: Tx.h3, fontWeight: FontWeight.w700)),
                ),
              ),
              if (!force) ...[
                const SizedBox(height: 4),
                TextButton(onPressed: () => Navigator.pop(context), child: const Text('Later', style: TextStyle(color: mut, fontSize: Tx.body, fontWeight: FontWeight.w600))),
              ],
            ],
          ]),
        ),
      ),
    );
  }
}

/// Opens a web page; false if nothing could open it.
Future<bool> launchPage(Uri u) => openPage(u);
