import 'dart:math';
import '../models/game_models.dart';

class GameEngine {
  final LevelConfig level;
  final GameMode mode;
  final Random _rng;

  late WaiterState player1;
  WaiterState? player2;

  final List<Obstacle> obstacles = [];
  final List<FlyingCup> flyingCups = [];
  final List<CoffeeDroplet> droplets = [];
  final List<FloatingCallout> callouts = [];

  double elapsedTime = 0;
  double windForce = 0;
  bool isGameOver = false;
  String? winnerLabel;

  // Callbacks pour feedback haptique / audio léger
  void Function()? onCupLost;
  void Function()? onJump;
  void Function()? onFinish;

  GameEngine({
    required this.level,
    required this.mode,
    int seed = 42,
  }) : _rng = Random(seed) {
    _init();
  }

  void _init() {
    player1 = WaiterState(
      label: 'P1',
      handicap: level.handicap,
      totalCups: level.totalCups,
    );

    if (mode == GameMode.vsBot || mode == GameMode.bluetooth) {
      player2 = WaiterState(
        label: 'P2',
        handicap: level.handicap,
        totalCups: level.totalCups,
      );
      player2!.x = 85;
    }

    _generateObstacles();
  }

  void _generateObstacles() {
    obstacles.clear();
    double cursor = 460;
    int idx = 0;
    while (cursor < level.trackLength - 320) {
      final roll = _rng.nextDouble();
      final ObstacleType type;
      double width = 56;
      double height = 22;

      if (roll < 0.40) {
        type = ObstacleType.puddle;
        width = 74;
        height = 10;
      } else if (roll < 0.78) {
        type = ObstacleType.step;
        width = 48;
        height = 28;
      } else {
        type = ObstacleType.dog;
        width = 58;
        height = 34;
      }

      obstacles.add(
        Obstacle(
          id: 'obs_$idx',
          x: cursor,
          width: width,
          height: height,
          type: type,
        ),
      );
      idx++;
      final spacing = level.handicap == WaiterHandicap.foot
          ? 270 + _rng.nextDouble() * 190
          : 230 + _rng.nextDouble() * 180;
      cursor += spacing;
    }
  }

  void injectOpponentBanana(double aheadOfX) {
    obstacles.add(
      Obstacle(
        id: 'banana_${elapsedTime.toStringAsFixed(2)}',
        x: (aheadOfX + 260).clamp(200, level.trackLength - 180),
        width: 44,
        height: 16,
        type: ObstacleType.bananaPeel,
      ),
    );
  }

  void step(double dt) {
    if (isGameOver) return;
    final clampedDt = dt.clamp(0.001, 0.05);
    elapsedTime += clampedDt;

    // Rafales de vent périodiques (surtout au niveau 3)
    if (level.windStrength > 0) {
      windForce = sin(elapsedTime * 1.6) * level.windStrength +
          cos(elapsedTime * 3.1) * (level.windStrength * 0.35);
    } else {
      windForce = 0;
    }

    _updateWaiter(player1, clampedDt, isPrimary: true);

    if (player2 != null) {
      if (mode == GameMode.vsBot) {
        _driveBotAI(player2!, clampedDt);
      }
      _updateWaiter(player2!, clampedDt, isPrimary: false);
    }

    _updateParticles(clampedDt);
    _checkWinConditions();
  }

  void _driveBotAI(WaiterState bot, double dt) {
    if (bot.finished) return;

    // Le Bot accélère prudemment et compense l'angle de son plateau
    bot.throttleInput = bot.trayAngle.abs() > 0.32 ? -0.35 : 0.85;
    bot.balanceInput = (-bot.trayAngle * 2.4).clamp(-1.0, 1.0);

    // Saut devant les obstacles proches
    for (final obs in obstacles) {
      final dist = obs.x - bot.x;
      if (dist > 30 && dist < 115 && bot.isGrounded && _rng.nextDouble() < 0.18) {
        bot.jumpRequested = true;
        break;
      }
    }
  }

  void _updateWaiter(WaiterState w, double dt, {required bool isPrimary}) {
    if (w.finished) {
      w.speed = max(0, w.speed - level.friction * 2.0 * dt);
      w.trayAngle *= (1 - 4 * dt).clamp(0.0, 1.0);
      return;
    }

    if (w.stumbleTimer > 0) {
      w.stumbleTimer = max(0, w.stumbleTimer - dt);
    }

    // 1. Vitesse horizontale
    final prevSpeed = w.speed;
    if (w.throttleInput > 0) {
      w.speed += level.acceleration * w.throttleInput * dt;
    } else if (w.throttleInput < 0) {
      final brakePower = w.handicap == WaiterHandicap.rollerSkates
          ? level.friction * 1.8
          : level.friction * 2.8;
      w.speed += brakePower * w.throttleInput * dt;
    } else {
      // Décélération naturelle (très faible en patins !)
      w.speed = max(0, w.speed - level.friction * 0.45 * dt);
    }

    // Vitesse minimale douce pour garder le rythme de course
    w.speed = w.speed.clamp(0.0, level.maxSpeed);
    w.x += w.speed * dt;
    w.stridePhase += (w.speed * 0.032 + 2.2) * dt;

    // 2. Saut & gravité
    if (w.jumpRequested && w.isGrounded) {
      w.vy = 520;
      w.y = 1;
      w.trayAngularVel += 0.35;
      if (isPrimary) onJump?.call();
    }
    w.jumpRequested = false;

    if (!w.isGrounded || w.vy > 0) {
      w.vy -= 1420 * dt;
      w.y += w.vy * dt;
      if (w.y <= 0) {
        w.y = 0;
        if (w.vy < -260) {
          // Impact d'atterrissage secoue légèrement le plateau
          w.trayAngularVel += (_rng.nextBool() ? 1 : -1) * 0.45;
        }
        w.vy = 0;
      }
    }

    // 3. Physique du plateau (inertie d'accélération + contrôle joueur + vent)
    final accel = (w.speed - prevSpeed) / dt;
    final inertiaTorque = -accel * 0.0014;
    final playerTorque = w.balanceInput * 2.85;
    final instability = (w.speed / level.maxSpeed) *
        (w.handicap == WaiterHandicap.foot ? 0.32 : 0.68) *
        sin(elapsedTime * 5.2 + (isPrimary ? 0 : 1.7));

    w.trayAngularVel += (inertiaTorque + playerTorque + windForce + instability) * dt;
    // Amortissement
    w.trayAngularVel *= (1 - 2.6 * dt).clamp(0.0, 1.0);
    w.trayAngle += w.trayAngularVel * dt;

    // Limite physique
    if (w.trayAngle.abs() > 0.85) {
      w.trayAngle = w.trayAngle.sign * 0.85;
      w.trayAngularVel *= -0.3;
    }

    // 4. Collisions obstacles
    for (final obs in obstacles) {
      if (obs.triggered) continue;
      final hitX = (w.x - obs.x).abs() < (obs.width * 0.45 + 14);
      final hitY = w.y < obs.height;
      if (hitX && hitY) {
        obs.triggered = true;
        w.stumbleTimer = 0.65;
        w.speed *= 0.45;
        w.trayAngularVel += (_rng.nextBool() ? 1 : -1) * 2.4;
        _spillCup(w, isPrimary: isPrimary, reason: 'OUPS !');
      }
    }

    // 5. Perte de tasse si le plateau reste trop incliné
    if (w.trayAngle.abs() > 0.46) {
      w.overloadTimer += dt;
      if (w.overloadTimer > 0.55) {
        w.overloadTimer = 0;
        _spillCup(w, isPrimary: isPrimary, reason: 'CASSÉ !');
      }
    } else {
      w.overloadTimer = max(0, w.overloadTimer - dt * 1.5);
    }

    // Gouttes de café quand le plateau tangue fort
    if (w.trayAngle.abs() > 0.28 && w.cupsRemaining > 0 && _rng.nextDouble() < 0.22) {
      droplets.add(
        CoffeeDroplet(
          x: w.x + 28 + sin(w.trayAngle) * 20,
          y: w.y + 115,
          vx: w.speed * 0.4 + (_rng.nextDouble() - 0.5) * 90,
          vy: 40 + _rng.nextDouble() * 70,
        ),
      );
    }

    w.panicLevel = (w.trayAngle.abs() / 0.65).clamp(0.0, 1.0);
    if (w.stumbleTimer > 0) w.panicLevel = 1.0;

    // 6. Arrivée
    if (w.x >= level.trackLength) {
      w.x = level.trackLength;
      w.finished = true;
      w.finishTime = elapsedTime;
      if (isPrimary) onFinish?.call();
    }
  }

  void _spillCup(WaiterState w, {required bool isPrimary, required String reason}) {
    if (w.cupsRemaining <= 0) return;
    w.cupsRemaining--;

    flyingCups.add(
      FlyingCup(
        x: w.x + 30,
        y: w.y + 122,
        vx: w.speed * 0.65 + (w.trayAngle >= 0 ? 140 : -110),
        vy: 230 + _rng.nextDouble() * 90,
        rotation: w.trayAngle,
        vRot: (_rng.nextBool() ? 1 : -1) * 7.5,
        isGlass: w.cupsRemaining % 3 == 0,
      ),
    );

    for (int i = 0; i < 6; i++) {
      droplets.add(
        CoffeeDroplet(
          x: w.x + 30,
          y: w.y + 120,
          vx: w.speed * 0.4 + (_rng.nextDouble() - 0.5) * 180,
          vy: 90 + _rng.nextDouble() * 140,
        ),
      );
    }

    callouts.add(
      FloatingCallout(
        text: reason,
        x: w.x + 25,
        y: w.y + 165,
      ),
    );

    if (isPrimary) onCupLost?.call();
  }

  void _updateParticles(double dt) {
    for (final cup in flyingCups) {
      cup.vy -= 880 * dt;
      cup.x += cup.vx * dt;
      cup.y += cup.vy * dt;
      cup.rotation += cup.vRot * dt;
    }
    flyingCups.removeWhere((c) => c.y < -20);

    for (final drop in droplets) {
      drop.vy -= 620 * dt;
      drop.x += drop.vx * dt;
      drop.y += drop.vy * dt;
      drop.life -= dt * 1.4;
    }
    droplets.removeWhere((d) => d.life <= 0 || d.y < 0);

    for (final c in callouts) {
      c.y += 38 * dt;
      c.life -= dt * 1.1;
    }
    callouts.removeWhere((c) => c.life <= 0);
  }

  void _checkWinConditions() {
    if (player1.cupsRemaining <= 0) {
      isGameOver = true;
      winnerLabel = player2 != null ? 'P2 GAGNE (P1 A TOUT CASSÉ !)' : 'PERDU — PLUS DE TASSES !';
      return;
    }

    if (mode == GameMode.solo && player1.finished) {
      isGameOver = true;
      winnerLabel = 'SERVICE RÉUSSI ! (${player1.cupsRemaining}/${player1.totalCups} tasses)';
      return;
    }

    if (player2 != null && player1.finished && player2!.finished) {
      isGameOver = true;
      final score1 = player1.cupsRemaining * 100 - player1.finishTime.round();
      final score2 = player2!.cupsRemaining * 100 - player2!.finishTime.round();
      winnerLabel = score1 >= score2 ? 'P1 REMPORTE LA COURSE !' : 'P2 REMPORTE LA COURSE !';
    }
  }
}
