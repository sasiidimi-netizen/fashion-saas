import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../api.dart';
import '../theme.dart';
import '../ui.dart';
import 'shell.dart';
import 'theme_editor.dart';
import 'pages.dart';
import 'menus.dart';

const _swatches = ['#245B4A', '#1F4E79', '#7A1F3D', '#5B3A8C', '#8A4B1F', '#2F6F73', '#B03A2E', '#17211D'];
Color _hex(String h) => Color(int.parse('FF${h.substring(1)}', radix: 16));

/// Storefront look and details: logo, hero photo, colour, contact, policies and the size guide (spec section 6).
/// Gentle hint only, never blocks the upload: tall photos and phone screenshots crop badly on the cover.
String? brandPhotoHint(String kind, int w, int h) {
  if (w <= 0 || h <= 0) return null;
  final r = w / h;
  if (kind == 'hero') {
    if (r < 0.62) return 'This looks like a phone screenshot. A clean wide photo looks better as the cover.';
    if (r < 0.95) return 'This photo is tall, so the top and bottom may be cut on the cover. A wide photo fits best.';
  } else if (r < 0.8 || r > 1.25) {
    return 'The logo is shown as a circle, so a square picture looks best.';
  }
  return null;
}

class BrandingScreen extends StatefulWidget {
  const BrandingScreen(this.ctx, {super.key});
  final Ctx ctx;
  @override
  State<BrandingScreen> createState() => _BrandingState();
}

class _BrandingState extends State<BrandingScreen> {
  Map<String, dynamic>? b;
  String? loadErr, color, uploading, themeId;
  List<Map<String, dynamic>> themes = [];
  bool busy = false;
  bool waOn = false;
  final t = <String, TextEditingController>{};
  final sizes = <Map<String, TextEditingController>>[];
  static const _text = ['about', 'tagline', 'announcement', 'contact_phone', 'whatsapp_number', 'contact_email', 'instagram', 'address', 'policy_shipping', 'policy_returns', 'policy_privacy', 'policy_terms'];
  static const _dims = ['size', 'chest_cm', 'waist_cm', 'hip_cm', 'length_cm'];

  @override
  void initState() { super.initState(); load(); }

  Future<void> load() async {
    try {
      final j = Map<String, dynamic>.from(await widget.ctx.api.call('GET', '${widget.ctx.base}/branding') as Map);
      for (final k in _text) { t[k] = TextEditingController(text: '${j[k] ?? ''}'); }
      waOn = j['whatsapp_order_enabled'] == true;
      color = j['brand_color'] as String?;
      themeId = j['theme_id'] as String? ?? 'dawn';
      try { themes = [for (final x in (await widget.ctx.api.call('GET', '/v1/themes') as List)) Map<String, dynamic>.from(x as Map)]; } catch (_) {}
      for (final r in (j['size_guide'] as List? ?? [])) { sizes.add({for (final d in _dims) d: TextEditingController(text: r[d] == null ? '' : '${r[d]}')}); }
      if (mounted) setState(() => b = j);
    } catch (e) { if (mounted) setState(() => loadErr = friendly(e)); }
  }

  String? photoHint;

  Future<void> pick(String kind) async {
    try {
      final f = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: kind == 'hero' ? 2000 : 600, imageQuality: 85);
      if (f == null) return;
      final Uint8List bytes = await f.readAsBytes();
      String? hint;
      try { final codec = await ui.instantiateImageCodec(bytes); final im = (await codec.getNextFrame()).image; hint = brandPhotoHint(kind, im.width, im.height); im.dispose(); codec.dispose(); } catch (_) {}
      setState(() => uploading = kind);
      final r = await widget.ctx.api.upload('${widget.ctx.base}/brand-image?kind=$kind', bytes, 'image/jpeg');
      setState(() { b = {...?b, '${kind}_url': (r as Map)['url']}; photoHint = hint == null ? (photoHint != null && photoHint!.startsWith('$kind|') ? null : photoHint) : '$kind|$hint'; });
      if (mounted) toast(context, kind == 'hero' ? 'Cover photo updated' : 'Logo updated');
    } catch (e) { if (mounted) toast(context, friendly(e)); }
    if (mounted) setState(() => uploading = null);
  }

  Future<void> removeImage(String kind) async {
    final ok = await confirmSheet(context, title: 'Remove ${kind == 'hero' ? 'cover photo' : 'logo'}?', body: 'Your store will show without it.', confirm: 'Remove', destructive: true);
    if (!ok) return;
    final r = await guard(context, () => widget.ctx.api.call('DELETE', '${widget.ctx.base}/brand-image?kind=$kind'));
    if (r != null && mounted) setState(() => b = {...?b, '${kind}_url': null});
  }

  Future<void> save() async {
    final guide = <Map<String, dynamic>>[];
    for (final r in sizes) {
      final size = r['size']!.text.trim();
      if (size.isEmpty) continue;
      final row = <String, dynamic>{'size': size};
      for (final d in _dims.skip(1)) {
        final v = r[d]!.text.trim();
        if (v.isEmpty) continue;
        final n = num.tryParse(v);
        if (n == null || n < 10 || n > 300) return toast(context, 'Check the $d value for size $size (10 to 300).');
        row[d] = n;
      }
      guide.add(row);
    }
    setState(() => busy = true);
    final body = {for (final k in _text) k: t[k]!.text.trim(), 'brand_color': color, 'whatsapp_order_enabled': waOn, 'size_guide': guide, 'theme_id': themeId};
    final r = await guard(context, () => widget.ctx.api.call('PATCH', '${widget.ctx.base}/branding', body));
    if (!mounted) return;
    setState(() => busy = false);
    if (r != null) { toast(context, 'Storefront updated'); Navigator.pop(context); }
  }

  Widget _photo(String kind, String title, String hint, {double w = 96, double h = 96}) {
    final url = b?['${kind}_url'] as String?;
    return AppCard(child: Row(children: [
      ClipRRect(borderRadius: BorderRadius.circular(12), child: SizedBox(width: w, height: h, child: url == null
          ? Container(color: T.tint, child: Icon(kind == 'logo' ? Icons.storefront_outlined : Icons.image_outlined, color: T.primary))
          : Image(image: photoProvider(url), fit: BoxFit.cover, errorBuilder: (c, e, s) => Container(color: T.tint)))),
      const SizedBox(width: T.s12),
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title, style: T.bodyStrong), Text(hint, style: T.caption),
        if (photoHint != null && photoHint!.startsWith('$kind|')) Padding(padding: const EdgeInsets.only(top: 4), child: Text(photoHint!.substring(kind.length + 1), style: T.caption.copyWith(color: T.warning))),
        const SizedBox(height: T.s8),
        Wrap(spacing: T.s8, children: [
          OutlinedButton(onPressed: uploading != null ? null : () => pick(kind), child: Text(uploading == kind ? 'Uploading...' : url == null ? 'Add photo' : 'Change')),
          if (url != null) TextButton(onPressed: () => removeImage(kind), child: const Text('Remove')),
        ]),
      ])),
    ]));
  }

  Widget _field(String k, String label, {int lines = 1, TextInputType? type, String? helper, int? max}) => Padding(
        padding: const EdgeInsets.only(bottom: T.s12),
        child: TextField(controller: t[k], minLines: lines, maxLines: lines == 1 ? 1 : lines + 4, keyboardType: type, maxLength: max, decoration: InputDecoration(labelText: label, helperText: helper, counterText: '')));

  @override
  Widget build(BuildContext context) {
    if (b == null) {
      return Scaffold(appBar: AppBar(title: const Text('Storefront')), body: loadErr != null ? ErrorState(loadErr!, onRetry: () { setState(() => loadErr = null); load(); }) : const ListSkeleton());
    }
    return FormPage(
      title: 'Storefront',
      action: FilledButton(onPressed: busy ? null : save, child: busy ? const SizedBox(height: 22, width: 22, child: CircularProgressIndicator(strokeWidth: 2.4, color: T.signalInk)) : const Text('Save')),
      children: [
        const SectionTitle('Photos'),
        _photo('logo', 'Logo', 'Square, shown in the store header.'),
        const SizedBox(height: T.s8),
        _photo('hero', 'Cover photo', 'Wide photo at the top of your home page.', w: 128, h: 80),
        const SectionTitle('Look'),
        const Text('Store theme', style: T.bodyStrong),
        const SizedBox(height: T.s4),
        const Text('The overall style of your online store. Preview it with the store link after saving.', style: T.caption),
        const SizedBox(height: T.s12),
        for (final th in themes) Padding(padding: const EdgeInsets.only(bottom: T.s8), child: Semantics(label: 'Theme ${th['name']}', selected: themeId == th['id'], button: true, child: InkWell(
          borderRadius: BorderRadius.circular(T.rCard),
          onTap: () => setState(() => themeId = th['id'] as String),
          child: Container(padding: const EdgeInsets.all(T.s12), decoration: BoxDecoration(color: T.surface, borderRadius: BorderRadius.circular(T.rCard), border: Border.all(color: themeId == th['id'] ? T.ink : T.border, width: themeId == th['id'] ? 2 : 1)),
            child: Row(children: [
              Container(width: 40, height: 40, decoration: BoxDecoration(color: _hex(th['swatch'] as String), borderRadius: BorderRadius.circular(10), border: Border.all(color: T.border))),
              const SizedBox(width: T.s12),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('${th['name']}', style: T.bodyStrong), Text('${th['blurb']}', style: T.caption)])),
              if (themeId == th['id']) const Icon(Icons.check_circle_rounded, color: T.ink),
            ]))))),
        const SizedBox(height: T.s8),
        _field('tagline', 'Tagline', max: 140, helper: 'One line under your store name.'),
        _field('announcement', 'Announcement', max: 200, helper: 'Optional banner at the top of every page, for sales or updates. Leave blank to hide.'),
        const Text('Brand colour', style: T.bodyStrong),
        const SizedBox(height: T.s8),
        Wrap(spacing: T.s12, runSpacing: T.s12, children: [
          for (final h in _swatches) Semantics(label: 'Colour $h', selected: color == h, button: true, child: InkWell(
              borderRadius: BorderRadius.circular(24), onTap: () => setState(() => color = h),
              child: Container(width: 44, height: 44, decoration: BoxDecoration(color: _hex(h), shape: BoxShape.circle, border: Border.all(color: color == h ? T.accent : T.border, width: color == h ? 3 : 1)),
                  child: color == h ? const Icon(Icons.check_rounded, color: Colors.white) : null))),
        ]),
        const SizedBox(height: T.s8),
        const Text('Customers see this colour on buttons and prices.', style: T.caption),
        const SectionTitle('Contact'),
        _field('contact_phone', 'Phone (10 digits)', type: TextInputType.phone, max: 10),
        _field('contact_email', 'Email', type: TextInputType.emailAddress),
        SwitchListTile(contentPadding: EdgeInsets.zero, value: waOn, onChanged: (v) => setState(() => waOn = v), title: const Text('Order on WhatsApp button'), subtitle: const Text('Shows a button on product and cart pages. Customers send you their order in WhatsApp.', style: T.caption)),
        if (waOn) _field('whatsapp_number', 'WhatsApp number (10 digits)', type: TextInputType.phone, max: 10, helper: 'Leave empty to use your phone number above.'),
        _field('instagram', 'Instagram username', helper: 'Without the @.'),
        _field('address', 'Address', lines: 2, max: 300),
        const SectionTitle('Size guide'),
        const Text('Body measurements in centimetres. Customers see this on product pages.', style: T.caption),
        const SizedBox(height: T.s8),
        for (var i = 0; i < sizes.length; i++) Padding(padding: const EdgeInsets.only(bottom: T.s8), child: AppCard(child: Column(children: [
          Row(children: [
            SizedBox(width: 90, child: TextField(controller: sizes[i]['size'], decoration: const InputDecoration(labelText: 'Size'))),
            const Spacer(),
            IconButton(tooltip: 'Remove row', onPressed: () => setState(() => sizes.removeAt(i)), icon: const Icon(Icons.delete_outline_rounded)),
          ]),
          const SizedBox(height: T.s8),
          Row(children: [for (final d in _dims.skip(1)) Expanded(child: Padding(padding: const EdgeInsets.only(right: 6), child: TextField(controller: sizes[i][d], keyboardType: TextInputType.number, decoration: InputDecoration(labelText: d.split('_').first[0].toUpperCase() + d.split('_').first.substring(1)))))]),
        ]))),
        OutlinedButton.icon(onPressed: sizes.length >= 20 ? null : () => setState(() => sizes.add({for (final d in _dims) d: TextEditingController()})), icon: const Icon(Icons.add_rounded), label: const Text('Add size')),
        const SectionTitle('Homepage sections'),
        const Text('Arrange and edit the sections on your home page: banner, products, text blocks and more.', style: T.caption),
        const SizedBox(height: T.s8),
        AppCard(padding: EdgeInsets.zero, child: Column(children: [
          ListTile(
            leading: const Icon(Icons.dashboard_customize_outlined),
            title: const Text('Edit homepage sections', style: T.bodyStrong),
            subtitle: const Text('Reorder, add, hide and configure sections', style: T.caption),
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => HomeSectionsScreen(widget.ctx)))),
          const Divider(height: 1),
          ListTile(
            leading: const Icon(Icons.article_outlined),
            title: const Text('Pages', style: T.bodyStrong),
            subtitle: const Text('Your own content pages, like "Our story"', style: T.caption),
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => PagesScreen(widget.ctx)))),
          const Divider(height: 1),
          ListTile(
            leading: const Icon(Icons.link_rounded),
            title: const Text('Menus', style: T.bodyStrong),
            subtitle: const Text('Header and footer links', style: T.caption),
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => MenusScreen(widget.ctx)))),
        ])),
        const SectionTitle('About page'),
        _field('about', 'About your store', lines: 3, helper: 'Shown on the public About page. Leave blank for a standard line.'),
        const SectionTitle('Policies'),
        const Text('Leave blank to show a standard policy.', style: T.caption),
        const SizedBox(height: T.s12),
        _field('policy_shipping', 'Shipping policy', lines: 3),
        _field('policy_returns', 'Returns and exchanges', lines: 3),
        _field('policy_privacy', 'Privacy', lines: 3),
        _field('policy_terms', 'Terms', lines: 3),
      ],
    );
  }
}
