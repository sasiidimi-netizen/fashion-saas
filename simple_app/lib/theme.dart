import 'dart:async';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:material_ui/material_ui.dart';

// ---- Design tokens: the public Polaris design language (colour, radius, shadow). ----
const bg = Color(0xFFFFFFFF); // page background: the reference is pure white, cards separate by hairline
const ink = Color(0xFF0D0D0D); // text and primary button fill
const mut = Color(0xFF5E5E5E); // secondary text
const line = Color(0xFFE8E8E8); // borders and dividers: neutral, no warm bias
const acc = Color(0xFF0D0D0D); // interactive fill: primary buttons, selected chips, switches
const inputLine = Color(0xFF8A8A8A); // input border
const linkBlue = Color(0xFF005BD3);
const okGreen = Color(0xFF047B5D);
const badRed = Color(0xFFC70A24);
// ONE-LINE SWITCH: the app's brand accent (icon tiles, badges, lock and update icons).
// Shopify's greens, per his ask: the bag front and its darker side. `brand` is the darker one, because
// it is the one that stays readable as an icon or a badge on white; the light green is for the mark.
const shopGreen = Color(0xFF95BF47);
const shopGreenShade = Color(0xFF5E8E3E);
const brand = shopGreenShade;
const kRadiusBtn = 12.0, kRadiusCard = 16.0, kRadiusSheet = 24.0; // radius-200, 300, 400

/// Type scale. One ramp for the whole app: nothing outside it, so a label never
/// competes with the title next to it. Steps are far enough apart to read as
/// hierarchy and close enough that the page looks made by one hand.
class Tx {
  static const display = 30.0; // hero figures only (revenue, plan price, initials)
  static const h1 = 26.0; // screen title in the app bar
  static const h2 = 18.0; // section header inside a page (20 against the 16 card title: a step you can see without weight doing all the work)
  static const dlg = h2; // a dialog or sheet title is a section header, not a separate size one pixel away from one
  static const h3 = 14.0; // card title, button label, lead paragraph (16 vs 14 body: a visible step, not a nudge)
  static const body = 13.0; // body text
  static const sm = 13.0; // secondary line, list subtitle
  static const control = 15.0; // text inside a control: the search field, a tab in the strip
  static const cap = 12.0; // caption, chip, badge
  static const micro = 10.0; // overline, eyebrow
}
/// The same ramp with the tracking and line height that make a level read as a level.
/// Size, tracking and leading carry the step; weight only firms it up, so a heading does not
/// have to be bolder than the thing under it to look bigger.
class TxStyles {
  static const display = TextStyle(fontSize: Tx.display, fontWeight: FontWeight.w700, letterSpacing: 0, height: 1.05);
  static const h1 = TextStyle(fontSize: Tx.h1, fontWeight: FontWeight.w500, letterSpacing: 0, height: 1.15);
  static const h2 = TextStyle(fontSize: Tx.h2, fontWeight: FontWeight.w600, letterSpacing: 0, height: 1.25);
  static const h3 = TextStyle(fontSize: Tx.h3, fontWeight: FontWeight.w600, letterSpacing: 0, height: 1.35);
  static const body = TextStyle(fontSize: Tx.body, height: 1.5);
  static const sm = TextStyle(fontSize: Tx.sm, height: 1.45);
  static const cap = TextStyle(fontSize: Tx.cap, fontWeight: FontWeight.w600, letterSpacing: 0.4, height: 1.2);
  static const micro = TextStyle(fontSize: Tx.micro, fontWeight: FontWeight.w600, letterSpacing: 0.8, height: 1.2);
  // All-caps section overlines: one definition, so the tracking cannot drift per screen.
  static const overline = TextStyle(fontSize: Tx.cap, fontWeight: FontWeight.w700, letterSpacing: 1.6, height: 1.2);
}

const wagreen = Color(0xFF1FA855);

/// The vertical rhythm, in one place. Every gap between blocks comes from here:
/// 4 inside a component, 8 label to its control, 12 between rows in a card,
/// 16 card padding, 24 between sections, 32 before a major section, 48 around a hero.
/// A value that is not one of those steps is a bug, not a choice.
class Gap {
  static const inComp = 4.0;
  static const label = 8.0;
  static const row = 10.0;
  static const card = 14.0;
  static const section = 20.0;
  static const major = 28.0;
  static const hero = 40.0;
}

ThemeData buildTheme() {
  final base = ColorScheme.fromSeed(
    seedColor: acc,
    brightness: Brightness.light,
  ).copyWith(primary: ink, onPrimary: Colors.white, surface: bg);
  OutlineInputBorder b(Color c) => OutlineInputBorder(
    borderRadius: BorderRadius.circular(kRadiusBtn),
    borderSide: BorderSide(color: c, width: 1.2),
  );
  return ThemeData(
    useMaterial3: true,
    colorScheme: base,
    // Android: the system back preview (Android 14+) with the fade-forward push; iOS keeps its slide and edge swipe.
    pageTransitionsTheme: const PageTransitionsTheme(builders: {
      TargetPlatform.android: PredictiveBackPageTransitionsBuilder(),
    }),
    splashFactory: InkRipple.splashFactory,
    highlightColor: const Color(0x0F000000),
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
        // A route header sits under a back arrow, so it stays at 20 while a tab screen's
        // title carries the 26.5 measured off the reference. Tx.h1 here crowded the arrow.
        fontSize: 20,
        fontWeight: FontWeight.w600,
        color: ink,
        letterSpacing: 0,
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
      titleTextStyle: const TextStyle(
        fontFamily: 'Inter',
        fontFamilyFallback: ['Noto Sans Malayalam', 'Noto Sans'],
        fontSize: Tx.dlg,
        fontWeight: FontWeight.w700,
        color: ink,
      ),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.white,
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
    // Type scale: tight tracking on big text, relaxed line height on body, figures that line up.
    textTheme: const TextTheme(
      headlineMedium: TextStyle(fontSize: Tx.display, fontWeight: FontWeight.w800, color: ink, letterSpacing: 0, height: 1.1),
      titleLarge: TextStyle(fontSize: Tx.h1, fontWeight: FontWeight.w700, color: ink, letterSpacing: 0, height: 1.2),
      titleMedium: TextStyle(fontSize: Tx.h2, fontWeight: FontWeight.w700, color: ink, letterSpacing: 0, height: 1.25),
      bodyLarge: TextStyle(fontSize: Tx.h3, color: ink, height: 1.35, fontFeatures: [FontFeature.tabularFigures()]),
      // Same size, same line height as TxStyles.body: body text must not change leading depending on
      // whether a widget took its style from the theme or from the scale.
      bodyMedium: TextStyle(fontSize: Tx.body, color: ink, height: 1.5, fontFeatures: [FontFeature.tabularFigures()]),
      labelLarge: TextStyle(fontSize: Tx.h3, fontWeight: FontWeight.w600, letterSpacing: 0),
    ),
    // One field shape everywhere: same radius as buttons, same fill, same 1.4px focus ring.
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Colors.white,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      hintStyle: const TextStyle(fontSize: Tx.h3, color: mut),
      border: b(inputLine),
      enabledBorder: b(inputLine),
      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(kRadiusBtn), borderSide: const BorderSide(color: ink, width: 1.4)),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith((s) => Colors.white),
      trackColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? acc : const Color(0xFFCCCCCC)),
      trackOutlineColor: WidgetStateProperty.resolveWith((s) => Colors.transparent),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: ink,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
    ),
  );
}

/// Red outline for a field that is required but empty, or holds an invalid value.
/// No helper text under the field; the red goes away as soon as the value is fixed.
InputDecoration badFieldDec(bool bad, {String? hintText}) {
  final b = OutlineInputBorder(
    borderRadius: BorderRadius.circular(kRadiusBtn),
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
    child: DecoratedBox(
      decoration: BoxDecoration(color: Color(0xFFFBF0D2), borderRadius: BorderRadius.all(Radius.circular(999))),
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        child: Text(
          'Unsaved',
          style: TextStyle(
            fontSize: Tx.cap,
            fontWeight: FontWeight.w700,
            color: Color(0xFF5E4200),
          ),
        ),
      ),
    ),
  ),
);


// ---- Motion: short, calm and tied to the tap (Polaris: purposeful, responsive, snappy) ----
const kFast = Duration(milliseconds: 120);
const kQuick = Duration(milliseconds: 200);
const kEase = Cubic(0.25, 0.1, 0.25, 1); // quick start, controlled finish
const kEaseOut = Cubic(0.19, 0.91, 0.38, 1);

/// One scroll feel everywhere, and the platform's own feel at that: Android lists stop at the
/// edge with the system's own overscroll, iOS lists stretch and bounce. Both always scroll, so a
/// short list can still be pulled.
class ShopScroll extends MaterialScrollBehavior {
  const ShopScroll();
  static bool _ios(BuildContext context) {
    final p = Theme.of(context).platform;
    return p == TargetPlatform.iOS || p == TargetPlatform.macOS;
  }

  @override
  ScrollPhysics getScrollPhysics(BuildContext context) => _ios(context)
      ? const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics())
      : const ClampingScrollPhysics(parent: AlwaysScrollableScrollPhysics());

  // The bounce is its own feedback, so iOS gets no indicator on top of it. Android keeps the
  // platform's indicator instead of the list stopping dead at the edge.
  @override
  Widget buildOverscrollIndicator(BuildContext context, Widget child, ScrollableDetails details) =>
      _ios(context) ? child : super.buildOverscrollIndicator(context, child, details);
}

/// Presses in a little on touch (instant feedback) and gives a light tap on release.
class Press extends StatefulWidget {
  const Press({super.key, required this.child, this.enabled = true, this.scale = 0.97});
  final Widget child;
  final bool enabled;
  final double scale;
  @override
  State<Press> createState() => _PressState();
}

class _PressState extends State<Press> {
  bool down = false;
  void _set(bool v) { if (widget.enabled && down != v) setState(() => down = v); }
  @override
  Widget build(BuildContext context) => Listener(
        behavior: HitTestBehavior.translucent,
        onPointerDown: (_) => _set(true),
        onPointerUp: (_) => _set(false),
        onPointerCancel: (_) => _set(false),
        child: AnimatedScale(scale: down ? widget.scale : 1, duration: kFast, curve: kEase, child: widget.child),
      );
}

/// Skeleton blocks pulse together from one clock.
class SkeletonScope extends StatefulWidget {
  const SkeletonScope({super.key, required this.child});
  final Widget child;
  @override
  State<SkeletonScope> createState() => _SkeletonScopeState();
}

class _SkeletonScopeState extends State<SkeletonScope> with SingleTickerProviderStateMixin {
  late final AnimationController c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1100))..repeat(reverse: true);
  @override
  void dispose() { c.dispose(); super.dispose(); }
  @override
  Widget build(BuildContext context) => ExcludeSemantics(
        child: IgnorePointer(
          child: FadeTransition(opacity: Tween(begin: 0.55, end: 1.0).animate(CurvedAnimation(parent: c, curve: Curves.easeInOut)), child: widget.child),
        ),
      );
}

class _Bone extends StatelessWidget {
  const _Bone({this.w, required this.h, this.r = 8, this.color = const Color(0xFFE3E3E3)});
  final double? w;
  final double h, r;
  final Color color;
  @override
  Widget build(BuildContext context) => Container(width: w, height: h, decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(r)));
}

/// Placeholder for the Store dashboard on first launch, before the shop is known:
/// the same header, sales card, action rows and quick tiles as the real screen.
/// Surfaces stay solid and only the bars pulse, so the dark card does not fade from grey to black.
class StoreSkeleton extends StatelessWidget {
  const StoreSkeleton({super.key});
  static const _onDark = Color(0x2EFFFFFF);
  @override
  Widget build(BuildContext context) => ListView(
        physics: const NeverScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
        children: [
          const SkeletonScope(
            child: Row(children: [
              _Bone(w: 52, h: 52, r: 26),
              SizedBox(width: 12),
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [_Bone(w: 148, h: 20, r: 6), SizedBox(height: 8), _Bone(w: 96, h: 13, r: 6)]),
              Spacer(),
              _Bone(w: 28, h: 28, r: 14),
            ]),
          ),
          const SizedBox(height: 24),
          Container(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 20),
            decoration: BoxDecoration(color: ink, borderRadius: BorderRadius.circular(kRadiusSheet)),
            child: const SkeletonScope(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                _Bone(w: 54, h: 11, r: 5, color: _onDark),
                SizedBox(height: 12),
                Row(children: [
                  _Bone(w: 62, h: 32, r: 16, color: _onDark),
                  SizedBox(width: 8),
                  _Bone(w: 74, h: 32, r: 16, color: _onDark),
                  SizedBox(width: 8),
                  _Bone(w: 84, h: 32, r: 16, color: _onDark),
                ]),
                SizedBox(height: 20),
                _Bone(w: 138, h: 34, r: 8, color: _onDark),
                SizedBox(height: 12),
                _Bone(w: 108, h: 13, r: 6, color: _onDark),
                SizedBox(height: 20),
                _Bone(h: 64, r: 10, color: Color(0x1AFFFFFF)),
              ]),
            ),
          ),
          const SizedBox(height: 24),
          const SkeletonScope(child: Align(alignment: Alignment.centerLeft, child: _Bone(w: 112, h: 16, r: 6))),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(kRadiusCard), border: Border.all(color: line)),
            child: SkeletonScope(
              child: Column(children: [
                for (var i = 0; i < 3; i++)
                  SizedBox(
                    height: 74,
                    child: Row(children: [
                      _Bone(w: 44, h: 44, r: 12),
                      SizedBox(width: 14),
                      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [_Bone(w: 190, h: 15, r: 6), SizedBox(height: 8), _Bone(w: 130, h: 12, r: 6)])),
                    ]),
                  ),
              ]),
            ),
          ),
          const SizedBox(height: 16),
          const SkeletonScope(
            child: Row(children: [
              Expanded(child: _Bone(h: 88, r: kRadiusCard)),
              SizedBox(width: 12),
              Expanded(child: _Bone(h: 88, r: kRadiusCard)),
              SizedBox(width: 12),
              Expanded(child: _Bone(h: 88, r: kRadiusCard)),
            ]),
          ),
        ],
      );
}

/// Placeholder for a list of cards (orders, settings rows) while the first answer loads.
/// A hairline under the tab strip while the list is being read again. It only shows when a
/// refresh will replace content that is already on screen, so the list never changes
/// underneath the seller without a sign. Held for a beat so a fast answer cannot blink.
class RefreshingBar extends StatelessWidget {
  const RefreshingBar({super.key, required this.on});
  final bool on;
  @override
  Widget build(BuildContext context) => SizedBox(
        height: 2,
        child: on
            ? LinearProgressIndicator(minHeight: 2, color: ink.withValues(alpha: 0.45), backgroundColor: Colors.transparent)
            : null,
      );
}

class SkeletonList extends StatelessWidget {
  const SkeletonList({super.key, this.count = 5});
  final int count;
  @override
  Widget build(BuildContext context) => SkeletonScope(
        child: ListView(
          physics: const NeverScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 100),
          children: [
            for (var i = 0; i < count; i++)
              Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12), border: Border.all(color: line)),
                child: const Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [_Bone(w: 120, h: 16), Spacer(), _Bone(w: 64, h: 22, r: 11)]),
                  SizedBox(height: 12),
                  Row(children: [_Bone(w: 52, h: 52, r: 12), SizedBox(width: 12), Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [_Bone(h: 14), SizedBox(height: 8), _Bone(w: 90, h: 12)]))]),
                ]),
              ),
          ],
        ),
      );
}

/// Placeholder for grouped settings rows (a heading and a card of rows, repeated) while the first answer loads.
class SkeletonGroups extends StatelessWidget {
  const SkeletonGroups({super.key, this.groups = const [2, 5, 1]});
  final List<int> groups;
  @override
  Widget build(BuildContext context) => SkeletonScope(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          for (final n in groups) ...[
            const Padding(padding: EdgeInsets.only(left: 4, top: 16, bottom: 8), child: Align(alignment: Alignment.centerLeft, child: _Bone(w: 90, h: 14, r: 6))),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12), border: Border.all(color: line)),
              child: Column(children: [
                for (var i = 0; i < n; i++)
                  const SizedBox(height: 60, child: Row(children: [_Bone(w: 140, h: 16), Spacer(), _Bone(w: 44, h: 24, r: 12)])),
              ]),
            ),
          ],
        ]),
      );
}

/// Placeholder for the two-column product grid.
class SkeletonGrid extends StatelessWidget {
  const SkeletonGrid({super.key});
  @override
  Widget build(BuildContext context) => SkeletonScope(
        child: GridView.count(
          physics: const NeverScrollableScrollPhysics(),
          crossAxisCount: 2,
          crossAxisSpacing: 12,
          mainAxisSpacing: 12,
          childAspectRatio: 0.78,
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 100),
          children: [
            for (var i = 0; i < 6; i++)
              const Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(child: _Bone(r: 18, h: double.infinity)),
                SizedBox(height: 8),
                _Bone(h: 14),
                SizedBox(height: 8),
                _Bone(w: 70, h: 12),
              ]),
          ],
        ),
      );
}

/// Skeleton, then content: cross-fades in 200 ms so the screen never jumps.
Widget swapIn(Widget child, {Object? key}) => AnimatedSwitcher(
      duration: kQuick,
      switchInCurve: kEaseOut,
      layoutBuilder: (cur, prev) => Stack(fit: StackFit.expand, children: [...prev, ?cur]),
      child: KeyedSubtree(key: ValueKey(key ?? child.runtimeType), child: child),
    );

/// For Image.network / Image.memory: the photo fades in instead of popping in.
Widget fadeFrame(BuildContext c, Widget child, int? frame, bool sync) => sync
    ? child
    : AnimatedOpacity(opacity: frame == null ? 0 : 1, duration: kQuick, curve: kEaseOut, child: child);

/// A switch that ticks once when it flips.
ValueChanged<bool>? tapped(ValueChanged<bool>? f) => f == null ? null : (v) { HapticFeedback.lightImpact(); f(v); };

/// List entrance: a short fade and 8 px rise, staggered by position (Polaris "appear above").
/// Plays once when the item is first built, never again on refresh.
class Appear extends StatelessWidget {
  const Appear({super.key, required this.index, required this.child});
  final int index;
  final Widget child;
  @override
  Widget build(BuildContext context) {
    final d = Duration(milliseconds: 180 + (index > 7 ? 7 : index) * 35);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: d,
      curve: kEaseOut,
      builder: (_, v, c) => Opacity(opacity: v, child: Transform.translate(offset: Offset(0, (1 - v) * 8), child: c)),
      child: child,
    );
  }
}

/// Pull to refresh with a light tap when the refresh starts.
Future<void> Function() withTap(Future<void> Function() f) => () { HapticFeedback.lightImpact(); return f(); };

/// Big, easy-to-tap button used everywhere.
/// The one error block in the app: what happened, that the app retries on its own,
/// and one button. Two lines of copy, so the message never repeats the button.
class ErrorState extends StatelessWidget {
  const ErrorState({
    required this.onRetry,
    required this.label,
    this.title = 'Cannot connect',
    this.body = 'The server is not answering right now.',
    this.hint = 'We keep trying in the background.',
    this.icon = Icons.cloud_off_outlined,
    super.key,
  });
  final String title;
  final String body;
  final String hint;
  final String label;
  final IconData icon;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 34, horizontal: 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 84,
              height: 84,
              decoration: const BoxDecoration(color: Color(0xFFEDEDEA), shape: BoxShape.circle),
              child: Icon(icon, size: 38, color: ink),
            ),
            const SizedBox(height: 16),
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: Tx.h2, fontWeight: FontWeight.w700, letterSpacing: 0),
            ),
            const SizedBox(height: 8),
            Text(
              body,
              textAlign: TextAlign.center,
              style: const TextStyle(color: mut, fontSize: Tx.body, height: 1.35),
            ),
            const SizedBox(height: 4),
            Text(
              hint,
              textAlign: TextAlign.center,
              style: const TextStyle(color: mut, fontSize: Tx.cap),
            ),
            const SizedBox(height: 20),
            Big(label, onRetry),
          ],
        ),
      );
}

/// The one confirmation dialog in the app: centred, interrupting, same card, same action
/// colour, same words. Sheets are for choosing and for forms; a confirmation interrupts, so
/// it is a dialog, and every confirmation in the app uses this one.
Future<bool> confirmDialog(
  BuildContext context, {
  required String title,
  String? body,
  required String action,
  String cancel = 'Cancel',
  bool danger = true,
}) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(kRadiusCard)),
      title: Text(title, style: const TextStyle(fontSize: Tx.dlg, fontWeight: FontWeight.w700, letterSpacing: 0, height: 1.25)),
      content: body == null || body.isEmpty
          ? null
          : Text(body, style: const TextStyle(fontSize: Tx.body, color: mut, height: 1.4)),
      actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(c, false),
          child: Text(cancel, style: const TextStyle(color: mut, fontSize: Tx.h3)),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: danger ? const Color(0xFF8E0B21) : acc,
            foregroundColor: Colors.white,
            minimumSize: const Size(88, 44),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(kRadiusBtn)),
          ),
          onPressed: () => Navigator.pop(c, true),
          child: Text(action, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: Tx.h3)),
        ),
      ],
    ),
  );
  return ok == true;
}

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
    this.height = 56,
    this.oneLine = false,
  });
  final bool oneLine;
  final double height;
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
    return SizedBox(
    width: double.infinity,
    child: ConstrainedBox(
      constraints: BoxConstraints(minHeight: height),
      child: Press(enabled: onTap != null && !busy, scale: 0.98, child: Material(
        color: color,
        elevation: border ? 0 : 6,
        shadowColor: const Color(0x400D0D0D),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(kRadiusBtn),
          side: border
              ? const BorderSide(color: line, width: 1)
              : BorderSide.none,
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(kRadiusBtn),
          onTap: busy || onTap == null ? null : () { HapticFeedback.lightImpact(); onTap!(); },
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
                          Icon(icon, color: fg, size: height >= 50 ? 22 : 18),
                          const SizedBox(width: 8),
                        ],
                        Flexible(
                          child: oneLine ? FittedBox(fit: BoxFit.scaleDown, child: Text(
                            label,
                            textAlign: TextAlign.center, maxLines: 1,
                            style: TextStyle(
                              color: onTap == null ? mut : fg,
                              fontSize: Tx.h3,
                              fontWeight: FontWeight.w600,
                            ),
                          ),) : Text(
                            label,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: onTap == null ? mut : fg,
                              fontSize: Tx.h3,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
            ),
          ),
        ),
      )),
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
  });
  final bool hi;
  final Widget child;
  final double pad;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Press(enabled: onTap != null, scale: 0.985, child: DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(kRadiusCard),
        boxShadow: const [
          BoxShadow(color: Color(0x0F0D0D0D), blurRadius: 2, offset: Offset(0, 1)),
          BoxShadow(color: Color(0x140D0D0D), blurRadius: 24, offset: Offset(0, 10), spreadRadius: -8),
        ],
      ),
      child: Material(
        color: Colors.white,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(kRadiusCard),
          side: BorderSide(color: hi ? wagreen : const Color(0x0D0D0D0D), width: hi ? 2 : 1),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(kRadiusCard),
          onTap: onTap,
          child: Padding(padding: EdgeInsets.all(pad + 2), child: child),
        ),
      ),
    )),
  );
}

void toast(BuildContext c, String m) => ScaffoldMessenger.of(c)
  ..hideCurrentSnackBar()
  ..showSnackBar(SnackBar(content: Text(m)));

Color hexColor(String? h) {
  final s = (h ?? '').replaceAll('#', '');
  if (s.length != 6) return const Color(0xFF047B5D);
  return Color(int.parse('FF$s', radix: 16));
}

String hexOf(Color c) =>
    '#${(c.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}';

class TabHead extends StatelessWidget {
  const TabHead(this.title, {super.key, this.lang, this.onLang, this.trailing});
  final String title;
  final String? lang;
  final ValueChanged<String>? onLang;
  final Widget? trailing;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
    child: Row(
      children: [
        Expanded(
          child: Text(
            title,
            style: Theme.of(context).textTheme.titleLarge,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        ?trailing,
      ],
    ),
  );
}

/// One filter pill for every screen. 32 px of visual height inside a 44 px touch
/// target, so the Products categories and the Orders status tabs cannot drift apart.
class Pill extends StatelessWidget {
  const Pill(this.label, {super.key, required this.on, required this.onTap, this.leading});
  final String label;
  final bool on;
  final VoidCallback onTap;
  final Widget? leading;
  @override
  Widget build(BuildContext context) => GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Center(
          child: Container(
            height: 32,
            alignment: Alignment.center,
            margin: const EdgeInsets.only(right: 8),
            padding: const EdgeInsets.symmetric(horizontal: 14),
            decoration: BoxDecoration(
              color: on ? acc : Colors.white,
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: on ? acc : line, width: 1),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (leading != null) ...[leading!, const SizedBox(width: 3)],
                Text(
                  label,
                  style: TextStyle(fontSize: Tx.sm, fontWeight: FontWeight.w600, color: on ? Colors.white : ink),
                ),
              ],
            ),
          ),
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
      padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // A quiet mark, not a slab of colour: an empty list is a normal state, not an alarm.
          Icon(icon, size: 34, color: mut),
          const SizedBox(height: 12),
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: Tx.h3,
              fontWeight: FontWeight.w600,
              color: ink,
            ),
          ),
          if (hint.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              hint,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: Tx.sm, color: mut, height: 1.35),
            ),
          ],
        ],
      ),
    ),
  );
}

/// Opens a web page outside the app. False if nothing could open it.
Future<bool> openPage(Uri u) async {
  try { return await launchUrl(u, mode: LaunchMode.externalApplication); } catch (_) { return false; }
}

/// Opens WhatsApp, the phone dialer or a web page. If nothing can open it, say so instead of failing silently.
Future<void> openExternal(BuildContext c, Uri u) async {
  try {
    if (!await launchUrl(u, mode: LaunchMode.externalApplication) && c.mounted) {
      toast(c, 'Could not open it on this phone.');
    }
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
            color: const Color(0xFFF7F7F7),
            borderRadius: BorderRadius.circular(12),
            border: has ? null : Border.all(color: inputLine, width: 1.2), // a photo needs no outline; the empty slot keeps its dashed-look border
            
          ),
          child: has
              ? Stack(fit: StackFit.expand, children: [
                  preview!,
                  Positioned(
                    right: 8, bottom: 8,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                      decoration: BoxDecoration(color: acc, borderRadius: BorderRadius.circular(20), boxShadow: const [BoxShadow(color: Color(0x26000000), blurRadius: 8, offset: Offset(0, 2), spreadRadius: -2)]),
                      child: const Row(mainAxisSize: MainAxisSize.min, children: [
                        Icon(Icons.edit_outlined, size: 15, color: Colors.white),
                        SizedBox(width: 5),
                        Text('Change', style: TextStyle(color: Colors.white, fontSize: Tx.sm, fontWeight: FontWeight.w700)),
                      ]),
                    ),
                  ),
                ])
              : Padding(padding: const EdgeInsets.all(8), child: FittedBox(fit: BoxFit.scaleDown, child: Column(mainAxisAlignment: MainAxisAlignment.center, mainAxisSize: MainAxisSize.min, children: [
                  Container(
                    width: compact ? 36 : 46, height: compact ? 36 : 46,
                    decoration: const BoxDecoration(color: brand, shape: BoxShape.circle),
                    child: Icon(Icons.cloud_upload_outlined, color: Colors.white, size: compact ? 20 : 25),
                  ),
                  SizedBox(height: compact ? 5 : 9),
                  Text(label, textAlign: TextAlign.center, style: TextStyle(color: ink, fontSize: compact ? Tx.sm : Tx.h3, fontWeight: FontWeight.w700)),
                  if (!compact && hint.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 2), child: Text(hint, textAlign: TextAlign.center, style: const TextStyle(color: mut, fontSize: Tx.sm))),
                ]))),
        ),
      ),
    );
  }
}
