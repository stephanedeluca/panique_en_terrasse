import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import '../engine/game_engine.dart';
import '../models/game_models.dart';
import '../painters/la_linea_painter.dart';
import '../services/audio_service.dart';
import '../services/bluetooth_multiplayer_service.dart';
import '../services/prefs_service.dart';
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

class _GameScreenState extends State<GameScreen>
    with SingleTickerProviderStateMixin {
  late int _levelIndex;
  late GameEngine _engine;
  late Ticker _ticker;
  Duration _lastTick = Duration.zero;
  bool _paused = false;

  int _bananaCooldown = 0;
  Timer? _cooldownTimer;
  Timer? _btSyncTimer;
  StreamSubscription<RemoteWaiterPacket>? _btSub;
  bool _waitingToStart = true;
  bool _localReady = false;
  bool _remoteReady = false;
  final FocusNode _focusNode = FocusNode();

  @override
  void initState() {
    super.initState();
    _levelIndex = widget.initialLevelIndex;
    _initEngine();
    _setupBluetoothSync();
    _ticker = createTicker(_onTick)..start();
  }

  void _setupBluetoothSync() {
    final bt = widget.bluetoothService;
    if (widget.mode != GameMode.bluetooth || bt == null) return;

    _btSub = bt.incomingPackets.listen((pkt) {
      if (!mounted) return;
      if (pkt.ready && _waitingToStart) {
        setState(() {
          _remoteReady = true;
          if (_localReady && _remoteReady) {
            _waitingToStart = false;
          }
        });
      }
      final p2 = _engine.player2;
      if (p2 != null) {
        p2.x = pkt.x;
        p2.y = pkt.y;
        p2.speed = pkt.speed;
        p2.trayAngle = pkt.trayAngle;
        p2.finished = pkt.finished;
        while (p2.trayItems.length > pkt.cupsRemaining && p2.trayItems.isNotEmpty) {
          p2.trayItems.removeLast();
        }
      }
      if (pkt.sendBanana) {
        _engine.injectOpponentBanana(
          _engine.player1.x,
          fromX: _engine.player2?.x,
          fromY: (_engine.player2?.y ?? 0) + 88,
        );
      }
      if (pkt.sendGust) {
        _engine.injectOpponentGust();
      }
      if (pkt.sendPigeon) {
        _engine.injectOpponentPigeon(_engine.player1.x);
      }
    });

    _btSyncTimer = Timer.periodic(const Duration(milliseconds: 50), (_) {
      if (!mounted || _waitingToStart) return;
      final p1 = _engine.player1;
      bt.sendPacket(RemoteWaiterPacket(
        x: p1.x,
        y: p1.y,
        speed: p1.speed,
        trayAngle: p1.trayAngle,
        cupsRemaining: p1.cupsRemaining,
        finished: p1.finished,
      ));
    });
  }

  void _initEngine({bool showIntro = true}) {
    _engine = GameEngine(
      level: LevelConfig.levels[_levelIndex],
      mode: widget.mode,
      hasAntiSlipTray: PrefsService.instance.ownAntiSlipTray,
      hasTurboSkates: PrefsService.instance.ownTurboSkates,
    );
    _engine.onCupLost = () {
      HapticFeedback.mediumImpact();
      AudioService.instance.playCupBreak();
    };
    _engine.onJump = () {
      HapticFeedback.lightImpact();
      AudioService.instance.playJump();
    };
    _engine.onFootstep = () => AudioService.instance.playFootstep();
    _engine.onWindGust = () => AudioService.instance.playWindGust();
    _engine.onChatterNearTable = (p) => AudioService.instance.playChatter(p);
    _engine.onFinish = () {
      HapticFeedback.heavyImpact();
      AudioService.instance.playFinish(_engine.level.index);
      PrefsService.instance.addMoney(_engine.player1.score);
    };
    AudioService.instance.startBgm(levelIndex: _engine.level.index);
    _lastTick = Duration.zero;
    _paused = false;
    _waitingToStart = showIntro;
    _localReady = !showIntro;
    _remoteReady = false;
  }

  void _dismissIntroIfNeeded() {
    if (!_waitingToStart) return;
    if (widget.mode == GameMode.bluetooth && widget.bluetoothService != null) {
      setState(() {
        _localReady = true;
        if (_localReady && _remoteReady) {
          _waitingToStart = false;
        }
      });
      final p1 = _engine.player1;
      widget.bluetoothService!.sendPacket(RemoteWaiterPacket(
        x: p1.x,
        y: p1.y,
        speed: p1.speed,
        trayAngle: p1.trayAngle,
        cupsRemaining: p1.cupsRemaining,
        finished: p1.finished,
        ready: true,
      ));
    } else {
      setState(() => _waitingToStart = false);
    }
  }

  void _onTick(Duration elapsed) {
    if (_paused || _waitingToStart || _engine.isGameOver) {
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
    if (_engine.isGameOver && _engine.earnedStars > 0) {
      PrefsService.instance.saveLevelStars(_engine.level.index, _engine.earnedStars);
    }
  }

  int _sabotageIndex = 0;
  static const _sabotageLabels = ['BANANE', 'RAFALE', 'PIGEON'];

  void _triggerBanana() {
    if (_bananaCooldown > 0 || _engine.player2 == null) return;
    final atk = _sabotageIndex % 3;
    _sabotageIndex++;
    if (widget.mode == GameMode.bluetooth && widget.bluetoothService != null) {
      final p1 = _engine.player1;
      widget.bluetoothService!.sendPacket(RemoteWaiterPacket(
        x: p1.x,
        y: p1.y,
        speed: p1.speed,
        trayAngle: p1.trayAngle,
        cupsRemaining: p1.cupsRemaining,
        finished: p1.finished,
        sendBanana: atk == 0,
        sendGust: atk == 1,
        sendPigeon: atk == 2,
      ));
    } else {
      if (atk == 0) {
        _engine.injectOpponentBanana(
          _engine.player2!.x,
          fromX: _engine.player1.x,
          fromY: _engine.player1.y + 88,
        );
      } else if (atk == 1) {
        _engine.callouts.add(
          FloatingCallout(x: _engine.player2!.x, y: _engine.player2!.y + 95, text: 'RAFALE ENVOYÉE !'),
        );
        _engine.player2!.trayAngularVel += 1.6;
      } else {
        _engine.injectOpponentPigeon(_engine.player2!.x);
      }
    }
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
    if (isDown) _dismissIntroIfNeeded();

    if (event.logicalKey == LogicalKeyboardKey.arrowLeft ||
        event.logicalKey == LogicalKeyboardKey.keyA) {
      _engine.player1.balanceInput =
          isDown ? -1.0 : (isUp ? 0.0 : _engine.player1.balanceInput);
      return KeyEventResult.handled;
    }
    if (event.logicalKey == LogicalKeyboardKey.arrowRight ||
        event.logicalKey == LogicalKeyboardKey.keyD) {
      _engine.player1.balanceInput =
          isDown ? 1.0 : (isUp ? 0.0 : _engine.player1.balanceInput);
      return KeyEventResult.handled;
    }
    if (event.logicalKey == LogicalKeyboardKey.arrowUp ||
        event.logicalKey == LogicalKeyboardKey.keyW) {
      _engine.player1.throttleInput =
          isDown ? 1.0 : (isUp ? 0.0 : _engine.player1.throttleInput);
      return KeyEventResult.handled;
    }
    if (event.logicalKey == LogicalKeyboardKey.arrowDown ||
        event.logicalKey == LogicalKeyboardKey.keyS) {
      _engine.player1.throttleInput =
          isDown ? -1.0 : (isUp ? 0.0 : _engine.player1.throttleInput);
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
    AudioService.instance.pauseBgm();
    _ticker.dispose();
    _cooldownTimer?.cancel();
    _btSyncTimer?.cancel();
    _btSub?.cancel();
    widget.bluetoothService?.dispose();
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
              painter: LaLineaPainter(
                engine: _engine,
                hasBeret: PrefsService.instance.ownBeret,
              ),
            ),

            // Boîte de dialogue d'intro (1ère fois uniquement ; fond dimmed comme l'écran rejouer ; une tape n'importe où la ferme)
            if (_waitingToStart)
              Positioned.fill(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: _dismissIntroIfNeeded,
                  child: Container(
                    color: _engine.level.backgroundColor.withOpacity(0.82),
                    child: Center(
                      child: Container(
                        constraints: const BoxConstraints(maxWidth: 440),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 24, vertical: 18),
                        decoration: BoxDecoration(
                          color: _engine.level.backgroundColor,
                          border: Border.all(color: Colors.white, width: 2.8),
                          borderRadius: BorderRadius.circular(18),
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              _engine.level.title,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 17,
                                fontWeight: FontWeight.w900,
                                letterSpacing: 1.4,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'Commande à livrer de ${_engine.level.initialTrayItems.fold(0, (s, i) => s + i.points)} €, table ${const [
                                4,
                                12,
                                7
                              ][_levelIndex % 3]} ! Dépêchez-vous !',
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              widget.mode == GameMode.bluetooth
                                  ? (_localReady && !_remoteReady
                                      ? 'Prêt ! En attente de l\'autre joueur...'
                                      : (_remoteReady && !_localReady
                                          ? 'Adversaire prêt ! Touchez pour démarrer ensemble !'
                                          : 'Touchez pour vous déclarer prêt (départ simultané)'))
                                  : _engine.level.subtitle,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: widget.mode == GameMode.bluetooth
                                    ? const Color(0xFFFFD600)
                                    : Colors.white70,
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),

            // HUD & Contrôles tactiles (toujours actifs pour démarrer d'un appui)
            HudOverlay(
              engine: _engine,
              isMuted: AudioService.instance.muted,
              onToggleMute: () async {
                await AudioService.instance.toggleMute();
                if (mounted) setState(() {});
              },
              onPause: () => setState(() => _paused = !_paused),
              onBalanceChanged: (v) => _engine.player1.balanceInput = v,
              onThrottleChanged: (v) {
                if (v != 0) _dismissIntroIfNeeded();
                _engine.player1.throttleInput = v;
              },
              onJump: () {
                _dismissIntroIfNeeded();
                _engine.player1.jumpRequested = true;
              },
              onSendBanana: _engine.player2 != null ? _triggerBanana : null,
              bananaCooldownSeconds: _bananaCooldown,
              sabotageLabel: _sabotageLabels[_sabotageIndex % 3],
            ),

            // Overlay Pause ou Fin de partie
            if (_paused || _engine.isGameOver)
              _EndOrPauseOverlay(
                isGameOver: _engine.isGameOver,
                stars: _engine.earnedStars,
                title: _engine.isGameOver
                    ? (_engine.winnerLabel ?? 'TERMINÉ !')
                    : 'PAUSE',
                bgColor: _engine.level.backgroundColor,
                hasNextLevel: _engine.isGameOver &&
                    _engine.player1.cupsRemaining > 0 &&
                    _levelIndex + 1 < LevelConfig.levels.length,
                onResume: () => setState(() => _paused = false),
                onRestart: () => setState(() => _initEngine(showIntro: false)),
                onNextLevel: () {
                  setState(() {
                    _levelIndex++;
                    _initEngine(showIntro: true);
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
  final int stars;
  final String title;
  final Color bgColor;
  final bool hasNextLevel;
  final VoidCallback onResume;
  final VoidCallback onRestart;
  final VoidCallback onNextLevel;
  final VoidCallback onMenu;

  const _EndOrPauseOverlay({
    required this.isGameOver,
    this.stars = 0,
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
      color: bgColor.withOpacity(0.82),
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
              if (isGameOver && stars > 0) ...[
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: List.generate(3, (i) {
                    final filled = i < stars;
                    return Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: Icon(
                        filled ? Icons.star_rounded : Icons.star_outline_rounded,
                        color: filled ? const Color(0xFFFFD600) : Colors.white38,
                        size: 38,
                      ),
                    );
                  }),
                ),
                const SizedBox(height: 10),
              ],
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
                      child: const Text('REPRENDRE',
                          style: TextStyle(fontWeight: FontWeight.w900)),
                    ),
                  if (hasNextLevel)
                    ElevatedButton(
                      onPressed: onNextLevel,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.white,
                        foregroundColor: bgColor,
                      ),
                      child: const Text('NIVEAU SUIVANT',
                          style: TextStyle(fontWeight: FontWeight.w900)),
                    ),
                  OutlinedButton(
                    onPressed: onRestart,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.white,
                      side: const BorderSide(color: Colors.white, width: 2),
                    ),
                    child: const Text('REJOUER',
                        style: TextStyle(fontWeight: FontWeight.w800)),
                  ),
                  OutlinedButton(
                    onPressed: onMenu,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.white,
                      side: const BorderSide(color: Colors.white, width: 2),
                    ),
                    child: const Text('MENU',
                        style: TextStyle(fontWeight: FontWeight.w800)),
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
