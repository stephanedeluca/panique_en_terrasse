import 'dart:ui';

enum GameMode {
  solo,
  vsBot,
  bluetooth,
}

enum WaiterHandicap {
  foot,
  rollerSkates,
  scooterWind,
}

enum ObstacleType {
  puddle,
  dog,
  pigeon,
  bananaPeel,
  awningBounce,
  speedStrip,
  gap,
}

enum BonusType {
  espressoTurbo,
  clocheShield,
  tipCoin,
  trayMagnet,
  spareCup,
}

class BonusItem {
  final String id;
  final double x;
  final double yOffset; // hauteur au-dessus du sol local
  final BonusType type;
  bool collected;

  BonusItem({
    required this.id,
    required this.x,
    required this.yOffset,
    required this.type,
    this.collected = false,
  });
}

enum PigeonBehavior {
  ground,
  takingOff,
  landing,
  flying,
}

enum TerrainSegmentKind {
  flat,
  ramp,
  stairs,
}

class TerrainSegment {
  final double startX;
  final double endX;
  final double startY;
  final double endY;
  final TerrainSegmentKind kind;
  final int steps;

  const TerrainSegment({
    required this.startX,
    required this.endX,
    required this.startY,
    required this.endY,
    required this.kind,
    this.steps = 1,
  });

  double heightAt(double x) {
    if (x <= startX) return startY;
    if (x >= endX) return endY;
    final t = (x - startX) / (endX - startX);
    if (kind == TerrainSegmentKind.stairs && steps > 1) {
      final stepIdx = (t * steps).floor().clamp(0, steps - 1);
      // Chaque palier monte/descend par paliers nets
      return startY + (endY - startY) * ((stepIdx + 1) / steps);
    }
    return startY + (endY - startY) * t;
  }

  double get slope {
    final dx = endX - startX;
    if (dx <= 0.001) return 0;
    return (endY - startY) / dx;
  }
}

class TerrainProfile {
  final List<TerrainSegment> segments;

  const TerrainProfile(this.segments);

  double heightAt(double x) {
    if (segments.isEmpty) return 0;
    if (x <= segments.first.startX) return segments.first.startY;
    for (final s in segments) {
      if (x <= s.endX) return s.heightAt(x);
    }
    return segments.last.endY;
  }

  double slopeAt(double x) {
    for (final s in segments) {
      if (x >= s.startX && x <= s.endX) return s.slope;
    }
    return 0;
  }

  TerrainSegmentKind kindAt(double x) {
    for (final s in segments) {
      if (x >= s.startX && x <= s.endX) return s.kind;
    }
    return TerrainSegmentKind.flat;
  }
}

enum TrayItemKind {
  croissant,
  coffeeCup,
  waterGlass,
  teapot,
  wineBottle,
  vipCake,
}

class TrayItem {
  final String id;
  final TrayItemKind kind;
  final double slotOffsetX;

  const TrayItem({
    required this.id,
    required this.kind,
    required this.slotOffsetX,
  });

  int get points {
    switch (kind) {
      case TrayItemKind.croissant:
        return 4;
      case TrayItemKind.coffeeCup:
        return 6;
      case TrayItemKind.waterGlass:
        return 5;
      case TrayItemKind.teapot:
        return 12;
      case TrayItemKind.wineBottle:
        return 25;
      case TrayItemKind.vipCake:
        return 50;
    }
  }

  /// Angle critique (radians) à partir duquel cet objet risque de tomber.
  /// Plus l'objet est haut/instable, plus le seuil est bas.
  double get stabilityThreshold {
    switch (kind) {
      case TrayItemKind.croissant:
        return 0.44;
      case TrayItemKind.coffeeCup:
        return 0.34;
      case TrayItemKind.waterGlass:
        return 0.27;
      case TrayItemKind.teapot:
        return 0.23;
      case TrayItemKind.wineBottle:
        return 0.18;
      case TrayItemKind.vipCake:
        return 0.19;
    }
  }
}

class Obstacle {
  final String id;
  final double x;
  final double width;
  final double height;
  final int stepsCount;
  final ObstacleType type;
  final PigeonBehavior pigeonBehavior;
  double dynamicY;
  double wingPhase;
  bool triggered;

  Obstacle({
    required this.id,
    required this.x,
    required this.width,
    required this.height,
    this.stepsCount = 1,
    required this.type,
    this.pigeonBehavior = PigeonBehavior.ground,
    this.dynamicY = 0,
    this.wingPhase = 0,
    this.triggered = false,
  });
}

class ThrownBanana {
  final double startX;
  final double startY;
  final double targetX;
  final double targetY;
  double progress;
  final double duration;
  final double arcHeight;

  ThrownBanana({
    required this.startX,
    required this.startY,
    required this.targetX,
    required this.targetY,
    this.progress = 0.0,
    this.duration = 0.72,
    this.arcHeight = 145.0,
  });

  double get x => startX + (targetX - startX) * progress;
  double get y =>
      startY + (targetY - startY) * progress + 4 * arcHeight * progress * (1 - progress);
}

class LevelConfig {
  final int index;
  final String title;
  final String subtitle;
  final Color backgroundColor;
  final WaiterHandicap handicap;
  final double trackLength;
  final double maxSpeed;
  final double acceleration;
  final double friction;
  final double windStrength;
  final List<TrayItem> initialTrayItems;
  final TerrainProfile terrain;
  final double goldTimeSeconds;
  final List<Obstacle> Function()? scriptedObstaclesBuilder;
  final List<BonusItem> Function()? scriptedBonusesBuilder;
  int get totalCups => initialTrayItems.length;

  const LevelConfig({
    required this.index,
    required this.title,
    required this.subtitle,
    required this.backgroundColor,
    required this.handicap,
    required this.trackLength,
    required this.maxSpeed,
    required this.acceleration,
    required this.friction,
    required this.windStrength,
    required this.initialTrayItems,
    required this.terrain,
    this.goldTimeSeconds = 18.0,
    this.scriptedObstaclesBuilder,
    this.scriptedBonusesBuilder,
  });

  static List<Obstacle> _lvl1Obstacles() => [
        // Acte 1 : Apprentissage sûr (flaque puis pigeon au sol)
        Obstacle(id: 'l1_1', x: 500, width: 70, height: 10, type: ObstacleType.puddle),
        Obstacle(id: 'l1_2', x: 820, width: 46, height: 28, type: ObstacleType.pigeon, pigeonBehavior: PigeonBehavior.ground),
        // Acte 2 : Palier haut après rampe (chien + pigeon en vol)
        Obstacle(id: 'l1_3', x: 1420, width: 56, height: 32, type: ObstacleType.dog),
        Obstacle(id: 'l1_4', x: 1730, width: 46, height: 28, type: ObstacleType.pigeon, pigeonBehavior: PigeonBehavior.flying, dynamicY: 142),
        // Acte 3 : Descente escalier + final rythmé
        Obstacle(id: 'l1_5', x: 2260, width: 72, height: 10, type: ObstacleType.puddle),
        Obstacle(id: 'l1_6', x: 2580, width: 46, height: 28, type: ObstacleType.pigeon, pigeonBehavior: PigeonBehavior.takingOff),
        Obstacle(id: 'l1_7', x: 2900, width: 56, height: 32, type: ObstacleType.dog),
      ];

  static List<Obstacle> _lvl2Obstacles() => [
        // Acte 1 : Mise en jambe en patins + tapis accélérateur
        Obstacle(id: 'l2_1', x: 510, width: 72, height: 10, type: ObstacleType.puddle),
        // Acte 2 : Palier haut puis grande descente rapide avec tapis turbo !
        Obstacle(id: 'l2_2', x: 1120, width: 58, height: 34, type: ObstacleType.dog),
        Obstacle(id: 'l2_s1', x: 1620, width: 110, height: 8, type: ObstacleType.speedStrip),
        Obstacle(id: 'l2_3', x: 2460, width: 46, height: 28, type: ObstacleType.pigeon, pigeonBehavior: PigeonBehavior.flying, dynamicY: 142),
        Obstacle(id: 'l2_4', x: 2720, width: 74, height: 10, type: ObstacleType.puddle),
        // Acte 3 : Remontée & finition
        Obstacle(id: 'l2_5', x: 3680, width: 46, height: 28, type: ObstacleType.pigeon, pigeonBehavior: PigeonBehavior.landing, dynamicY: 145),
        Obstacle(id: 'l2_6', x: 3980, width: 58, height: 34, type: ObstacleType.dog),
        Obstacle(id: 'l2_7', x: 4540, width: 72, height: 10, type: ObstacleType.puddle),
      ];

  static List<Obstacle> _lvl3Obstacles() => [
        // Toits & Auvents : auvents rebondissants + brèche à sauter !
        Obstacle(id: 'l3_1', x: 520, width: 72, height: 10, type: ObstacleType.puddle),
        Obstacle(id: 'l3_a1', x: 1120, width: 88, height: 22, type: ObstacleType.awningBounce),
        Obstacle(id: 'l3_2', x: 1320, width: 58, height: 34, type: ObstacleType.dog),
        Obstacle(id: 'l3_3', x: 1660, width: 46, height: 28, type: ObstacleType.pigeon, pigeonBehavior: PigeonBehavior.takingOff),
        Obstacle(id: 'l3_g1', x: 2040, width: 84, height: 20, type: ObstacleType.gap),
        Obstacle(id: 'l3_4', x: 2380, width: 46, height: 28, type: ObstacleType.pigeon, pigeonBehavior: PigeonBehavior.flying, dynamicY: 142),
        Obstacle(id: 'l3_a2', x: 2660, width: 88, height: 22, type: ObstacleType.awningBounce),
        Obstacle(id: 'l3_5', x: 2820, width: 74, height: 10, type: ObstacleType.puddle),
        Obstacle(id: 'l3_6', x: 3440, width: 46, height: 28, type: ObstacleType.pigeon, pigeonBehavior: PigeonBehavior.ground),
        Obstacle(id: 'l3_7', x: 3820, width: 58, height: 34, type: ObstacleType.dog),
        Obstacle(id: 'l3_8', x: 4560, width: 46, height: 28, type: ObstacleType.pigeon, pigeonBehavior: PigeonBehavior.landing, dynamicY: 145),
      ];

  static List<Obstacle> _lvl4Obstacles() => [
        // Tempête & rafales : tapis turbo + auvent + bourrasques
        Obstacle(id: 'l4_1', x: 500, width: 72, height: 10, type: ObstacleType.puddle),
        Obstacle(id: 'l4_2', x: 1200, width: 46, height: 28, type: ObstacleType.pigeon, pigeonBehavior: PigeonBehavior.flying, dynamicY: 142),
        Obstacle(id: 'l4_s1', x: 2050, width: 110, height: 8, type: ObstacleType.speedStrip),
        Obstacle(id: 'l4_3', x: 2560, width: 58, height: 34, type: ObstacleType.dog),
        Obstacle(id: 'l4_a1', x: 2820, width: 88, height: 22, type: ObstacleType.awningBounce),
        Obstacle(id: 'l4_4', x: 2960, width: 74, height: 10, type: ObstacleType.puddle),
        Obstacle(id: 'l4_5', x: 3560, width: 46, height: 28, type: ObstacleType.pigeon, pigeonBehavior: PigeonBehavior.takingOff),
        Obstacle(id: 'l4_6', x: 3920, width: 58, height: 34, type: ObstacleType.dog),
        Obstacle(id: 'l4_7', x: 4720, width: 46, height: 28, type: ObstacleType.pigeon, pigeonBehavior: PigeonBehavior.flying, dynamicY: 142),
      ];

  static List<Obstacle> _lvl5Obstacles() => [
        // VIP Nocturne : brèches, auvent, tapis turbo, pigeons & éclairs !
        Obstacle(id: 'l5_1', x: 520, width: 74, height: 10, type: ObstacleType.puddle),
        Obstacle(id: 'l5_g1', x: 960, width: 86, height: 20, type: ObstacleType.gap),
        Obstacle(id: 'l5_s1', x: 1460, width: 110, height: 8, type: ObstacleType.speedStrip),
        Obstacle(id: 'l5_2', x: 2080, width: 58, height: 34, type: ObstacleType.dog),
        Obstacle(id: 'l5_a1', x: 2420, width: 88, height: 22, type: ObstacleType.awningBounce),
        Obstacle(id: 'l5_3', x: 2580, width: 46, height: 28, type: ObstacleType.pigeon, pigeonBehavior: PigeonBehavior.flying, dynamicY: 142),
        Obstacle(id: 'l5_g2', x: 3200, width: 88, height: 20, type: ObstacleType.gap),
        Obstacle(id: 'l5_4', x: 3760, width: 46, height: 28, type: ObstacleType.pigeon, pigeonBehavior: PigeonBehavior.takingOff),
        Obstacle(id: 'l5_5', x: 4220, width: 58, height: 34, type: ObstacleType.dog),
        Obstacle(id: 'l5_6', x: 4860, width: 46, height: 28, type: ObstacleType.pigeon, pigeonBehavior: PigeonBehavior.ground),
      ];

  static List<BonusItem> _lvl1Bonuses() => [
        BonusItem(id: 'b1_1', x: 500, yOffset: 92, type: BonusType.tipCoin),
        BonusItem(id: 'b1_2', x: 1580, yOffset: 42, type: BonusType.espressoTurbo),
        BonusItem(id: 'b1_3', x: 2900, yOffset: 95, type: BonusType.tipCoin),
      ];

  static List<BonusItem> _lvl2Bonuses() => [
        BonusItem(id: 'b2_1', x: 1120, yOffset: 98, type: BonusType.tipCoin),
        BonusItem(id: 'b2_2', x: 2020, yOffset: 46, type: BonusType.clocheShield),
        BonusItem(id: 'b2_3', x: 3120, yOffset: 48, type: BonusType.trayMagnet),
        BonusItem(id: 'b2_4', x: 3780, yOffset: 52, type: BonusType.espressoTurbo),
        BonusItem(id: 'b2_5', x: 4540, yOffset: 92, type: BonusType.tipCoin),
      ];

  static List<BonusItem> _lvl3Bonuses() => [
        BonusItem(id: 'b3_1', x: 1290, yOffset: 132, type: BonusType.tipCoin),
        BonusItem(id: 'b3_2', x: 2040, yOffset: 108, type: BonusType.trayMagnet),
        BonusItem(id: 'b3_3', x: 2800, yOffset: 136, type: BonusType.tipCoin),
        BonusItem(id: 'b3_4', x: 3620, yOffset: 46, type: BonusType.clocheShield),
        BonusItem(id: 'b3_5', x: 4180, yOffset: 46, type: BonusType.spareCup),
      ];

  static List<BonusItem> _lvl4Bonuses() => [
        BonusItem(id: 'b4_1', x: 1260, yOffset: 44, type: BonusType.clocheShield),
        BonusItem(id: 'b4_2', x: 2560, yOffset: 98, type: BonusType.tipCoin),
        BonusItem(id: 'b4_3', x: 2950, yOffset: 136, type: BonusType.tipCoin),
        BonusItem(id: 'b4_4', x: 3300, yOffset: 46, type: BonusType.trayMagnet),
        BonusItem(id: 'b4_5', x: 3740, yOffset: 46, type: BonusType.espressoTurbo),
      ];

  static List<BonusItem> _lvl5Bonuses() => [
        BonusItem(id: 'b5_1', x: 960, yOffset: 105, type: BonusType.tipCoin),
        BonusItem(id: 'b5_2', x: 1800, yOffset: 46, type: BonusType.trayMagnet),
        BonusItem(id: 'b5_3', x: 2550, yOffset: 138, type: BonusType.clocheShield),
        BonusItem(id: 'b5_4', x: 3500, yOffset: 46, type: BonusType.spareCup),
        BonusItem(id: 'b5_5', x: 4220, yOffset: 98, type: BonusType.tipCoin),
      ];

  static const List<LevelConfig> levels = [
    LevelConfig(
      index: 1,
      title: 'NIVEAU 1 : TERRASSE MATINALE',
      subtitle: 'À pied — Apprentissage fluide & petites rampes',
      backgroundColor: Color(0xFF0044A5),
      handicap: WaiterHandicap.foot,
      trackLength: 3400,
      maxSpeed: 350,
      acceleration: 440,
      friction: 320,
      windStrength: 0.0,
      initialTrayItems: [
        TrayItem(id: 'n1_cr', kind: TrayItemKind.croissant, slotOffsetX: -66),
        TrayItem(id: 'n1_c1', kind: TrayItemKind.coffeeCup, slotOffsetX: 4),
        TrayItem(id: 'n1_g1', kind: TrayItemKind.waterGlass, slotOffsetX: 74),
      ],
      terrain: TerrainProfile([
        TerrainSegment(startX: 0, endX: 900, startY: 0, endY: 0, kind: TerrainSegmentKind.flat),
        TerrainSegment(startX: 900, endX: 1280, startY: 0, endY: 48, kind: TerrainSegmentKind.ramp),
        TerrainSegment(startX: 1280, endX: 1850, startY: 48, endY: 48, kind: TerrainSegmentKind.flat),
        TerrainSegment(startX: 1850, endX: 2120, startY: 48, endY: 0, kind: TerrainSegmentKind.stairs, steps: 3),
        TerrainSegment(startX: 2120, endX: 3000, startY: 0, endY: 0, kind: TerrainSegmentKind.flat),
        TerrainSegment(startX: 3000, endX: 3260, startY: 0, endY: 32, kind: TerrainSegmentKind.ramp),
        TerrainSegment(startX: 3260, endX: 3600, startY: 32, endY: 32, kind: TerrainSegmentKind.flat),
      ]),
      goldTimeSeconds: 13.5,
      scriptedObstaclesBuilder: _lvl1Obstacles,
      scriptedBonusesBuilder: _lvl1Bonuses,
    ),
    LevelConfig(
      index: 2,
      title: 'NIVEAU 2 : RUSH DU MIDI',
      subtitle: 'Patins à roulettes — Grande descente & inertie',
      backgroundColor: Color(0xFF003285),
      handicap: WaiterHandicap.rollerSkates,
      trackLength: 4800,
      maxSpeed: 500,
      acceleration: 250,
      friction: 28,
      windStrength: 0.12,
      initialTrayItems: [
        TrayItem(id: 'n2_c1', kind: TrayItemKind.coffeeCup, slotOffsetX: -76),
        TrayItem(id: 'n2_tp', kind: TrayItemKind.teapot, slotOffsetX: 0),
        TrayItem(id: 'n2_g1', kind: TrayItemKind.waterGlass, slotOffsetX: 78),
      ],
      terrain: TerrainProfile([
        TerrainSegment(startX: 0, endX: 600, startY: 0, endY: 0, kind: TerrainSegmentKind.flat),
        TerrainSegment(startX: 600, endX: 950, startY: 0, endY: 72, kind: TerrainSegmentKind.stairs, steps: 4),
        TerrainSegment(startX: 950, endX: 1380, startY: 72, endY: 72, kind: TerrainSegmentKind.flat),
        TerrainSegment(startX: 1380, endX: 2280, startY: 72, endY: -55, kind: TerrainSegmentKind.ramp),
        TerrainSegment(startX: 2280, endX: 2880, startY: -55, endY: -55, kind: TerrainSegmentKind.flat),
        TerrainSegment(startX: 2880, endX: 3520, startY: -55, endY: 60, kind: TerrainSegmentKind.ramp),
        TerrainSegment(startX: 3520, endX: 4120, startY: 60, endY: 60, kind: TerrainSegmentKind.flat),
        TerrainSegment(startX: 4120, endX: 4420, startY: 60, endY: 0, kind: TerrainSegmentKind.stairs, steps: 3),
        TerrainSegment(startX: 4420, endX: 5000, startY: 0, endY: 0, kind: TerrainSegmentKind.flat),
      ]),
      goldTimeSeconds: 14.5,
      scriptedObstaclesBuilder: _lvl2Obstacles,
      scriptedBonusesBuilder: _lvl2Bonuses,
    ),
    LevelConfig(
      index: 3,
      title: 'NIVEAU 3 : TOITS & AUVENTS',
      subtitle: 'Patins + Auvents rebondissants & pourboires aériens',
      backgroundColor: Color(0xFF0A2463),
      handicap: WaiterHandicap.rollerSkates,
      trackLength: 5000,
      maxSpeed: 520,
      acceleration: 270,
      friction: 32,
      windStrength: 0.22,
      initialTrayItems: [
        TrayItem(id: 'n3q_cr', kind: TrayItemKind.croissant, slotOffsetX: -108),
        TrayItem(id: 'n3q_c1', kind: TrayItemKind.coffeeCup, slotOffsetX: -36),
        TrayItem(id: 'n3q_tp', kind: TrayItemKind.teapot, slotOffsetX: 36),
        TrayItem(id: 'n3q_g1', kind: TrayItemKind.waterGlass, slotOffsetX: 108),
      ],
      terrain: TerrainProfile([
        TerrainSegment(startX: 0, endX: 620, startY: 0, endY: 0, kind: TerrainSegmentKind.flat),
        TerrainSegment(startX: 620, endX: 1040, startY: 0, endY: 56, kind: TerrainSegmentKind.ramp),
        TerrainSegment(startX: 1040, endX: 1420, startY: 56, endY: 56, kind: TerrainSegmentKind.flat),
        TerrainSegment(startX: 1420, endX: 1840, startY: 56, endY: -36, kind: TerrainSegmentKind.ramp),
        TerrainSegment(startX: 1840, endX: 2220, startY: -36, endY: -36, kind: TerrainSegmentKind.flat),
        TerrainSegment(startX: 2220, endX: 2920, startY: -36, endY: -36, kind: TerrainSegmentKind.flat),
        TerrainSegment(startX: 2920, endX: 3280, startY: -36, endY: 54, kind: TerrainSegmentKind.stairs, steps: 4),
        TerrainSegment(startX: 3280, endX: 4000, startY: 54, endY: 54, kind: TerrainSegmentKind.flat),
        TerrainSegment(startX: 4000, endX: 4400, startY: 54, endY: 0, kind: TerrainSegmentKind.ramp),
        TerrainSegment(startX: 4400, endX: 5200, startY: 0, endY: 0, kind: TerrainSegmentKind.flat),
      ]),
      goldTimeSeconds: 15.0,
      scriptedObstaclesBuilder: _lvl3Obstacles,
      scriptedBonusesBuilder: _lvl3Bonuses,
    ),
    LevelConfig(
      index: 4,
      title: 'NIVEAU 4 : TEMPÊTE EN TERRASSE',
      subtitle: 'Trottinette & Rafales — Dénivelés extrêmes & Grand Cru',
      backgroundColor: Color(0xFF9E1B32),
      handicap: WaiterHandicap.scooterWind,
      trackLength: 5200,
      maxSpeed: 540,
      acceleration: 390,
      friction: 140,
      windStrength: 0.42,
      initialTrayItems: [
        TrayItem(id: 'n4_cr', kind: TrayItemKind.croissant, slotOffsetX: -112),
        TrayItem(id: 'n4_wb', kind: TrayItemKind.wineBottle, slotOffsetX: -40),
        TrayItem(id: 'n4_tp', kind: TrayItemKind.teapot, slotOffsetX: 36),
        TrayItem(id: 'n4_g2', kind: TrayItemKind.waterGlass, slotOffsetX: 112),
      ],
      terrain: TerrainProfile([
        TerrainSegment(startX: 0, endX: 580, startY: 0, endY: 0, kind: TerrainSegmentKind.flat),
        TerrainSegment(startX: 580, endX: 1020, startY: 0, endY: 88, kind: TerrainSegmentKind.ramp),
        TerrainSegment(startX: 1020, endX: 1420, startY: 88, endY: 88, kind: TerrainSegmentKind.flat),
        TerrainSegment(startX: 1420, endX: 1780, startY: 88, endY: 0, kind: TerrainSegmentKind.stairs, steps: 5),
        TerrainSegment(startX: 1780, endX: 2350, startY: 0, endY: -56, kind: TerrainSegmentKind.ramp),
        TerrainSegment(startX: 2350, endX: 3000, startY: -56, endY: -56, kind: TerrainSegmentKind.flat),
        TerrainSegment(startX: 3000, endX: 3360, startY: -56, endY: 44, kind: TerrainSegmentKind.stairs, steps: 4),
        TerrainSegment(startX: 3360, endX: 4060, startY: 44, endY: 44, kind: TerrainSegmentKind.flat),
        TerrainSegment(startX: 4060, endX: 4540, startY: 44, endY: 110, kind: TerrainSegmentKind.ramp),
        TerrainSegment(startX: 4540, endX: 5400, startY: 110, endY: 110, kind: TerrainSegmentKind.flat),
      ]),
      goldTimeSeconds: 15.5,
      scriptedObstaclesBuilder: _lvl4Obstacles,
      scriptedBonusesBuilder: _lvl4Bonuses,
    ),
    LevelConfig(
      index: 5,
      title: 'NIVEAU 5 : SERVICE VIP NOCTURNE',
      subtitle: 'Trottinette de nuit — Brèches, éclairs & Pièce Montée (50 €)',
      backgroundColor: Color(0xFF0D1321),
      handicap: WaiterHandicap.scooterWind,
      trackLength: 5400,
      maxSpeed: 560,
      acceleration: 410,
      friction: 145,
      windStrength: 0.48,
      initialTrayItems: [
        TrayItem(id: 'n5_cr', kind: TrayItemKind.croissant, slotOffsetX: -112),
        TrayItem(id: 'n5_vc', kind: TrayItemKind.vipCake, slotOffsetX: -36),
        TrayItem(id: 'n5_wb', kind: TrayItemKind.wineBottle, slotOffsetX: 40),
        TrayItem(id: 'n5_g2', kind: TrayItemKind.waterGlass, slotOffsetX: 112),
      ],
      terrain: TerrainProfile([
        TerrainSegment(startX: 0, endX: 600, startY: 0, endY: 0, kind: TerrainSegmentKind.flat),
        TerrainSegment(startX: 600, endX: 1200, startY: 0, endY: 0, kind: TerrainSegmentKind.flat),
        TerrainSegment(startX: 1200, endX: 1650, startY: 0, endY: -48, kind: TerrainSegmentKind.ramp),
        TerrainSegment(startX: 1650, endX: 2800, startY: -48, endY: -48, kind: TerrainSegmentKind.flat),
        TerrainSegment(startX: 2800, endX: 3500, startY: -48, endY: 50, kind: TerrainSegmentKind.flat),
        TerrainSegment(startX: 3500, endX: 3920, startY: 50, endY: 96, kind: TerrainSegmentKind.stairs, steps: 4),
        TerrainSegment(startX: 3920, endX: 5600, startY: 96, endY: 96, kind: TerrainSegmentKind.flat),
      ]),
      goldTimeSeconds: 16.0,
      scriptedObstaclesBuilder: _lvl5Obstacles,
      scriptedBonusesBuilder: _lvl5Bonuses,
    ),
  ];
}

class FlyingCup {
  double x;
  double y;
  double vx;
  double vy;
  double rotation;
  double vRot;
  TrayItemKind kind;

  FlyingCup({
    required this.x,
    required this.y,
    required this.vx,
    required this.vy,
    required this.rotation,
    required this.vRot,
    this.kind = TrayItemKind.coffeeCup,
  });

  bool get isGlass => kind == TrayItemKind.waterGlass;
}

class CoffeeDroplet {
  double x;
  double y;
  double vx;
  double vy;
  double life;

  CoffeeDroplet({
    required this.x,
    required this.y,
    required this.vx,
    required this.vy,
    this.life = 1.0,
  });
}

class FloatingCallout {
  final String text;
  double x;
  double y;
  double life;

  FloatingCallout({
    required this.text,
    required this.x,
    required this.y,
    this.life = 1.0,
  });
}

class WaiterState {
  final String label;
  final WaiterHandicap handicap;
  double x = 120;
  double y = 0; // Hauteur au-dessus du sol (>= 0)
  double vy = 0;
  double speed = 0;
  double trayAngle = 0; // Radians
  double trayAngularVel = 0;
  double liquidAngle = 0; // Inclinaison dynamique du liquide (simulation)
  double liquidVel = 0;
  double stridePhase = 0;
  double panicLevel = 0;
  double stumbleTimer = 0;
  double overloadTimer = 0;
  double jumpBufferTimer = 0;
  double coyoteTimer = 0;
  double bonusTurboTimer = 0;
  double bonusMagnetTimer = 0;
  bool hasShield = false;
  int bonusTips = 0;
  int nearMissCombo = 0;
  final List<TrayItem> trayItems;
  int get cupsRemaining => trayItems.length;
  int get score => trayItems.fold(0, (sum, item) => sum + item.points) + bonusTips;
  final int totalCups;
  bool finished = false;
  double finishTime = 0;

  // Contrôles courants (-1..1)
  double balanceInput = 0;
  double throttleInput = 0; // -1 frein, 0 neutre, +1 accélérer
  bool jumpRequested = false;

  WaiterState({
    required this.label,
    required this.handicap,
    List<TrayItem>? initialItems,
  })  : trayItems = initialItems ??
            [
              const TrayItem(id: 'coffee_1', kind: TrayItemKind.coffeeCup, slotOffsetX: -36),
              const TrayItem(id: 'water_1', kind: TrayItemKind.waterGlass, slotOffsetX: 42),
            ],
        totalCups = (initialItems?.length ?? 2);

  bool isGrounded = true;

  bool get isDanger => trayAngle.abs() > 0.34 || stumbleTimer > 0;
}
