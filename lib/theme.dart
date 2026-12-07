import 'package:url_launcher/url_launcher.dart';
import 'package:material_ui/material_ui.dart';

const bg = Color(0xFFF7F5F6);
const ink = Color(0xFF1B1719);
const mut = Color(0xFF5B5559);
const line = Color(0xFFE6E0E3);
const accDeep = Color(0xFFA83A5E);
const accSoft = Color(0xFFFCE9F0);
/// Soft two-layer shadow shared by every raised card.
const softShadow = [
  BoxShadow(color: Color(0x0F1B1719), blurRadius: 3, offset: Offset(0, 1)),
  BoxShadow(color: Color(0x141B1719), blurRadius: 18, offset: Offset(0, 8)),
];
const acc = Color(0xFFCC4F75);
const wagreen = Color(0xFF1FA855);

ThemeData buildTheme() {
  final base = ColorScheme.fromSeed(
    seedColor: acc,
    brightness: Brightness.light,
  ).copyWith(primary: ink, onPrimary: Colors.white, surface: bg);
  OutlineInputBorder b(Color c) => OutlineInputBorder(
    borderRadius: BorderRadius.circular(18),
    borderSide: BorderSide(color: c, width: 1.2),
  );
  return ThemeData(
    useMaterial3: true,
    colorScheme: base,
    scaffoldBackgroundColor: bg,
    appBarTheme: const AppBarTheme(
      backgroundColor: bg,
      surfaceTintColor: bg,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: TextStyle(
        fontFamily: 'Inter',
        fontFamilyFallback: ['Noto Sans Malayalam', 'Noto Sans'],
        fontSize: 22,
        fontWeight: FontWeight.w800,
        color: ink,
        letterSpacing: -0.3,
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: bg,
      surfaceTintColor: bg,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
      titleTextStyle: const TextStyle(
        fontFamily: 'Inter',
        fontFamilyFallback: ['Noto Sans Malayalam', 'Noto Sans'],
        fontSize: 20,
        fontWeight: FontWeight.w800,
        color: ink,
      ),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: bg,
      surfaceTintColor: bg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
    ),
    chipTheme: ChipThemeData(
      shape: const StadiumBorder(),
      side: const BorderSide(color: line),
    ),
    fontFamily: 'Inter',
    fontFamilyFallback: const ['Noto Sans Malayalam', 'Noto Sans'],
    textTheme: const TextTheme(
      headlineMedium: TextStyle(
        fontSize: 32,
        fontWeight: FontWeight.w800,
        color: ink,
        letterSpacing: -0.9,
        height: 1.1,
      ),
      titleMedium: TextStyle(
        fontSize: 18,
        fontWeight: FontWeight.w600,
        color: ink,
      ),
      bodyLarge: TextStyle(fontSize: 17, color: ink),
      bodyMedium: TextStyle(fontSize: 16, color: ink),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Colors.white,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      border: b(line),
      enabledBorder: b(line),
      focusedBorder: b(ink),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith((s) => Colors.white),
      trackColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? acc : const Color(0xFFD5D7DB)),
      trackOutlineColor: WidgetStateProperty.resolveWith((s) => Colors.transparent),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: ink,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    ),
  );
}

/// Red outline for a field that is required but empty, or holds an invalid value.
/// No helper text under the field; the red goes away as soon as the value is fixed.
InputDecoration badFieldDec(bool bad, {String? hintText}) {
  final b = OutlineInputBorder(
    borderRadius: BorderRadius.circular(18),
    borderSide: const BorderSide(color: Color(0xFF8E0B21), width: 1.4),
  );
  return InputDecoration(
    hintText: hintText,
    enabledBorder: bad ? b : null,
    focusedBorder: bad ? b : null,
  );
}

/// Small amber "Unsaved" chip for an edit screen's app bar while there are unsaved edits.
const unsavedChip = Padding(
  padding: EdgeInsets.only(right: 14),
  child: Center(
    child: Text(
      'Unsaved',
      style: TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w700,
        color: Color(0xFF5E4200),
      ),
    ),
  ),
);

/// Big, easy-to-tap button used everywhere.
class Big extends StatelessWidget {
  const Big(
    this.label,
    this.onTap, {
    super.key,
    this.color = acc,
    this.fg = Colors.white,
    this.border = false,
    this.busy = false,
    this.icon,
  });
  final String label;
  final VoidCallback? onTap;
  final Color color, fg;
  final bool border, busy;
  final IconData? icon;
  // A light button (white, with a border) must never get white text: pick a dark label when the background is light.
  Color get _fg => (fg == Colors.white && color.computeLuminance() > 0.55) ? ink : fg;
  @override
  Widget build(BuildContext context) {
    final fg = _fg;
    final primary = color == acc && !border;
    return SizedBox(
    width: double.infinity,
    child: DecoratedBox(
     decoration: BoxDecoration(
       borderRadius: BorderRadius.circular(18),
       boxShadow: primary && onTap != null ? const [BoxShadow(color: Color(0x40CC4F75), blurRadius: 16, offset: Offset(0, 7))] : (border ? softShadow : null),
     ),
     child: ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 56),
      child: Material(
        color: color,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: border
              ? const BorderSide(color: line, width: 1.5)
              : BorderSide.none,
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: busy ? null : onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
            child: Center(
              heightFactor: 1,
              child: busy
                  ? SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.5,
                        color: fg,
                      ),
                    )
                  : Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (icon != null) ...[
                          Icon(icon, color: fg, size: 22),
                          const SizedBox(width: 8),
                        ],
                        Flexible(
                          child: Text(
                            label,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: onTap == null ? mut : fg,
                              fontSize: 17,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
            ),
          ),
        ),
      ),
     ),
    ),
  );
  }
}

class Card1 extends StatelessWidget {
  const Card1({
    super.key,
    required this.child,
    this.pad = 16,
    this.onTap,
    this.hi = false,
    this.strip,
  });
  final Color? strip;
  final bool hi;
  final Widget child;
  final double pad;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 14),
    child: Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        boxShadow: softShadow,
        border: Border.all(color: hi ? wagreen : const Color(0xFFF1ECEF), width: hi ? 2 : 1),
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(22),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: strip == null
              ? Padding(padding: EdgeInsets.all(pad), child: child)
              : IntrinsicHeight(child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [Container(width: 6, color: strip), Expanded(child: Padding(padding: EdgeInsets.all(pad), child: child))])),
        ),
      ),
    ),
  );
}

void toast(BuildContext c, String m) => ScaffoldMessenger.of(c)
  ..hideCurrentSnackBar()
  ..showSnackBar(SnackBar(content: Text(m)));

Color hexColor(String? h) {
  final s = (h ?? '').replaceAll('#', '');
  if (s.length != 6) return const Color(0xFF29845A);
  return Color(int.parse('FF$s', radix: 16));
}

String hexOf(Color c) =>
    '#${(c.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}';

class TabHead extends StatelessWidget {
  const TabHead(this.title, {super.key, this.lang, this.onLang});
  final String title;
  final String? lang;
  final ValueChanged<String>? onLang;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(20, 18, 20, 14),
    child: Row(
      children: [
        Expanded(
          child: Text(
            title,
            style: Theme.of(context).textTheme.headlineMedium,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    ),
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
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 72,
            height: 72,
            decoration: BoxDecoration(
              gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [acc, accDeep]),
              borderRadius: BorderRadius.circular(26),
              boxShadow: const [BoxShadow(color: Color(0x40CC4F75), blurRadius: 18, offset: Offset(0, 8))],
            ),
            child: Icon(icon, size: 32, color: Colors.white),
          ),
          const SizedBox(height: 18),
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w700,
              color: ink,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            hint,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 15, color: mut, height: 1.35),
          ),
        ],
      ),
    ),
  );
}

/// Opens WhatsApp, the phone dialer or a web page. If nothing can open it, say so instead of failing silently.
Future<void> openExternal(BuildContext c, Uri u) async {
  try {
    if (!await launchUrl(u, mode: LaunchMode.externalApplication) && c.mounted)
      toast(c, 'Could not open it on this phone.');
  } catch (_) {
    if (c.mounted) toast(c, 'Could not open it on this phone.');
  }
}

/// Upload card used for every photo spot: pink tint and border, round upload badge, clear label.
/// With a picture it shows the preview and a visible "Change" pill.
class UploadCard extends StatelessWidget {
  const UploadCard({super.key, required this.label, required this.hint, required this.onTap, this.preview, this.height = 110, this.width, this.compact = false});
  final String label, hint;
  final VoidCallback? onTap;
  final Widget? preview;
  final double height;
  final double? width;
  final bool compact;
  @override
  Widget build(BuildContext context) {
    final has = preview != null;
    return GestureDetector(
      onTap: onTap,
      child: Opacity(
        opacity: onTap == null ? 0.6 : 1,
        child: Container(
          width: width,
          height: height,
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: const Color(0xFFFCEFF3),
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: acc, width: 1.6),
            boxShadow: const [BoxShadow(color: Color(0x1ACC4F75), blurRadius: 14, offset: Offset(0, 5))],
          ),
          child: has
              ? Stack(fit: StackFit.expand, children: [
                  preview!,
                  Positioned(
                    right: 8, bottom: 8,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                      decoration: BoxDecoration(color: acc, borderRadius: BorderRadius.circular(20), boxShadow: const [BoxShadow(color: Color(0x33000000), blurRadius: 8)]),
                      child: const Row(mainAxisSize: MainAxisSize.min, children: [
                        Icon(Icons.edit_rounded, size: 15, color: Colors.white),
                        SizedBox(width: 5),
                        Text('Change', style: TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w800)),
                      ]),
                    ),
                  ),
                ])
              : Padding(padding: const EdgeInsets.all(8), child: FittedBox(fit: BoxFit.scaleDown, child: Column(mainAxisAlignment: MainAxisAlignment.center, mainAxisSize: MainAxisSize.min, children: [
                  Container(
                    width: compact ? 36 : 46, height: compact ? 36 : 46,
                    decoration: const BoxDecoration(color: acc, shape: BoxShape.circle),
                    child: Icon(Icons.cloud_upload_rounded, color: Colors.white, size: compact ? 20 : 25),
                  ),
                  SizedBox(height: compact ? 5 : 9),
                  Text(label, textAlign: TextAlign.center, style: TextStyle(color: ink, fontSize: compact ? 13 : 16, fontWeight: FontWeight.w800)),
                  if (!compact && hint.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 2), child: Text(hint, textAlign: TextAlign.center, style: const TextStyle(color: mut, fontSize: 13))),
                ]))),
        ),
      ),
    );
  }
}
