import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'theme.dart';

/// The app's one search field. Every screen that narrows a list by typing uses this, so the
/// field cannot drift into two looks: a full-width white pill, a magnifier, and one word.
class SearchField extends StatelessWidget {
  const SearchField({
    super.key,
    required this.controller,
    this.hint = 'Search',
    this.onChanged,
    this.focusNode,
    this.autofocus = false,
    this.textInputAction,
    this.fieldKey,
  });

  final TextEditingController controller;
  final String hint;
  final ValueChanged<String>? onChanged;
  final FocusNode? focusNode;
  final bool autofocus;
  final TextInputAction? textInputAction;

  /// Key for the inner TextField, so a test that finds the input by key keeps working.
  final Key? fieldKey;

  @override
  Widget build(BuildContext context) => Container(
        height: 50,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(21),
          border: Border.all(color: line, width: 1),
          boxShadow: [BoxShadow(color: ink.withValues(alpha: 0.04), blurRadius: 2, offset: const Offset(0, 1))],
        ),
        child: Row(
          children: [
            const SizedBox(width: 14),
            const Icon(Icons.search, size: 20, color: mut),
            const SizedBox(width: 10),
            Expanded(
              child: TextField(
                key: fieldKey,
                controller: controller,
                focusNode: focusNode,
                autofocus: autofocus,
                onChanged: onChanged,
                textInputAction: textInputAction,
                textAlignVertical: TextAlignVertical.center,
                cursorColor: ink,
                style: const TextStyle(fontSize: Tx.control, color: ink, height: 1.2),
                decoration: InputDecoration(
                  isCollapsed: true,
                  filled: false,
                  hintText: hint,
                  hintStyle: const TextStyle(fontSize: Tx.control, color: mut, height: 1.2),
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                ),
              ),
            ),
            const SizedBox(width: 14),
          ],
        ),
      );
}

/// A press layer for controls that are not Material buttons. Nothing changes at rest; while a
/// finger is down a flat tint sits over the control and fades out on release, so a tap is
/// acknowledged before anything happens. The tint is Material's pressed state layer: 12% of the
/// ink colour on light surfaces, 12% of white on dark ones. The reference recording could not
/// settle the weight (a press lasts a few frames and the capture is variable rate), so this is
/// Material's standard, not a number measured from Shopify.
class Pressable extends StatefulWidget {
  const Pressable({super.key, required this.onTap, required this.child, this.radius = 999, this.onDark = false, this.behavior = HitTestBehavior.opaque});
  final VoidCallback onTap;
  final Widget child;
  final double radius;
  final bool onDark;
  final HitTestBehavior behavior;
  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  bool _down = false;
  @override
  Widget build(BuildContext context) => GestureDetector(
        behavior: widget.behavior,
        onTapDown: (_) => setState(() => _down = true),
        onTapUp: (_) => setState(() => _down = false),
        onTapCancel: () => setState(() => _down = false),
        onTap: widget.onTap,
        child: Stack(children: [
          widget.child,
          Positioned.fill(
            child: IgnorePointer(
              child: AnimatedOpacity(
                opacity: _down ? 1 : 0,
                duration: const Duration(milliseconds: 90),
                curve: Curves.easeOut,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: widget.onDark ? const Color(0x1FFFFFFF) : const Color(0x1F000000),
                    borderRadius: BorderRadius.circular(widget.radius),
                  ),
                ),
              ),
            ),
          ),
        ]),
      );
}

/// One tab: an id the screen filters on, and the word shown.
class TabItem {
  const TabItem(this.id, this.label);
  final String id;
  final String label;
}

/// The app's one tab strip. A row that scrolls sideways, one tab filled in the hairline grey
/// with bold ink, every other tab plain. No counters, no icons: the strip only says which
/// slice of the list you are looking at.
///
/// The fill is ONE pill that travels between tabs, never a background per tab fading in and out,
/// so two tabs can never read as selected at the same moment. The motion is measured from the
/// reference recording, frame by frame off presentation timestamps because the capture is
/// variable frame rate: 210-220 ms, an ease-out-quad curve, position and width travelling
/// together with no stretch, and no colour crossfade on the labels, which switch in one frame.
/// It animates two numbers on one small box, only for those 220 ms after a tap, never on a rebuild.
class TabStrip extends StatefulWidget {
  const TabStrip({
    super.key,
    required this.tabs,
    required this.selected,
    required this.onSelect,
    this.keyPrefix,
    this.trailingLabel,
    this.onTrailing,
    this.trailingKey,
    this.padding = const EdgeInsets.symmetric(horizontal: 20),
  });

  final List<TabItem> tabs;
  final String selected;
  final ValueChanged<String> onSelect;

  /// Keys the tabs `<prefix>_<id>`, so existing tests that tap a chip by key still find it.
  final String? keyPrefix;

  /// An action at the end of the row, drawn like a plain tab (the category strip's "+ New").
  final String? trailingLabel;
  final VoidCallback? onTrailing;
  final Key? trailingKey;

  final EdgeInsets padding;

  @override
  State<TabStrip> createState() => _TabStripState();
}

class _TabStripState extends State<TabStrip> with SingleTickerProviderStateMixin {
  // 220 ms on an ease-out quad: the measured values, not chosen ones.
  static const _motion = Duration(milliseconds: 220);
  late final AnimationController _c = AnimationController(vsync: this, duration: _motion);
  _Pill? _from, _to, _now;

  // The row scrolls sideways, so it owns its own position: a chip that is selected (tapped, or
  // restored from state) is always brought fully into view instead of sitting half under the
  // edge, and the two edges fade while there is more row beyond them.
  final ScrollController _sc = ScrollController();
  bool _back = false, _fwd = false;

  @override
  void initState() {
    super.initState();
    _c.addListener(() {
      final v = Curves.easeOutQuad.transform(_c.value);
      final a = _from!, b = _to!;
      setState(() => _now = _Pill(
            a.left + (b.left - a.left) * v,
            a.width + (b.width - a.width) * v,
            a.height + (b.height - a.height) * v,
          ));
    });
    _sc.addListener(_onScroll);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // MediaQuery is only readable from here on, so the first rect is measured here, not in initState.
    _now ??= _rectFor(widget.selected);
    _from ??= _now;
    _to ??= _now;
    _syncEdges();
    if (!_revealedOnce) {
      _revealedOnce = true;
      WidgetsBinding.instance.addPostFrameCallback((_) => _reveal(animate: false));
    }
  }

  bool _revealedOnce = false;

  void _onScroll() {
    if (!_sc.hasClients) return;
    final p = _sc.position;
    final back = p.pixels > 0.5;
    final fwd = p.pixels < p.maxScrollExtent - 0.5;
    if (back != _back || fwd != _fwd) {
      setState(() {
        _back = back;
        _fwd = fwd;
      });
    }
  }

  void _syncEdges() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _onScroll();
    });
  }

  /// Scrolls the selected chip inside the viewport with the strip's own lead-in kept in front of
  /// it, so the pill is never clipped by either edge.
  void _reveal({bool animate = true}) {
    if (!_sc.hasClients) return;
    final p = _sc.position;
    final r = _rectFor(widget.selected);
    final lead = widget.padding.left;
    final tail = widget.padding.right;
    final view = p.viewportDimension;
    // Only move the row when the chip is actually out of sight: the smallest scroll that brings it
    // fully in, never a jump to the left edge, so opening a screen keeps the first chip where it was.
    double target;
    if (r.left < p.pixels + lead - 4) {
      target = r.left - lead + 4;
    } else if (r.left + r.width > p.pixels + view - tail + 4) {
      target = r.left + r.width + tail - view - 4;
    } else {
      return;
    }
    target = target.clamp(0.0, p.maxScrollExtent);
    if ((p.pixels - target).abs() < 1) return;
    if (animate) {
      _sc.animateTo(target, duration: _motion, curve: Curves.easeOutQuad);
    } else {
      _sc.jumpTo(target);
    }
  }

  @override
  void didUpdateWidget(TabStrip old) {
    super.didUpdateWidget(old);
    if (old.selected != widget.selected || old.tabs.length != widget.tabs.length) {
      final from = _now ?? _rectFor(old.selected);
      final to = _rectFor(widget.selected);
      _from = from;
      _to = to;
      if ((from.left - to.left).abs() < 0.5 && (from.width - to.width).abs() < 0.5) {
        _now = to;
      } else {
        _c.forward(from: 0);
      }
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _reveal();
        _onScroll();
      });
    }
  }

  @override
  void dispose() { _c.dispose(); _sc.dispose(); super.dispose(); }

  TextPainter _painter(String label, bool bold) => TextPainter(
        text: TextSpan(
          text: label,
          // Same face as the chip's own Text: measuring in the default font came up narrow and
          // clipped the last glyph of a long label.
          style: TextStyle(fontFamily: 'Inter', fontFamilyFallback: const ['Noto Sans Malayalam', 'Noto Sans'], fontSize: Tx.control, fontWeight: bold ? FontWeight.w700 : FontWeight.w400, letterSpacing: 0),
        ),
        textDirection: TextDirection.ltr,
        textScaler: MediaQuery.textScalerOf(context),
      )..layout();

  double _width(String label, bool bold) => _painter(label, bold).width.ceilToDouble() + 34;

  _Pill _rectFor(String selected) {
    var x = 0.0;
    for (final t in widget.tabs) {
      final bold = t.id == selected;
      final w = _width(t.label, bold);
      if (bold) return _Pill(x, w, _painter(t.label, true).height + 16);
      x += w + 4;
    }
    return const _Pill(0, 0, 0);
  }

  @override
  Widget build(BuildContext context) {
    // The strip takes its height from the text it holds, so no display-size setting can crop a chip.
    final label = MediaQuery.textScalerOf(context).scale(Tx.control);
    final h = (label * 1.35 + 20).clamp(44.0, 140.0);
    final widths = [for (final t in widget.tabs) _width(t.label, t.id == widget.selected)];
    var x = 0.0;
    for (final w in widths) { x += w + 4; }
    final trailingW = widget.trailingLabel == null ? 0.0 : _width(widget.trailingLabel!, false);
    final total = x + trailingW + (trailingW > 0 ? 4 : 0) + 8;
    final now = _now ?? _rectFor(widget.selected);
    final top = (h - now.height) / 2;
    // Painted, not a DecoratedBox: the strip's one pill is the only decorated box in the tree, so a
    // test that counts pills still counts one.
    Widget fade(bool left) => IgnorePointer(child: CustomPaint(painter: _EdgeFade(left)));
    return SizedBox(
      height: h,
      child: Stack(children: [
        Positioned.fill(
          child: SingleChildScrollView(
        controller: _sc,
        scrollDirection: Axis.horizontal,
        padding: widget.padding,
        child: SizedBox(
          width: total,
          height: h,
          child: Stack(children: [
            if (now.width > 0)
              Positioned(
                left: now.left,
                top: top < 0 ? 0 : top,
                width: now.width,
                height: now.height > h ? h : now.height,
                child: DecoratedBox(decoration: BoxDecoration(color: line, borderRadius: BorderRadius.circular(999))),
              ),
            Positioned.fill(child: Row(children: [
              for (var i = 0; i < widget.tabs.length; i++) ...[
                if (i > 0) const SizedBox(width: 4),
                Pressable(
                  key: widget.keyPrefix == null ? null : Key('${widget.keyPrefix}_${widget.tabs[i].id}'),
                  radius: 999,
                  onTap: () {
                    HapticFeedback.selectionClick();
                    widget.onSelect(widget.tabs[i].id);
                  },
                  child: SizedBox(
                    width: widths[i],
                    height: h,
                    child: Center(
                      child: Text(
                        widget.tabs[i].label,
                        maxLines: 1,
                        softWrap: false,
                        style: TextStyle(
                          fontSize: Tx.control,
                          fontWeight: widget.tabs[i].id == widget.selected ? FontWeight.w700 : FontWeight.w400,
                          letterSpacing: 0,
                          color: widget.tabs[i].id == widget.selected ? ink : mut,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
              if (widget.trailingLabel != null) ...[
                const SizedBox(width: 4),
                Pressable(
                  key: widget.trailingKey,
                  radius: 999,
                  onTap: widget.onTrailing ?? () {},
                  child: SizedBox(
                    width: trailingW,
                    height: h,
                    child: Center(child: Text(widget.trailingLabel!, maxLines: 1, softWrap: false, style: const TextStyle(fontSize: Tx.control, fontWeight: FontWeight.w400, letterSpacing: 0, color: mut))),
                  ),
                ),
              ],
              const SizedBox(width: 8),
            ])),
          ]),
        ),
          ),
        ),
        if (_back) Positioned(left: 0, top: 0, bottom: 0, width: 28, child: fade(true)),
        if (_fwd) Positioned(right: 0, top: 0, bottom: 0, width: 28, child: fade(false)),
      ]),
    );
  }
}

/// The soft edge that says "the row continues this way".
class _EdgeFade extends CustomPainter {
  const _EdgeFade(this.left);
  final bool left;
  @override
  void paint(Canvas c, Size s) {
    final box = Offset.zero & s;
    c.drawRect(
      box,
      Paint()
        ..shader = LinearGradient(
          begin: left ? Alignment.centerLeft : Alignment.centerRight,
          end: left ? Alignment.centerRight : Alignment.centerLeft,
          colors: [bg, bg.withValues(alpha: 0)],
        ).createShader(box),
    );
  }

  @override
  bool shouldRepaint(_EdgeFade old) => old.left != left;
}

class _Pill {
  const _Pill(this.left, this.width, this.height);
  final double left, width, height;
}
