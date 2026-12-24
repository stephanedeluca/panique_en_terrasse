import 'package:flutter_test/flutter_test.dart';
import 'package:garcon_panique_terrasse/engine/game_engine.dart';
import 'package:garcon_panique_terrasse/models/game_models.dart';

void main() {
  group('GameEngine', () {
    test('le serveur avance quand throttleInput est positif', () {
      final engine = GameEngine(
        level: LevelConfig.levels[0],
        mode: GameMode.solo,
      );
      final initialX = engine.player1.x;
      engine.player1.throttleInput = 1.0;

      for (int i = 0; i < 30; i++) {
        engine.step(0.016);
      }

      expect(engine.player1.x, greaterThan(initialX));
      expect(engine.player1.speed, greaterThan(0));
    });

    test('le saut élève le serveur puis il retombe au sol', () {
      final engine = GameEngine(
        level: LevelConfig.levels[0],
        mode: GameMode.solo,
      );
      engine.player1.jumpRequested = true;
      engine.step(0.016);

      expect(engine.player1.isGrounded, isFalse);
      expect(engine.player1.y, greaterThan(0));

      for (int i = 0; i < 80; i++) {
        engine.step(0.016);
      }

      expect(engine.player1.isGrounded, isTrue);
      expect(engine.player1.y, equals(0));
    });

    test('un plateau trop incliné finit par faire tomber une tasse', () {
      final engine = GameEngine(
        level: LevelConfig.levels[0],
        mode: GameMode.solo,
      );
      final initialCups = engine.player1.cupsRemaining;
      engine.player1.trayAngle = 0.7;

      for (int i = 0; i < 60; i++) {
        engine.player1.trayAngle = 0.7;
        engine.step(0.016);
      }

      expect(engine.player1.cupsRemaining, lessThan(initialCups));
      expect(engine.player1.trayItems.length, equals(engine.player1.cupsRemaining));
      expect(engine.flyingCups.isNotEmpty || engine.callouts.isNotEmpty, isTrue);
    });

    test('injectOpponentBanana ajoute un obstacle devant l adversaire', () {
      final engine = GameEngine(
        level: LevelConfig.levels[1],
        mode: GameMode.vsBot,
      );
      final beforeCount = engine.obstacles.length;
      engine.injectOpponentBanana(engine.player2!.x);

      expect(engine.thrownBananas.length, equals(1));
      for (int i = 0; i < 60; i++) {
        engine.step(0.016);
      }
      expect(engine.thrownBananas, isEmpty);
      expect(engine.obstacles.length, equals(beforeCount + 1));
      expect(engine.obstacles.last.type, equals(ObstacleType.bananaPeel));
    });
  });
}
