import 'dart:math';
import 'package:flutter/material.dart';
import '../engine/game_engine.dart';
import '../models/game_models.dart';

/// Rendu 100% vectoriel inspiré d'Osvaldo Cavandoli ("La Linea") :
/// - Fond uni saturé (bleu cobalt #003B9E par défaut)
/// - Trait blanc pur continu avec masquage systématique de la couleur de fond
/// - Personnages agrandis pour le mode paysage, sans main ni crayon
class LaLineaPainter extends CustomPainter {
  final GameEngine engine;

  LaLineaPainter({required this.engine});

  @override
  void paint(Canvas canvas, Size size) {
    final bgColor = engine.level.backgroundColor;

    // 1. Fond uni plat style La Linea
    final bgPaint = Paint()..color = bgColor;
    canvas.drawRect(Offset.zero & size, bgPaint);

    // Pinceaux principaux
    final linePaint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.8
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final maskPaint = Paint()
      ..color = bgColor
      ..style = PaintingStyle.fill;

    final thinLinePaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.85)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final groundY = size.height * 0.78;
    // Caméra centrée légèrement devant P1 pour bien voir les obstacles arriver
    final cameraX = engine.player1.x - size.width * 0.28;

    // 2. Lignes de vent (si niveau venteux)
    if (engine.windForce.abs() > 0.05) {
      _drawWindStreaks(canvas, size, thinLinePaint, engine.elapsedTime, engine.windForce);
    }

    // 3. Ligne de sol continue + obstacles + tables bistrot début/fin
    _drawContinuousGround(canvas, size, groundY, cameraX, linePaint, maskPaint);

    // 4. Joueur 2 (en arrière-plan léger si présent)
    if (engine.player2 != null) {
      final p2ScreenX = engine.player2!.x - cameraX;
      if (p2ScreenX > -180 && p2ScreenX < size.width + 180) {
        _drawWaiter(
          canvas,
          waiter: engine.player2!,
          screenX: p2ScreenX,
          groundY: groundY - 8,
          scale: 1.08,
          linePaint: linePaint..color = Colors.white.withValues(alpha: 0.82),
          maskPaint: maskPaint,
          thinPaint: thinLinePaint,
          tag: 'P2',
        );
        linePaint.color = Colors.white;
      }
    }

    // 5. Joueur 1 (héros en grand format)
    final p1ScreenX = engine.player1.x - cameraX;
    _drawWaiter(
      canvas,
      waiter: engine.player1,
      screenX: p1ScreenX,
      groundY: groundY,
      scale: 1.24,
      linePaint: linePaint,
      maskPaint: maskPaint,
      thinPaint: thinLinePaint,
      tag: engine.player2 != null ? 'P1' : null,
    );

    // 6. Tasses volantes & gouttes de café
    for (final cup in engine.flyingCups) {
      final cx = cup.x - cameraX;
      final cy = groundY - cup.y;
      canvas.save();
      canvas.translate(cx, cy);
      canvas.rotate(cup.rotation);
      if (cup.isGlass) {
        _drawGlass(canvas, Offset.zero, linePaint, maskPaint, scale: 1.15);
      } else {
        _drawCupWithSaucer(canvas, Offset.zero, linePaint, maskPaint, scale: 1.15);
      }
      canvas.restore();
    }

    for (final drop in engine.droplets) {
      final dx = drop.x - cameraX;
      final dy = groundY - drop.y;
      canvas.drawCircle(
        Offset(dx, dy),
        2.6,
        Paint()..color = Colors.white.withValues(alpha: drop.life.clamp(0.0, 1.0)),
      );
    }

    // 7. Onomatopées ("CASSÉ !", "OUPS !")
    for (final c in engine.callouts) {
      final tx = c.x - cameraX;
      final ty = groundY - c.y;
      final tp = TextPainter(
        text: TextSpan(
          text: c.text,
          style: TextStyle(
            color: Colors.white.withValues(alpha: c.life.clamp(0.0, 1.0)),
            fontSize: 18,
            fontWeight: FontWeight.w900,
            letterSpacing: 1.5,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(tx - tp.width / 2, ty));
    }
  }

  void _drawWindStreaks(
    Canvas canvas,
    Size size,
    Paint thinPaint,
    double t,
    double windForce,
  ) {
    final dir = windForce >= 0 ? 1.0 : -1.0;
    for (int i = 0; i < 6; i++) {
      final y = size.height * (0.22 + i * 0.11);
      final x = ((t * 420 * dir + i * 210) % (size.width + 160)) - 80;
      final path = Path()
        ..moveTo(x, y)
        ..quadraticBezierTo(x + 35 * dir, y - 8, x + 75 * dir, y);
      canvas.drawPath(path, thinPaint);
    }
  }

  void _drawContinuousGround(
    Canvas canvas,
    Size size,
    double groundY,
    double cameraX,
    Paint linePaint,
    Paint maskPaint,
  ) {
    final groundPath = Path();
    groundPath.moveTo(-20, groundY);

    // Table bistrot de départ (comptoir à x = 35)
    final startScreenX = 35 - cameraX;
    if (startScreenX > -160 && startScreenX < size.width + 160) {
      _drawBistroTable(canvas, Offset(startScreenX, groundY), linePaint, maskPaint, customerFacingRight: true);
    }

    // Parcours des obstacles visibles triés par X
    final visibleObs = engine.obstacles.where((o) {
      final sx = o.x - cameraX;
      return sx > -120 && sx < size.width + 120;
    }).toList()
      ..sort((a, b) => a.x.compareTo(b.x));

    for (final obs in visibleObs) {
      final sx = obs.x - cameraX;
      switch (obs.type) {
        case ObstacleType.puddle:
          groundPath.lineTo(sx - obs.width / 2, groundY);
          groundPath.quadraticBezierTo(sx - obs.width * 0.25, groundY - 9, sx, groundY - 2);
          groundPath.quadraticBezierTo(sx + obs.width * 0.25, groundY + 6, sx + obs.width / 2, groundY);
          break;
        case ObstacleType.step:
          groundPath.lineTo(sx - obs.width / 2, groundY);
          groundPath.lineTo(sx - obs.width / 2, groundY - obs.height);
          groundPath.lineTo(sx + obs.width / 2, groundY - obs.height);
          groundPath.lineTo(sx + obs.width / 2, groundY);
          break;
        case ObstacleType.dog:
          groundPath.lineTo(sx - 24, groundY);
          // Petit chien en ligne continue
          groundPath.lineTo(sx - 20, groundY - 20);
          groundPath.quadraticBezierTo(sx - 12, groundY - 26, sx + 8, groundY - 22);
          groundPath.lineTo(sx + 14, groundY - 32); // Tête
          groundPath.quadraticBezierTo(sx + 26, groundY - 30, sx + 22, groundY - 18);
          groundPath.lineTo(sx + 18, groundY);
          break;
        case ObstacleType.bananaPeel:
          groundPath.lineTo(sx - 18, groundY);
          groundPath.quadraticBezierTo(sx, groundY - 18, sx + 18, groundY);
          break;
      }
    }

    // Table bistrot d'arrivée (terrasse clients)
    final finishScreenX = engine.level.trackLength + 85 - cameraX;
    if (finishScreenX > -160 && finishScreenX < size.width + 160) {
      _drawBistroTable(canvas, Offset(finishScreenX, groundY), linePaint, maskPaint, customerFacingRight: false);
      // Drapeau / Arche d'arrivée simple
      final flagX = engine.level.trackLength - cameraX;
      groundPath.lineTo(flagX, groundY);
      groundPath.lineTo(flagX, groundY - 135);
      groundPath.lineTo(flagX + 36, groundY - 120);
      groundPath.lineTo(flagX, groundY - 105);
      groundPath.lineTo(flagX, groundY);
    }

    groundPath.lineTo(size.width + 20, groundY);
    canvas.drawPath(groundPath, linePaint);
  }

  void _drawBistroTable(
    Canvas canvas,
    Offset base,
    Paint linePaint,
    Paint maskPaint, {
    required bool customerFacingRight,
  }) {
    final dir = customerFacingRight ? 1.0 : -1.0;

    // Pied de table
    final tablePath = Path()
      ..moveTo(base.dx, base.dy)
      ..lineTo(base.dx, base.dy - 58)
      ..moveTo(base.dx - 34, base.dy - 58)
      ..lineTo(base.dx + 34, base.dy - 58);
    canvas.drawPath(tablePath, linePaint);

    // Tasse sur la table
    _drawCupWithSaucer(canvas, Offset(base.dx + 6 * dir, base.dy - 62), linePaint, maskPaint, scale: 0.9);

    // Client attablé style La Linea
    final clientX = base.dx - 44 * dir;
    final headCenter = Offset(clientX, base.dy - 92);
    final clientPath = Path()
      ..moveTo(clientX - 12 * dir, base.dy)
      ..lineTo(clientX - 12 * dir, base.dy - 45)
      ..lineTo(clientX + 10 * dir, base.dy - 45)
      ..quadraticBezierTo(clientX + 14 * dir, base.dy - 72, headCenter.dx, headCenter.dy + 14)
      // Nez du client
      ..quadraticBezierTo(
        headCenter.dx + 22 * dir,
        headCenter.dy + 4,
        headCenter.dx + 8 * dir,
        headCenter.dy - 14,
      )
      ..quadraticBezierTo(headCenter.dx - 14 * dir, headCenter.dy - 18, headCenter.dx - 14 * dir, headCenter.dy + 8);

    canvas.drawPath(clientPath, maskPaint);
    canvas.drawPath(clientPath, linePaint);
  }

  void _drawWaiter(
    Canvas canvas, {
    required WaiterState waiter,
    required double screenX,
    required double groundY,
    required double scale,
    required Paint linePaint,
    required Paint maskPaint,
    required Paint thinPaint,
    String? tag,
  }) {
    canvas.save();
    canvas.translate(screenX, groundY - waiter.y);
    canvas.scale(scale, scale);

    final runLean = (waiter.speed / 450).clamp(0.0, 1.0) * 0.16;
    final stride = sin(waiter.stridePhase);
    final strideCos = cos(waiter.stridePhase);
    final bob = waiter.isGrounded ? (stride.abs() * -5.0) : -8.0;

    // Traits de vitesse derrière le serveur
    if (waiter.speed > 180) {
      for (int i = 0; i < 3; i++) {
        final sy = -22.0 - i * 24.0;
        final sx = -42.0 - i * 10.0;
        canvas.drawLine(Offset(sx, sy), Offset(sx - 26, sy), thinPaint);
      }
    }

    canvas.translate(0, bob);
    canvas.rotate(runLean);

    // 1. Jambe arrière
    _drawWaiterLeg(
      canvas,
      hip: const Offset(-4, -46),
      angle: -stride * 0.65,
      handicap: waiter.handicap,
      linePaint: linePaint,
      maskPaint: maskPaint,
    );

    // 2. Jambe avant
    _drawWaiterLeg(
      canvas,
      hip: const Offset(4, -46),
      angle: stride * 0.65,
      handicap: waiter.handicap,
      linePaint: linePaint,
      maskPaint: maskPaint,
    );

    // Trottinette (Niveau 3)
    if (waiter.handicap == WaiterHandicap.scooterWind) {
      _drawScooter(canvas, linePaint, maskPaint);
    }

    // 3. Torse + Tablier + Rubans flottants
    final torsoPath = Path()
      ..moveTo(-13, -44)
      ..quadraticBezierTo(-16, -72, -10, -96)
      ..lineTo(12, -96)
      ..quadraticBezierTo(17, -72, 13, -44)
      ..close();
    canvas.drawPath(torsoPath, maskPaint);
    canvas.drawPath(torsoPath, linePaint);

    // Tablier avec rubans qui flottent dans le dos
    final ribbonWave = sin(waiter.stridePhase * 1.4) * 5;
    final apronPath = Path()
      ..moveTo(-13, -64)
      ..lineTo(14, -64)
      ..lineTo(16, -34)
      ..quadraticBezierTo(0, -30, -14, -34)
      ..close();
    canvas.drawPath(apronPath, maskPaint);
    canvas.drawPath(apronPath, linePaint);

    final ribbonPath = Path()
      ..moveTo(-13, -64)
      ..quadraticBezierTo(-26, -68 + ribbonWave, -34, -60 - ribbonWave * 0.5)
      ..moveTo(-13, -64)
      ..quadraticBezierTo(-24, -56 + ribbonWave, -31, -48);
    canvas.drawPath(ribbonPath, linePaint);

    // Nœud papillon
    final bowtie = Path()
      ..moveTo(6, -93)
      ..lineTo(14, -97)
      ..lineTo(14, -89)
      ..close()
      ..moveTo(14, -93)
      ..lineTo(22, -97)
      ..lineTo(22, -89)
      ..close();
    canvas.drawPath(bowtie, maskPaint);
    canvas.drawPath(bowtie, linePaint);

    // 4. Bras arrière (balancier)
    final backArmAngle = -0.5 + strideCos * 0.45 - waiter.panicLevel * 0.4;
    canvas.save();
    canvas.translate(-6, -90);
    canvas.rotate(backArmAngle);
    final backArm = Path()
      ..moveTo(0, 0)
      ..quadraticBezierTo(-16, 12, -26, 22);
    canvas.drawPath(backArm, linePaint);
    canvas.restore();

    // 5. Tête de profil La Linea (grand nez arrondi, bouche qui crie, 2 mèches)
    _drawLaLineaHead(canvas, waiter, linePaint, maskPaint, thinPaint);

    // 6. Bras avant tenant le plateau
    final trayAnchor = Offset(24, -118 + waiter.panicLevel * -4);
    final frontArm = Path()
      ..moveTo(8, -88)
      ..quadraticBezierTo(24, -92, trayAnchor.dx, trayAnchor.dy + 4);
    canvas.drawPath(frontArm, linePaint);

    // 7. Plateau + Pile dynamique de tasses & verres
    _drawTrayAndCups(canvas, trayAnchor, waiter, linePaint, maskPaint, thinPaint);

    canvas.restore();

    // Tag discret P1/P2 en multijoueur
    if (tag != null) {
      final tp = TextPainter(
        text: TextSpan(
          text: tag,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 13,
            fontWeight: FontWeight.bold,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(screenX - tp.width / 2, groundY - waiter.y - 195 * scale));
    }
  }

  void _drawWaiterLeg(
    Canvas canvas, {
    required Offset hip,
    required double angle,
    required WaiterHandicap handicap,
    required Paint linePaint,
    required Paint maskPaint,
  }) {
    canvas.save();
    canvas.translate(hip.dx, hip.dy);
    canvas.rotate(angle);

    final legPath = Path()
      ..moveTo(0, 0)
      ..quadraticBezierTo(6, 18, 2, 36)
      ..lineTo(14, 38);
    canvas.drawPath(legPath, linePaint);

    // Patins à roulettes (Niveau 2)
    if (handicap == WaiterHandicap.rollerSkates) {
      canvas.drawCircle(const Offset(1, 42), 4.2, maskPaint);
      canvas.drawCircle(const Offset(1, 42), 4.2, linePaint);
      canvas.drawCircle(const Offset(13, 42), 4.2, maskPaint);
      canvas.drawCircle(const Offset(13, 42), 4.2, linePaint);
    }

    canvas.restore();
  }

  void _drawScooter(Canvas canvas, Paint linePaint, Paint maskPaint) {
    final scooter = Path()
      ..moveTo(-22, -6)
      ..lineTo(24, -6)
      ..lineTo(20, -68)
      ..lineTo(28, -70);
    canvas.drawPath(scooter, linePaint);
    canvas.drawCircle(const Offset(-22, -6), 6, maskPaint);
    canvas.drawCircle(const Offset(-22, -6), 6, linePaint);
    canvas.drawCircle(const Offset(24, -6), 6, maskPaint);
    canvas.drawCircle(const Offset(24, -6), 6, linePaint);
  }

  void _drawLaLineaHead(
    Canvas canvas,
    WaiterState waiter,
    Paint linePaint,
    Paint maskPaint,
    Paint thinPaint,
  ) {
    // Profil classique La Linea : crâne rond, 2 mèches derrière, grand nez bulbeux, bouche ouverte
    final shout = (0.25 + waiter.panicLevel * 0.75).clamp(0.2, 1.0);
    final mouthOpen = 6.0 + shout * 10.0;

    final headPath = Path()
      ..moveTo(-6, -96) // Cou arrière
      ..lineTo(-10, -112)
      // 2 mèches de cheveux
      ..lineTo(-18, -118)
      ..lineTo(-11, -121)
      ..lineTo(-17, -127)
      ..lineTo(-8, -128)
      // Sommet du crâne
      ..quadraticBezierTo(6, -140, 18, -126)
      // Grand nez bulbeux
      ..quadraticBezierTo(38, -124, 36, -114)
      ..quadraticBezierTo(33, -108, 18, -110)
      // Lèvre supérieure -> bouche ouverte criant
      ..lineTo(24, -106)
      ..quadraticBezierTo(12, -106 + mouthOpen * 0.5, 22, -104 + mouthOpen)
      // Menton -> cou avant
      ..quadraticBezierTo(14, -95, 8, -96)
      ..close();

    canvas.drawPath(headPath, maskPaint);
    canvas.drawPath(headPath, linePaint);

    // Œil & sourcil expressif
    final eyeY = -123.0;
    canvas.drawCircle(Offset(11, eyeY), 2.1, Paint()..color = Colors.white);
    canvas.drawLine(
      Offset(5, eyeY - 5 - waiter.panicLevel * 3),
      Offset(15, eyeY - 7 + waiter.panicLevel * 3),
      linePaint,
    );

    // Gouttes de sueur si panique
    if (waiter.panicLevel > 0.5) {
      for (int i = 0; i < 3; i++) {
        final sx = -22.0 - i * 8.0;
        final sy = -126.0 - (i % 2) * 8.0;
        canvas.drawOval(
          Rect.fromCenter(center: Offset(sx, sy), width: 4.5, height: 7),
          thinPaint,
        );
      }
    }
  }

  void _drawTrayAndCups(
    Canvas canvas,
    Offset anchor,
    WaiterState waiter,
    Paint linePaint,
    Paint maskPaint,
    Paint thinPaint,
  ) {
    canvas.save();
    canvas.translate(anchor.dx, anchor.dy);
    canvas.rotate(waiter.trayAngle);

    // Plateau ovale
    final trayRect = Rect.fromCenter(center: Offset.zero, width: 64, height: 8);
    canvas.drawOval(trayRect, maskPaint);
    canvas.drawOval(trayRect, linePaint);

    // Nombre visuel de tasses empilées (1 à 4 selon le reste)
    final visibleStack = waiter.cupsRemaining <= 0
        ? 0
        : (1 + (waiter.cupsRemaining / 6).floor()).clamp(1, 4);

    for (int i = 0; i < visibleStack; i++) {
      final sway = sin(waiter.trayAngle) * (i * 5.5);
      final cupPos = Offset(-12 + i * 5.0 + sway, -6.0 - i * 14.0);
      if (i == visibleStack - 1 && visibleStack >= 2) {
        _drawGlass(canvas, Offset(14 + sway, -8), linePaint, maskPaint, scale: 0.95);
      }
      _drawCupWithSaucer(canvas, cupPos, linePaint, maskPaint, scale: 0.9);
    }

    // Vapeur ondulante au-dessus des tasses
    if (visibleStack > 0) {
      for (int s = 0; s < 2; s++) {
        final sx = -8.0 + s * 16.0;
        final sy = -14.0 - visibleStack * 14.0;
        final wave = sin(engine.elapsedTime * 5 + s) * 3.5;
        final steam = Path()
          ..moveTo(sx, sy)
          ..quadraticBezierTo(sx + wave, sy - 9, sx - wave, sy - 18);
        canvas.drawPath(steam, thinPaint);
      }
    }

    canvas.restore();
  }

  void _drawCupWithSaucer(
    Canvas canvas,
    Offset pos,
    Paint linePaint,
    Paint maskPaint, {
    double scale = 1.0,
  }) {
    canvas.save();
    canvas.translate(pos.dx, pos.dy);
    canvas.scale(scale, scale);

    // Soucoupe
    canvas.drawLine(const Offset(-11, 2), const Offset(11, 2), linePaint);

    // Tasse + anse
    final cup = Path()
      ..moveTo(-8, -11)
      ..lineTo(8, -11)
      ..quadraticBezierTo(7, 2, 0, 2)
      ..quadraticBezierTo(-7, 2, -8, -11)
      ..close();
    canvas.drawPath(cup, maskPaint);
    canvas.drawPath(cup, linePaint);

    final handle = Path()
      ..moveTo(8, -9)
      ..quadraticBezierTo(14, -9, 13, -4)
      ..quadraticBezierTo(12, 0, 7, -1);
    canvas.drawPath(handle, linePaint);

    canvas.restore();
  }

  void _drawGlass(
    Canvas canvas,
    Offset pos,
    Paint linePaint,
    Paint maskPaint, {
    double scale = 1.0,
  }) {
    canvas.save();
    canvas.translate(pos.dx, pos.dy);
    canvas.scale(scale, scale);

    final glass = Path()
      ..moveTo(-6, -18)
      ..lineTo(6, -18)
      ..lineTo(4, 2)
      ..lineTo(-4, 2)
      ..close();
    canvas.drawPath(glass, maskPaint);
    canvas.drawPath(glass, linePaint);

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant LaLineaPainter oldDelegate) => true;
}
