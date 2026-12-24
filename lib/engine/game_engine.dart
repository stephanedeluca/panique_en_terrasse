import 'dart:math';
import '../models/game_models.dart';

class GameEngine {
  final LevelConfig level;
  final GameMode mode;
  final Random _rng;

  late WaiterState player1;
  WaiterState? player2;

  final List<Obstacle> obstacles = [];
  final List<BonusItem> bonuses = [];
  final List<double> passingTableXs = [];
  final List<FlyingCup> flyingCups = [];
  final List<ThrownBanana> thrownBananas = [];
  final List<CoffeeDroplet> droplets = [];
  final List<FloatingCallout> callouts = [];

  double elapsedTime = 0;
  double windForce = 0;
  double sabotageGustTimer = 0;
  bool isGameOver = false;
  String? winnerLabel;
  int earnedStars = 0;
  bool _firstFinishAwarded = false;

  final bool hasAntiSlipTray;
  final bool hasTurboSkates;

  // Callbacks pour feedback haptique / audio
  void Function()? onCupLost;
  void Function()? onJump;
  void Function()? onFinish;
  void Function()? onFootstep;
  void Function()? onWindGust;
  void Function(double proximity)? onChatterNearTable;

  GameEngine({
    required this.level,
    required this.mode,
    int seed = 42,
    this.hasAntiSlipTray = false,
    this.hasTurboSkates = false,
  }) : _rng = Random(seed) {
    _init();
  }

  void _init() {
    player1 = WaiterState(
      label: 'TOI',
      handicap: level.handicap,
      initialItems: List<TrayItem>.from(level.initialTrayItems),
    );

    if (mode == GameMode.vsBot || mode == GameMode.bluetooth) {
      player2 = WaiterState(
        label: 'ADVERSAIRE',
        handicap: level.handicap,
        initialItems: List<TrayItem>.from(level.initialTrayItems),
      );
      player2!.x = 85;
    }

    _generateObstacles();
  }

  void _generateObstacles() {
    obstacles.clear();
    bonuses.clear();
    if (level.scriptedBonusesBuilder != null) {
      bonuses.addAll(level.scriptedBonusesBuilder!());
    }
    passingTableXs.clear();
    for (double tx = 1150; tx < level.trackLength - 500; tx += 1150) {
      passingTableXs.add(tx);
    }
    if (level.scriptedObstaclesBuilder != null) {
      obstacles.addAll(level.scriptedObstaclesBuilder!());
      return;
    }
    double cursor = 460;
    int idx = 0;
    while (cursor < level.trackLength - 320) {
      final kindOnTrack = level.terrain.kindAt(cursor);
      // Pas d'obstacles sur les escaliers ni rampes raides, seulement sur les paliers
      if (kindOnTrack == TerrainSegmentKind.flat) {
        final roll = _rng.nextDouble();
        final ObstacleType type;
        double width = 64;
        double height = 22;
        PigeonBehavior pBehavior = PigeonBehavior.ground;
        double initDynY = 0;

        if (roll < 0.38) {
          type = ObstacleType.puddle;
          width = 74;
          height = 10;
        } else if (roll < 0.65) {
          type = ObstacleType.dog;
          width = 58;
          height = 34;
        } else {
          type = ObstacleType.pigeon;
          width = 46;
          height = 28;
          final bRoll = _rng.nextInt(4);
          pBehavior = PigeonBehavior.values[bRoll];
          if (pBehavior == PigeonBehavior.landing) {
            initDynY = 145;
          } else if (pBehavior == PigeonBehavior.flying) {
            initDynY = 142;
          }
        }

        obstacles.add(
          Obstacle(
            id: 'obs_$idx',
            x: cursor,
            width: width,
            height: height,
            type: type,
            pigeonBehavior: pBehavior,
            dynamicY: initDynY,
            wingPhase: _rng.nextDouble() * pi * 2,
          ),
        );
        idx++;
      }
      final spacing = level.handicap == WaiterHandicap.foot
          ? 290 + _rng.nextDouble() * 180
          : 320 + _rng.nextDouble() * 190;
      cursor += spacing;
    }
  }

  void injectOpponentBanana(double aheadOfX, {double? fromX, double? fromY}) {
    final targetX = (aheadOfX + 320).clamp(200.0, level.trackLength - 180.0);
    final targetY = level.terrain.heightAt(targetX);

    double startX;
    if (fromX != null && (fromX - targetX).abs() <= 680) {
      startX = fromX;
    } else if (player2 != null && (player2!.x - targetX).abs() <= 680) {
      startX = player2!.x;
    } else if (fromX != null && fromX > targetX) {
      startX = targetX + 360;
    } else {
      startX = max(40.0, aheadOfX - 180);
    }
    final startY = fromY ?? (level.terrain.heightAt(startX) + 88);

    thrownBananas.add(
      ThrownBanana(
        startX: startX,
        startY: startY,
        targetX: targetX,
        targetY: targetY,
      ),
    );
    callouts.add(FloatingCallout(x: startX, y: startY + 28, text: 'BANANE !'));
  }

  void injectOpponentGust() {
    sabotageGustTimer = 2.2;
    callouts.add(FloatingCallout(x: player1.x, y: player1.y + 105, text: 'RAFALE !'));
    onWindGust?.call();
  }

  void injectOpponentPigeon(double aheadOfX) {
    final px = (aheadOfX + 340).clamp(220.0, level.trackLength - 180.0);
    obstacles.add(
      Obstacle(
        id: 'pigeon_atk_${elapsedTime.toStringAsFixed(2)}_${obstacles.length}',
        x: px,
        width: 46,
        height: 28,
        type: ObstacleType.pigeon,
        pigeonBehavior: PigeonBehavior.landing,
        dynamicY: 150,
      ),
    );
    callouts.add(FloatingCallout(x: px, y: level.terrain.heightAt(px) + 155, text: 'PIGEON !'));
  }

  void step(double dt) {
    if (isGameOver) return;
    final clampedDt = dt.clamp(0.001, 0.05);
    elapsedTime += clampedDt;

    if (sabotageGustTimer > 0) {
      sabotageGustTimer = max(0, sabotageGustTimer - clampedDt);
    }

    // Rafales de vent périodiques + éventuelle rafale envoyée par l'adversaire
    if (level.windStrength > 0 || sabotageGustTimer > 0) {
      final baseWind = level.windStrength > 0
          ? sin(elapsedTime * 1.6) * level.windStrength +
              cos(elapsedTime * 3.1) * (level.windStrength * 0.35)
          : 0.0;
      final extraGust = sabotageGustTimer > 0 ? 0.55 * sin(elapsedTime * 8.0) : 0.0;
      windForce = baseWind + extraGust;
      if (windForce.abs() > 0.28) {
        onWindGust?.call();
      }
    } else {
      windForce = 0;
    }

    // Discussions lointaines près des tables de passage (faible -> moyen -> faible)
    for (final tx in passingTableXs) {
      final dist = (player1.x - tx).abs();
      if (dist < 320 && player1.speed > 10) {
        final proximity = (1.0 - dist / 320.0).clamp(0.0, 1.0);
        onChatterNearTable?.call(proximity);
        break;
      }
    }

    _updatePigeons(clampedDt);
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

    // Saut devant les obstacles proches (le bot ne voit pas les peaux de banane !)
    for (final obs in obstacles) {
      if (obs.type == ObstacleType.bananaPeel) continue;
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
    if (w.bonusTurboTimer > 0) {
      w.bonusTurboTimer = max(0, w.bonusTurboTimer - dt);
    }
    if (w.bonusMagnetTimer > 0) {
      w.bonusMagnetTimer = max(0, w.bonusMagnetTimer - dt);
    }

    // 1. Vitesse horizontale + effet de pente & inertie (en patins, on glisse loin !)
    final prevSpeed = w.speed;
    final prevX = w.x;
    final slope = level.terrain.slopeAt(w.x);
    final slopeEffect = -slope * (w.handicap == WaiterHandicap.foot ? 140.0 : 380.0);
    final shopSpeedMult = (isPrimary && hasTurboSkates) ? 1.10 : 1.0;
    final effectiveMaxSpeed =
        (w.bonusTurboTimer > 0 ? level.maxSpeed * 1.35 : level.maxSpeed) * shopSpeedMult;

    if (w.bonusTurboTimer > 0) {
      w.speed += level.acceleration * 1.25 * dt;
    } else if (w.throttleInput > 0) {
      w.speed += (level.acceleration * w.throttleInput + slopeEffect) * dt;
    } else if (w.throttleInput < 0) {
      final brakePower = w.handicap == WaiterHandicap.rollerSkates
          ? 145.0
          : level.friction * 2.8;
      w.speed += (brakePower * w.throttleInput + slopeEffect) * dt;
    } else {
      w.speed = max(0, w.speed - level.friction * 0.45 * dt + slopeEffect * dt);
    }

    w.speed = w.speed.clamp(0.0, effectiveMaxSpeed);
    w.x += w.speed * dt;
    final prevStrideStep = (w.stridePhase / pi).floor();
    w.stridePhase += (w.speed * 0.032 + 2.2) * dt;
    if (isPrimary && w.isGrounded && w.speed > 45 && (w.stridePhase / pi).floor() > prevStrideStep) {
      onFootstep?.call();
    }

    // 2. Saut & gravité avec jump buffer (0.13s) + coyote time (0.09s) pour une réactivité parfaite
    final groundY = level.terrain.heightAt(w.x);
    if (w.isGrounded) {
      w.coyoteTimer = 0.09;
    } else {
      w.coyoteTimer = max(0, w.coyoteTimer - dt);
    }

    if (w.jumpRequested) {
      w.jumpBufferTimer = 0.13;
      w.jumpRequested = false;
    } else {
      w.jumpBufferTimer = max(0, w.jumpBufferTimer - dt);
    }

    if (w.jumpBufferTimer > 0 && w.coyoteTimer > 0) {
      w.vy = 470;
      w.y = groundY + 1;
      w.isGrounded = false;
      w.jumpBufferTimer = 0;
      w.coyoteTimer = 0;
      w.trayAngularVel += 0.28;
      if (isPrimary) onJump?.call();
    }

    if (!w.isGrounded || w.y > groundY) {
      w.vy -= 1380 * dt;
      w.y += w.vy * dt;
      if (w.y <= groundY) {
        w.y = groundY;
        w.isGrounded = true;
        if (w.vy < -280) {
          w.trayAngularVel += (_rng.nextBool() ? 1 : -1) * 0.36;
        }
        w.vy = 0;
      }
    } else {
      w.y = groundY;
      w.isGrounded = true;
    }

    // 3. Physique du plateau (ou stabilisation auto si Café Turbo / Aimant actif)
    final accel = (w.speed - prevSpeed) / dt;
    if (w.bonusTurboTimer > 0 || w.bonusMagnetTimer > 0) {
      w.trayAngle *= (1 - 10 * dt).clamp(0.0, 1.0);
      w.trayAngularVel *= (1 - 10 * dt).clamp(0.0, 1.0);
    } else {
      final stabilityScale = (isPrimary && hasAntiSlipTray) ? 0.80 : 1.0;
      final inertiaTorque = -accel * 0.0012 * stabilityScale;
      final autoStabilize = -6.5 * w.trayAngle;
      final instability = (w.speed / level.maxSpeed) *
          (w.handicap == WaiterHandicap.foot ? 0.22 : 0.48) *
          stabilityScale *
          sin(elapsedTime * 5.2 + (isPrimary ? 0 : 1.7));

      w.trayAngularVel +=
          (inertiaTorque + autoStabilize + windForce * stabilityScale + instability) * dt;
      // Amortissement
      w.trayAngularVel *= (1 - 3.2 * dt).clamp(0.0, 1.0);
      w.trayAngle += w.trayAngularVel * dt;
    }

    // Limite physique (empêche le plateau de rentrer dans le visage à gauche)
    if (w.trayAngle < -0.34) {
      w.trayAngle = -0.34;
      w.trayAngularVel = w.trayAngularVel.abs() * 0.25;
    } else if (w.trayAngle > 0.78) {
      w.trayAngle = 0.78;
      w.trayAngularVel = -w.trayAngularVel.abs() * 0.25;
    }

    // 3b. Simulation physique du liquide (oscillateur ressort-amortisseur)
    final liquidForce = -28.0 * (w.liquidAngle - w.trayAngle) -
        4.2 * w.liquidVel +
        accel * 0.0014;
    w.liquidVel += liquidForce * dt;
    w.liquidAngle = (w.liquidAngle + w.liquidVel * dt).clamp(-0.65, 0.65);

    // 4. Collisions obstacles, éléments spéciaux (auvents / tapis turbo) & combo OLÉ !
    for (final obs in obstacles) {
      if (obs.triggered) continue;
      final obsGroundY = level.terrain.heightAt(obs.x);
      final hitX = (w.x - obs.x).abs() < (obs.width * 0.34 + 6);

      if (obs.type == ObstacleType.awningBounce) {
        if (hitX && (w.y - obsGroundY) < 34 && w.vy <= 120) {
          obs.triggered = true;
          w.vy = 640;
          w.y = obsGroundY + 4;
          w.isGrounded = false;
          if (isPrimary) {
            onJump?.call();
            callouts.add(FloatingCallout(x: w.x, y: w.y + 95, text: 'BOING !'));
          }
        }
        continue;
      }

      if (obs.type == ObstacleType.speedStrip) {
        if (hitX && (w.y - obsGroundY) < 18) {
          obs.triggered = true;
          w.speed = min(level.maxSpeed * 1.28, w.speed + 160);
          if (isPrimary) {
            callouts.add(FloatingCallout(x: w.x, y: w.y + 90, text: 'TURBO !'));
          }
        }
        continue;
      }

      // Bonus OLÉ ! si le joueur saute proprement par-dessus un obstacle au sol
      if (isPrimary &&
          prevX < obs.x &&
          w.x >= obs.x &&
          !w.isGrounded &&
          obs.type != ObstacleType.pigeon) {
        w.nearMissCombo++;
        w.bonusTips += 3;
        callouts.add(FloatingCallout(
          x: w.x,
          y: w.y + 92,
          text: w.nearMissCombo > 1 ? 'OLÉ ×${w.nearMissCombo} ! +3 €' : 'OLÉ ! +3 €',
        ));
      }

      if (w.stumbleTimer > 0) continue;

      final bool hitY;
      if (obs.type == ObstacleType.pigeon) {
        final pigeonY = obsGroundY + obs.dynamicY;
        hitY = (w.y - pigeonY).abs() < 26;
      } else if (obs.type == ObstacleType.gap) {
        hitY = (w.y - obsGroundY) < 10;
      } else {
        hitY = (w.y - obsGroundY) < (obs.height * 0.78);
      }

      if (hitX && hitY) {
        obs.triggered = true;
        if (obs.type == ObstacleType.gap) {
          w.vy = 260;
          w.isGrounded = false;
        }
        if (w.hasShield) {
          w.hasShield = false;
          if (isPrimary) {
            callouts.add(FloatingCallout(x: w.x, y: w.y + 95, text: 'CLOCHE !'));
          }
          break;
        }
        if (w.bonusTurboTimer > 0 && obs.type == ObstacleType.puddle) {
          // Le Café Turbo survole les flaques !
          break;
        }
        w.nearMissCombo = 0;
        w.stumbleTimer = 0.55;
        w.speed *= 0.52;
        w.trayAngularVel += (_rng.nextBool() ? 1 : -1) * 2.1;
        _spillCup(w, isPrimary: isPrimary, reason: obs.type == ObstacleType.gap ? 'TROU !' : 'OUPS !');
        break;
      }
    }

    // 4b. Bonus & pourboires à ramasser
    if (isPrimary) {
      for (final b in bonuses) {
        if (b.collected) continue;
        final by = level.terrain.heightAt(b.x) + b.yOffset;
        if ((w.x - b.x).abs() < 38 && (w.y + 42 - by).abs() < 52) {
          b.collected = true;
          switch (b.type) {
            case BonusType.espressoTurbo:
              w.bonusTurboTimer = 3.5;
              callouts.add(FloatingCallout(x: w.x, y: w.y + 95, text: 'CAFÉ TURBO !'));
              break;
            case BonusType.clocheShield:
              w.hasShield = true;
              callouts.add(FloatingCallout(x: w.x, y: w.y + 95, text: 'CLOCHE !'));
              break;
            case BonusType.tipCoin:
              w.bonusTips += 10;
              callouts.add(FloatingCallout(x: w.x, y: w.y + 95, text: '+10 € !'));
              break;
            case BonusType.trayMagnet:
              w.bonusMagnetTimer = 5.0;
              callouts.add(FloatingCallout(x: w.x, y: w.y + 95, text: 'AIMANT 5s !'));
              break;
            case BonusType.spareCup:
              if (w.trayItems.length < level.initialTrayItems.length) {
                final missing = level.initialTrayItems.firstWhere(
                  (initItem) => !w.trayItems.any((cur) => cur.id == initItem.id),
                  orElse: () => level.initialTrayItems.first,
                );
                w.trayItems.add(missing);
                callouts.add(FloatingCallout(x: w.x, y: w.y + 95, text: 'COMMANDE SAUVÉE !'));
              } else {
                w.bonusTips += 15;
                callouts.add(FloatingCallout(x: w.x, y: w.y + 95, text: 'POURBOIRE +15 € !'));
              }
              break;
          }
        }
      }
    }

    // 5. Perte de l'objet le plus instable si le plateau dépasse son seuil critique
    if (w.trayItems.isNotEmpty) {
      final minThreshold = w.trayItems
          .map((e) => e.stabilityThreshold)
          .reduce((a, b) => a < b ? a : b);
      if (w.trayAngle.abs() > minThreshold + 0.18) {
        w.overloadTimer += dt;
        if (w.overloadTimer > 0.75) {
          w.overloadTimer = 0;
          _spillCup(w, isPrimary: isPrimary, reason: 'CASSÉ !');
        }
      } else {
        w.overloadTimer = max(0, w.overloadTimer - dt * 1.8);
      }
    }

    w.panicLevel = (w.trayAngle.abs() / 0.65).clamp(0.0, 1.0);
    if (w.stumbleTimer > 0) w.panicLevel = 1.0;

    // 6. Arrivée
    if (w.x >= level.trackLength) {
      w.x = level.trackLength;
      w.finished = true;
      w.finishTime = elapsedTime;
      if (player2 != null && !_firstFinishAwarded) {
        _firstFinishAwarded = true;
        w.bonusTips += 15;
        if (isPrimary) {
          callouts.add(FloatingCallout(x: w.x, y: w.y + 100, text: 'PREMIER SERVI ! +15 €'));
        }
      }
      if (isPrimary) onFinish?.call();
    }
  }

  void _spillCup(WaiterState w, {required bool isPrimary, required String reason}) {
    if (w.trayItems.isEmpty) return;

    // L'objet le plus instable (seuil le plus bas, ex: bouteille de vin) tombe en premier
    int idxToDrop = 0;
    for (int i = 1; i < w.trayItems.length; i++) {
      if (w.trayItems[i].stabilityThreshold < w.trayItems[idxToDrop].stabilityThreshold) {
        idxToDrop = i;
      }
    }
    final dropped = w.trayItems.removeAt(idxToDrop);

    final edgeDir = w.trayAngle >= 0 ? 1.0 : -1.0;
    final spawnX = w.x + 92 + edgeDir * 24;
    final spawnY = w.y + 172;

    flyingCups.add(
      FlyingCup(
        x: spawnX,
        y: spawnY,
        vx: w.speed * 0.55 + (edgeDir > 0 ? 140 : 60),
        vy: 240 + _rng.nextDouble() * 80,
        rotation: w.trayAngle,
        vRot: edgeDir * 6.5,
        kind: dropped.kind,
      ),
    );

    for (int i = 0; i < 6; i++) {
      droplets.add(
        CoffeeDroplet(
          x: spawnX,
          y: spawnY,
          vx: w.speed * 0.4 + (_rng.nextDouble() - 0.5) * 160,
          vy: 90 + _rng.nextDouble() * 140,
        ),
      );
    }

    callouts.add(
      FloatingCallout(
        text: reason,
        x: w.x + 115,
        y: w.y + 235,
      ),
    );

    if (isPrimary) onCupLost?.call();
  }

  void _updatePigeons(double dt) {
    for (final obs in obstacles) {
      if (obs.type != ObstacleType.pigeon) continue;
      final dist = obs.x - player1.x;
      switch (obs.pigeonBehavior) {
        case PigeonBehavior.ground:
          obs.dynamicY = 0;
          break;
        case PigeonBehavior.takingOff:
          if (dist < 280) {
            obs.dynamicY = min(155, obs.dynamicY + 115 * dt);
            obs.wingPhase += 18 * dt;
          }
          break;
        case PigeonBehavior.landing:
          if (dist < 380 && obs.dynamicY > 0) {
            obs.dynamicY = max(0, obs.dynamicY - 105 * dt);
            obs.wingPhase += 16 * dt;
          }
          break;
        case PigeonBehavior.flying:
          obs.wingPhase += 17 * dt;
          obs.dynamicY = 142 + sin(elapsedTime * 3.8 + obs.x * 0.02) * 14;
          break;
      }
    }
  }

  void _updateParticles(double dt) {
    for (final cup in flyingCups) {
      cup.vy -= 880 * dt;
      cup.x += cup.vx * dt;
      cup.y += cup.vy * dt;
      cup.rotation += cup.vRot * dt;
    }
    flyingCups.removeWhere((c) => c.y < -20);

    for (final b in thrownBananas) {
      b.progress += dt / b.duration;
      if (b.progress >= 1.0) {
        obstacles.add(
          Obstacle(
            id: 'banana_${elapsedTime.toStringAsFixed(2)}_${obstacles.length}',
            x: b.targetX,
            width: 44,
            height: 16,
            type: ObstacleType.bananaPeel,
          ),
        );
      }
    }
    thrownBananas.removeWhere((b) => b.progress >= 1.0);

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
      winnerLabel = player2 != null
          ? 'ADVERSAIRE GAGNE (TU AS TOUT CASSÉ !)'
          : 'PERDU — PLUS DE TASSES !';
      return;
    }

    if (mode == GameMode.solo && player1.finished) {
      isGameOver = true;
      final zeroCasse = player1.cupsRemaining == player1.totalCups;
      if (zeroCasse) {
        player1.bonusTips += player1.score; // Bonus ZÉRO CASSE ×2 !
      }
      earnedStars = zeroCasse
          ? (elapsedTime <= level.goldTimeSeconds ? 3 : 2)
          : 1;
      winnerLabel = zeroCasse
          ? 'ZÉRO CASSE ×2 : +${player1.score} € !'
          : 'SERVICE PAYÉ : +${player1.score} € (${player1.cupsRemaining}/${player1.totalCups} livrés)';
      return;
    }

    if (player2 != null && player1.finished && player2!.finished) {
      isGameOver = true;
      final zeroCasse = player1.cupsRemaining == player1.totalCups;
      earnedStars = zeroCasse
          ? (elapsedTime <= level.goldTimeSeconds ? 3 : 2)
          : (player1.cupsRemaining > 0 ? 1 : 0);
      final score1 = player1.score * 10 - player1.finishTime.round();
      final score2 = player2!.score * 10 - player2!.finishTime.round();
      winnerLabel = score1 >= score2
          ? 'TU GAGNES ! (+${player1.score} €)'
          : 'ADVERSAIRE GAGNE ! (${player2!.score} €)';
    }
  }
}
