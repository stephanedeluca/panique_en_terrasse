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
  step,
  dog,
  bananaPeel,
}

class Obstacle {
  final String id;
  final double x;
  final double width;
  final double height;
  final ObstacleType type;
  bool triggered;

  Obstacle({
    required this.id,
    required this.x,
    required this.width,
    required this.height,
    required this.type,
    this.triggered = false,
  });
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
  final int totalCups;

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
    this.totalCups = 20,
  });

  static const List<LevelConfig> levels = [
    LevelConfig(
      index: 1,
      title: 'NIVEAU 1 : TERRASSE MATINALE',
      subtitle: 'À pied — Attention aux marches et flaques de café',
      backgroundColor: Color(0xFF003B9E),
      handicap: WaiterHandicap.foot,
      trackLength: 3200,
      maxSpeed: 340,
      acceleration: 420,
      friction: 320,
      windStrength: 0.0,
    ),
    LevelConfig(
      index: 2,
      title: 'NIVEAU 2 : RUSH DU MIDI',
      subtitle: 'Patins à roulettes — Inertie folle et freinage glissant',
      backgroundColor: Color(0xFF003285),
      handicap: WaiterHandicap.rollerSkates,
      trackLength: 4000,
      maxSpeed: 460,
      acceleration: 310,
      friction: 110,
      windStrength: 0.12,
    ),
    LevelConfig(
      index: 3,
      title: 'NIVEAU 3 : TEMPÊTE EN TERRASSE',
      subtitle: 'Trottinette & Rafales — Équilibre extrême sous le vent',
      backgroundColor: Color(0xFF9E1B32),
      handicap: WaiterHandicap.scooterWind,
      trackLength: 4800,
      maxSpeed: 540,
      acceleration: 390,
      friction: 140,
      windStrength: 0.45,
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
  bool isGlass;

  FlyingCup({
    required this.x,
    required this.y,
    required this.vx,
    required this.vy,
    required this.rotation,
    required this.vRot,
    this.isGlass = false,
  });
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
  double stridePhase = 0;
  double panicLevel = 0;
  double stumbleTimer = 0;
  double overloadTimer = 0;
  int cupsRemaining;
  int totalCups;
  bool finished = false;
  double finishTime = 0;

  // Contrôles courants (-1..1)
  double balanceInput = 0;
  double throttleInput = 0; // -1 frein, 0 neutre, +1 accélérer
  bool jumpRequested = false;

  WaiterState({
    required this.label,
    required this.handicap,
    this.totalCups = 20,
  }) : cupsRemaining = totalCups;

  bool get isGrounded => y <= 0.001;

  bool get isDanger => trayAngle.abs() > 0.34 || stumbleTimer > 0;
}
