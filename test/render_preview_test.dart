import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:garcon_panique_terrasse/engine/game_engine.dart';
import 'package:garcon_panique_terrasse/models/game_models.dart';
import 'package:garcon_panique_terrasse/painters/la_linea_painter.dart';
import 'package:garcon_panique_terrasse/services/sprite_bank.dart';

void main() {
  testWidgets('Génère une planche contact des 4 poses pour inspection visuelle', (tester) async {
    await tester.runAsync(() async {
      await SpriteBank.instance.loadAll();

      const cellW = 500.0;
      const cellH = 340.0;
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder, const Rect.fromLTWH(0, 0, cellW * 2, cellH * 2));

      final configs = [
        (title: '1. Debout calme (Niv 1)', level: LevelConfig.levels[0], speed: 0.0, stride: 0.0, angle: 0.0, y: 0.0),
        (title: '2. Patins foulée 1 (Niv 2)', level: LevelConfig.levels[1], speed: 240.0, stride: 0.2, angle: 0.06, y: 0.0),
        (title: '3. Patins glisse (Niv 2)', level: LevelConfig.levels[1], speed: 320.0, stride: 1.4, angle: -0.10, y: 0.0),
        (title: '4. Saut + liquide (Niv 3)', level: LevelConfig.levels[2], speed: 380.0, stride: 2.2, angle: 0.28, y: 45.0),
      ];

      for (int i = 0; i < configs.length; i++) {
        final c = configs[i];
        final ox = (i % 2) * cellW;
        final oy = (i ~/ 2) * cellH;
        canvas.save();
        canvas.translate(ox, oy);
        canvas.clipRect(const Rect.fromLTWH(0, 0, cellW, cellH));

        final engine = GameEngine(
          level: c.level,
          mode: i == 2 ? GameMode.vsBot : GameMode.solo,
        );
        engine.player1.x = 220;
        engine.player1.y = c.y;
        engine.player1.speed = c.speed;
        engine.player1.stridePhase = c.stride;
        engine.player1.trayAngle = c.angle;
        engine.player1.liquidAngle = c.angle * 0.35;
        if (engine.player2 != null) {
          engine.player2!.x = 340;
          engine.player2!.speed = 240;
          engine.player2!.stridePhase = 0.9;
        }

        LaLineaPainter(engine: engine).paint(canvas, const Size(cellW, cellH));

        final tp = TextPainter(
          text: TextSpan(
            text: c.title,
            style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        tp.paint(canvas, const Offset(14, 12));
        canvas.restore();
      }

      final picture = recorder.endRecording();
      final img = await picture.toImage((cellW * 2).toInt(), (cellH * 2).toInt());
      final byteData = await img.toByteData(format: ui.ImageByteFormat.png);
      File('/tmp/waiter_poses_preview.png').writeAsBytesSync(byteData!.buffer.asUint8List());
    });

    expect(File('/tmp/waiter_poses_preview.png').existsSync(), isTrue);
  });
}
