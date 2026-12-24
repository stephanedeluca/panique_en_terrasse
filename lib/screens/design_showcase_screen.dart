import 'package:flutter/material.dart';
import '../painters/reference_design_painter.dart';

/// Écran de validation 1:1 permettant de comparer le tracé vectoriel Flutter
/// avec l'image de référence `assets/design/reference_la_linea.jpg`.
class DesignShowcaseScreen extends StatefulWidget {
  const DesignShowcaseScreen({super.key});

  @override
  State<DesignShowcaseScreen> createState() => _DesignShowcaseScreenState();
}

class _DesignShowcaseScreenState extends State<DesignShowcaseScreen> {
  double _referenceOpacity = 0.0;
  bool _wireframeRed = false;
  bool _showControls = true;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: ReferenceDesignPainter.cobaltBlue,
      body: GestureDetector(
        onTap: () => setState(() => _showControls = !_showControls),
        child: Stack(
          fit: StackFit.expand,
          children: [
            // Image de référence en fond (quand opacité > 0)
            if (_referenceOpacity > 0)
              Opacity(
                opacity: _referenceOpacity,
                child: Image.asset(
                  'assets/design/reference_la_linea.jpg',
                  fit: BoxFit.contain,
                ),
              ),

            // Tracé vectoriel Flutter 1:1 par-dessus
            CustomPaint(
              painter: ReferenceDesignPainter(
                drawBackground: _referenceOpacity == 0,
                wireframeRed: _wireframeRed,
              ),
            ),

            // Barre de contrôle discrète en bas
            if (_showControls)
              Positioned(
                left: 16,
                right: 16,
                bottom: 12,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.55),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: Colors.white54),
                  ),
                  child: Row(
                    children: [
                      IconButton(
                        onPressed: () => Navigator.of(context).pop(),
                        icon: const Icon(Icons.arrow_back, color: Colors.white),
                      ),
                      const Text(
                        'Calque Référence :',
                        style: TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w700),
                      ),
                      Expanded(
                        child: Slider(
                          value: _referenceOpacity,
                          min: 0.0,
                          max: 1.0,
                          activeColor: Colors.white,
                          onChanged: (v) => setState(() => _referenceOpacity = v),
                        ),
                      ),
                      Text(
                        '${(_referenceOpacity * 100).round()}%',
                        style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(width: 12),
                      FilterChip(
                        label: const Text('Fil rouge', style: TextStyle(fontSize: 12)),
                        selected: _wireframeRed,
                        onSelected: (v) => setState(() => _wireframeRed = v),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
