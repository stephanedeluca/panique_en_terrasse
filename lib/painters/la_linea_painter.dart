import 'dart:math';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import '../engine/game_engine.dart';
import '../models/game_models.dart';
import '../services/sprite_bank.dart';

/// Rendu 100% vectoriel inspiré d'Osvaldo Cavandoli ("La Linea") :
/// - Fond uni saturé (bleu cobalt #003B9E par défaut)
/// - Trait blanc pur continu avec masquage systématique de la couleur de fond
/// - Personnages agrandis pour le mode paysage, sans main ni crayon
class LaLineaPainter extends CustomPainter {
  final GameEngine engine;
  final bool hasBeret;

  LaLineaPainter({required this.engine, this.hasBeret = false});

  @override
  void paint(Canvas canvas, Size size) {
    final bgColor = engine.level.backgroundColor;

    // 1. Fond uni plat style La Linea (+ éclairs ponctuels au Niveau 5 nocturne)
    final bgPaint = Paint()..color = bgColor;
    canvas.drawRect(Offset.zero & size, bgPaint);
    if (engine.level.index == 5 && sin(engine.elapsedTime * 1.9) > 0.965) {
      canvas.drawRect(
        Offset.zero & size,
        Paint()..color = Colors.white.withOpacity(0.16),
      );
    }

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
      ..color = Colors.white.withOpacity(0.85)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final baseGroundY = size.height * 0.80;
    // Caméra horizontale + suivi vertical doux selon le relief du terrain
    final cameraX = engine.player1.x - size.width * 0.28;
    final cameraY = engine.level.terrain.heightAt(engine.player1.x) * 0.65;
    double screenY(double worldY) => baseGroundY + cameraY - worldY;

    // 2. Lignes de vent (si niveau venteux)
    if (engine.windForce.abs() > 0.05) {
      _drawWindStreaks(
          canvas, size, thinLinePaint, engine.elapsedTime, engine.windForce);
    }

    // 3. Ligne de sol continue (rampes, escaliers, paliers) + obstacles + tables bistrot
    _drawContinuousGround(
        canvas, size, baseGroundY, cameraX, cameraY, linePaint, maskPaint);

    // 4. Joueur 2 (Bot IA / Rival : même animation Sprite Sheet que P1, teinte cyan pour le distinguer)
    if (engine.player2 != null) {
      final p2ScreenX = engine.player2!.x - cameraX;
      if (p2ScreenX > -220 && p2ScreenX < size.width + 220) {
        if (SpriteBank.instance.isLoaded) {
          _drawSpriteSheetWaiter1(
            canvas,
            waiter: engine.player2!,
            screenX: p2ScreenX,
            groundY: screenY(0) - 6,
            scale: 0.36,
            tag: 'ADVERSAIRE',
            lineColor: const Color(0xFF80E5FF).withOpacity(0.85),
          );
        } else {
          _drawWaiter(
            canvas,
            waiter: engine.player2!,
            screenX: p2ScreenX,
            groundY: screenY(0) - 8,
            scale: 1.08,
            linePaint: linePaint..color = Colors.white.withOpacity(0.82),
            maskPaint: maskPaint,
            thinPaint: thinLinePaint,
            tag: 'ADVERSAIRE',
          );
          linePaint.color = Colors.white;
        }
      }
    }

    // 5. Joueur 1 (héros en grand format zoomé comme sur l'image de référence)
    final p1ScreenX = engine.player1.x - cameraX;
    if (SpriteBank.instance.isLoaded) {
      _drawSpriteSheetWaiter1(
        canvas,
        waiter: engine.player1,
        screenX: p1ScreenX,
        groundY: screenY(0),
        scale: 0.40,
        tag: engine.player2 != null ? 'TOI' : null,
      );
    } else {
      _drawWaiter(
        canvas,
        waiter: engine.player1,
        screenX: p1ScreenX,
        groundY: screenY(0),
        scale: 1.24,
        linePaint: linePaint,
        maskPaint: maskPaint,
        thinPaint: thinLinePaint,
        tag: engine.player2 != null ? 'TOI' : null,
      );
    }

    // 6. Objets qui tombent du plateau (modèles identiques à ceux sur le plateau) & gouttes de café
    if (hasBeret) {
      _drawWaiterBeret(
        canvas,
        Offset(p1ScreenX + 2, screenY(engine.player1.y) - 134),
        linePaint,
        maskPaint,
      );
    }
    for (final b in engine.thrownBananas) {
      final bx = b.x - cameraX;
      final by = screenY(b.y);
      // Traînée discrète montrant d'où vient la banane
      final trailPaint = Paint()
        ..color = const Color(0xFFFFD600).withOpacity(0.45)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0
        ..strokeCap = StrokeCap.round;
      final prevP = (b.progress - 0.14).clamp(0.0, 1.0);
      final prevX = b.startX + (b.targetX - b.startX) * prevP - cameraX;
      final prevY = screenY(
        b.startY + (b.targetY - b.startY) * prevP + 4 * b.arcHeight * prevP * (1 - prevP),
      );
      canvas.drawLine(Offset(prevX, prevY), Offset(bx, by), trailPaint);

      canvas.save();
      canvas.translate(bx, by);
      canvas.rotate(b.progress * 12.0);
      _drawBananaPeel(canvas, const Offset(0, 8), linePaint);
      canvas.restore();
    }

    for (final cup in engine.flyingCups) {
      final cx = cup.x - cameraX;
      final cy = screenY(cup.y);
      canvas.save();
      canvas.translate(cx, cy);
      canvas.rotate(cup.rotation);
        if (SpriteBank.instance.isLoaded) {
        canvas.scale(0.42, 0.42);
        final itemLinePaint = Paint()
          ..color = Colors.white
          ..style = PaintingStyle.stroke
          ..strokeWidth = 7.2
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round;
        _drawTrayItemByKind(
          canvas,
          cup.kind,
          const Offset(0, 26),
          relLiquid: cup.rotation.clamp(-0.6, 0.6),
          maskPaint: maskPaint,
          linePaint: itemLinePaint,
        );
      } else if (cup.isGlass) {
        _drawGlass(canvas, Offset.zero, linePaint, maskPaint, scale: 1.15);
      } else {
        _drawCupWithSaucer(canvas, Offset.zero, linePaint, maskPaint,
            scale: 1.15);
      }
      canvas.restore();
    }

    for (final drop in engine.droplets) {
      final dx = drop.x - cameraX;
      final dy = screenY(drop.y);
      canvas.drawCircle(
        Offset(dx, dy),
        2.6,
        Paint()..color = Colors.white.withOpacity(drop.life.clamp(0.0, 1.0)),
      );
    }

    // 7. Onomatopées ("CASSÉ !", "OUPS !")
    for (final c in engine.callouts) {
      final tx = c.x - cameraX;
      final ty = screenY(c.y);
      final tp = TextPainter(
        text: TextSpan(
          text: c.text,
          style: TextStyle(
            color: Colors.white.withOpacity(c.life.clamp(0.0, 1.0)),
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
    final windPaint = Paint()
      ..color = Colors.white.withOpacity(0.35)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round;
    for (int i = 0; i < 4; i++) {
      final y = size.height * (0.24 + i * 0.14);
      final x = ((t * 360 * dir + i * 260) % (size.width + 220)) - 110;
      final path = Path()
        ..moveTo(x, y)
        ..cubicTo(
          x + 30 * dir,
          y - 6,
          x + 65 * dir,
          y + 6,
          x + 95 * dir,
          y - 2,
        )
        ..quadraticBezierTo(
          x + 108 * dir,
          y - 10,
          x + 98 * dir,
          y - 14,
        );
      canvas.drawPath(path, windPaint);
    }
  }

  void _drawContinuousGround(
    Canvas canvas,
    Size size,
    double baseGroundY,
    double cameraX,
    double cameraY,
    Paint linePaint,
    Paint maskPaint,
  ) {
    double sy(double worldY) => baseGroundY + cameraY - worldY;
    final terrain = engine.level.terrain;
    final groundPath = Path();
    final minWorldX = cameraX - 40;
    final maxWorldX = cameraX + size.width + 40;
    groundPath.moveTo(-40, sy(terrain.heightAt(minWorldX)));

    // Table bistrot de départ (comptoir à x = 35) — atténuée en arrière-plan, complète
    final cafeBgPaint = Paint()
      ..filterQuality = FilterQuality.high
      ..color = Colors.white.withOpacity(0.48);

    final startScreenX = 35 - cameraX;
    final startGroundY = sy(terrain.heightAt(35));
    if (startScreenX > -220 && startScreenX < size.width + 220) {
      if (SpriteBank.instance.isLoaded) {
        final img = SpriteBank.instance.leftCafe;
        const s = 0.175;
        canvas.save();
        canvas.translate(startScreenX - img.width * s * 0.5, startGroundY);
        canvas.scale(s, s);
        canvas.drawImage(img, Offset(0, -img.height.toDouble()), cafeBgPaint);
        canvas.restore();
      } else {
        _drawBistroTable(
            canvas, Offset(startScreenX, startGroundY), linePaint, maskPaint,
            customerFacingRight: true);
      }
    }

    // Parcours du relief (paliers, rampes, escaliers) + obstacles posés sur le sol
    final visibleObs = engine.obstacles.where((o) {
      final sx = o.x - cameraX;
      return sx > -120 && sx < size.width + 120;
    }).toList()
      ..sort((a, b) => a.x.compareTo(b.x));

    int obsCursor = 0;
    void emitObstacle(Obstacle obs) {
      final sx = obs.x - cameraX;
      final gy = sy(terrain.heightAt(obs.x));
      switch (obs.type) {
        case ObstacleType.puddle:
          groundPath.lineTo(sx - obs.width / 2, gy);
          groundPath.quadraticBezierTo(
              sx - obs.width * 0.25, gy - 9, sx, gy - 2);
          groundPath.quadraticBezierTo(
              sx + obs.width * 0.25, gy + 6, sx + obs.width / 2, gy);
          break;
        case ObstacleType.dog:
          groundPath.lineTo(sx - 24, gy);
          groundPath.lineTo(sx - 20, gy - 20);
          groundPath.quadraticBezierTo(sx - 12, gy - 26, sx + 8, gy - 22);
          groundPath.lineTo(sx + 14, gy - 32);
          groundPath.quadraticBezierTo(sx + 26, gy - 30, sx + 22, gy - 18);
          groundPath.lineTo(sx + 18, gy);
          break;
        case ObstacleType.pigeon:
          // Le pigeon est dessiné indépendamment de la ligne de sol (au sol ou en vol)
          break;
        case ObstacleType.bananaPeel:
        case ObstacleType.awningBounce:
        case ObstacleType.speedStrip:
          // Dessinés séparément sur le sol
          break;
        case ObstacleType.gap:
          groundPath.lineTo(sx - obs.width / 2, gy);
          groundPath.lineTo(sx - obs.width / 2, gy + 70);
          groundPath.moveTo(sx + obs.width / 2, gy + 70);
          groundPath.lineTo(sx + obs.width / 2, gy);
          break;
      }
    }

    for (final seg in terrain.segments) {
      if (seg.endX < minWorldX || seg.startX > maxWorldX) continue;
      if (seg.kind == TerrainSegmentKind.stairs && seg.steps > 1) {
        final stepW = (seg.endX - seg.startX) / seg.steps;
        final stepH = (seg.endY - seg.startY) / seg.steps;
        groundPath.lineTo(seg.startX - cameraX, sy(seg.startY));
        for (int s = 1; s <= seg.steps; s++) {
          final stepX = seg.startX + (s - 1) * stepW - cameraX;
          final nextX = seg.startX + s * stepW - cameraX;
          final stepY = sy(seg.startY + s * stepH);
          groundPath.lineTo(stepX, stepY);
          groundPath.lineTo(nextX, stepY);
        }
      } else {
        groundPath.lineTo(seg.startX - cameraX, sy(seg.startY));
        while (obsCursor < visibleObs.length && visibleObs[obsCursor].x <= seg.endX) {
          emitObstacle(visibleObs[obsCursor]);
          obsCursor++;
        }
        groundPath.lineTo(seg.endX - cameraX, sy(seg.endY));
      }
    }

    // Tables de terrasse intermédiaires en profondeur : alignées SUR la ligne du sol (gy), complètes et variées
    final depthTablePaint = Paint()
      ..filterQuality = FilterQuality.high
      ..color = Colors.white.withOpacity(0.36);

    for (int i = 0; i < engine.passingTableXs.length; i++) {
      final tx = engine.passingTableXs[i];
      final sx = tx - cameraX;
      if (sx > -220 && sx < size.width + 220 && SpriteBank.instance.isLoaded) {
        final gy = sy(terrain.heightAt(tx));
        final variety = i % 3;
        final img = variety == 0
            ? SpriteBank.instance.leftCafe
            : (variety == 1
                ? SpriteBank.instance.parasolCafe
                : SpriteBank.instance.rightCafe);
        const s = 0.115;
        canvas.save();
        canvas.translate(sx - img.width * s * 0.5, gy);
        canvas.scale(s, s);
        canvas.drawImage(img, Offset(0, -img.height.toDouble()), depthTablePaint);
        canvas.restore();
      }
    }

    // Table & client à livrer à l'arrivée : blanc pur (comme le sol, pas atténué !)
    final finishX = engine.level.trackLength + 85;
    final finishScreenX = finishX - cameraX;
    final finishGroundY = sy(terrain.heightAt(finishX));
    if (finishScreenX > -220 && finishScreenX < size.width + 220) {
      if (SpriteBank.instance.isLoaded) {
        final img = SpriteBank.instance.rightCafe;
        const s = 0.175;
        canvas.save();
        canvas.translate(finishScreenX - img.width * s * 0.35, finishGroundY);
        canvas.scale(s, s);
        canvas.drawImage(
          img,
          Offset(0, -img.height.toDouble()),
          Paint()..filterQuality = FilterQuality.high,
        );
        canvas.restore();
      } else {
        _drawBistroTable(
            canvas, Offset(finishScreenX, finishGroundY), linePaint, maskPaint,
            customerFacingRight: false);
      }
    }

    groundPath.lineTo(size.width + 40, sy(terrain.heightAt(maxWorldX)));
    canvas.drawPath(groundPath, linePaint);

    // Pigeons, Peaux de banane, Auvents rebondissants, Tapis turbo & Bonus
    for (final obs in visibleObs) {
      final sx = obs.x - cameraX;
      if (obs.type == ObstacleType.pigeon) {
        final py = sy(terrain.heightAt(obs.x) + obs.dynamicY);
        _drawPigeon(canvas, Offset(sx, py), obs, linePaint, maskPaint);
      } else if (obs.type == ObstacleType.bananaPeel && !obs.triggered) {
        final by = sy(terrain.heightAt(obs.x));
        _drawBananaPeel(canvas, Offset(sx, by), linePaint);
      } else if (obs.type == ObstacleType.awningBounce) {
        final ay = sy(terrain.heightAt(obs.x));
        _drawAwningBounce(canvas, Offset(sx, ay), linePaint, maskPaint, obs.triggered);
      } else if (obs.type == ObstacleType.speedStrip) {
        final ty = sy(terrain.heightAt(obs.x));
        _drawSpeedStrip(canvas, Offset(sx, ty));
      }
    }

    for (final b in engine.bonuses) {
      if (b.collected) continue;
      final bx = b.x - cameraX;
      if (bx > -80 && bx < size.width + 80) {
        final bob = sin(engine.elapsedTime * 5.0 + b.x * 0.03) * 5.0;
        final by = sy(terrain.heightAt(b.x) + b.yOffset) + bob;
        _drawBonusItem(canvas, Offset(bx, by), b.type, linePaint, maskPaint);
      }
    }
  }

  void _drawAwningBounce(
    Canvas canvas,
    Offset pos,
    Paint linePaint,
    Paint maskPaint,
    bool triggered,
  ) {
    final bounceOffset = triggered ? 4.0 : 0.0;
    final topY = pos.dy - 22 + bounceOffset;
    final awning = Path()
      ..moveTo(pos.dx - 44, pos.dy - 2)
      ..quadraticBezierTo(pos.dx, topY - 12, pos.dx + 44, pos.dy - 2)
      ..close();
    canvas.drawPath(awning, Paint()..color = const Color(0xFFFF6B35));
    canvas.drawPath(awning, linePaint);
    // Rayures blanches sur l'auvent
    for (final dx in [-22.0, 0.0, 22.0]) {
      canvas.drawLine(
        Offset(pos.dx + dx, pos.dy - 3),
        Offset(pos.dx + dx * 0.75, topY + 2),
        linePaint,
      );
    }
  }

  void _drawSpeedStrip(Canvas canvas, Offset pos) {
    final chevronPaint = Paint()
      ..color = const Color(0xFF00F5D4)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final phase = (engine.elapsedTime * 6.0) % 1.0;
    for (int i = -2; i <= 2; i++) {
      final cx = pos.dx + i * 20 + phase * 10;
      final cy = pos.dy - 10;
      final p = Path()
        ..moveTo(cx - 7, cy - 6)
        ..lineTo(cx + 3, cy)
        ..lineTo(cx - 7, cy + 6);
      canvas.drawPath(p, chevronPaint);
    }
  }

  void _drawBonusItem(
    Canvas canvas,
    Offset pos,
    BonusType type,
    Paint linePaint,
    Paint maskPaint,
  ) {
    final goldPaint = Paint()..color = const Color(0xFFFFD600);
    final haloPaint = Paint()
      ..color = const Color(0xFFFFD600).withOpacity(0.28)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2;
    canvas.drawCircle(pos, 22, haloPaint);

    switch (type) {
      case BonusType.tipCoin:
        canvas.drawCircle(pos, 15, goldPaint);
        canvas.drawCircle(pos, 15, linePaint);
        final tp = TextPainter(
          text: const TextSpan(
            text: '€',
            style: TextStyle(
              color: Color(0xFF003285),
              fontSize: 16,
              fontWeight: FontWeight.w900,
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        tp.paint(canvas, Offset(pos.dx - tp.width / 2, pos.dy - tp.height / 2));
        break;
      case BonusType.espressoTurbo:
        final cup = Path()
          ..moveTo(pos.dx - 11, pos.dy - 4)
          ..lineTo(pos.dx + 11, pos.dy - 4)
          ..quadraticBezierTo(pos.dx + 9, pos.dy + 12, pos.dx, pos.dy + 12)
          ..quadraticBezierTo(pos.dx - 9, pos.dy + 12, pos.dx - 11, pos.dy - 4)
          ..close();
        canvas.drawPath(cup, Paint()..color = const Color(0xFFFF9F1C));
        canvas.drawPath(cup, linePaint);
        // Éclair turbo au-dessus
        final bolt = Path()
          ..moveTo(pos.dx + 2, pos.dy - 19)
          ..lineTo(pos.dx - 4, pos.dy - 11)
          ..lineTo(pos.dx + 1, pos.dy - 11)
          ..lineTo(pos.dx - 3, pos.dy - 5);
        canvas.drawPath(bolt, Paint()
          ..color = const Color(0xFFFFD600)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.6
          ..strokeCap = StrokeCap.round);
        break;
      case BonusType.clocheShield:
        final dome = Path()
          ..moveTo(pos.dx - 16, pos.dy + 8)
          ..arcToPoint(Offset(pos.dx + 16, pos.dy + 8),
              radius: const Radius.circular(16))
          ..close();
        canvas.drawPath(dome, Paint()..color = const Color(0xFF90E0EF));
        canvas.drawPath(dome, linePaint);
        canvas.drawCircle(Offset(pos.dx, pos.dy - 11), 3.5, linePaint);
        break;
      case BonusType.trayMagnet:
        final mag = Path()
          ..moveTo(pos.dx - 10, pos.dy + 10)
          ..lineTo(pos.dx - 10, pos.dy - 4)
          ..arcToPoint(Offset(pos.dx + 10, pos.dy - 4),
              radius: const Radius.circular(10))
          ..lineTo(pos.dx + 10, pos.dy + 10);
        canvas.drawPath(
          mag,
          Paint()
            ..color = const Color(0xFFFF4D6D)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 6.0
            ..strokeCap = StrokeCap.round,
        );
        canvas.drawPath(mag, linePaint);
        break;
      case BonusType.spareCup:
        canvas.drawCircle(pos, 15, Paint()..color = const Color(0xFF06D6A0));
        canvas.drawCircle(pos, 15, linePaint);
        canvas.drawLine(Offset(pos.dx - 7, pos.dy), Offset(pos.dx + 7, pos.dy), linePaint);
        canvas.drawLine(Offset(pos.dx, pos.dy - 7), Offset(pos.dx, pos.dy + 7), linePaint);
        break;
    }
  }

  void _drawWaiterBeret(Canvas canvas, Offset pos, Paint linePaint, Paint maskPaint) {
    final beret = Path()
      ..moveTo(pos.dx - 20, pos.dy + 4)
      ..quadraticBezierTo(pos.dx - 24, pos.dy - 14, pos.dx + 2, pos.dy - 14)
      ..quadraticBezierTo(pos.dx + 22, pos.dy - 12, pos.dx + 16, pos.dy + 4)
      ..close();
    canvas.drawPath(beret, maskPaint);
    canvas.drawPath(beret, linePaint);
    canvas.drawLine(
      Offset(pos.dx, pos.dy - 14),
      Offset(pos.dx + 2, pos.dy - 20),
      linePaint,
    );
  }

  void _drawBananaPeel(Canvas canvas, Offset pos, Paint linePaint) {
    final bananaFill = Paint()
      ..color = const Color(0xFFFFD600)
      ..style = PaintingStyle.fill;
    final peel = Path()
      ..moveTo(pos.dx - 20, pos.dy - 2)
      ..quadraticBezierTo(pos.dx - 6, pos.dy - 22, pos.dx, pos.dy - 14)
      ..quadraticBezierTo(pos.dx + 8, pos.dy - 22, pos.dx + 20, pos.dy - 2)
      ..quadraticBezierTo(pos.dx, pos.dy - 8, pos.dx - 20, pos.dy - 2)
      ..close();
    canvas.drawPath(peel, bananaFill);
    canvas.drawPath(peel, linePaint);
  }

  void _drawBgParasolTable(Canvas canvas, Offset base, Paint paint) {
    // Table bistrot avec parasol posée sur le sol
    final p = Path()
      ..moveTo(base.dx - 14, base.dy)
      ..lineTo(base.dx + 14, base.dy)
      ..moveTo(base.dx, base.dy)
      ..lineTo(base.dx, base.dy - 110)
      ..moveTo(base.dx - 24, base.dy - 36)
      ..lineTo(base.dx + 24, base.dy - 36)
      // Parasol ouvert
      ..moveTo(base.dx - 46, base.dy - 92)
      ..quadraticBezierTo(base.dx, base.dy - 122, base.dx + 46, base.dy - 92)
      ..lineTo(base.dx - 46, base.dy - 92);
    canvas.drawPath(p, paint);
  }

  void _drawBgCoupleTable(
    Canvas canvas,
    Offset base,
    Paint paint, {
    double scale = 1.0,
  }) {
    canvas.save();
    canvas.translate(base.dx, base.dy);
    canvas.scale(scale, scale);
    final p = Path()
      // Table bistrot centrale
      ..moveTo(-12, 0)
      ..lineTo(12, 0)
      ..moveTo(0, 0)
      ..lineTo(0, -36)
      ..moveTo(-24, -36)
      ..lineTo(24, -36)
      // Tasse et verre sur la table
      ..moveTo(-11, -36)
      ..lineTo(-11, -43)
      ..lineTo(-4, -43)
      ..lineTo(-4, -36)
      ..moveTo(5, -36)
      ..lineTo(6, -47)
      ..lineTo(11, -47)
      ..lineTo(12, -36)
      // Client gauche complet (chaise + personnage assis face à droite)
      ..moveTo(-42, 0)
      ..lineTo(-42, -52)
      ..quadraticBezierTo(-34, -56, -32, -24)
      ..lineTo(-32, 0)
      ..moveTo(-36, -24)
      ..lineTo(-22, -24)
      ..lineTo(-20, 0)
      // Buste + tête profil gauche
      ..moveTo(-34, -24)
      ..quadraticBezierTo(-36, -54, -28, -58)
      ..quadraticBezierTo(-24, -74, -33, -76)
      ..quadraticBezierTo(-42, -75, -39, -56)
      // Nez + bras vers la table
      ..moveTo(-25, -67)
      ..lineTo(-20, -65)
      ..lineTo(-24, -62)
      ..moveTo(-29, -48)
      ..quadraticBezierTo(-18, -46, -13, -40)
      // Client droit complet (chaise + personnage assis face à gauche)
      ..moveTo(42, 0)
      ..lineTo(42, -52)
      ..quadraticBezierTo(34, -56, 32, -24)
      ..lineTo(32, 0)
      ..moveTo(36, -24)
      ..lineTo(22, -24)
      ..lineTo(20, 0)
      ..moveTo(34, -24)
      ..quadraticBezierTo(36, -54, 28, -58)
      ..quadraticBezierTo(24, -74, 33, -76)
      ..quadraticBezierTo(42, -75, 39, -56)
      ..moveTo(25, -67)
      ..lineTo(20, -65)
      ..lineTo(24, -62)
      ..moveTo(29, -48)
      ..quadraticBezierTo(18, -46, 13, -40);
    canvas.drawPath(p, paint);
    canvas.restore();
  }

  void _drawBgSingleClientTable(Canvas canvas, Offset base, Paint paint) {
    // Table bistrot avec un seul client complet à droite lisant/buvant son café
    final p = Path()
      ..moveTo(base.dx - 10, base.dy)
      ..lineTo(base.dx + 10, base.dy)
      ..moveTo(base.dx, base.dy)
      ..lineTo(base.dx, base.dy - 36)
      ..moveTo(base.dx - 22, base.dy - 36)
      ..lineTo(base.dx + 20, base.dy - 36)
      // Chaise vide à gauche
      ..moveTo(base.dx - 34, base.dy)
      ..lineTo(base.dx - 34, base.dy - 46)
      ..quadraticBezierTo(base.dx - 26, base.dy - 50, base.dx - 24, base.dy - 22)
      ..lineTo(base.dx - 24, base.dy)
      // Tasse fumante sur la table
      ..moveTo(base.dx - 4, base.dy - 36)
      ..lineTo(base.dx - 4, base.dy - 43)
      ..lineTo(base.dx + 3, base.dy - 43)
      ..lineTo(base.dx + 3, base.dy - 36)
      // Client complet à droite
      ..moveTo(base.dx + 38, base.dy)
      ..lineTo(base.dx + 38, base.dy - 52)
      ..quadraticBezierTo(base.dx + 30, base.dy - 56, base.dx + 28, base.dy - 24)
      ..lineTo(base.dx + 28, base.dy)
      ..moveTo(base.dx + 32, base.dy - 24)
      ..lineTo(base.dx + 18, base.dy - 24)
      ..lineTo(base.dx + 16, base.dy)
      ..moveTo(base.dx + 30, base.dy - 24)
      ..quadraticBezierTo(base.dx + 32, base.dy - 54, base.dx + 24, base.dy - 58)
      ..quadraticBezierTo(base.dx + 20, base.dy - 74, base.dx + 29, base.dy - 76)
      ..quadraticBezierTo(base.dx + 38, base.dy - 75, base.dx + 35, base.dy - 56)
      ..moveTo(base.dx + 21, base.dy - 67)
      ..lineTo(base.dx + 16, base.dy - 65)
      ..lineTo(base.dx + 20, base.dy - 62)
      ..moveTo(base.dx + 25, base.dy - 48)
      ..quadraticBezierTo(base.dx + 14, base.dy - 46, base.dx + 9, base.dy - 40);
    canvas.drawPath(p, paint);
  }

  void _drawBgEmptyBistroTable(Canvas canvas, Offset base, Paint paint) {
    // Petite table + 2 chaises courbées + bouteille posée sur le sol
    final p = Path()
      ..moveTo(base.dx, base.dy)
      ..lineTo(base.dx, base.dy - 36)
      ..moveTo(base.dx - 22, base.dy - 36)
      ..lineTo(base.dx + 22, base.dy - 36)
      // Chaise gauche
      ..moveTo(base.dx - 34, base.dy)
      ..lineTo(base.dx - 34, base.dy - 46)
      ..quadraticBezierTo(base.dx - 26, base.dy - 50, base.dx - 24, base.dy - 22)
      ..lineTo(base.dx - 24, base.dy)
      // Chaise droite
      ..moveTo(base.dx + 34, base.dy)
      ..lineTo(base.dx + 34, base.dy - 46)
      ..quadraticBezierTo(base.dx + 26, base.dy - 50, base.dx + 24, base.dy - 22)
      ..lineTo(base.dx + 24, base.dy)
      // Petite bouteille sur la table
      ..moveTo(base.dx - 3, base.dy - 36)
      ..lineTo(base.dx - 3, base.dy - 50)
      ..lineTo(base.dx + 3, base.dy - 50)
      ..lineTo(base.dx + 3, base.dy - 36);
    canvas.drawPath(p, paint);
  }

  void _drawPigeon(
    Canvas canvas,
    Offset pos,
    Obstacle obs,
    Paint linePaint,
    Paint maskPaint,
  ) {
    final isAirborne = obs.dynamicY > 4 || obs.pigeonBehavior == PigeonBehavior.flying;
    final wingFlap = sin(obs.wingPhase) * 14.0;

    canvas.save();
    canvas.translate(pos.dx, pos.dy);

    // Pattes si au sol
    if (!isAirborne) {
      canvas.drawLine(const Offset(-4, -2), const Offset(-6, 0), linePaint);
      canvas.drawLine(const Offset(4, -2), const Offset(2, 0), linePaint);
    }

    // Corps du pigeon tourné vers la gauche (face au serveur)
    final body = Path()
      ..moveTo(-14, -14)
      ..quadraticBezierTo(-16, -24, -8, -24) // Tête
      ..quadraticBezierTo(-2, -24, 2, -16) // Cou
      ..quadraticBezierTo(16, -18, 22, -10) // Dos & queue
      ..lineTo(14, -4)
      ..quadraticBezierTo(0, -2, -12, -8)
      ..close();
    canvas.drawPath(body, maskPaint);
    canvas.drawPath(body, linePaint);

    // Bec pointu + œil
    final beak = Path()
      ..moveTo(-15, -20)
      ..lineTo(-22, -18)
      ..lineTo(-15, -16);
    canvas.drawPath(beak, linePaint);
    canvas.drawCircle(const Offset(-11, -20), 1.6, Paint()..color = Colors.white);

    // Ailes qui battent en vol / décollage / atterrissage
    if (isAirborne) {
      final wing = Path()
        ..moveTo(0, -14)
        ..quadraticBezierTo(10, -28 + wingFlap, 20, -22 + wingFlap * 1.2)
        ..quadraticBezierTo(12, -12, 4, -12);
      canvas.drawPath(wing, maskPaint);
      canvas.drawPath(wing, linePaint);
    }

    canvas.restore();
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
    _drawCupWithSaucer(
        canvas, Offset(base.dx + 6 * dir, base.dy - 62), linePaint, maskPaint,
        scale: 0.9);

    // Client attablé style La Linea
    final clientX = base.dx - 44 * dir;
    final headCenter = Offset(clientX, base.dy - 92);
    final clientPath = Path()
      ..moveTo(clientX - 12 * dir, base.dy)
      ..lineTo(clientX - 12 * dir, base.dy - 45)
      ..lineTo(clientX + 10 * dir, base.dy - 45)
      ..quadraticBezierTo(
          clientX + 14 * dir, base.dy - 72, headCenter.dx, headCenter.dy + 14)
      // Nez du client
      ..quadraticBezierTo(
        headCenter.dx + 22 * dir,
        headCenter.dy + 4,
        headCenter.dx + 8 * dir,
        headCenter.dy - 14,
      )
      ..quadraticBezierTo(headCenter.dx - 14 * dir, headCenter.dy - 18,
          headCenter.dx - 14 * dir, headCenter.dy + 8);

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
    _drawTrayAndCups(
        canvas, trayAnchor, waiter, linePaint, maskPaint, thinPaint);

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
      tp.paint(canvas,
          Offset(screenX - tp.width / 2, groundY - waiter.y - 195 * scale));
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
    const eyeY = -123.0;
    canvas.drawCircle(
        const Offset(11, eyeY), 2.1, Paint()..color = Colors.white);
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
        _drawGlass(canvas, Offset(14 + sway, -8), linePaint, maskPaint,
            scale: 0.95);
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

  void _drawSpriteSheetWaiter1(
    Canvas canvas, {
    required WaiterState waiter,
    required double screenX,
    required double groundY,
    required double scale,
    String? tag,
    Color lineColor = Colors.white,
  }) {
    final sprites = SpriteBank.instance;
    final bgColor = engine.level.backgroundColor;
    final maskPaint = Paint()
      ..color = bgColor
      ..style = PaintingStyle.fill;
    final linePaint = Paint()
      ..color = lineColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 7.2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    // Interpolation continue 60fps entre frames (pose calme -> cycle de course -> saut)
    const cycle = [1, 2, 3, 2];
    final runFactor = (waiter.speed / 70.0).clamp(0.0, 1.0);

    late int idxA;
    late int idxB;
    late double blend;

    if (!waiter.isGrounded) {
      idxA = 4;
      idxB = 4;
      blend = 0.0;
    } else if (waiter.speed < 8 && waiter.panicLevel < 0.25) {
      idxA = 0;
      idxB = 0;
      blend = 0.0;
    } else if (runFactor < 1.0) {
      // Transition douce depuis la pose debout calme (0) vers la première foulée (1)
      idxA = 0;
      idxB = 1;
      blend = runFactor * runFactor * (3 - 2 * runFactor);
    } else {
      final phase = (waiter.stridePhase / 0.68) % cycle.length;
      final step = phase.floor() % cycle.length;
      final rawT = phase - phase.floor();
      // Smoothstep pour une transition douce sans à-coup
      blend = rawT * rawT * (3 - 2 * rawT);
      idxA = cycle[step];
      idxB = cycle[(step + 1) % cycle.length];
    }

    final frames = waiter.handicap == WaiterHandicap.foot
        ? sprites.footFrames
        : sprites.skateFrames;
    final fills = waiter.handicap == WaiterHandicap.foot
        ? sprites.footFills
        : sprites.skateFills;
    final frameA = frames[idxA];
    final frameB = frames[idxB];
    final fillA = fills[idxA];
    final fillB = fills[idxB];

    // Coordonnées exactes de la paume, du pied d'ancrage et du centre de la tête dans chaque frame
    const palmAnchors = [
      Offset(315, 108),
      Offset(489, 97),
      Offset(387, 97),
      Offset(455, 95),
      Offset(392, 96),
    ];
    const headCenters = [
      Offset(175, 82),
      Offset(350, 100),
      Offset(250, 100),
      Offset(318, 104),
      Offset(255, 98),
    ];
    const footAnchorsX = [200.0, 345.0, 250.0, 320.0, 265.0];

    final palm = Offset.lerp(palmAnchors[idxA], palmAnchors[idxB], blend)!;
    final head = Offset.lerp(headCenters[idxA], headCenters[idxB], blend)!;
    final footX = ui.lerpDouble(footAnchorsX[idxA], footAnchorsX[idxB], blend)!;
    final footY = ui.lerpDouble(
        frameA.height.toDouble(), frameB.height.toDouble(), blend)!;

    // Fluidité 60fps par-dessus les frames : respiration au repos, rebond en course, inclinaison
    final idleFactor = 1.0 - runFactor;
    final idleBreath = sin(engine.elapsedTime * 3.4) * 0.018 * idleFactor;
    final idleSway = sin(engine.elapsedTime * 2.1) * 0.020 * idleFactor;
    final idleTrayBob =
        sin(engine.elapsedTime * 3.4 + 0.6) * 0.022 * idleFactor;

    final bob = waiter.isGrounded
        ? (sin(waiter.stridePhase * 2.0).abs() * -14.0 * runFactor)
        : 0.0;
    final runLean = runFactor * 0.07 +
        idleSway +
        (waiter.stumbleTimer > 0 ? sin(engine.elapsedTime * 28) * 0.05 : 0.0);

    canvas.save();
    canvas.translate(screenX, groundY - waiter.y);
    canvas.scale(scale * (1.0 - idleBreath * 0.4), scale * (1.0 + idleBreath));

    // Traits de vitesse derrière le dos et les patins (dès que le serveur avance)
    if (waiter.speed > 75) {
      final speedAlpha = ((waiter.speed - 75) / 260).clamp(0.25, 0.95);
      final speedPaint = Paint()
        ..color = Colors.white.withOpacity(speedAlpha)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 6.5
        ..strokeCap = StrokeCap.round;
      final dashLen = 65.0 + (waiter.speed / 450) * 75.0;
      final jitter = sin(engine.elapsedTime * 22) * 14.0;
      canvas.drawLine(
        Offset(-footX - 30 - jitter, -footY + head.dy + 95),
        Offset(-footX - 30 - dashLen - jitter, -footY + head.dy + 95),
        speedPaint,
      );
      canvas.drawLine(
        Offset(-footX - 10 + jitter * 0.6, -footY + head.dy + 125),
        Offset(
            -footX - 10 - dashLen * 0.8 + jitter * 0.6, -footY + head.dy + 125),
        speedPaint,
      );
      canvas.drawLine(
        Offset(-footX + 20 - jitter * 0.5, -26),
        Offset(-footX + 20 - dashLen * 0.9 - jitter * 0.5, -26),
        speedPaint,
      );
    }

    canvas.translate(0, bob);
    canvas.rotate(runLean);

    // Dessin opaque (silhouette teintée bgColor) puis contour (lineColor) par-dessus
    final opaqueBgFilter = ColorFilter.mode(bgColor, BlendMode.srcIn);
    final lineTintFilter =
        lineColor == Colors.white ? null : ColorFilter.mode(lineColor, BlendMode.srcIn);
    if (blend <= 0.01 || idxA == idxB) {
      canvas.drawImage(
        fillA,
        Offset(-footAnchorsX[idxA], -frameA.height.toDouble() - 4),
        Paint()
          ..filterQuality = FilterQuality.high
          ..colorFilter = opaqueBgFilter,
      );
      canvas.drawImage(
        frameA,
        Offset(-footAnchorsX[idxA], -frameA.height.toDouble() - 4),
        Paint()
          ..filterQuality = FilterQuality.high
          ..colorFilter = lineTintFilter,
      );
    } else if (blend >= 0.99) {
      canvas.drawImage(
        fillB,
        Offset(-footAnchorsX[idxB], -frameB.height.toDouble() - 4),
        Paint()
          ..filterQuality = FilterQuality.high
          ..colorFilter = opaqueBgFilter,
      );
      canvas.drawImage(
        frameB,
        Offset(-footAnchorsX[idxB], -frameB.height.toDouble() - 4),
        Paint()
          ..filterQuality = FilterQuality.high
          ..colorFilter = lineTintFilter,
      );
    } else {
      // Silhouette opaque combinée pour cacher tout décor dessous pendant le fondu
      canvas.drawImage(
        fillA,
        Offset(-footAnchorsX[idxA], -frameA.height.toDouble() - 4),
        Paint()
          ..filterQuality = FilterQuality.high
          ..colorFilter = opaqueBgFilter,
      );
      canvas.drawImage(
        fillB,
        Offset(-footAnchorsX[idxB], -frameB.height.toDouble() - 4),
        Paint()
          ..filterQuality = FilterQuality.high
          ..colorFilter = opaqueBgFilter,
      );
      canvas.drawImage(
        frameA,
        Offset(-footAnchorsX[idxA], -frameA.height.toDouble() - 4),
        Paint()
          ..filterQuality = FilterQuality.high
          ..colorFilter = lineTintFilter
          ..color = lineColor.withOpacity(1.0 - blend),
      );
      canvas.drawImage(
        frameB,
        Offset(-footAnchorsX[idxB], -frameB.height.toDouble() - 4),
        Paint()
          ..filterQuality = FilterQuality.high
          ..colorFilter = lineTintFilter
          ..color = lineColor.withOpacity(blend),
      );
    }

    // Gouttes de sueur La Linea (en larme effilée, disposées en éventail derrière la tête comme sur la référence)
    if (waiter.speed > 90 || waiter.panicLevel > 0.25) {
      final sweatPaint = Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 5.5
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round;
      const dropOffsets = [
        (dx: -138.0, dy: -76.0, angle: -0.70, scale: 1.0),
        (dx: -160.0, dy: -32.0, angle: -1.15, scale: 0.9),
        (dx: -108.0, dy: -114.0, angle: -0.35, scale: 0.85),
      ];
      final count = waiter.panicLevel > 0.35 ? 3 : 2;
      for (int i = 0; i < count; i++) {
        final d = dropOffsets[i];
        final flutter = sin(engine.elapsedTime * 11 + i * 1.4) * 4.5;
        canvas.save();
        canvas.translate(-footX + head.dx + d.dx, -footY + head.dy + d.dy + flutter);
        canvas.rotate(d.angle);
        canvas.scale(d.scale, d.scale);
        // Forme de larme effilée vers la tête, arrondie à l'extérieur
        final teardrop = Path()
          ..moveTo(0, 16)
          ..quadraticBezierTo(10, -2, 7, -11)
          ..quadraticBezierTo(0, -17, -7, -11)
          ..quadraticBezierTo(-10, -2, 0, 16)
          ..close();
        canvas.drawPath(teardrop, maskPaint);
        canvas.drawPath(teardrop, sweatPaint);
        canvas.restore();
      }
    }

    // Plateau ovale multi-tailles (s'adapte au nombre de commandes : 2, 3, 4+)
    final trayWidth = max(184.0, waiter.totalCups * 76.0 + 32.0);
    final trayCenterShift = (trayWidth - 184.0) * 0.32;
    final trayPos = Offset(
        -footX + palm.dx + 4 + trayCenterShift, -footY + palm.dy - 6 + idleTrayBob * 120);
    canvas.save();
    canvas.translate(trayPos.dx, trayPos.dy);
    canvas.rotate(waiter.trayAngle + idleTrayBob);
    canvas.scale(1.05, 1.05);

    final ovalRect =
        Rect.fromCenter(center: const Offset(0, 0), width: trayWidth, height: 24);
    canvas.drawOval(ovalRect, maskPaint);
    canvas.drawOval(ovalRect, linePaint);

    final relLiquid = (waiter.liquidAngle - waiter.trayAngle).clamp(-0.6, 0.6);
    for (final item in waiter.trayItems) {
      _drawTrayItemByKind(
        canvas,
        item.kind,
        Offset(item.slotOffsetX, -2),
        relLiquid: relLiquid,
        maskPaint: maskPaint,
        linePaint: linePaint,
      );
    }
    canvas.restore();

    canvas.restore();

    if (tag != null) {
      final tp = TextPainter(
        text: TextSpan(
          text: tag,
          style: const TextStyle(
              color: Colors.white, fontSize: 13, fontWeight: FontWeight.bold),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(
          canvas, Offset(screenX - tp.width / 2, groundY - waiter.y - 180));
    }
  }

  void _drawArticulatedWaiter1(
    Canvas canvas, {
    required WaiterState waiter,
    required double screenX,
    required double groundY,
    required double scale,
    String? tag,
  }) {
    final sprites = SpriteBank.instance;
    final imgPaint = Paint()..filterQuality = FilterQuality.high;
    final bgColor = engine.level.backgroundColor;
    final jointMaskPaint = Paint()
      ..color = bgColor
      ..style = PaintingStyle.fill;
    final splinePaint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 9.0
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final runFactor = (waiter.speed / 75.0).clamp(0.0, 1.0);
    final stride = sin(waiter.stridePhase) * runFactor;
    final strideCos = cos(waiter.stridePhase) * runFactor;
    final bob = waiter.isGrounded ? (stride.abs() * -11.0 * runFactor) : -18.0;
    final runLean = runFactor * 0.08;

    // Choix des sprites de jambes : à pied (sans roues) au Niveau 1, patins ensuite
    final isFoot = waiter.handicap == WaiterHandicap.foot;
    final backLegSprite = isFoot ? sprites.w1BackLegFoot : sprites.w1BackLeg;
    final frontLegSprite = isFoot ? sprites.w1FrontLegFoot : sprites.w1FrontLeg;

    canvas.save();
    canvas.translate(screenX, groundY - waiter.y);
    canvas.scale(scale, scale);
    canvas.translate(0, bob);
    canvas.rotate(runLean);

    // Coordonnées de référence (hanche à (0, -254) pour poser les roues/chaussures sur groundY)
    const hipOrigin = Offset(0, -254);

    // 1. Bras arrière : relâché le long du corps à l'arrêt, balancier en course
    final backArmPos = hipOrigin + const Offset(-18, -196);
    final backArmAngle = ui.lerpDouble(
        -0.35, strideCos * 0.22 - waiter.panicLevel * 0.18, runFactor)!;
    _drawSpritePivoted(
      canvas,
      sprites.w1BackArm,
      worldPos: backArmPos,
      pivotInSprite: const Offset(175, 25),
      angle: backArmAngle,
      paint: imgPaint,
    );

    // 2. Jambes : posture debout à l'arrêt (runFactor < 0.15) -> foulée en course
    if (runFactor < 0.15) {
      // Jambe arrière droite (debout)
      _drawSpritePivoted(
        canvas,
        frontLegSprite,
        worldPos: hipOrigin + const Offset(-14, 6),
        pivotInSprite: const Offset(50, 5),
        angle: 0.04,
        paint: imgPaint,
      );
      // Jambe avant droite (debout)
      _drawSpritePivoted(
        canvas,
        frontLegSprite,
        worldPos: hipOrigin + const Offset(28, 6),
        pivotInSprite: const Offset(50, 5),
        angle: -0.02,
        paint: imgPaint,
      );
    } else {
      // Jambe arrière en course
      _drawSpritePivoted(
        canvas,
        backLegSprite,
        worldPos: hipOrigin + const Offset(-20, -4),
        pivotInSprite: const Offset(260, 25),
        angle: -stride * 0.30,
        paint: imgPaint,
      );
      // Jambe avant en course
      _drawSpritePivoted(
        canvas,
        frontLegSprite,
        worldPos: hipOrigin + const Offset(36, 6),
        pivotInSprite: const Offset(50, 5),
        angle: stride * 0.30,
        paint: imgPaint,
      );
    }

    // 3. Masque bleu cobalt sous le tablier pour cacher les raccords des jambes, puis Torse + Tablier
    final apronMask = Path()
      ..moveTo(hipOrigin.dx - 58, hipOrigin.dy - 140)
      ..lineTo(hipOrigin.dx + 68, hipOrigin.dy - 140)
      ..lineTo(hipOrigin.dx + 82, hipOrigin.dy + 10)
      ..lineTo(hipOrigin.dx - 70, hipOrigin.dy + 10)
      ..close();
    canvas.drawPath(apronMask, jointMaskPaint);

    _drawSpritePivoted(
      canvas,
      sprites.w1Torso,
      worldPos: hipOrigin,
      pivotInSprite: const Offset(125, 240),
      angle: 0,
      paint: imgPaint,
    );

    // 4. Tête La Linea : bouche calme au repos, bouche ouverte en course/panique + sueur dynamique
    final headPos = hipOrigin + const Offset(12, -220);
    final headAngle = (sin(waiter.stridePhase * 1.5) * 0.04 * runFactor) -
        waiter.panicLevel * 0.08;
    final isCalm = runFactor < 0.2 && waiter.panicLevel < 0.25;
    // Masque opaque derrière la tête pour cacher le haut du torse/mâchoire sous la bouche calme
    canvas.save();
    canvas.translate(headPos.dx, headPos.dy);
    canvas.rotate(headAngle);
    canvas.drawOval(const Rect.fromLTWH(-20, -110, 115, 112), jointMaskPaint);
    canvas.restore();
    _drawSpritePivoted(
      canvas,
      isCalm ? sprites.w1HeadCalm : sprites.w1Head,
      worldPos: headPos,
      pivotInSprite: const Offset(110, 135),
      angle: headAngle,
      paint: imgPaint,
    );

    if (waiter.speed > 180 || waiter.panicLevel > 0.45) {
      final sweatPaint = Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 5.5
        ..strokeCap = StrokeCap.round;
      for (int i = 0; i < 2; i++) {
        final sx = headPos.dx - 78.0 - i * 24.0;
        final sy = headPos.dy -
            102.0 +
            i * 26.0 +
            sin(engine.elapsedTime * 8 + i) * 4.0;
        canvas.save();
        canvas.translate(sx, sy);
        canvas.rotate(-0.45);
        canvas.drawOval(const Rect.fromLTWH(-6, -12, 12, 22), jointMaskPaint);
        canvas.drawOval(const Rect.fromLTWH(-6, -12, 12, 22), sweatPaint);
        canvas.restore();
      }
    }

    // 5. Bras avant soutenant le dessous du plateau (part sous le nœud papillon, passe par le coude, monte sous le plateau)
    final trayAnchor = hipOrigin + const Offset(262, -246);
    final elbowPos = hipOrigin + const Offset(168, -148);
    final shoulderFront = hipOrigin + const Offset(86, -158);
    final handTarget = trayAnchor +
        Offset(sin(waiter.trayAngle) * -8, cos(waiter.trayAngle) * 14);

    // Masque + bras avant en spline continue pour soutenir exactement le plateau
    final frontArmMask = Path()
      ..moveTo(shoulderFront.dx, shoulderFront.dy - 14)
      ..lineTo(elbowPos.dx - 4, elbowPos.dy - 14)
      ..lineTo(handTarget.dx - 14, handTarget.dy)
      ..lineTo(handTarget.dx + 14, handTarget.dy + 6)
      ..lineTo(elbowPos.dx + 10, elbowPos.dy + 14)
      ..lineTo(shoulderFront.dx, shoulderFront.dy + 14)
      ..close();
    canvas.drawPath(frontArmMask, jointMaskPaint);

    final frontArmStroke = Path()
      ..moveTo(shoulderFront.dx + 4, shoulderFront.dy - 12)
      ..quadraticBezierTo(
          elbowPos.dx - 2, elbowPos.dy - 10, handTarget.dx - 12, handTarget.dy)
      ..moveTo(shoulderFront.dx + 2, shoulderFront.dy + 12)
      ..quadraticBezierTo(elbowPos.dx + 8, elbowPos.dy + 14, handTarget.dx + 10,
          handTarget.dy + 4);
    canvas.drawPath(frontArmStroke, splinePaint);

    // 6. Plateau ovale en perspective + 1 tasse de café & 1 verre d'eau avec simulation de liquide
    canvas.save();
    canvas.translate(trayAnchor.dx, trayAnchor.dy);
    canvas.rotate(waiter.trayAngle);
    final ovalRect =
        Rect.fromCenter(center: const Offset(12, 10), width: 176, height: 24);
    canvas.drawOval(ovalRect, jointMaskPaint);
    canvas.drawOval(ovalRect, splinePaint);

    final relLiquid = (waiter.liquidAngle - waiter.trayAngle).clamp(-0.6, 0.6);
    _drawProgrammaticCoffeeCup(
      canvas,
      const Offset(-30, 8),
      relLiquid: relLiquid,
      maskPaint: jointMaskPaint,
      linePaint: splinePaint,
    );
    _drawProgrammaticWaterGlass(
      canvas,
      const Offset(48, 8),
      relLiquid: relLiquid,
      maskPaint: jointMaskPaint,
      linePaint: splinePaint,
    );
    canvas.restore();

    canvas.restore();

    if (tag != null) {
      final tp = TextPainter(
        text: TextSpan(
          text: tag,
          style: const TextStyle(
              color: Colors.white, fontSize: 13, fontWeight: FontWeight.bold),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(
          canvas, Offset(screenX - tp.width / 2, groundY - waiter.y - 310));
    }
  }

  void _drawArticulatedWaiter2(
    Canvas canvas, {
    required WaiterState waiter,
    required double screenX,
    required double groundY,
    required double scale,
  }) {
    final img = SpriteBank.instance.w2Full;
    final imgPaint = Paint()
      ..filterQuality = FilterQuality.high
      ..color = Colors.white.withOpacity(0.88);
    final bob =
        waiter.isGrounded ? (sin(waiter.stridePhase).abs() * -10.0) : -16.0;

    canvas.save();
    canvas.translate(screenX, groundY - waiter.y + bob * scale);
    canvas.scale(scale, scale);
    canvas.rotate(sin(waiter.stridePhase) * 0.04);
    canvas.drawImage(
        img, Offset(-img.width / 2, -img.height.toDouble()), imgPaint);
    canvas.restore();
  }

  void _drawTrayItemByKind(
    Canvas canvas,
    TrayItemKind kind,
    Offset baseCenter, {
    required double relLiquid,
    required Paint maskPaint,
    required Paint linePaint,
  }) {
    switch (kind) {
      case TrayItemKind.croissant:
        _drawProgrammaticCroissant(canvas, baseCenter, maskPaint: maskPaint, linePaint: linePaint);
        break;
      case TrayItemKind.coffeeCup:
        _drawProgrammaticCoffeeCup(canvas, baseCenter, relLiquid: relLiquid, maskPaint: maskPaint, linePaint: linePaint);
        break;
      case TrayItemKind.waterGlass:
        _drawProgrammaticWaterGlass(canvas, baseCenter, relLiquid: relLiquid, maskPaint: maskPaint, linePaint: linePaint);
        break;
      case TrayItemKind.teapot:
        _drawProgrammaticTeapot(canvas, baseCenter, maskPaint: maskPaint, linePaint: linePaint);
        break;
      case TrayItemKind.wineBottle:
        _drawProgrammaticWineBottle(canvas, baseCenter, relLiquid: relLiquid, maskPaint: maskPaint, linePaint: linePaint);
        break;
      case TrayItemKind.vipCake:
        _drawProgrammaticVipCake(canvas, baseCenter, maskPaint: maskPaint, linePaint: linePaint);
        break;
    }
  }

  void _drawProgrammaticVipCake(
    Canvas canvas,
    Offset baseCenter, {
    required Paint maskPaint,
    required Paint linePaint,
  }) {
    canvas.save();
    canvas.translate(baseCenter.dx, baseCenter.dy);
    const tier1 = Rect.fromLTWH(-28, -28, 56, 28);
    const tier2 = Rect.fromLTWH(-18, -52, 36, 24);
    canvas.drawRect(tier1, maskPaint);
    canvas.drawRect(tier1, Paint()..color = const Color(0xFFFFB5A7));
    canvas.drawRect(tier1, linePaint);
    canvas.drawRect(tier2, maskPaint);
    canvas.drawRect(tier2, Paint()..color = const Color(0xFFFCD5CE));
    canvas.drawRect(tier2, linePaint);
    // Cerise dorée au sommet
    canvas.drawCircle(const Offset(0, -58), 6, Paint()..color = const Color(0xFFFFD600));
    canvas.drawCircle(const Offset(0, -58), 6, linePaint);
    canvas.restore();
  }

  void _drawProgrammaticCroissant(
    Canvas canvas,
    Offset baseCenter, {
    required Paint maskPaint,
    required Paint linePaint,
  }) {
    canvas.save();
    canvas.translate(baseCenter.dx, baseCenter.dy);
    // Forme courbée de croissant doré
    final body = Path()
      ..moveTo(-32, -2)
      ..quadraticBezierTo(-24, -30, 0, -32)
      ..quadraticBezierTo(24, -30, 32, -2)
      ..quadraticBezierTo(22, 3, 14, -4)
      ..quadraticBezierTo(0, -10, -14, -4)
      ..quadraticBezierTo(-22, 3, -32, -2)
      ..close();
    canvas.drawPath(body, maskPaint);
    canvas.drawPath(body, Paint()..color = const Color(0xFFE09F3E));
    canvas.drawPath(body, linePaint);
    // Plis caractéristiques du croissant
    canvas.drawLine(const Offset(-11, -28), const Offset(-14, -4), linePaint);
    canvas.drawLine(const Offset(11, -28), const Offset(14, -4), linePaint);
    canvas.restore();
  }

  void _drawProgrammaticTeapot(
    Canvas canvas,
    Offset baseCenter, {
    required Paint maskPaint,
    required Paint linePaint,
  }) {
    canvas.save();
    canvas.translate(baseCenter.dx, baseCenter.dy);
    // Corps rond de la théière
    final pot = Path()
      ..moveTo(-22, 0)
      ..quadraticBezierTo(-34, -26, -16, -46)
      ..lineTo(16, -46)
      ..quadraticBezierTo(34, -26, 22, 0)
      ..close();
    canvas.drawPath(pot, maskPaint);
    canvas.drawPath(pot, linePaint);
    // Couvercle + bouton
    canvas.drawArc(const Rect.fromLTWH(-14, -56, 28, 18), pi, pi, false, linePaint);
    canvas.drawCircle(const Offset(0, -60), 4, linePaint);
    // Bec verseur & anse
    final spout = Path()
      ..moveTo(24, -18)
      ..quadraticBezierTo(40, -24, 42, -40);
    canvas.drawPath(spout, linePaint);
    final handle = Path()
      ..moveTo(-24, -38)
      ..quadraticBezierTo(-42, -38, -40, -18)
      ..quadraticBezierTo(-36, -6, -22, -10);
    canvas.drawPath(handle, linePaint);
    canvas.restore();
  }

  void _drawProgrammaticWineBottle(
    Canvas canvas,
    Offset baseCenter, {
    required double relLiquid,
    required Paint maskPaint,
    required Paint linePaint,
  }) {
    canvas.save();
    canvas.translate(baseCenter.dx, baseCenter.dy);
    final bottle = Path()
      ..moveTo(-18, 0)
      ..lineTo(-18, -56)
      ..quadraticBezierTo(-18, -74, -8, -82)
      ..lineTo(-8, -112)
      ..lineTo(8, -112)
      ..lineTo(8, -82)
      ..quadraticBezierTo(18, -74, 18, -56)
      ..lineTo(18, 0)
      ..close();
    canvas.drawPath(bottle, maskPaint);
    // Légère teinte verre vert-bouteille
    canvas.drawPath(bottle, Paint()..color = const Color(0x3370C1B3));

    // Vin rouge rubis à l'intérieur qui oscille
    canvas.save();
    canvas.clipPath(bottle);
    final slosh = tan(relLiquid) * 18.0;
    final wine = Path()
      ..moveTo(-22, -56 - slosh)
      ..quadraticBezierTo(0, -56 + sin(engine.elapsedTime * 7) * 2.5, 22, -56 + slosh)
      ..lineTo(22, 4)
      ..lineTo(-22, 4)
      ..close();
    canvas.drawPath(wine, Paint()..color = const Color(0xFFD62849));
    // Capsule rouge en haut du goulot
    canvas.drawRect(
      const Rect.fromLTWH(-10, -114, 20, 22),
      Paint()..color = const Color(0xFFD62849),
    );
    canvas.restore();

    // Étiquette crème sur la bouteille
    const labelRect = Rect.fromLTWH(-12, -40, 24, 20);
    canvas.drawRect(labelRect, Paint()..color = const Color(0xFFFDF6E3));
    canvas.drawPath(bottle, linePaint);
    canvas.drawRect(labelRect, linePaint);
    canvas.restore();
  }

  void _drawProgrammaticCoffeeCup(
    Canvas canvas,
    Offset baseCenter, {
    required double relLiquid,
    required Paint maskPaint,
    required Paint linePaint,
  }) {
    canvas.save();
    canvas.translate(baseCenter.dx, baseCenter.dy);

    // Soucoupe
    final saucer = Path()
      ..moveTo(-42, 0)
      ..quadraticBezierTo(0, 12, 42, 0);
    canvas.drawPath(saucer, linePaint);

    // Corps de la tasse
    final cupShape = Path()
      ..moveTo(-30, -48)
      ..lineTo(30, -48)
      ..quadraticBezierTo(26, -4, 0, -2)
      ..quadraticBezierTo(-26, -4, -30, -48)
      ..close();
    canvas.drawPath(cupShape, maskPaint);

    // Café marron qui oscille à l'intérieur
    canvas.save();
    canvas.clipPath(cupShape);
    final slosh = tan(relLiquid) * 24.0;
    final wave = sin(engine.elapsedTime * 7.0) * 3.0;
    final coffeePath = Path()
      ..moveTo(-34, -32 - slosh)
      ..quadraticBezierTo(0, -32 + wave, 34, -32 + slosh)
      ..lineTo(34, 4)
      ..lineTo(-34, 4)
      ..close();
    canvas.drawPath(coffeePath, Paint()..color = const Color(0xFF6B3E26));
    canvas.restore();

    canvas.drawPath(cupShape, linePaint);

    // Anse
    final handle = Path()
      ..moveTo(30, -42)
      ..quadraticBezierTo(48, -42, 46, -24)
      ..quadraticBezierTo(44, -12, 26, -14);
    canvas.drawPath(handle, linePaint);

    // Vapeur
    final steamPaint = Paint()
      ..color = Colors.white.withOpacity(0.85)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5.0
      ..strokeCap = StrokeCap.round;
    for (final sx in [-10.0, 2.0, 14.0]) {
      final w = sin(engine.elapsedTime * 4.5 + sx) * 4.0;
      final steam = Path()
        ..moveTo(sx, -56)
        ..quadraticBezierTo(sx + w, -68, sx - w, -80);
      canvas.drawPath(steam, steamPaint);
    }

    canvas.restore();
  }

  void _drawProgrammaticWaterGlass(
    Canvas canvas,
    Offset baseCenter, {
    required double relLiquid,
    required Paint maskPaint,
    required Paint linePaint,
  }) {
    canvas.save();
    canvas.translate(baseCenter.dx, baseCenter.dy);

    final glassShape = Path()
      ..moveTo(-26, -78)
      ..lineTo(26, -78)
      ..lineTo(18, 0)
      ..lineTo(-18, 0)
      ..close();
    canvas.drawPath(glassShape, maskPaint);

    // Eau bleu clair translucide avec ménisque oscillant
    canvas.save();
    canvas.clipPath(glassShape);
    final slosh = tan(relLiquid) * 22.0;
    final wave = sin(engine.elapsedTime * 8.0 + 1.2) * 3.5;
    final waterPath = Path()
      ..moveTo(-30, -46 - slosh)
      ..quadraticBezierTo(0, -46 + wave, 30, -46 + slosh)
      ..lineTo(30, 4)
      ..lineTo(-30, 4)
      ..close();
    canvas.drawPath(
        waterPath, Paint()..color = const Color(0xFF6EC6FF).withOpacity(0.55));
    // Ligne de surface de l'eau bien lisible
    final surfaceLine = Path()
      ..moveTo(-26, -46 - slosh)
      ..quadraticBezierTo(0, -46 + wave, 26, -46 + slosh);
    canvas.drawPath(
      surfaceLine,
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 5.0
        ..strokeCap = StrokeCap.round,
    );
    canvas.restore();

    canvas.drawPath(glassShape, linePaint);
    canvas.restore();
  }

  void _drawSpritePivoted(
    Canvas canvas,
    ui.Image image, {
    required Offset worldPos,
    required Offset pivotInSprite,
    required double angle,
    required Paint paint,
  }) {
    canvas.save();
    canvas.translate(worldPos.dx, worldPos.dy);
    canvas.rotate(angle);
    canvas.drawImage(image, -pivotInSprite, paint);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant LaLineaPainter oldDelegate) => true;
}
