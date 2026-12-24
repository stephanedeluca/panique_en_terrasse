import 'package:flutter/material.dart';
import '../engine/game_engine.dart';
import '../models/game_models.dart';

class HudOverlay extends StatelessWidget {
  final GameEngine engine;
  final bool isMuted;
  final VoidCallback onToggleMute;
  final VoidCallback onPause;
  final void Function(double balance) onBalanceChanged;
  final void Function(double throttle) onThrottleChanged;
  final VoidCallback onJump;
  final VoidCallback? onSendBanana;
  final int bananaCooldownSeconds;
  final String sabotageLabel;

  const HudOverlay({
    super.key,
    required this.engine,
    this.isMuted = false,
    required this.onToggleMute,
    required this.onPause,
    required this.onBalanceChanged,
    required this.onThrottleChanged,
    required this.onJump,
    this.onSendBanana,
    this.bananaCooldownSeconds = 0,
    this.sabotageLabel = 'BANANE',
  });

  @override
  Widget build(BuildContext context) {
    final p1 = engine.player1;
    final p2 = engine.player2;
    final progress = (p1.x / engine.level.trackLength).clamp(0.0, 1.0);

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            // --- BARRE SUPÉRIEURE (HUD LA LINEA) ---
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Haut gauche : P1 + Jauge d'équilibre
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'TOI : ${p1.cupsRemaining}/${p1.totalCups} • ${p1.score} €',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 0.8,
                        ),
                      ),
                      const SizedBox(height: 4),
                      _WobbleMeter(
                        angle: p1.trayAngle,
                        isDanger: p1.isDanger,
                      ),
                      if (p1.hasShield || p1.bonusTurboTimer > 0 || p1.bonusMagnetTimer > 0) ...[
                        const SizedBox(height: 4),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (p1.hasShield)
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                decoration: BoxDecoration(
                                  color: const Color(0xFF90E0EF).withOpacity(0.28),
                                  border: Border.all(color: const Color(0xFF90E0EF), width: 1.2),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: const Text(
                                  'CLOCHE',
                                  style: TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.w900),
                                ),
                              ),
                            if (p1.hasShield && (p1.bonusTurboTimer > 0 || p1.bonusMagnetTimer > 0))
                              const SizedBox(width: 6),
                            if (p1.bonusTurboTimer > 0)
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFFFD600).withOpacity(0.28),
                                  border: Border.all(color: const Color(0xFFFFD600), width: 1.2),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  'TURBO ${p1.bonusTurboTimer.toStringAsFixed(1)}s',
                                  style: const TextStyle(color: Color(0xFFFFD600), fontSize: 9, fontWeight: FontWeight.w900),
                                ),
                              ),
                            if (p1.bonusTurboTimer > 0 && p1.bonusMagnetTimer > 0)
                              const SizedBox(width: 6),
                            if (p1.bonusMagnetTimer > 0)
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFFF4D6D).withOpacity(0.28),
                                  border: Border.all(color: const Color(0xFFFF4D6D), width: 1.2),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  'AIMANT ${p1.bonusMagnetTimer.toStringAsFixed(1)}s',
                                  style: const TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.w900),
                                ),
                              ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),

                // Haut centre : Titre & But du niveau + Progression
                Expanded(
                  flex: 2,
                  child: Column(
                    children: [
                      Text(
                        engine.level.title,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 14,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 1.5,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'BUT : Livrer ${engine.level.totalCups} commandes intactes à la terrasse',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 5),
                      SizedBox(
                        width: 240,
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(4),
                          child: LinearProgressIndicator(
                            value: progress,
                            minHeight: 5,
                            backgroundColor: Colors.white24,
                            valueColor: const AlwaysStoppedAnimation<Color>(Colors.white),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                // Haut droite : P2 / Bluetooth + Bouton Pause
                Expanded(
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          if (p2 != null)
                            Text(
                              'ADVERSAIRE : ${p2.cupsRemaining}/${p2.totalCups} ☕',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 18,
                                fontWeight: FontWeight.w900,
                                letterSpacing: 1.0,
                              ),
                            ),
                          const SizedBox(height: 3),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (engine.mode == GameMode.bluetooth) ...[
                                const Icon(Icons.bluetooth_connected, color: Colors.white, size: 14),
                                const SizedBox(width: 4),
                                const Text(
                                  'BLUETOOTH 2J',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ] else if (engine.mode == GameMode.vsBot) ...[
                                const Icon(Icons.smart_toy_outlined, color: Colors.white, size: 14),
                                const SizedBox(width: 4),
                                const Text(
                                  'BOT IA',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ] else ...[
                                Text(
                                  '${engine.elapsedTime.toStringAsFixed(1)}s',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 15,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ],
                      ),
                      const SizedBox(width: 8),
                      IconButton(
                        onPressed: onToggleMute,
                        icon: Icon(
                          isMuted ? Icons.volume_off : Icons.volume_up,
                          color: Colors.white,
                          size: 24,
                        ),
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(),
                      ),
                      const SizedBox(width: 8),
                      IconButton(
                        onPressed: onPause,
                        icon: const Icon(Icons.pause_circle_outline, color: Colors.white, size: 28),
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(),
                      ),
                    ],
                  ),
                ),
              ],
            ),

            // --- CONTRÔLES TACTILES BAS (PAYSAGE : FREIN/COURIR À GAUCHE, SAUTER À DROITE) ---
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                // Pouce gauche : Frein & Courir
                Row(
                  children: [
                    _HoldButton(
                      icon: Icons.fast_rewind,
                      label: 'FREIN',
                      onHoldStart: () => onThrottleChanged(-1.0),
                      onHoldEnd: () => onThrottleChanged(0.0),
                    ),
                    const SizedBox(width: 10),
                    _HoldButton(
                      icon: Icons.fast_forward,
                      label: 'COURIR',
                      onHoldStart: () => onThrottleChanged(1.0),
                      onHoldEnd: () => onThrottleChanged(0.0),
                    ),
                  ],
                ),

                // Pouce droit : Sauter (+ Banane en duel)
                Row(
                  children: [
                    if (onSendBanana != null) ...[
                      _TapActionButton(
                        icon: Icons.warning_amber_rounded,
                        label: bananaCooldownSeconds > 0 ? '${bananaCooldownSeconds}s' : sabotageLabel,
                        enabled: bananaCooldownSeconds == 0,
                        onTap: onSendBanana!,
                      ),
                      const SizedBox(width: 10),
                    ],
                    _TapActionButton(
                      icon: Icons.arrow_upward,
                      label: 'SAUTER',
                      onTap: onJump,
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _WobbleMeter extends StatelessWidget {
  final double angle;
  final bool isDanger;

  const _WobbleMeter({required this.angle, required this.isDanger});

  @override
  Widget build(BuildContext context) {
    final norm = (angle / 0.65).clamp(-1.0, 1.0);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          isDanger ? 'ATTENTION !' : 'STABLE',
          style: TextStyle(
            color: isDanger ? const Color(0xFFFFD600) : Colors.white,
            fontSize: 11,
            fontWeight: FontWeight.w900,
            letterSpacing: 1.0,
          ),
        ),
        const SizedBox(width: 8),
        Container(
          width: 90,
          height: 10,
          decoration: BoxDecoration(
            border: Border.all(color: Colors.white, width: 1.8),
            borderRadius: BorderRadius.circular(5),
          ),
          child: Stack(
            alignment: Alignment.center,
            children: [
              Container(width: 1.5, height: 8, color: Colors.white54),
              Align(
                alignment: Alignment(norm, 0),
                child: Container(
                  width: 10,
                  height: 8,
                  decoration: BoxDecoration(
                    color: isDanger ? const Color(0xFFFFD600) : Colors.white,
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _HoldButton extends StatefulWidget {
  final IconData icon;
  final String label;
  final VoidCallback onHoldStart;
  final VoidCallback onHoldEnd;

  const _HoldButton({
    required this.icon,
    required this.label,
    required this.onHoldStart,
    required this.onHoldEnd,
  });

  @override
  State<_HoldButton> createState() => _HoldButtonState();
}

class _HoldButtonState extends State<_HoldButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    return Listener(
      behavior: HitTestBehavior.opaque,
      onPointerDown: (_) {
        setState(() => _pressed = true);
        widget.onHoldStart();
      },
      onPointerUp: (_) {
        setState(() => _pressed = false);
        widget.onHoldEnd();
      },
      onPointerCancel: (_) {
        setState(() => _pressed = false);
        widget.onHoldEnd();
      },
      child: Container(
        width: 74,
        height: 64,
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(_pressed ? 0.34 : 0.14),
          border: Border.all(color: Colors.white, width: 2.2),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(widget.icon, color: Colors.white, size: 26),
            Text(
              widget.label,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 10,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TapActionButton extends StatefulWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool enabled;

  const _TapActionButton({
    required this.icon,
    required this.label,
    required this.onTap,
    this.enabled = true,
  });

  @override
  State<_TapActionButton> createState() => _TapActionButtonState();
}

class _TapActionButtonState extends State<_TapActionButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    return Listener(
      behavior: HitTestBehavior.opaque,
      onPointerDown: widget.enabled
          ? (_) {
              setState(() => _pressed = true);
              widget.onTap();
            }
          : null,
      onPointerUp: (_) => setState(() => _pressed = false),
      onPointerCancel: (_) => setState(() => _pressed = false),
      child: Opacity(
        opacity: widget.enabled ? 1.0 : 0.45,
        child: Container(
          width: 76,
          height: 64,
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(_pressed ? 0.40 : 0.22),
            border: Border.all(color: Colors.white, width: 2.4),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(widget.icon, color: Colors.white, size: 26),
              Text(
                widget.label,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 10,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
