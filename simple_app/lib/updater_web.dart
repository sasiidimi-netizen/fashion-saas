import 'package:material_ui/material_ui.dart';
import 'theme.dart';

/// The server's answer to "is there a newer build". Same shape as the phone's, so the screens are unchanged.
class UpdateInfo {
  const UpdateInfo({required this.page, required this.apk, required this.sha256, required this.name, required this.force});
  final Uri page;
  final Uri? apk;
  final String sha256;
  final String name;
  final bool force;
}

/// Browser and desktop always run the newest build: the prompt only offers to open the download page.
class UpdateDialog extends StatefulWidget {
  const UpdateDialog(this.info, {super.key});
  final UpdateInfo info;
  @override
  State<UpdateDialog> createState() => _UpdateDialogState();
}

class _UpdateDialogState extends State<UpdateDialog> {
  @override
  Widget build(BuildContext context) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('New version available', style: TextStyle(fontSize: Tx.dlg, fontWeight: FontWeight.w700)),
        content: Text(
          widget.info.name.isEmpty ? 'A newer version of Shopmate is ready.' : 'Shopmate ${widget.info.name} is ready.',
          style: const TextStyle(fontSize: Tx.h3, color: mut),
        ),
        actions: [
          if (!widget.info.force)
            TextButton(onPressed: () => Navigator.pop(context), child: const Text('Later', style: TextStyle(color: mut, fontSize: Tx.h3))),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: acc, foregroundColor: Colors.white, minimumSize: const Size(96, 46), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8))),
            onPressed: () => openPage(widget.info.page),
            child: const Text('Open', style: TextStyle(fontWeight: FontWeight.w700, fontSize: Tx.h3)),
          ),
        ],
      );
}
