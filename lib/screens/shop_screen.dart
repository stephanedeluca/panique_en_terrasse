import 'package:flutter/material.dart';
import '../services/prefs_service.dart';

class ShopScreen extends StatefulWidget {
  const ShopScreen({super.key});

  @override
  State<ShopScreen> createState() => _ShopScreenState();
}

class _ShopScreenState extends State<ShopScreen> {
  Future<void> _buy(String key, int cost) async {
    final ok = await PrefsService.instance.buyShopItem(key, cost);
    if (!mounted) return;
    if (ok) {
      setState(() {});
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Pas assez de pourboires !')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final prefs = PrefsService.instance;
    return Scaffold(
      backgroundColor: const Color(0xFF003B9E),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        foregroundColor: Colors.white,
        title: const Text(
          'BOUTIQUE DU GARÇON',
          style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: 1.5),
        ),
        actions: [
          Center(
            child: Padding(
              padding: const EdgeInsets.only(right: 20),
              child: Text(
                'CAISSE : ${prefs.totalMoney} €',
                style: const TextStyle(
                  color: Color(0xFFFFD600),
                  fontSize: 16,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 14),
          child: Row(
            children: [
              Expanded(
                child: _ShopCard(
                  icon: Icons.face_retouching_natural,
                  title: 'BÉRET PARISIEN',
                  description: 'Style La Linea chic sur la tête du garçon',
                  cost: 40,
                  owned: prefs.ownBeret,
                  onBuy: () => _buy('ownBeret', 40),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: _ShopCard(
                  icon: Icons.balance,
                  title: 'PLATEAU ANTI-DÉRAPANT',
                  description: '+20 % de stabilité dans les pentes et rafales',
                  cost: 80,
                  owned: prefs.ownAntiSlipTray,
                  onBuy: () => _buy('ownAntiSlipTray', 80),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: _ShopCard(
                  icon: Icons.bolt,
                  title: 'PATINS TURBO',
                  description: '+10 % de vitesse maximale sur tous les niveaux',
                  cost: 120,
                  owned: prefs.ownTurboSkates,
                  onBuy: () => _buy('ownTurboSkates', 120),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ShopCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String description;
  final int cost;
  final bool owned;
  final VoidCallback onBuy;

  const _ShopCard({
    required this.icon,
    required this.title,
    required this.description,
    required this.cost,
    required this.owned,
    required this.onBuy,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.12),
        border: Border.all(
          color: owned ? const Color(0xFF06D6A0) : Colors.white,
          width: 2.2,
        ),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, color: Colors.white, size: 40),
          const SizedBox(height: 10),
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 15,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            description,
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.white70, fontSize: 12),
          ),
          const SizedBox(height: 14),
          if (owned)
            const Chip(
              label: Text('ÉQUIPÉ ✓', style: TextStyle(fontWeight: FontWeight.w900)),
              backgroundColor: Color(0xFF06D6A0),
              labelStyle: TextStyle(color: Color(0xFF003B9E)),
            )
          else
            ElevatedButton(
              onPressed: onBuy,
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFFFD600),
                foregroundColor: const Color(0xFF003B9E),
              ),
              child: Text(
                'ACHETER • $cost €',
                style: const TextStyle(fontWeight: FontWeight.w900),
              ),
            ),
        ],
      ),
    );
  }
}
