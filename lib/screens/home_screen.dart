import 'package:flutter/material.dart';
import '../models/game_models.dart';
import '../services/prefs_service.dart';
import 'bluetooth_lobby_screen.dart';
import 'game_screen.dart';
import 'shop_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late int _selectedLevelIndex;

  @override
  void initState() {
    super.initState();
    _selectedLevelIndex = PrefsService.instance.selectedLevelIndex.clamp(0, LevelConfig.levels.length - 1);
  }

  @override
  Widget build(BuildContext context) {
    final level = LevelConfig.levels[_selectedLevelIndex];

    return Scaffold(
      backgroundColor: level.backgroundColor,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 16),
          child: Row(
            children: [
              // Colonne gauche : Titre & Sélection de niveau
              Expanded(
                flex: 5,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Text(
                      'GARÇON !',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 44,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 4.0,
                        height: 1.0,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'PANIQUE EN TERRASSE • CAISSE : ${PrefsService.instance.totalMoney} €',
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1.8,
                      ),
                    ),
                    const SizedBox(height: 22),
                    const Text(
                      'CHOISISSEZ VOTRE SERVICE :',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.4,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 10,
                      runSpacing: 8,
                      children: List.generate(LevelConfig.levels.length, (i) {
                        final cfg = LevelConfig.levels[i];
                        final selected = i == _selectedLevelIndex;
                        final stars = PrefsService.instance.starsForLevel(cfg.index);
                        final starText = stars > 0 ? ' ${'★' * stars}' : '';
                        return ChoiceChip(
                          label: Text(
                            '${cfg.index}. ${_levelChipLabel(cfg.index)}$starText',
                            style: TextStyle(
                              color: selected ? cfg.backgroundColor : Colors.white,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          selected: selected,
                          selectedColor: Colors.white,
                          backgroundColor: Colors.white.withOpacity(0.14),
                          side: const BorderSide(color: Colors.white, width: 1.8),
                          onSelected: (_) {
                            setState(() => _selectedLevelIndex = i);
                            PrefsService.instance.setSelectedLevelIndex(i);
                          },
                        );
                      }),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      level.subtitle,
                      style: const TextStyle(color: Colors.white, fontSize: 13),
                    ),
                  ],
                ),
              ),

              const SizedBox(width: 24),

              // Colonne droite : Modes de jeu
              Expanded(
                flex: 4,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _MenuActionButton(
                      icon: Icons.play_arrow_rounded,
                      title: 'JOUER SOLO',
                      subtitle: 'Livrez les 20 tasses sans casse',
                      onTap: () => _launchGame(GameMode.solo),
                    ),
                    const SizedBox(height: 12),
                    _MenuActionButton(
                      icon: Icons.smart_toy_outlined,
                      title: 'COURSE VS BOT IA',
                      subtitle: 'Affrontez un serveur rival',
                      onTap: () => _launchGame(GameMode.vsBot),
                    ),
                    const SizedBox(height: 12),
                    _MenuActionButton(
                      icon: Icons.bluetooth,
                      title: 'BLUETOOTH MULTIJOUEUR',
                      subtitle: 'Duel 2 joueurs à proximité',
                      onTap: () {
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => BluetoothLobbyScreen(levelIndex: _selectedLevelIndex),
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: 12),
                    _MenuActionButton(
                      icon: Icons.storefront_outlined,
                      title: 'BOUTIQUE DU GARÇON',
                      subtitle: 'Caisse : ${PrefsService.instance.totalMoney} € — Béret, Plateau, Patins',
                      onTap: () async {
                        await Navigator.of(context).push(
                          MaterialPageRoute(builder: (_) => const ShopScreen()),
                        );
                        if (mounted) setState(() {});
                      },
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _levelChipLabel(int idx) {
    switch (idx) {
      case 1:
        return 'MATIN (À PIED)';
      case 2:
        return 'HALLES (PATINS)';
      case 3:
        return 'AUVENTS';
      case 4:
        return 'TEMPÊTE';
      case 5:
        return 'VIP NUIT';
      default:
        return 'NIVEAU $idx';
    }
  }

  void _launchGame(GameMode mode) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => GameScreen(
          initialLevelIndex: _selectedLevelIndex,
          mode: mode,
        ),
      ),
    );
  }
}

class _MenuActionButton extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _MenuActionButton({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(0.12),
          border: Border.all(color: Colors.white, width: 2.2),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          children: [
            Icon(icon, color: Colors.white, size: 30),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 1.0,
                    ),
                  ),
                  Text(
                    subtitle,
                    style: const TextStyle(color: Colors.white70, fontSize: 11),
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right, color: Colors.white),
          ],
        ),
      ),
    );
  }
}
