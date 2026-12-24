import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import '../engine/game_engine.dart';
import '../models/game_models.dart';
import '../painters/la_linea_painter.dart';
import '../services/bluetooth_multiplayer_service.dart';
import '../widgets/hud_overlay.dart';

class GameScreen extends StatefulWidget {
  final int initialLevelIndex;
  final GameMode mode;
  final BluetoothMultiplayerService? bluetoothService;

  const GameScreen({
    super.key,
    required this.initialLevelIndex,
    required this.mode,
    this.bluetoothService,
  });

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen> with SingleTickerProviderStateMixin {
  late int _levelIndex;
  late GameEngine _engine;
  late Ticker _ticker;
  Duration _lastTick = Duration.zero;
  bool _paused = false;

  int _bananaCooldown = 0;
  Timer? _cooldownTimer;
  final FocusNode _focusNode = FocusNode();

  @override
  void initState() {
    super.initState();
    _levelIndex = widget.initialLevelIndex;
    _initEngine();
    _ticker = createTicker(_onTick)..start();
  }

  void _initEngine() {
    _engine = GameEngine(
      level: LevelConfig.levels[_levelIndex],
      mode: widget.mode,
    );
    _engine.onCupLost = () => HapticFeedback.mediumImpact();
    _engine.onJump = () => HapticFeedback.lightImpact();
    _engine.onFinish = () => HapticFeedback.heavyImpact();
    _lastTick = Duration.zero;
    _paused = false;
  }

  void _onTick(Duration elapsed) {
    if (_paused || _engine.isGameOver) {
      _lastTick = elapsed;
      return;
    }
    final dt = _lastTick == Duration.zero
        ? 0.016
        : (elapsed - _lastTick).inMicroseconds / 1000000.0;
    _lastTick = elapsed;

    setState(() {
      _engine.step(dt);
    });
  }

  void _triggerBanana() {
    if (_bananaCooldown > 0 || _engine.player2 == null) return;
    _engine.injectOpponentBanana(_engine.player2!.x);
    setState(() => _bananaCooldown = 6);
    _cooldownTimer?.cancel();
    _cooldownTimer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      setState(() {
        _bananaCooldown--;
        if (_bananaCooldown <= 0) t.cancel();
      });
    });
  }

  KeyEventResult _handleKeyEvent(FocusNode node, KeyEvent event) {
    final isDown = event is KeyDownEvent || event is KeyRepeatEvent;
    final isUp = event is KeyUpEvent;

    if (event.logicalKey == LogicalKeyboardKey.arrowLeft ||
        event.logicalKey == LogicalKeyboardKey.keyA) {
      _engine.player1.balanceInput = isDown ? -1.0 : (isUp ? 0.0 : _engine.player1.balanceInput);
      return KeyEventResult.handled;
    }
    if (event.logicalKey == LogicalKeyboardKey.arrowRight ||
        event.logicalKey == LogicalKeyboardKey.keyD) {
      _engine.player1.balanceInput = isDown ? 1.0 : (isUp ? 0.0 : _engine.player1.balanceInput);
      return KeyEventResult.handled;
    }
    if (event.logicalKey == LogicalKeyboardKey.arrowUp ||
        event.logicalKey == LogicalKeyboardKey.keyW) {
      _engine.player1.throttleInput = isDown ? 1.0 : (isUp ? 0.0 : _engine.player1.throttleInput);
      return KeyEventResult.handled;
    }
    if (event.logicalKey == LogicalKeyboardKey.arrowDown ||
        event.logicalKey == LogicalKeyboardKey.keyS) {
      _engine.player1.throttleInput = isDown ? -1.0 : (isUp ? 0.0 : _engine.player1.throttleInput);
      return KeyEventResult.handled;
    }
    if (event is KeyDownEvent && event.logicalKey == LogicalKeyboardKey.space) {
      _engine.player1.jumpRequested = true;
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  void dispose() {
    _ticker.dispose();
    _cooldownTimer?.cancel();
    _focusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Focus(
      focusNode: _focusNode,
      autofocus: true,
      onKeyEvent: _handleKeyEvent,
      child: Scaffold(
        body: Stack(
          fit: StackFit.expand,
          children: [
            // Canvas principal La Linea
            CustomPaint(
              painter: LaLineaPainter(engine: _engine),
            ),

            // HUD & Contrôles tactiles
            HudOverlay(
              engine: _engine,
              onPause: () => setState(() => _paused = !_paused),
              onBalanceChanged: (v) => _engine.player1.balanceInput = v,
              onThrottleChanged: (v) => _engine.player1.throttleInput = v,
              onJump: () => _engine.player1.jumpRequested = true,
              onSendBanana: _engine.player2 != null ? _triggerBanana : null,
              bananaCooldownSeconds: _bananaCooldown,
            ),

            // Overlay Pause ou Fin de partie
            if (_paused || _engine.isGameOver)
              _EndOrPauseOverlay(
                isGameOver: _engine.isGameOver,
                title: _engine.isGameOver
                    ? (_engine.winnerLabel ?? 'TERMINÉ !')
                    : 'PAUSE',
                bgColor: _engine.level.backgroundColor,
                hasNextLevel: _engine.isGameOver &&
                    _engine.player1.cupsRemaining > 0 &&
                    _levelIndex + 1 < LevelConfig.levels.length,
                onResume: () => setState(() => _paused = false),
                onRestart: () => setState(_initEngine),
                onNextLevel: () {
                  setState(() {
                    _levelIndex++;
                    _initEngine();
                  });
                },
                onMenu: () => Navigator.of(context).pop(),
              ),
          ],
        ),
      ),
    );
  }
}

class _EndOrPauseOverlay extends StatelessWidget {
  final bool isGameOver;
  final String title;
  final Color bgColor;
  final bool hasNextLevel;
  final VoidCallback onResume;
  final VoidCallback onRestart;
  final VoidCallback onNextLevel;
  final VoidCallback onMenu;

  const _EndOrPauseOverlay({
    required this.isGameOver,
    required this.title,
    required this.bgColor,
    required this.hasNextLevel,
    required this.onResume,
    required this.onRestart,
    required this.onNextLevel,
    required this.onMenu,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      color: bgColor.withValues(alpha: 0.82),
      child: Center(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 24),
          decoration: BoxDecoration(
            color: bgColor,
            border: Border.all(color: Colors.white, width: 3),
            borderRadius: BorderRadius.circular(18),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                title,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 24,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 1.5,
                ),
              ),
              const SizedBox(height: 20),
              Wrap(
                spacing: 12,
                children: [
                  if (!isGameOver)
                    ElevatedButton(
                      onPressed: onResume,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.white,
                        foregroundColor: bgColor,
                      ),
                      child: const Text('REPRENDRE', style: TextStyle(fontWeight: FontWeight.w900)),
                    ),
                  if (hasNextLevel)
                    ElevatedButton(
                      onPressed: onNextLevel,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.white,
                        foregroundColor: bgColor,
                      ),
                      child: const Text('NIVEAU SUIVANT', style: TextStyle(fontWeight: FontWeight.w900)),
                    ),
                  OutlinedButton(
                    onPressed: onRestart,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.white,
                      side: const BorderSide(color: Colors.white, width: 2),
                    ),
                    child: const Text('REJOUER', style: TextStyle(fontWeight: FontWeight.w800)),
                  ),
                  OutlinedButton(
                    onPressed: onMenu,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.white,
                      side: const BorderSide(color: Colors.white, width: 2),
                    ),
                    child: const Text('MENU', style: TextStyle(fontWeight: FontWeight.w800)),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
