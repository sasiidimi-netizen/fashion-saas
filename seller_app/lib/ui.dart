import 'package:flutter/material.dart';
import 'api.dart';
import 'theme.dart';

void toast(BuildContext c, String m) {
  final s = ScaffoldMessenger.of(c);
  s.hideCurrentSnackBar();
  s.showSnackBar(SnackBar(content: Text(m)));
}

/// Runs an API action, shows a friendly error, returns null on failure.
Future<T?> guard<T>(BuildContext c, Future<T> Function() f) async {
  try {
    return await f();
  } catch (e) {
    if (c.mounted) toast(c, friendly(e));
    return null;
  }
}

enum Tone { neutral, success, warning, error, info, primary }

Color toneFg(Tone t) => switch (t) {
      Tone.success => T.success, Tone.warning => T.warning, Tone.error => T.error,
      Tone.info => T.info, Tone.primary => T.blue, Tone.neutral => T.inkSoft,
    };
Color toneBg(Tone t) => switch (t) {
      Tone.success => T.successSoft, Tone.warning => T.warningSoft, Tone.error => T.errorSoft,
      Tone.info => T.infoSoft, Tone.primary => T.lavender, Tone.neutral => T.surfaceSoft,
    };

/// Status is always text plus an icon, never colour alone (spec 4.2).
class Pill extends StatelessWidget {
  const Pill(this.label, {super.key, this.tone = Tone.neutral, this.icon});
  final String label;
  final Tone tone;
  final IconData? icon;
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
        decoration: BoxDecoration(color: toneBg(tone), borderRadius: BorderRadius.circular(T.rChip)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (icon != null) ...[Icon(icon, size: 13, color: toneFg(tone)), const SizedBox(width: 4)],
          Text(label, style: TextStyle(fontFamily: T.family, fontSize: 12, fontWeight: FontWeight.w600, color: toneFg(tone), height: 1.3)),
        ]),
      );
}

Pill fulfilmentPill(String s) => switch (s) {
      'new' => const Pill('New', tone: Tone.info, icon: Icons.fiber_new_rounded),
      'confirmed' => const Pill('Processing', tone: Tone.warning, icon: Icons.autorenew_rounded),
      'packed' => const Pill('Packed', tone: Tone.warning, icon: Icons.inventory_2_outlined),
      'shipped' => const Pill('Shipped', tone: Tone.primary, icon: Icons.local_shipping_outlined),
      'delivered' => const Pill('Delivered', tone: Tone.success, icon: Icons.check_circle_outline_rounded),
      'cancelled' => const Pill('Cancelled', tone: Tone.error, icon: Icons.cancel_outlined),
      _ => Pill(s),
    };

Pill paymentPill(String method, String status) {
  if (status == 'paid') return const Pill('Paid', tone: Tone.success, icon: Icons.check_rounded);
  if (status == 'refunded') return const Pill('Refunded', tone: Tone.neutral, icon: Icons.undo_rounded);
  if (status == 'failed') return const Pill('Failed', tone: Tone.error, icon: Icons.error_outline_rounded);
  if (method == 'cod') return const Pill('COD', tone: Tone.neutral, icon: Icons.payments_outlined);
  return const Pill('Pending', tone: Tone.warning, icon: Icons.schedule_rounded);
}

class AppCard extends StatelessWidget {
  const AppCard({super.key, required this.child, this.padding = const EdgeInsets.all(T.s16), this.onTap, this.onLongPress});
  final Widget child;
  final EdgeInsets padding;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  @override
  Widget build(BuildContext context) => Card(
        clipBehavior: Clip.antiAlias,
        child: InkWell(onTap: onTap, onLongPress: onLongPress, child: Padding(padding: padding, child: child)),
      );
}

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key, this.action, this.onAction});
  final String text;
  final String? action;
  final VoidCallback? onAction;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: T.s24, bottom: T.s8),
        child: Row(children: [
          Expanded(child: Text(text, style: T.section)),
          if (action != null) TextButton(onPressed: onAction, child: Text(action!)),
        ]),
      );
}

class MetricTile extends StatelessWidget {
  const MetricTile({super.key, required this.label, required this.value, this.hint, this.info});
  final String label, value;
  final String? hint, info;
  @override
  Widget build(BuildContext context) => AppCard(
        padding: const EdgeInsets.fromLTRB(T.s16, T.s12, T.s16, T.s16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(child: Text(label, style: T.caption.copyWith(fontWeight: FontWeight.w500))),
            if (info != null) Tooltip(message: info!, triggerMode: TooltipTriggerMode.tap, showDuration: const Duration(seconds: 5),
                child: const Padding(padding: EdgeInsets.all(4), child: Icon(Icons.info_outline_rounded, size: 16, color: T.muted))),
          ]),
          const SizedBox(height: 4),
          FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(value, style: T.metric)),
          if (hint != null) Padding(padding: const EdgeInsets.only(top: 4), child: Text(hint!, style: T.caption)),
        ]),
      );
}

class EmptyState extends StatelessWidget {
  const EmptyState({super.key, required this.icon, required this.title, required this.body, this.cta, this.onCta});
  final IconData icon;
  final String title, body;
  final String? cta;
  final VoidCallback? onCta;
  @override
  Widget build(BuildContext context) => Center(
        child: Padding(padding: const EdgeInsets.all(T.s32), child: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(width: 64, height: 64, decoration: const BoxDecoration(color: T.surfaceSoft, shape: BoxShape.circle), child: Icon(icon, size: 28, color: T.ink)),
          const SizedBox(height: T.s16),
          Text(title, style: T.section, textAlign: TextAlign.center),
          const SizedBox(height: T.s8),
          Text(body, style: T.bodySmall, textAlign: TextAlign.center),
          if (cta != null) ...[const SizedBox(height: T.s20), FilledButton(onPressed: onCta, child: Text(cta!))],
        ])),
      );
}

class ErrorState extends StatelessWidget {
  const ErrorState(this.message, {super.key, required this.onRetry});
  final String message;
  final VoidCallback onRetry;
  @override
  Widget build(BuildContext context) => Center(
        child: Padding(padding: const EdgeInsets.all(T.s32), child: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(width: 64, height: 64, decoration: BoxDecoration(color: toneBg(Tone.error), shape: BoxShape.circle), child: const Icon(Icons.cloud_off_rounded, size: 28, color: T.error)),
          const SizedBox(height: T.s16),
          const Text('Could not load', style: T.section),
          const SizedBox(height: T.s8),
          Text(message, style: T.bodySmall, textAlign: TextAlign.center),
          const SizedBox(height: T.s20),
          OutlinedButton.icon(onPressed: onRetry, icon: const Icon(Icons.refresh_rounded, size: 20), label: const Text('Try again')),
        ])),
      );
}

class Skeleton extends StatefulWidget {
  const Skeleton({super.key, this.w, this.h = 16, this.r = 8});
  final double? w;
  final double h, r;
  @override
  State<Skeleton> createState() => _SkeletonState();
}

class _SkeletonState extends State<Skeleton> with SingleTickerProviderStateMixin {
  late final c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1100))..repeat(reverse: true);
  @override
  void dispose() { c.dispose(); super.dispose(); }
  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: c,
        builder: (_, __) => Container(width: widget.w, height: widget.h,
            decoration: BoxDecoration(color: Color.lerp(T.surfaceSoft, T.line, c.value), borderRadius: BorderRadius.circular(widget.r))),
      );
}

/// Loading placeholder shaped like a list of rows, so the layout does not jump.
class ListSkeleton extends StatelessWidget {
  const ListSkeleton({super.key, this.rows = 6});
  final int rows;
  @override
  Widget build(BuildContext context) => ListView(
        physics: const NeverScrollableScrollPhysics(),
        padding: const EdgeInsets.all(T.inset),
        children: [for (var i = 0; i < rows; i++) const Padding(padding: EdgeInsets.only(bottom: T.s12), child: Row(children: [
          Skeleton(w: 56, h: 56, r: 12), SizedBox(width: 12),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Skeleton(w: 160, h: 14), SizedBox(height: 8), Skeleton(w: 100, h: 12)])),
        ]))],
      );
}

/// Image source hook. Production uses the network; design-preview tests supply local files.
ImageProvider Function(String url) photoProvider = (u) => NetworkImage(u);

/// Product photo with a reserved square, a calm placeholder and an error fallback.
class PhotoThumb extends StatelessWidget {
  const PhotoThumb(this.url, {super.key, this.size = 56, this.radius = 12, this.icon = Icons.checkroom_outlined});
  final String? url;
  final double size, radius;
  final IconData icon;
  String? get _small => url == null ? null : url!.replaceFirst('/image/upload/', '/image/upload/c_fill,w_${(size * 3).round()},h_${(size * 3).round()},f_auto,q_auto/');
  @override
  Widget build(BuildContext context) {
    final ph = Container(width: size, height: size, color: T.surfaceSoft, child: Icon(icon, size: size * 0.4, color: T.ink.withValues(alpha: 0.45)));
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: SizedBox(width: size, height: size, child: url == null ? ph : Image(image: photoProvider(_small!), fit: BoxFit.cover, width: size, height: size,
          loadingBuilder: (c, w, p) => p == null ? w : ph, errorBuilder: (c, e, s) => ph)),
    );
  }
}

Future<bool> confirmSheet(BuildContext c, {required String title, required String body, required String confirm, bool destructive = false, String cancel = 'Go back'}) async {
  final r = await showModalBottomSheet<bool>(
    context: c, showDragHandle: true, useSafeArea: true,
    builder: (x) => Padding(
      padding: const EdgeInsets.fromLTRB(T.inset, 0, T.inset, T.s20),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title, style: T.section), const SizedBox(height: T.s8), Text(body, style: T.bodySmall), const SizedBox(height: T.s24),
        SizedBox(width: double.infinity, child: FilledButton(
          style: destructive ? FilledButton.styleFrom(backgroundColor: T.error, foregroundColor: T.surface) : null,
          onPressed: () => Navigator.pop(x, true), child: Text(confirm))),
        const SizedBox(height: T.s8),
        SizedBox(width: double.infinity, child: OutlinedButton(onPressed: () => Navigator.pop(x, false), child: Text(cancel))),
      ]),
    ),
  );
  return r == true;
}

String shortDate(String iso) {
  final d = DateTime.tryParse(iso)?.toLocal();
  if (d == null) return '';
  const m = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  final now = DateTime.now();
  final h = d.hour % 12 == 0 ? 12 : d.hour % 12;
  final t = '$h:${d.minute.toString().padLeft(2, '0')} ${d.hour >= 12 ? 'pm' : 'am'}';
  if (d.year == now.year && d.month == now.month && d.day == now.day) return 'Today, $t';
  return '${d.day} ${m[d.month - 1]}, $t';
}

/// Form screen scaffold with a sticky bottom action that stays above the keyboard and system bar.
class FormPage extends StatelessWidget {
  const FormPage({super.key, required this.title, required this.children, required this.action, this.actions});
  final String title;
  final List<Widget> children;
  final Widget action;
  final List<Widget>? actions;
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(title), actions: actions),
        body: SafeArea(child: Column(children: [
          Expanded(child: ListView(padding: const EdgeInsets.fromLTRB(T.inset, T.s8, T.inset, T.s24), keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag, children: children)),
          Container(decoration: const BoxDecoration(color: T.surface, border: Border(top: BorderSide(color: T.line))),
              padding: const EdgeInsets.fromLTRB(T.inset, T.s12, T.inset, T.s12), child: SizedBox(width: double.infinity, child: action)),
        ])),
      );
}
