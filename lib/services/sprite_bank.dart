import 'dart:ui' as ui;
import 'package:flutter/services.dart';

class SpriteBank {
  SpriteBank._();
  static final SpriteBank instance = SpriteBank._();

  bool _loaded = false;
  bool get isLoaded => _loaded;

  late ui.Image w1Head;
  late ui.Image w1HeadCalm;
  late ui.Image w1Torso;
  late ui.Image w1BackArm;
  late ui.Image w1FrontArm;
  late ui.Image w1BackLeg;
  late ui.Image w1FrontLeg;
  late ui.Image w1BackLegFoot;
  late ui.Image w1FrontLegFoot;
  late ui.Image w1Tray;
  late ui.Image w2Full;
  late ui.Image leftCafe;
  late ui.Image rightCafe;
  late ui.Image parasolCafe;
  late ui.Image puddleSplash;
  late ui.Image flyingCup;
  late List<ui.Image> skateFrames;
  late List<ui.Image> skateFills;
  late List<ui.Image> footFrames;
  late List<ui.Image> footFills;

  Future<void> loadAll() async {
    if (_loaded) return;
    final results = await Future.wait([
      _load('assets/sprites/w1_head.png'),
      _load('assets/sprites/w1_head_calm.png'),
      _load('assets/sprites/w1_torso.png'),
      _load('assets/sprites/w1_back_arm.png'),
      _load('assets/sprites/w1_front_arm.png'),
      _load('assets/sprites/w1_back_leg.png'),
      _load('assets/sprites/w1_front_leg.png'),
      _load('assets/sprites/w1_back_leg_foot.png'),
      _load('assets/sprites/w1_front_leg_foot.png'),
      _load('assets/sprites/w1_tray.png'),
      _load('assets/sprites/w2_full.png'),
      _load('assets/sprites/left_cafe.png'),
      _load('assets/sprites/right_cafe.png'),
      _load('assets/sprites/parasol_cafe.png'),
      _load('assets/sprites/puddle_splash.png'),
      _load('assets/sprites/flying_cup.png'),
      _load('assets/sprites/skates/skate_0.png'),
      _load('assets/sprites/skates/skate_1.png'),
      _load('assets/sprites/skates/skate_2.png'),
      _load('assets/sprites/skates/skate_3.png'),
      _load('assets/sprites/skates/skate_4.png'),
      _load('assets/sprites/foot/foot_0.png'),
      _load('assets/sprites/foot/foot_1.png'),
      _load('assets/sprites/foot/foot_2.png'),
      _load('assets/sprites/foot/foot_3.png'),
      _load('assets/sprites/foot/foot_4.png'),
      _load('assets/sprites/skates/skate_fill_0.png'),
      _load('assets/sprites/skates/skate_fill_1.png'),
      _load('assets/sprites/skates/skate_fill_2.png'),
      _load('assets/sprites/skates/skate_fill_3.png'),
      _load('assets/sprites/skates/skate_fill_4.png'),
      _load('assets/sprites/foot/foot_fill_0.png'),
      _load('assets/sprites/foot/foot_fill_1.png'),
      _load('assets/sprites/foot/foot_fill_2.png'),
      _load('assets/sprites/foot/foot_fill_3.png'),
      _load('assets/sprites/foot/foot_fill_4.png'),
    ]);

    w1Head = results[0];
    w1HeadCalm = results[1];
    w1Torso = results[2];
    w1BackArm = results[3];
    w1FrontArm = results[4];
    w1BackLeg = results[5];
    w1FrontLeg = results[6];
    w1BackLegFoot = results[7];
    w1FrontLegFoot = results[8];
    w1Tray = results[9];
    w2Full = results[10];
    leftCafe = results[11];
    rightCafe = results[12];
    parasolCafe = results[13];
    puddleSplash = results[14];
    flyingCup = results[15];
    skateFrames = results.sublist(16, 21);
    footFrames = results.sublist(21, 26);
    skateFills = results.sublist(26, 31);
    footFills = results.sublist(31, 36);
    _loaded = true;
  }

  Future<ui.Image> _load(String path) async {
    final data = await rootBundle.load(path);
    final codec = await ui.instantiateImageCodec(data.buffer.asUint8List());
    final frame = await codec.getNextFrame();
    return frame.image;
  }
}
