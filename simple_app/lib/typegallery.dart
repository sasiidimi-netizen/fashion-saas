import 'package:flutter/material.dart';

// Temporary evidence page: the same three lines in the variants under test, at the
// app's real colours. Built on its own with `flutter build web -t lib/typegallery.dart`,
// never shipped and never committed.
const bg = Color(0xFFFFFFFF);
const ink = Color(0xFF0D0D0D);
const mut = Color(0xFF5E5E5E);

class Sample {
  final String text;
  final double size;
  final FontWeight weight;
  final double tracking;
  final Color color;
  const Sample(this.text, this.size, this.weight, this.tracking, this.color);
}

void main() => runApp(const Gallery());

class Gallery extends StatelessWidget {
  const Gallery({super.key});
  @override
  Widget build(BuildContext context) {
    const variants = <String>[
      'A current: Inter, fractional, tracking',
      'B Inter, whole sizes, tracking',
      'C Inter, fractional, zero tracking',
      'D Roboto, whole sizes, zero tracking',
    ];
    // [text, fractional size, whole size, weight, fractional tracking, color, family]
    const rows = <List<Object>>[
      ['Products', 26.5, 26.0, FontWeight.w600, -0.6, ink, 'Inter'],
      ['Products', 26.5, 26.0, FontWeight.w500, -0.6, ink, 'Inter'],
      ['All', 15.5, 15.0, FontWeight.w400, -0.1, mut, 'Inter'],
      ['Draft', 15.5, 15.0, FontWeight.w700, 0, ink, 'Inter'],
      ['Draft', 15.5, 15.0, FontWeight.w700, 0, ink, 'InterSynth'],
      ['12 in stock', 13.5, 13.0, FontWeight.w400, -0.3, mut, 'Inter'],
    ];
    Widget line(String family, double size, FontWeight w, double ls, Color c, String text) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Text(text, style: TextStyle(fontFamily: family, fontSize: size, fontWeight: w, letterSpacing: ls, color: c)),
        );
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      home: Scaffold(
        backgroundColor: bg,
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 20, 16, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final v in variants)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Text(v, style: const TextStyle(fontFamily: 'Inter', fontSize: 11, color: Color(0xFF888888))),
                  ),
                const Divider(),
                for (final r in rows) ...[
                  Text('${r[0]}', style: const TextStyle(fontFamily: 'Inter', fontSize: 10, color: Color(0xFF999999))),
                  // A: current
                  line('Inter', r[1] as double, r[3] as FontWeight, r[4] as double, r[5] as Color, r[0] as String),
                  // B: whole sizes, same tracking
                  line('Inter', r[2] as double, r[3] as FontWeight, r[4] as double, r[5] as Color, r[0] as String),
                  // C: fractional, zero tracking
                  line('Inter', r[1] as double, r[3] as FontWeight, 0, r[5] as Color, r[0] as String),
                  // D: Roboto whole, zero tracking
                  line('Roboto', r[2] as double, r[3] as FontWeight, 0, r[5] as Color, r[0] as String),
                  const SizedBox(height: 10),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
