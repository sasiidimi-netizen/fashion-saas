import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'countries.dart';
import 'theme.dart';

// Shared palette: the country sheet must look like the rest of the app.
const _ink = ink, _mut = mut, _faint = mut, _line = line, _pink = acc, _red = badRed;

/// Country picker sheet: flags, search by name or code, India first.
Future<Country?> pickCountry(BuildContext context, Country current) {
  return showModalBottomSheet<Country>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(12))),
    builder: (ctx) => _CountrySheet(current),
  );
}

class _CountrySheet extends StatefulWidget {
  const _CountrySheet(this.current);
  final Country current;
  @override
  State<_CountrySheet> createState() => _CountrySheetState();
}

class _CountrySheetState extends State<_CountrySheet> {
  final q = TextEditingController();
  @override
  void dispose() { q.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) {
    final s = q.text.trim().toLowerCase().replaceAll('+', '');
    final list = [
      for (final c in countries) if (s.isEmpty || c.name.toLowerCase().contains(s) || c.dial.startsWith(s) || c.iso.toLowerCase() == s) c,
    ];
    final h = MediaQuery.of(context).size.height;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SizedBox(
        height: h * 0.72,
        child: Column(children: [
          const SizedBox(height: 10),
          Container(width: 38, height: 4, decoration: BoxDecoration(color: _line, borderRadius: BorderRadius.circular(2))),
          const Padding(
            padding: EdgeInsets.fromLTRB(22, 16, 22, 4),
            child: Align(alignment: Alignment.centerLeft, child: Text('Select country', style: TextStyle(fontFamily: 'Manrope', fontSize: Tx.dlg, fontWeight: FontWeight.w700, color: _ink))),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 8, 18, 8),
            child: TextField(
              key: const Key('country_search'),
              controller: q,
              onChanged: (_) => setState(() {}),
              style: const TextStyle(fontFamily: 'Manrope', fontSize: Tx.body, fontWeight: FontWeight.w600, color: _ink),
              decoration: InputDecoration(
                hintText: 'Search country or code',
                hintStyle: const TextStyle(fontFamily: 'Manrope', fontSize: Tx.body, color: _faint),
                prefixIcon: const Icon(Icons.search_outlined, color: _faint),
                filled: true, fillColor: const Color(0xFFF4F4F4),
                contentPadding: const EdgeInsets.symmetric(vertical: 12),
                enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(kRadiusBtn), borderSide: BorderSide.none),
                focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(kRadiusBtn), borderSide: const BorderSide(color: _pink, width: 1.4)),
              ),
            ),
          ),
          Expanded(
            child: list.isEmpty
                ? const Center(child: Text('No country found', style: TextStyle(fontFamily: 'Manrope', color: _faint, fontSize: Tx.body)))
                : ListView.builder(
                    itemCount: list.length,
                    itemBuilder: (_, i) {
                      final c = list[i];
                      final on = c.iso == widget.current.iso;
                      return InkWell(
                        key: Key('country_${c.iso}'),
                        onTap: () => Navigator.pop(context, c),
                        child: Container(
                          color: on ? const Color(0x0F000000) : null,
                          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 13),
                          child: Row(children: [
                            Text(c.flag, style: const TextStyle(fontSize: Tx.h1)),
                            const SizedBox(width: 14),
                            Expanded(child: Text(c.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontFamily: 'Manrope', fontSize: Tx.body, fontWeight: on ? FontWeight.w700 : FontWeight.w600, color: _ink))),
                            Text('+${c.dial}', style: const TextStyle(fontFamily: 'Manrope', fontSize: Tx.body, fontWeight: FontWeight.w700, color: _mut)),
                            if (on) const Padding(padding: EdgeInsets.only(left: 8), child: Icon(Icons.check_outlined, size: 20, color: _pink)),
                          ]),
                        ),
                      );
                    },
                  ),
          ),
        ]),
      ),
    );
  }
}

/// Country chip plus number box with a live length check. Read `country` and the controller text.
class PhoneField extends StatefulWidget {
  const PhoneField({super.key, required this.controller, required this.country, this.label = 'WhatsApp number', this.action, this.onSubmit, this.onChanged, this.errorText});
  final TextEditingController controller;
  final ValueNotifier<Country> country;
  final String label;
  final TextInputAction? action;
  final VoidCallback? onSubmit;
  final VoidCallback? onChanged;
  final String? errorText;
  @override
  State<PhoneField> createState() => _PhoneFieldState();
}

class _PhoneFieldState extends State<PhoneField> {
  bool touched = false;
  @override
  void initState() { super.initState(); widget.country.addListener(_r); }
  @override
  void dispose() { widget.country.removeListener(_r); super.dispose(); }
  void _r() { if (mounted) setState(() {}); }

  @override
  Widget build(BuildContext context) {
    final c = widget.country.value;
    final hint = checkNational(c, widget.controller.text);
    final showHint = touched && widget.controller.text.isNotEmpty && hint != null;
    final err = widget.errorText ?? (showHint ? hint : null);
    final maxLen = c.lens.last;
    return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
      if (widget.label.isNotEmpty) Padding(padding: const EdgeInsets.only(left: 2, bottom: 7), child: Text(widget.label, style: const TextStyle(fontFamily: 'Manrope', fontSize: Tx.sm, fontWeight: FontWeight.w700, color: _ink))),
      IntrinsicHeight(child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        GestureDetector(
          key: const Key('country_chip'),
          onTap: () async {
            FocusManager.instance.primaryFocus?.unfocus();
            final p = await pickCountry(context, c);
            if (p != null) { widget.country.value = p; widget.onChanged?.call(); }
          },
          child: Container(
            constraints: const BoxConstraints(minHeight: 52), alignment: Alignment.center, padding: const EdgeInsets.symmetric(horizontal: 8),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(kRadiusBtn), border: Border.all(color: err != null ? _red : _line)),
            child: FittedBox(fit: BoxFit.scaleDown, child: Row(mainAxisSize: MainAxisSize.min, children: [
              Text(c.flag, style: const TextStyle(fontSize: Tx.h1)),
              const SizedBox(width: 4),
              Text('+${c.dial}', style: const TextStyle(fontFamily: 'Manrope', fontSize: Tx.body, fontWeight: FontWeight.w700, color: _ink)),
              const SizedBox(width: 2),
              const Icon(Icons.keyboard_arrow_down_outlined, size: 20, color: _faint),
            ])),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: TextField(
            controller: widget.controller,
            keyboardType: TextInputType.phone,
            textInputAction: widget.action,
            onSubmitted: (_) => widget.onSubmit?.call(),
            inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9 ]')), LengthLimitingTextInputFormatter(maxLen + 4)],
            onChanged: (_) { HapticFeedback.selectionClick(); setState(() => touched = true); widget.onChanged?.call(); },
            style: const TextStyle(fontFamily: 'Manrope', fontSize: Tx.body, fontWeight: FontWeight.w600, color: _ink),
            decoration: InputDecoration(
                            filled: true, fillColor: Colors.white,
              contentPadding: const EdgeInsets.only(left: 14, right: 4, top: 15, bottom: 15),
              enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(kRadiusBtn), borderSide: BorderSide(color: err != null ? _red : _line)),
              focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(kRadiusBtn), borderSide: BorderSide(color: err != null ? _red : _pink, width: 1.4)),
              suffixIconConstraints: const BoxConstraints(minWidth: 34, minHeight: 20),
              suffixIcon: checkNational(c, widget.controller.text) == null ? const Padding(padding: EdgeInsets.only(right: 10), child: Icon(Icons.check_circle_outlined, color: Color(0xFF047B5D), size: 20)) : null,
            ),
          ),
        ),
      ])),
      if (err != null) Padding(padding: const EdgeInsets.only(left: 2, top: 6), child: Text(err, style: const TextStyle(fontFamily: 'Manrope', fontSize: Tx.cap, fontWeight: FontWeight.w600, color: _red))),
    ]);
  }
}
