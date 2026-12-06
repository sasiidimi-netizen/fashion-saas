import 'package:url_launcher/url_launcher.dart';
import 'package:material_ui/material_ui.dart';

const bg = Color(0xFFFAF8F3);
const ink = Color(0xFF17181A);
const mut = Color(0xFF6C7077);
const line = Color(0xFFE8E9EC);
const lime = Color(0xFFD9F36A);
const wagreen = Color(0xFF1FA855);

ThemeData buildTheme() {
  final base = ColorScheme.fromSeed(seedColor: lime, brightness: Brightness.light).copyWith(primary: ink, onPrimary: Colors.white, surface: bg);
  OutlineInputBorder b(Color c) => OutlineInputBorder(borderRadius: BorderRadius.circular(18), borderSide: BorderSide(color: c, width: 1.2));
  return ThemeData(
    useMaterial3: true,
    colorScheme: base,
    scaffoldBackgroundColor: bg,
    appBarTheme: const AppBarTheme(backgroundColor: bg, surfaceTintColor: bg, elevation: 0, scrolledUnderElevation: 0, centerTitle: false, titleTextStyle: TextStyle(fontFamily: 'Inter', fontFamilyFallback: ['Noto Sans Malayalam', 'Noto Sans'], fontSize: 22, fontWeight: FontWeight.w800, color: ink, letterSpacing: -0.3)),
    dialogTheme: DialogThemeData(backgroundColor: bg, surfaceTintColor: bg, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)), titleTextStyle: const TextStyle(fontFamily: 'Inter', fontFamilyFallback: ['Noto Sans Malayalam', 'Noto Sans'], fontSize: 20, fontWeight: FontWeight.w800, color: ink)),
    bottomSheetTheme: BottomSheetThemeData(backgroundColor: bg, surfaceTintColor: bg, shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28)))),
    chipTheme: ChipThemeData(shape: const StadiumBorder(), side: const BorderSide(color: line)),
    fontFamily: 'Inter',
    fontFamilyFallback: const ['Noto Sans Malayalam', 'Noto Sans'],
    textTheme: const TextTheme(
      headlineMedium: TextStyle(fontSize: 34, fontWeight: FontWeight.w800, color: ink, letterSpacing: -0.5),
      titleMedium: TextStyle(fontSize: 18, fontWeight: FontWeight.w600, color: ink),
      bodyLarge: TextStyle(fontSize: 17, color: ink),
      bodyMedium: TextStyle(fontSize: 16, color: ink),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true, fillColor: Colors.white, contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      border: b(line), enabledBorder: b(line), focusedBorder: b(ink),
    ),
    snackBarTheme: SnackBarThemeData(behavior: SnackBarBehavior.floating, backgroundColor: ink, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
  );
}

/// Red outline for a field that is required but empty, or holds an invalid value.
/// No helper text under the field; the red goes away as soon as the value is fixed.
InputDecoration badFieldDec(bool bad, {String? hintText}) {
  final b = OutlineInputBorder(borderRadius: BorderRadius.circular(18), borderSide: const BorderSide(color: Color(0xFFB3261E), width: 1.4));
  return InputDecoration(hintText: hintText, enabledBorder: bad ? b : null, focusedBorder: bad ? b : null);
}

/// Small amber "Unsaved" chip for an edit screen's app bar while there are unsaved edits.
const unsavedChip = Padding(padding: EdgeInsets.only(right: 14), child: Center(child: Text('Unsaved', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: Color(0xFFB7791F)))));

/// Shown when leaving a form with unsaved edits: Save / Discard / Stay.
Future<String?> askSaveChanges(BuildContext context) => showDialog<String>(
      context: context,
      builder: (c) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
        title: const Text('Unsaved changes', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
        content: const Text('Save your changes before leaving?', style: TextStyle(fontSize: 16)),
        actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
        actions: [
          TextButton(key: const Key('ucs_stay'), onPressed: () => Navigator.pop(c), child: const Text('Stay', style: TextStyle(color: mut, fontSize: 16))),
          TextButton(key: const Key('ucs_discard'), onPressed: () => Navigator.pop(c, 'discard'), child: const Text('Discard', style: TextStyle(color: Color(0xFFB3261E), fontSize: 16))),
          FilledButton(key: const Key('ucs_save'), style: FilledButton.styleFrom(backgroundColor: lime, foregroundColor: ink, minimumSize: const Size(96, 46), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))), onPressed: () => Navigator.pop(c, 'save'), child: const Text('Save', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16))),
        ],
      ),
    );

/// Wraps an edit screen: leaving with unsaved edits (phone back button included) asks Save / Discard / Stay.
class UnsavedGuard extends StatelessWidget {
  const UnsavedGuard({super.key, required this.dirty, required this.onSave, required this.child});
  final bool dirty;
  final Future<void> Function() onSave;
  final Widget child;
  @override
  Widget build(BuildContext context) => PopScope(
        canPop: !dirty,
        onPopInvokedWithResult: (didPop, _) async {
          if (didPop) return;
          final a = await askSaveChanges(context);
          if (a == 'discard') { if (context.mounted) Navigator.pop(context); }
          if (a == 'save') await onSave();
        },
        child: child,
      );
}

/// Big, easy-to-tap button used everywhere.
class Big extends StatelessWidget {
  const Big(this.label, this.onTap, {super.key, this.color = lime, this.fg = ink, this.border = false, this.busy = false, this.icon});
  final String label;
  final VoidCallback? onTap;
  final Color color, fg;
  final bool border, busy;
  final IconData? icon;
  @override
  Widget build(BuildContext context) => SizedBox(
        width: double.infinity,
        child: ConstrainedBox(constraints: const BoxConstraints(minHeight: 56), child: Material(
          color: color,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20), side: border ? const BorderSide(color: line, width: 1.5) : BorderSide.none),
          child: InkWell(
            borderRadius: BorderRadius.circular(20),
            onTap: busy ? null : onTap,
            child: Padding(padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6), child: Center(
              heightFactor: 1,
              child: busy
                  ? SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5, color: fg))
                  : Row(mainAxisSize: MainAxisSize.min, children: [
                      if (icon != null) ...[Icon(icon, color: fg, size: 22), const SizedBox(width: 8)],
                      Flexible(child: Text(label, textAlign: TextAlign.center, style: TextStyle(color: onTap == null ? mut : fg, fontSize: 17, fontWeight: FontWeight.w600))),
                    ]),
            )),
          ),
        )),
      );
}


class Card1 extends StatelessWidget {
  const Card1({super.key, required this.child, this.pad = 16, this.onTap, this.hi = false});
  final bool hi;
  final Widget child;
  final double pad;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Material(
          color: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22), side: BorderSide(color: hi ? wagreen : line, width: hi ? 2 : 1)),
          child: InkWell(borderRadius: BorderRadius.circular(22), onTap: onTap, child: Padding(padding: EdgeInsets.all(pad), child: child)),
        ),
      );
}

void toast(BuildContext c, String m) => ScaffoldMessenger.of(c)..hideCurrentSnackBar()..showSnackBar(SnackBar(content: Text(m)));

Color hexColor(String? h) {
  final s = (h ?? '').replaceAll('#', '');
  if (s.length != 6) return const Color(0xFF1B6B4F);
  return Color(int.parse('FF$s', radix: 16));
}

String hexOf(Color c) => '#${(c.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}';

class TabHead extends StatelessWidget {
  const TabHead(this.title, {super.key, this.lang, this.onLang});
  final String title;
  final String? lang;
  final ValueChanged<String>? onLang;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 14),
        child: Row(children: [
          Expanded(child: Text(title, style: Theme.of(context).textTheme.headlineMedium, maxLines: 1, overflow: TextOverflow.ellipsis)),
        ]),
      );
}


/// Calm empty state: icon, one line of title, one line of hint.
class Empty extends StatelessWidget {
  const Empty(this.icon, this.title, this.hint, {super.key});
  final IconData icon;
  final String title, hint;
  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(36),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Container(width: 72, height: 72, decoration: BoxDecoration(color: lime, borderRadius: BorderRadius.circular(24)), child: Icon(icon, size: 32, color: ink)),
            const SizedBox(height: 18),
            Text(title, textAlign: TextAlign.center, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: ink)),
            const SizedBox(height: 6),
            Text(hint, textAlign: TextAlign.center, style: const TextStyle(fontSize: 15, color: mut, height: 1.35)),
          ]),
        ),
      );
}

/// Opens WhatsApp, the phone dialer or a web page. If nothing can open it, say so instead of failing silently.
Future<void> openExternal(BuildContext c, Uri u) async {
  try {
    if (!await launchUrl(u, mode: LaunchMode.externalApplication) && c.mounted) toast(c, 'Could not open it on this phone.');
  } catch (_) {
    if (c.mounted) toast(c, 'Could not open it on this phone.');
  }
}
