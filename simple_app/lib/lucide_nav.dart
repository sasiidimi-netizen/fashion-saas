import 'package:material_ui/material_ui.dart';

/// The bottom bar's four glyphs are the browser sidebar's own icons: the exact path data from the
/// site's icon package (lucide-react v0.460.0, House / Package / ReceiptText / Settings), scaled from
/// its 24x24 view box with its 2pt round stroke. Nothing here is a redrawn lookalike.
///
/// Each icon is a silhouette (first sub path) plus detail lines. Inactive draws every sub path as a
/// line. Active fills the silhouette and cuts the detail lines back out in the bar's own colour, which
/// is the filled treatment the reference uses: the glyph itself goes solid, no shape behind it.
class NavIcon extends StatelessWidget {
  const NavIcon({super.key, required this.name, required this.active, required this.color, required this.cut, this.size = 22});
  final String name;
  final bool active;
  final Color color;
  final Color cut;
  final double size;
  @override
  Widget build(BuildContext context) => SizedBox(
        width: size,
        height: size,
        child: CustomPaint(painter: _NavPainter(_shapes[name]!, active, color, cut, name == 'store' ? 2 : 1), size: Size.square(size)),
      );
}

class _NavPainter extends CustomPainter {
  _NavPainter(this.shapes, this.active, this.color, this.cut, this.fills);
  final int fills;
  final List<List<List<num>>> shapes;
  final bool active;
  final Color color, cut;

  static Path build(List<List<num>> cmds) {
    final p = Path();
    for (final c in cmds) {
      final op = c[0].toInt();
      if (op == 0) {
        p.moveTo(c[1].toDouble(), c[2].toDouble());
      } else if (op == 1) {
        p.lineTo(c[1].toDouble(), c[2].toDouble());
      } else if (op == 2) {
        p.cubicTo(c[1].toDouble(), c[2].toDouble(), c[3].toDouble(), c[4].toDouble(), c[5].toDouble(), c[6].toDouble());
      } else {
        p.close();
      }
    }
    return p;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final scale = size.width / 24.0;
    canvas.save();
    canvas.scale(scale);
    Paint stroke(Color c) => Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = c;
    if (active) {
      // Every sub path that is part of the body goes solid (the shop's awning band included), then only the detail lines are cut back out.
      for (final b in shapes.take(fills)) {
        final sil = build(b);
        canvas.drawPath(sil, Paint()..style = PaintingStyle.fill..color = color);
        canvas.drawPath(sil, stroke(color));
      }
      // The package's tape stroke crowds the lid once it is solid, so the solid state keeps the centre seam and the lid fold only.
      for (final d in shapes.skip(fills).take(shapes.length - fills - (fills == 1 && shapes.length == 4 ? 1 : 0))) {
        canvas.drawPath(build(d), stroke(cut)..strokeWidth = 1.6);
      }
    } else {
      final s = stroke(color);
      for (final d in shapes) {
        canvas.drawPath(build(d), s);
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_NavPainter old) => old.active != active || old.color != color || old.cut != cut || old.fills != fills;
}

const Map<String, List<List<List<num>>>> _shapes = {
  'home': [
    // silhouette
    [[0,3.000,10.000],
     [2,3.000,9.411,3.259,8.852,3.709,8.472],
     [1,10.709,2.473],
     [2,11.454,1.843,12.546,1.843,13.291,2.473],
     [1,20.291,8.472],
     [2,20.741,8.852,21.000,9.411,21.000,10.000],
     [1,21.000,19.000],
     [2,21.000,20.105,20.105,21.000,19.000,21.000],
     [1,5.000,21.000],
     [2,3.895,21.000,3.000,20.105,3.000,19.000],
     [3]],
    [[0,15.000,21.000],
     [1,15.000,13.000],
     [2,15.000,12.448,14.552,12.000,14.000,12.000],
     [1,10.000,12.000],
     [2,9.448,12.000,9.000,12.448,9.000,13.000],
     [1,9.000,21.000]]
  ],
  'store': [
    // silhouette: roof band + shop body
    [[0,2.000,7.000],
     [1,6.410,2.590],
     [2,6.786,2.212,7.297,2.000,7.830,2.000],
     [1,16.170,2.000],
     [2,16.703,2.000,17.214,2.212,17.590,2.590],
     [1,22.000,7.000],
     [0,4.000,12.000],
     [1,4.000,20.000],
     [2,4.000,21.105,4.895,22.000,6.000,22.000],
     [1,18.000,22.000],
     [2,19.105,22.000,20.000,21.105,20.000,20.000],
     [1,20.000,12.000]],
    [[0,22.000,7.000],
     [1,22.000,10.000],
     [2,22.000,11.105,21.105,12.000,20.000,12.000],
     [2,19.416,11.968,18.858,11.747,18.410,11.370],
     [2,18.165,11.193,17.835,11.193,17.590,11.370],
     [2,17.142,11.747,16.584,11.968,16.000,12.000],
     [2,15.416,11.968,14.858,11.747,14.410,11.370],
     [2,14.165,11.193,13.835,11.193,13.590,11.370],
     [2,13.142,11.747,12.584,11.968,12.000,12.000],
     [2,11.416,11.968,10.858,11.747,10.410,11.370],
     [2,10.165,11.193,9.835,11.193,9.590,11.370],
     [2,9.142,11.747,8.584,11.968,8.000,12.000],
     [2,7.416,11.968,6.858,11.747,6.410,11.370],
     [2,6.165,11.193,5.835,11.193,5.590,11.370],
     [2,5.142,11.747,4.584,11.968,4.000,12.000],
     [2,2.895,12.000,2.000,11.105,2.000,10.000],
     [1,2.000,7.000]],
    [[0,15.000,22.000],
     [1,15.000,18.000],
     [2,15.000,16.895,14.105,16.000,13.000,16.000],
     [1,11.000,16.000],
     [2,9.895,16.000,9.000,16.895,9.000,18.000],
     [1,9.000,22.000]],
    [[0,2.000,7.000],
     [1,22.000,7.000]]
  ],
  'package': [
    // silhouette
    [[0,11.000,21.730],
     [2,11.619,22.087,12.381,22.087,13.000,21.730],
     [1,20.000,17.730],
     [2,20.618,17.373,20.999,16.714,21.000,16.000],
     [1,21.000,8.000],
     [2,20.999,7.286,20.618,6.627,20.000,6.270],
     [1,13.000,2.270],
     [2,12.381,1.913,11.619,1.913,11.000,2.270],
     [1,4.000,6.270],
     [2,3.382,6.627,3.001,7.286,3.000,8.000],
     [1,3.000,16.000],
     [2,3.001,16.714,3.382,17.373,4.000,17.730],
     [3]],
    [[0,12.000,22.000],
     [1,12.000,12.000]],
    [[0,3.300,7.000],
     [1,11.003,11.734],
     [2,11.620,12.089,12.380,12.089,12.997,11.734],
     [1,20.700,7.000]],
    [[0,7.500,4.270],
     [1,16.500,9.420]]
  ],
  'bag': [
    // silhouette
    [[0,6.000,2.000],
     [1,3.000,6.000],
     [1,3.000,20.000],
     [2,3.000,21.105,3.895,22.000,5.000,22.000],
     [1,19.000,22.000],
     [2,20.105,22.000,21.000,21.105,21.000,20.000],
     [1,21.000,6.000],
     [1,18.000,2.000],
     [3]],
    [[0,3.000,6.000],
     [1,21.000,6.000]],
    [[0,16.000,10.000],
     [2,16.000,12.209,14.209,14.000,12.000,14.000],
     [2,9.791,14.000,8.000,12.209,8.000,10.000]]
  ],
  'settings': [
    // silhouette
    [[0,12.220,2.000],
     [1,11.780,2.000],
     [2,10.675,2.000,9.780,2.895,9.780,4.000],
     [1,9.780,4.180],
     [2,9.779,4.894,9.398,5.553,8.780,5.910],
     [1,8.350,6.160],
     [2,7.731,6.517,6.969,6.517,6.350,6.160],
     [1,6.200,6.080],
     [2,5.244,5.529,4.023,5.855,3.470,6.810],
     [1,3.250,7.190],
     [2,2.699,8.146,3.025,9.367,3.980,9.920],
     [1,4.130,10.020],
     [2,4.745,10.375,5.126,11.030,5.130,11.740],
     [1,5.130,12.250],
     [2,5.133,12.967,4.751,13.631,4.130,13.990],
     [1,3.980,14.080],
     [2,3.025,14.633,2.699,15.854,3.250,16.810],
     [1,3.470,17.190],
     [2,4.023,18.145,5.244,18.471,6.200,17.920],
     [1,6.350,17.840],
     [2,6.969,17.483,7.731,17.483,8.350,17.840],
     [1,8.780,18.090],
     [2,9.398,18.447,9.779,19.106,9.780,19.820],
     [1,9.780,20.000],
     [2,9.780,21.105,10.675,22.000,11.780,22.000],
     [1,12.220,22.000],
     [2,13.325,22.000,14.220,21.105,14.220,20.000],
     [1,14.220,19.820],
     [2,14.221,19.106,14.602,18.447,15.220,18.090],
     [1,15.650,17.840],
     [2,16.269,17.483,17.031,17.483,17.650,17.840],
     [1,17.800,17.920],
     [2,18.756,18.471,19.977,18.145,20.530,17.190],
     [1,20.750,16.800],
     [2,21.301,15.844,20.975,14.623,20.020,14.070],
     [1,19.870,13.990],
     [2,19.249,13.631,18.867,12.967,18.870,12.250],
     [1,18.870,11.750],
     [2,18.867,11.033,19.249,10.369,19.870,10.010],
     [1,20.020,9.920],
     [2,20.975,9.367,21.301,8.146,20.750,7.190],
     [1,20.530,6.810],
     [2,19.977,5.855,18.756,5.529,17.800,6.080],
     [1,17.650,6.160],
     [2,17.031,6.517,16.269,6.517,15.650,6.160],
     [1,15.220,5.910],
     [2,14.602,5.553,14.221,4.894,14.220,4.180],
     [1,14.220,4.000],
     [2,14.220,2.895,13.325,2.000,12.220,2.000],
     [3]],
    [[0,15.000,12.000],
     [2,15.000,13.657,13.657,15.000,12.000,15.000],
     [2,10.343,15.000,9.000,13.657,9.000,12.000],
     [2,9.000,10.343,10.343,9.000,12.000,9.000],
     [2,13.657,9.000,15.000,10.343,15.000,12.000],
     [3]]
  ],
};
