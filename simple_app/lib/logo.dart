import 'package:flutter/widgets.dart';

import 'theme.dart';

/// The Shopmate bag, drawn as vector paths so it stays sharp at any size and pixel density.
class ShopLogo extends StatelessWidget {
  const ShopLogo({super.key, required this.size, this.ground = true});

  /// True draws the white square the mark sits on (launcher-style tiles, avatars). False draws the
  /// bag straight onto whatever is behind it, for a white page where a white square would read as a tile.
  final bool ground;
  final double size;
  @override
  Widget build(BuildContext context) => SizedBox(width: size, height: size, child: CustomPaint(painter: _LogoPainter(ground), isComplex: false, willChange: false));
}

class _LogoPainter extends CustomPainter {
  const _LogoPainter(this.ground);
  final bool ground;
  @override
  void paint(Canvas canvas, Size s) {
    final k = s.width / 1072;
    if (ground) {
      canvas.drawRect(
        Offset.zero & s,
        Paint()..color = const Color(0xFFFFFFFF),
      );
    }
    final p = Path()..fillType = PathFillType.evenOdd;
    p.moveTo(294.00*k,348.00*k);
    p.lineTo(388.00*k,348.00*k);
    p.lineTo(388.00*k,334.00*k);
    p.cubicTo(388.00*k,252.26*k, 454.26*k,186.00*k, 536.00*k,186.00*k);
    p.cubicTo(617.74*k,186.00*k, 684.00*k,252.26*k, 684.00*k,334.00*k);
    p.lineTo(684.00*k,348.00*k);
    p.lineTo(778.00*k,348.00*k);
    p.lineTo(808.00*k,818.00*k);
    p.cubicTo(808.00*k,839.00*k, 791.00*k,856.00*k, 770.00*k,856.00*k);
    p.lineTo(303.00*k,856.00*k);
    p.cubicTo(282.00*k,856.00*k, 265.00*k,839.00*k, 265.00*k,818.00*k);
    p.close();
    p.moveTo(416.00*k,348.00*k);
    p.lineTo(416.00*k,334.00*k);
    p.cubicTo(416.00*k,267.73*k, 469.73*k,214.00*k, 536.00*k,214.00*k);
    p.cubicTo(602.27*k,214.00*k, 656.00*k,267.73*k, 656.00*k,334.00*k);
    p.lineTo(656.00*k,348.00*k);
    p.close();
    p.moveTo(539.05*k,778.09*k);
    p.cubicTo(513.99*k,778.09*k, 491.39*k,773.67*k, 471.26*k,764.82*k);
    p.cubicTo(451.13*k,755.96*k, 434.60*k,743.27*k, 421.67*k,726.75*k);
    p.cubicTo(408.75*k,710.22*k, 400.56*k,690.52*k, 397.12*k,667.64*k);
    p.lineTo(463.86*k,657.77*k);
    p.cubicTo(468.56*k,677.20*k, 478.27*k,692.16*k, 493.00*k,702.66*k);
    p.cubicTo(507.72*k,713.15*k, 524.49*k,718.40*k, 543.28*k,718.40*k);
    p.cubicTo(553.78*k,718.40*k, 563.97*k,716.76*k, 573.84*k,713.47*k);
    p.cubicTo(583.71*k,710.18*k, 591.81*k,705.32*k, 598.16*k,698.90*k);
    p.cubicTo(604.50*k,692.48*k, 607.67*k,684.56*k, 607.67*k,675.16*k);
    p.cubicTo(607.67*k,671.72*k, 607.17*k,668.39*k, 606.15*k,665.18*k);
    p.cubicTo(605.13*k,661.96*k, 603.44*k,658.95*k, 601.10*k,656.13*k);
    p.cubicTo(598.75*k,653.31*k, 595.42*k,650.64*k, 591.11*k,648.14*k);
    p.cubicTo(586.80*k,645.63*k, 581.36*k,643.36*k, 574.77*k,641.32*k);
    p.lineTo(486.88*k,615.47*k);
    p.cubicTo(480.31*k,613.59*k, 472.67*k,610.93*k, 463.97*k,607.48*k);
    p.cubicTo(455.28*k,604.04*k, 446.86*k,599.10*k, 438.71*k,592.68*k);
    p.cubicTo(430.56*k,586.25*k, 423.79*k,577.76*k, 418.38*k,567.18*k);
    p.cubicTo(412.98*k,556.61*k, 410.27*k,543.25*k, 410.27*k,527.11*k);
    p.cubicTo(410.27*k,504.40*k, 415.99*k,485.52*k, 427.43*k,470.48*k);
    p.cubicTo(438.87*k,455.44*k, 454.14*k,444.24*k, 473.25*k,436.87*k);
    p.cubicTo(492.37*k,429.51*k, 513.52*k,425.91*k, 536.71*k,426.06*k);
    p.cubicTo(560.05*k,426.38*k, 580.88*k,430.37*k, 599.22*k,438.05*k);
    p.cubicTo(617.54*k,445.73*k, 632.90*k,456.89*k, 645.27*k,471.54*k);
    p.cubicTo(657.65*k,486.18*k, 666.58*k,504.08*k, 672.07*k,525.23*k);
    p.lineTo(602.98*k,536.98*k);
    p.cubicTo(600.47*k,526.02*k, 595.85*k,516.77*k, 589.11*k,509.25*k);
    p.cubicTo(582.37*k,501.73*k, 574.34*k,496.02*k, 565.02*k,492.10*k);
    p.cubicTo(555.70*k,488.18*k, 545.95*k,486.07*k, 535.76*k,485.75*k);
    p.cubicTo(525.74*k,485.44*k, 516.30*k,486.81*k, 507.45*k,489.87*k);
    p.cubicTo(498.60*k,492.92*k, 491.39*k,497.35*k, 485.83*k,503.14*k);
    p.cubicTo(480.27*k,508.94*k, 477.49*k,515.83*k, 477.49*k,523.82*k);
    p.cubicTo(477.49*k,531.19*k, 479.76*k,537.18*k, 484.30*k,541.80*k);
    p.cubicTo(488.84*k,546.42*k, 494.56*k,550.14*k, 501.45*k,552.96*k);
    p.cubicTo(508.35*k,555.78*k, 515.40*k,558.13*k, 522.61*k,560.01*k);
    p.lineTo(581.36*k,575.99*k);
    p.cubicTo(590.13*k,578.34*k, 599.84*k,581.44*k, 610.50*k,585.28*k);
    p.cubicTo(621.15*k,589.11*k, 631.37*k,594.44*k, 641.16*k,601.26*k);
    p.cubicTo(650.95*k,608.07*k, 659.02*k,617.04*k, 665.37*k,628.16*k);
    p.cubicTo(671.71*k,639.29*k, 674.88*k,653.39*k, 674.88*k,670.46*k);
    p.cubicTo(674.88*k,688.64*k, 671.09*k,704.50*k, 663.49*k,718.05*k);
    p.cubicTo(655.89*k,731.60*k, 645.67*k,742.80*k, 632.82*k,751.66*k);
    p.cubicTo(619.97*k,760.51*k, 605.44*k,767.13*k, 589.23*k,771.51*k);
    p.cubicTo(573.01*k,775.90*k, 556.29*k,778.09*k, 539.05*k,778.09*k);
    p.close();
    // One flat green bag. The S is the white ground showing through the even-odd path.
    canvas.drawPath(p, Paint()..color = shopGreen..isAntiAlias = true);
  }

  @override
  bool shouldRepaint(covariant _LogoPainter old) => old.ground != ground;
}
