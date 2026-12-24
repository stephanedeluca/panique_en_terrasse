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
  });

  static const List<LevelConfig> levels = [
    LevelConfig(
      index: 1,
      title: 'NIVEAU 1 : TERRASSE MATINALE',
      subtitle: 'À pied — Petites rampes et escalier doux',
      backgroundColor: Color(0xFF0044A5),
      handicap: WaiterHandicap.foot,
      trackLength: 3200,
      maxSpeed: 340,
      acceleration: 420,
      friction: 320,
      windStrength: 0.0,
      initialTrayItems: [
        TrayItem(id: 'n1_cr', kind: TrayItemKind.croissant, slotOffsetX: -66),
        TrayItem(id: 'n1_c1', kind: TrayItemKind.coffeeCup, slotOffsetX: 4),
        TrayItem(id: 'n1_g1', kind: TrayItemKind.waterGlass, slotOffsetX: 74),
      ],
      terrain: TerrainProfile([
        TerrainSegment(startX: 0, endX: 700, startY: 0, endY: 0, kind: TerrainSegmentKind.flat),
        TerrainSegment(startX: 700, endX: 1100, startY: 0, endY: 48, kind: TerrainSegmentKind.ramp),
        TerrainSegment(startX: 1100, endX: 1600, startY: 48, endY: 48, kind: TerrainSegmentKind.flat),
        TerrainSegment(startX: 1600, endX: 1850, startY: 48, endY: 0, kind: TerrainSegmentKind.stairs, steps: 3),
        TerrainSegment(startX: 1850, endX: 2500, startY: 0, endY: 0, kind: TerrainSegmentKind.flat),
        TerrainSegment(startX: 2500, endX: 2800, startY: 0, endY: 36, kind: TerrainSegmentKind.ramp),
        TerrainSegment(startX: 2800, endX: 3400, startY: 36, endY: 36, kind: TerrainSegmentKind.flat),
      ]),
    ),
    LevelConfig(
      index: 2,
      title: 'NIVEAU 2 : RUSH DU MIDI',
      subtitle: 'Patins à roulettes — Forte inertie : anticipez vos freinages sur les rampes !',
      backgroundColor: Color(0xFF003285),
      handicap: WaiterHandicap.rollerSkates,
      trackLength: 4800,
      maxSpeed: 500,
      acceleration: 240,
      friction: 28,
      windStrength: 0.12,
      initialTrayItems: [
        TrayItem(id: 'n2_c1', kind: TrayItemKind.coffeeCup, slotOffsetX: -76),
        TrayItem(id: 'n2_tp', kind: TrayItemKind.teapot, slotOffsetX: 0),
        TrayItem(id: 'n2_g1', kind: TrayItemKind.waterGlass, slotOffsetX: 78),
      ],
      terrain: TerrainProfile([
        TerrainSegment(startX: 0, endX: 550, startY: 0, endY: 0, kind: TerrainSegmentKind.flat),
        TerrainSegment(startX: 550, endX: 900, startY: 0, endY: 72, kind: TerrainSegmentKind.stairs, steps: 4),
        TerrainSegment(startX: 900, endX: 1350, startY: 72, endY: 72, kind: TerrainSegmentKind.flat),
        TerrainSegment(startX: 1350, endX: 2250, startY: 72, endY: -55, kind: TerrainSegmentKind.ramp),
        TerrainSegment(startX: 2250, endX: 2750, startY: -55, endY: -55, kind: TerrainSegmentKind.flat),
        TerrainSegment(startX: 2750, endX: 3450, startY: -55, endY: 60, kind: TerrainSegmentKind.ramp),
        TerrainSegment(startX: 3450, endX: 3950, startY: 60, endY: 60, kind: TerrainSegmentKind.flat),
        TerrainSegment(startX: 3950, endX: 4250, startY: 60, endY: 0, kind: TerrainSegmentKind.stairs, steps: 3),
        TerrainSegment(startX: 4250, endX: 5000, startY: 0, endY: 0, kind: TerrainSegmentKind.flat),
      ]),
    ),
    LevelConfig(
      index: 3,
      title: 'NIVEAU 3 : TEMPÊTE EN TERRASSE',
      subtitle: 'Trottinette & Rafales — Dénivelés extrêmes & 4 commandes',
      backgroundColor: Color(0xFF9E1B32),
      handicap: WaiterHandicap.scooterWind,
      trackLength: 4800,
      maxSpeed: 540,
      acceleration: 390,
      friction: 140,
      windStrength: 0.45,
      initialTrayItems: [
        TrayItem(id: 'n3_cr', kind: TrayItemKind.croissant, slotOffsetX: -112),
        TrayItem(id: 'n3_wb', kind: TrayItemKind.wineBottle, slotOffsetX: -40),
        TrayItem(id: 'n3_tp', kind: TrayItemKind.teapot, slotOffsetX: 36),
        TrayItem(id: 'n3_g2', kind: TrayItemKind.waterGlass, slotOffsetX: 112),
      ],
      terrain: TerrainProfile([
        TerrainSegment(startX: 0, endX: 500, startY: 0, endY: 0, kind: TerrainSegmentKind.flat),
        TerrainSegment(startX: 500, endX: 950, startY: 0, endY: 88, kind: TerrainSegmentKind.ramp),
        TerrainSegment(startX: 950, endX: 1400, startY: 88, endY: 88, kind: TerrainSegmentKind.flat),
        TerrainSegment(startX: 1400, endX: 1750, startY: 88, endY: 0, kind: TerrainSegmentKind.stairs, steps: 5),
        TerrainSegment(startX: 1750, endX: 2300, startY: 0, endY: -56, kind: TerrainSegmentKind.ramp),
        TerrainSegment(startX: 2300, endX: 2800, startY: -56, endY: -56, kind: TerrainSegmentKind.flat),
        TerrainSegment(startX: 2800, endX: 3150, startY: -56, endY: 40, kind: TerrainSegmentKind.stairs, steps: 4),
        TerrainSegment(startX: 3150, endX: 3750, startY: 40, endY: 40, kind: TerrainSegmentKind.flat),
        TerrainSegment(startX: 3750, endX: 4300, startY: 40, endY: 110, kind: TerrainSegmentKind.ramp),
        TerrainSegment(startX: 4300, endX: 5000, startY: 110, endY: 110, kind: TerrainSegmentKind.flat),
      ]),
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
  final List<TrayItem> trayItems;
  int get cupsRemaining => trayItems.length;
  int get score => trayItems.fold(0, (sum, item) => sum + item.points);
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
