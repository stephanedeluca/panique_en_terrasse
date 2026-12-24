import 'dart:math';
import 'package:flutter/material.dart';

/// Duplication vectorielle 1:1 de l'image de référence `assets/design/reference_la_linea.jpg`
/// dans un repère normalisé 1600 x 900 (16:9).
class ReferenceDesignPainter extends CustomPainter {
  final bool drawBackground;
  final bool wireframeRed;

  const ReferenceDesignPainter({
    this.drawBackground = true,
    this.wireframeRed = false,
  });

  static const Color cobaltBlue = Color(0xFF00449E);
  static const Color coffeeBrown = Color(0xFF6B3E26);

  @override
  void paint(Canvas canvas, Size size) {
    final sx = size.width / 1600.0;
    final sy = size.height / 900.0;
    final scale = min(sx, sy);
    final offsetX = (size.width - 1600.0 * scale) / 2.0;
    final offsetY = (size.height - 900.0 * scale) / 2.0;

    if (drawBackground) {
      canvas.drawRect(Offset.zero & size, Paint()..color = cobaltBlue);
    }

    canvas.save();
    canvas.translate(offsetX, offsetY);
    canvas.scale(scale, scale);

    final strokeColor = wireframeRed ? const Color(0xFFFF3B30) : Colors.white;

    final linePaint = Paint()
      ..color = strokeColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4.5
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final thinPaint = Paint()
      ..color = strokeColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.6
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final maskPaint = Paint()
      ..color = drawBackground ? cobaltBlue : Colors.transparent
      ..style = PaintingStyle.fill;

    // 1. HUD supérieur fidèle à l'image de référence
    _drawHud(canvas, strokeColor, linePaint, thinPaint, maskPaint);

    // 2. Ligne de sol continue + flaques + marches
    _drawGroundAndSplashes(canvas, linePaint, thinPaint, maskPaint);

    // 3. Tables & clients à gauche et à droite
    _drawLeftCafeCouple(canvas, linePaint, thinPaint, maskPaint);
    _drawRightCafeTable(canvas, linePaint, thinPaint, maskPaint);

    // 4. Serveur 1 (gauche, plateau empilé)
    _drawWaiter1(canvas, linePaint, thinPaint, maskPaint);

    // 5. Serveur 2 (droite, en panique vers la tasse volante)
    _drawWaiter2(canvas, linePaint, thinPaint, maskPaint);

    // 6. Tasse volante devant le Serveur 2
    _drawFlyingCup(canvas, const Offset(1292, 398), linePaint, thinPaint, maskPaint);

    canvas.restore();
  }

  void _drawHud(
    Canvas canvas,
    Color strokeColor,
    Paint linePaint,
    Paint thinPaint,
    Paint maskPaint,
  ) {
    // P1: 14/20
    _drawText(canvas, 'P1: 14/20', const Offset(282, 54), 34, FontWeight.w800, strokeColor);
    // Petite tasse fumante à droite de P1
    _drawCupOnSaucer(canvas, const Offset(472, 84), 0.72, linePaint, maskPaint, steam: true);
    canvas.drawLine(const Offset(282, 106), const Offset(498, 106), thinPaint);

    // STABLE + jauge pilule
    _drawText(canvas, 'STABLE', const Offset(282, 124), 24, FontWeight.w700, strokeColor);
    final meterRect = RRect.fromRectAndRadius(
      const Rect.fromLTWH(400, 124, 96, 22),
      const Radius.circular(11),
    );
    canvas.drawRRect(meterRect, thinPaint);
    canvas.drawLine(const Offset(408, 135), const Offset(488, 135), thinPaint);
    canvas.drawRRect(
      RRect.fromRectAndRadius(const Rect.fromLTWH(444, 121, 8, 28), const Radius.circular(3)),
      thinPaint,
    );

    // GARÇON ! (lettres blanches évidées)
    final titleOutline = TextPainter(
      text: TextSpan(
        text: 'GARÇON !',
        style: TextStyle(
          fontSize: 78,
          fontWeight: FontWeight.w900,
          letterSpacing: 3,
          foreground: Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 4.2
            ..color = strokeColor,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    titleOutline.paint(canvas, Offset(800 - titleOutline.width / 2, 56));

    // P2: 11/20
    _drawText(canvas, 'P2: 11/20', const Offset(1108, 54), 34, FontWeight.w800, strokeColor);
    canvas.save();
    canvas.translate(1284, 78);
    canvas.rotate(0.28);
    _drawCupOnSaucer(canvas, Offset.zero, 0.72, linePaint, maskPaint, withSaucer: false);
    canvas.restore();
    canvas.drawLine(const Offset(1108, 106), const Offset(1320, 106), thinPaint);
    _drawText(canvas, 'ATTENTION !', const Offset(1108, 124), 24, FontWeight.w700, strokeColor);

    // BLUETOOTH MULTIJOUEUR
    canvas.drawCircle(const Offset(1406, 68), 20, Paint()..color = strokeColor);
    _drawBluetoothGlyph(
      canvas,
      const Offset(1406, 68),
      11,
      Paint()
        ..color = drawBackground ? cobaltBlue : Colors.black
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.6
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
    _drawText(canvas, 'BLUETOOTH', const Offset(1438, 44), 16, FontWeight.w800, strokeColor);
    _drawText(canvas, 'MULTIJOUEUR', const Offset(1438, 64), 16, FontWeight.w800, strokeColor);

    // Icône 2 JOUEURS
    _drawBluetoothGlyph(canvas, const Offset(1414, 114), 11, thinPaint);
    canvas.drawLine(const Offset(1434, 108), const Offset(1476, 108), thinPaint);
    canvas.drawLine(const Offset(1434, 122), const Offset(1476, 122), thinPaint);
    canvas.drawCircle(const Offset(1498, 106), 10, thinPaint);
    canvas.drawArc(const Rect.fromLTWH(1482, 118, 32, 22), pi, pi, false, thinPaint);
    _drawText(canvas, '2 JOUEURS', const Offset(1414, 140), 16, FontWeight.w700, strokeColor);
  }

  void _drawGroundAndSplashes(
    Canvas canvas,
    Paint linePaint,
    Paint thinPaint,
    Paint maskPaint,
  ) {
    final ground = Path()
      ..moveTo(190, 725)
      ..quadraticBezierTo(265, 722, 310, 755)
      ..lineTo(355, 818)
      ..moveTo(430, 818)
      ..lineTo(980, 818)
      ..lineTo(980, 790)
      ..lineTo(1062, 790)
      ..lineTo(1062, 818)
      ..lineTo(1182, 818)
      ..moveTo(1235, 818)
      ..lineTo(1292, 728)
      ..lineTo(1322, 728)
      ..lineTo(1322, 766)
      ..lineTo(1386, 766)
      ..lineTo(1386, 730)
      ..lineTo(1450, 730)
      ..lineTo(1450, 694)
      ..lineTo(1600, 694);
    canvas.drawPath(ground, linePaint);

    // Flaque gauche
    _drawPuddleSplash(canvas, const Offset(365, 825), linePaint, thinPaint);
    // Flaque droite
    _drawPuddleSplash(canvas, const Offset(1210, 825), linePaint, thinPaint);
  }

  void _drawPuddleSplash(Canvas canvas, Offset c, Paint linePaint, Paint thinPaint) {
    final puddle = Path()
      ..moveTo(c.dx - 115, c.dy + 6)
      ..quadraticBezierTo(c.dx - 65, c.dy - 14, c.dx - 20, c.dy - 4)
      ..quadraticBezierTo(c.dx + 45, c.dy - 16, c.dx + 95, c.dy + 6)
      ..quadraticBezierTo(c.dx + 20, c.dy + 22, c.dx - 55, c.dy + 16)
      ..close();
    canvas.drawPath(puddle, thinPaint);

    // Giclées
    final rays = Path()
      ..moveTo(c.dx - 10, c.dy - 6)
      ..quadraticBezierTo(c.dx - 26, c.dy - 48, c.dx - 44, c.dy - 68)
      ..moveTo(c.dx + 2, c.dy - 8)
      ..quadraticBezierTo(c.dx + 16, c.dy - 55, c.dx + 32, c.dy - 78)
      ..moveTo(c.dx + 14, c.dy - 4)
      ..quadraticBezierTo(c.dx + 38, c.dy - 30, c.dx + 58, c.dy - 42);
    canvas.drawPath(rays, linePaint);
  }

  void _drawLeftCafeCouple(Canvas canvas, Paint linePaint, Paint thinPaint, Paint maskPaint) {
    // Table bistrot gauche
    final table = Path()
      ..moveTo(15, 582)
      ..lineTo(185, 582)
      ..moveTo(100, 582)
      ..lineTo(100, 725)
      ..moveTo(68, 725)
      ..lineTo(132, 725);
    canvas.drawPath(table, linePaint);

    // Tasse + verre sur la table
    _drawCupOnSaucer(canvas, const Offset(70, 574), 0.65, linePaint, maskPaint, steam: true);
    _drawGlass(canvas, const Offset(115, 566), 0.62, linePaint, maskPaint);

    // Client de gauche
    final leftPerson = Path()
      ..moveTo(0, 468)
      ..quadraticBezierTo(34, 465, 36, 492)
      ..quadraticBezierTo(48, 496, 44, 508)
      ..lineTo(30, 514)
      ..quadraticBezierTo(28, 535, 42, 560)
      ..lineTo(54, 628)
      ..lineTo(18, 636)
      ..lineTo(12, 718);
    canvas.drawPath(leftPerson, linePaint);

    // Client de droite + chaise courbée
    final rightPerson = Path()
      ..moveTo(184, 474)
      ..quadraticBezierTo(158, 470, 152, 496)
      ..quadraticBezierTo(136, 504, 146, 514)
      ..lineTo(160, 520)
      ..quadraticBezierTo(158, 544, 134, 568)
      ..lineTo(175, 628)
      ..lineTo(222, 628)
      ..lineTo(212, 718);
    canvas.drawPath(rightPerson, linePaint);

    final chair = Path()
      ..moveTo(232, 718)
      ..lineTo(238, 622)
      ..quadraticBezierTo(246, 554, 274, 540)
      ..quadraticBezierTo(292, 544, 286, 588)
      ..lineTo(272, 718);
    canvas.drawPath(chair, linePaint);
  }

  void _drawRightCafeTable(Canvas canvas, Paint linePaint, Paint thinPaint, Paint maskPaint) {
    // Chaise droite
    final chair = Path()
      ..moveTo(1366, 694)
      ..lineTo(1352, 566)
      ..quadraticBezierTo(1344, 522, 1368, 516)
      ..quadraticBezierTo(1394, 520, 1396, 568)
      ..lineTo(1408, 694);
    canvas.drawPath(chair, linePaint);

    // Table droite
    final table = Path()
      ..moveTo(1434, 582)
      ..lineTo(1596, 582)
      ..moveTo(1514, 582)
      ..lineTo(1514, 694);
    canvas.drawPath(table, linePaint);
    _drawCupOnSaucer(canvas, const Offset(1498, 574), 0.65, linePaint, maskPaint, steam: true);

    // Cliente droite
    final customer = Path()
      ..moveTo(1598, 464)
      ..quadraticBezierTo(1564, 462, 1558, 492)
      ..quadraticBezierTo(1542, 502, 1554, 512)
      ..lineTo(1566, 520)
      ..quadraticBezierTo(1560, 546, 1538, 568)
      ..lineTo(1572, 636)
      ..lineTo(1598, 636);
    canvas.drawPath(customer, linePaint);
  }

  void _drawWaiter1(Canvas canvas, Paint linePaint, Paint thinPaint, Paint maskPaint) {
    // Traits de vitesse derrière P1
    canvas.drawLine(const Offset(345, 422), const Offset(432, 422), thinPaint);
    canvas.drawLine(const Offset(368, 438), const Offset(432, 438), thinPaint);
    canvas.drawLine(const Offset(470, 774), const Offset(560, 774), thinPaint);
    canvas.drawLine(const Offset(495, 788), const Offset(550, 788), thinPaint);

    // Jambe arrière (gauche) levée
    final backLeg = Path()
      ..moveTo(570, 575)
      ..lineTo(525, 622)
      ..lineTo(468, 584)
      ..lineTo(454, 608)
      ..lineTo(528, 658)
      ..lineTo(592, 595)
      ..close();
    canvas.drawPath(backLeg, maskPaint);
    canvas.drawPath(backLeg, linePaint);
    _drawRollerSkate(canvas, const Offset(445, 592), -0.82, linePaint, maskPaint);

    // Jambe avant (droite) au sol
    final frontLeg = Path()
      ..moveTo(615, 580)
      ..lineTo(648, 658)
      ..lineTo(628, 742)
      ..lineTo(656, 746)
      ..lineTo(680, 655)
      ..lineTo(646, 576)
      ..close();
    canvas.drawPath(frontLeg, maskPaint);
    canvas.drawPath(frontLeg, linePaint);
    _drawRollerSkate(canvas, const Offset(644, 756), 0.0, linePaint, maskPaint);

    // Bras arrière (5 doigts)
    final backArm = Path()
      ..moveTo(572, 428)
      ..lineTo(506, 464)
      ..lineTo(462, 502)
      ..lineTo(476, 518)
      ..lineTo(518, 484)
      ..lineTo(576, 454)
      ..close();
    canvas.drawPath(backArm, maskPaint);
    canvas.drawPath(backArm, linePaint);
    _drawFiveFingerHand(canvas, const Offset(462, 508), -2.5, linePaint, maskPaint);

    // Torse + Tablier + Rubans
    final torso = Path()
      ..moveTo(582, 412)
      ..quadraticBezierTo(564, 495, 558, 595)
      ..quadraticBezierTo(614, 612, 668, 590)
      ..quadraticBezierTo(656, 495, 636, 412)
      ..close();
    canvas.drawPath(torso, maskPaint);
    canvas.drawPath(torso, linePaint);

    // Rubans du tablier dans le dos
    final ties = Path()
      ..moveTo(566, 516)
      ..quadraticBezierTo(534, 526, 516, 518)
      ..quadraticBezierTo(534, 538, 564, 530)
      ..moveTo(564, 530)
      ..quadraticBezierTo(536, 550, 524, 542);
    canvas.drawPath(ties, linePaint);

    // Nœud papillon
    _drawBowtie(canvas, const Offset(632, 424), linePaint, maskPaint);

    // Tête La Linea (P1)
    _drawLaLineaHead(canvas, const Offset(622, 372), 1.0, linePaint, thinPaint, maskPaint, sweatCount: 2);

    // Bras avant tenant le plateau
    final frontArm = Path()
      ..moveTo(646, 444)
      ..lineTo(706, 458)
      ..lineTo(736, 412)
      ..lineTo(718, 402)
      ..lineTo(692, 434)
      ..lineTo(646, 422)
      ..close();
    canvas.drawPath(frontArm, maskPaint);
    canvas.drawPath(frontArm, linePaint);

    // Plateau + pile de 3 tasses + 2 verres
    _drawWaiter1Tray(canvas, const Offset(758, 392), -0.09, linePaint, thinPaint, maskPaint);
  }

  void _drawWaiter1Tray(
    Canvas canvas,
    Offset center,
    double angle,
    Paint linePaint,
    Paint thinPaint,
    Paint maskPaint,
  ) {
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(angle);

    // Plateau ovale
    final trayRect = Rect.fromCenter(center: Offset.zero, width: 150, height: 18);
    canvas.drawOval(trayRect, maskPaint);
    canvas.drawOval(trayRect, linePaint);

    // Pile de 3 tasses à gauche
    _drawCupOnSaucer(canvas, const Offset(-26, -16), 1.05, linePaint, maskPaint);
    canvas.save();
    canvas.translate(-20, -48);
    canvas.rotate(0.14);
    _drawCupOnSaucer(canvas, Offset.zero, 1.02, linePaint, maskPaint);
    canvas.restore();
    canvas.save();
    canvas.translate(-32, -84);
    canvas.rotate(-0.18);
    _drawCupOnSaucer(canvas, Offset.zero, 1.02, linePaint, maskPaint, steam: true);
    canvas.restore();

    // 2 verres à droite (celui du haut penche et éclabousse du café !)
    _drawGlass(canvas, const Offset(34, -22), 1.0, linePaint, maskPaint);
    canvas.save();
    canvas.translate(36, -78);
    canvas.rotate(0.28);
    _drawGlass(canvas, Offset.zero, 1.0, linePaint, maskPaint, withCoffee: true);
    canvas.restore();

    // Giclées de café du verre du haut
    _drawCoffeeSplash(canvas, const Offset(56, -108), thinPaint);

    canvas.restore();
  }

  void _drawWaiter2(Canvas canvas, Paint linePaint, Paint thinPaint, Paint maskPaint) {
    // Jambe arrière (gauche) levée
    final backLeg = Path()
      ..moveTo(962, 578)
      ..lineTo(918, 622)
      ..lineTo(862, 588)
      ..lineTo(848, 610)
      ..lineTo(920, 656)
      ..lineTo(982, 598)
      ..close();
    canvas.drawPath(backLeg, maskPaint);
    canvas.drawPath(backLeg, linePaint);
    _drawRollerSkate(canvas, const Offset(838, 594), -0.82, linePaint, maskPaint);

    // Jambe avant (droite) trébuchant sur la marche
    final frontLeg = Path()
      ..moveTo(1012, 580)
      ..lineTo(1058, 646)
      ..lineTo(1082, 732)
      ..lineTo(1108, 724)
      ..lineTo(1084, 636)
      ..lineTo(1038, 570)
      ..close();
    canvas.drawPath(frontLeg, maskPaint);
    canvas.drawPath(frontLeg, linePaint);
    _drawRollerSkate(canvas, const Offset(1106, 738), -0.35, linePaint, maskPaint);

    // Torse penché en avant + Tablier + Rubans
    final torso = Path()
      ..moveTo(995, 422)
      ..quadraticBezierTo(966, 502, 952, 592)
      ..quadraticBezierTo(1008, 610, 1054, 584)
      ..quadraticBezierTo(1052, 495, 1050, 428)
      ..close();
    canvas.drawPath(torso, maskPaint);
    canvas.drawPath(torso, linePaint);

    final ties = Path()
      ..moveTo(964, 520)
      ..quadraticBezierTo(932, 530, 912, 524)
      ..moveTo(962, 532)
      ..quadraticBezierTo(934, 548, 922, 546);
    canvas.drawPath(ties, linePaint);

    _drawBowtie(canvas, const Offset(1048, 434), linePaint, maskPaint);

    // Tête La Linea (P2)
    _drawLaLineaHead(canvas, const Offset(1052, 384), 1.0, linePaint, thinPaint, maskPaint, sweatCount: 3);

    // Deux bras tendus vers l'avant en panique
    final farArm = Path()
      ..moveTo(1048, 444)
      ..lineTo(1124, 412)
      ..lineTo(1168, 390)
      ..lineTo(1160, 374)
      ..lineTo(1114, 396)
      ..lineTo(1044, 424)
      ..close();
    canvas.drawPath(farArm, maskPaint);
    canvas.drawPath(farArm, linePaint);
    _drawFiveFingerHand(canvas, const Offset(1172, 380), -0.35, linePaint, maskPaint);

    final nearArm = Path()
      ..moveTo(1038, 466)
      ..lineTo(1114, 468)
      ..lineTo(1172, 442)
      ..lineTo(1164, 424)
      ..lineTo(1108, 448)
      ..lineTo(1038, 446)
      ..close();
    canvas.drawPath(nearArm, maskPaint);
    canvas.drawPath(nearArm, linePaint);
    _drawFiveFingerHand(canvas, const Offset(1176, 432), -0.25, linePaint, maskPaint);
  }

  void _drawFlyingCup(
    Canvas canvas,
    Offset pos,
    Paint linePaint,
    Paint thinPaint,
    Paint maskPaint,
  ) {
    canvas.save();
    canvas.translate(pos.dx, pos.dy);
    canvas.rotate(0.45);
    _drawCupOnSaucer(canvas, Offset.zero, 1.15, linePaint, maskPaint, withSaucer: false);
    canvas.restore();
    _drawCoffeeSplash(canvas, Offset(pos.dx + 22, pos.dy - 14), thinPaint);

    // Arcs de trajectoire
    canvas.drawArc(
      Rect.fromLTWH(pos.dx - 75, pos.dy - 48, 80, 60),
      pi * 1.1,
      pi * 0.55,
      false,
      thinPaint,
    );
  }

  void _drawLaLineaHead(
    Canvas canvas,
    Offset neckCenter,
    double scale,
    Paint linePaint,
    Paint thinPaint,
    Paint maskPaint, {
    int sweatCount = 2,
  }) {
    canvas.save();
    canvas.translate(neckCenter.dx, neckCenter.dy);
    canvas.scale(scale, scale);

    final head = Path()
      ..moveTo(-24, 42)
      ..lineTo(-28, 12)
      // 2 mèches à l'arrière
      ..lineTo(-34, -18)
      ..lineTo(-24, -26)
      ..lineTo(-30, -34)
      ..lineTo(-16, -34)
      ..quadraticBezierTo(6, -54, 30, -32)
      // Grand nez bulbeux
      ..quadraticBezierTo(78, -32, 76, -12)
      ..quadraticBezierTo(72, 4, 28, 0)
      // Bouche grande ouverte criant
      ..lineTo(42, 6)
      ..quadraticBezierTo(16, 18, 36, 36)
      ..quadraticBezierTo(16, 48, 4, 42)
      ..close();

    canvas.drawPath(head, maskPaint);
    canvas.drawPath(head, linePaint);

    // Œil & sourcil
    canvas.drawCircle(const Offset(18, -22), 3.6, Paint()..color = linePaint.color);
    canvas.drawArc(const Rect.fromLTWH(4, -38, 22, 12), pi, pi, false, thinPaint);

    // Gouttes de sueur
    for (int i = 0; i < sweatCount; i++) {
      canvas.save();
      canvas.translate(-46.0 - i * 16.0, -34.0 + (i % 2) * 20.0);
      canvas.rotate(-0.4);
      canvas.drawOval(const Rect.fromLTWH(-4, -8, 8, 14), thinPaint);
      canvas.restore();
    }

    canvas.restore();
  }

  void _drawBowtie(Canvas canvas, Offset c, Paint linePaint, Paint maskPaint) {
    final bow = Path()
      ..moveTo(c.dx, c.dy)
      ..lineTo(c.dx - 13, c.dy - 9)
      ..lineTo(c.dx - 13, c.dy + 9)
      ..close()
      ..moveTo(c.dx, c.dy)
      ..lineTo(c.dx + 13, c.dy - 9)
      ..lineTo(c.dx + 13, c.dy + 9)
      ..close();
    canvas.drawPath(bow, maskPaint);
    canvas.drawPath(bow, linePaint);
  }

  void _drawFiveFingerHand(
    Canvas canvas,
    Offset wrist,
    double angle,
    Paint linePaint,
    Paint maskPaint,
  ) {
    canvas.save();
    canvas.translate(wrist.dx, wrist.dy);
    canvas.rotate(angle);
    final hand = Path()
      ..moveTo(0, -6)
      ..lineTo(14, -14)
      ..lineTo(18, -9)
      ..lineTo(24, -4)
      ..lineTo(26, 2)
      ..lineTo(20, 8)
      ..lineTo(12, 12)
      ..lineTo(0, 6)
      ..close();
    canvas.drawPath(hand, maskPaint);
    canvas.drawPath(hand, linePaint);
    canvas.restore();
  }

  void _drawRollerSkate(
    Canvas canvas,
    Offset center,
    double angle,
    Paint linePaint,
    Paint maskPaint,
  ) {
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(angle);

    // Bottine à lacets
    final boot = Path()
      ..moveTo(-22, -26)
      ..lineTo(4, -26)
      ..lineTo(14, -8)
      ..lineTo(36, -4)
      ..quadraticBezierTo(44, 6, 34, 12)
      ..lineTo(-22, 12)
      ..close();
    canvas.drawPath(boot, maskPaint);
    canvas.drawPath(boot, linePaint);

    // 2 roues quad avec moyeu
    for (final wx in [-12.0, 22.0]) {
      canvas.drawCircle(Offset(wx, 22), 10, maskPaint);
      canvas.drawCircle(Offset(wx, 22), 10, linePaint);
      canvas.drawCircle(Offset(wx, 22), 3.2, linePaint);
    }

    canvas.restore();
  }

  void _drawCupOnSaucer(
    Canvas canvas,
    Offset pos,
    double scale,
    Paint linePaint,
    Paint maskPaint, {
    bool withSaucer = true,
    bool steam = false,
  }) {
    canvas.save();
    canvas.translate(pos.dx, pos.dy);
    canvas.scale(scale, scale);

    if (withSaucer) {
      final saucer = Path()
        ..moveTo(-26, 4)
        ..quadraticBezierTo(0, 12, 26, 4);
      canvas.drawPath(saucer, linePaint);
    }

    final cup = Path()
      ..moveTo(-18, -16)
      ..lineTo(18, -16)
      ..quadraticBezierTo(16, 4, 0, 5)
      ..quadraticBezierTo(-16, 4, -18, -16)
      ..close();
    canvas.drawPath(cup, maskPaint);
    canvas.drawPath(cup, linePaint);

    final handle = Path()
      ..moveTo(18, -13)
      ..quadraticBezierTo(28, -13, 27, -4)
      ..quadraticBezierTo(26, 2, 16, 0);
    canvas.drawPath(handle, linePaint);

    if (steam) {
      for (final sx in [-6.0, 0.0, 6.0]) {
        final s = Path()
          ..moveTo(sx, -24)
          ..quadraticBezierTo(sx + 4, -30, sx - 2, -36)
          ..quadraticBezierTo(sx - 5, -42, sx + 2, -48);
        canvas.drawPath(s, linePaint);
      }
    }

    canvas.restore();
  }

  void _drawGlass(
    Canvas canvas,
    Offset pos,
    double scale,
    Paint linePaint,
    Paint maskPaint, {
    bool withCoffee = false,
  }) {
    canvas.save();
    canvas.translate(pos.dx, pos.dy);
    canvas.scale(scale, scale);

    final glass = Path()
      ..moveTo(-14, -28)
      ..lineTo(14, -28)
      ..lineTo(10, 18)
      ..lineTo(-10, 18)
      ..close();
    canvas.drawPath(glass, maskPaint);

    if (withCoffee) {
      final fill = Path()
        ..moveTo(-11, -12)
        ..lineTo(11, -12)
        ..lineTo(8, 15)
        ..lineTo(-8, 15)
        ..close();
      canvas.drawPath(fill, Paint()..color = coffeeBrown);
    }

    canvas.drawPath(glass, linePaint);
    canvas.restore();
  }

  void _drawCoffeeSplash(Canvas canvas, Offset origin, Paint thinPaint) {
    final splashPaint = Paint()
      ..color = coffeeBrown
      ..style = PaintingStyle.fill;
    for (final d in [
      const Offset(8, -12),
      const Offset(24, -18),
      const Offset(28, -2),
    ]) {
      canvas.drawOval(
        Rect.fromCenter(center: origin + d, width: 9, height: 6),
        splashPaint,
      );
      canvas.drawOval(
        Rect.fromCenter(center: origin + d, width: 9, height: 6),
        thinPaint,
      );
    }
  }

  void _drawBluetoothGlyph(Canvas canvas, Offset c, double r, Paint paint) {
    final p = Path()
      ..moveTo(c.dx, c.dy - r)
      ..lineTo(c.dx, c.dy + r)
      ..moveTo(c.dx - r * 0.55, c.dy - r * 0.45)
      ..lineTo(c.dx + r * 0.55, c.dy + r * 0.45)
      ..lineTo(c.dx, c.dy + r)
      ..moveTo(c.dx - r * 0.55, c.dy + r * 0.45)
      ..lineTo(c.dx + r * 0.55, c.dy - r * 0.45)
      ..lineTo(c.dx, c.dy - r);
    canvas.drawPath(p, paint);
  }

  void _drawText(
    Canvas canvas,
    String text,
    Offset pos,
    double size,
    FontWeight weight,
    Color color,
  ) {
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(color: color, fontSize: size, fontWeight: weight),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, pos);
  }

  @override
  bool shouldRepaint(covariant ReferenceDesignPainter oldDelegate) {
    return oldDelegate.drawBackground != drawBackground ||
        oldDelegate.wireframeRed != wireframeRed;
  }
}
