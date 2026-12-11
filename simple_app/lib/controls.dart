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

/// One tab: an id the screen filters on, and the word shown.
class TabItem {
  const TabItem(this.id, this.label);
  final String id;
  final String label;
}

/// The app's one tab strip. A row that scrolls sideways, one tab filled in the hairline grey
/// with bold ink, every other tab plain. No counters, no icons: the strip only says which
/// slice of the list you are looking at.
class TabStrip extends StatelessWidget {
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
  Widget build(BuildContext context) {
    // A fixed 44 was fine at the default text size and cut the label in half at 1.3. The strip now
    // takes its height from the text it holds, so no display-size setting can crop a chip.
    final label = MediaQuery.textScalerOf(context).scale(Tx.control);
    final h = (label * 1.35 + 20).clamp(44.0, 140.0);
    return SizedBox(
        height: h,
        child: ListView(
          scrollDirection: Axis.horizontal,
          padding: padding,
          children: [
            for (final t in tabs)
              TabLabel(
                t.label,
                key: keyPrefix == null ? null : Key('${keyPrefix}_${t.id}'),
                on: t.id == selected,
                onTap: () {
                  HapticFeedback.selectionClick();
                  onSelect(t.id);
                },
              ),
            if (trailingLabel != null)
              TabLabel(trailingLabel!, key: trailingKey, on: false, onTap: onTrailing ?? () {}),
            const SizedBox(width: 8),
          ],
        ),
      );
  }
}

/// One word in a strip. Selected sits in a hairline pill in bold ink; the rest are plain.
class TabLabel extends StatelessWidget {
  const TabLabel(this.label, {super.key, required this.on, required this.onTap});
  final String label;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Center(
          // No fade on the pill. An animated background meant the old tab kept its pill while
          // the new one faded in, so for a few frames two tabs read as selected at once. The
          // selection now clears and appears on the same frame, so one lit tab is the only
          // thing the strip can draw.
          child: Container(
            margin: const EdgeInsets.only(right: 4),
            // Shape is untouched from 2.17.1: capsule, flat fill, no shadow. Only the size
            // moved to the measurement, so the strip keeps the look he already approved.
            padding: const EdgeInsets.symmetric(horizontal: 16.5, vertical: 8),
            decoration: BoxDecoration(
              color: on ? line : Colors.transparent,
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text(
              label,
              style: TextStyle(
                fontSize: Tx.control,
                fontWeight: on ? FontWeight.w700 : FontWeight.w400,
                letterSpacing: 0,
                color: on ? ink : mut,
              ),
            ),
          ),
        ),
      );
}
