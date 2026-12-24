import 'dart:async';
import 'package:flutter/material.dart';
import '../models/game_models.dart';
import '../services/bluetooth_multiplayer_service.dart';
import 'game_screen.dart';

class BluetoothLobbyScreen extends StatefulWidget {
  final int levelIndex;

  const BluetoothLobbyScreen({super.key, required this.levelIndex});

  @override
  State<BluetoothLobbyScreen> createState() => _BluetoothLobbyScreenState();
}

class _BluetoothLobbyScreenState extends State<BluetoothLobbyScreen> {
  final _btService = BluetoothMultiplayerService();
  List<NearbyWaiterDevice> _devices = [];
  StreamSubscription<List<NearbyWaiterDevice>>? _sub;
  StreamSubscription<NearbyWaiterDevice>? _connSub;
  bool _scanning = false;
  bool _connecting = false;
  bool _launched = false;

  @override
  void initState() {
    super.initState();
    _sub = _btService.devicesStream.listen((list) {
      if (!mounted) return;
      setState(() {
        _devices = list;
        _scanning = false;
      });
    });
    _connSub = _btService.connectedStream.listen((_) {
      if (!mounted || _launched) return;
      _launched = true;
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (_) => GameScreen(
            initialLevelIndex: widget.levelIndex,
            mode: GameMode.bluetooth,
            bluetoothService: _btService,
          ),
        ),
      );
    });
    _startScan();
  }

  Future<void> _startScan() async {
    setState(() => _scanning = true);
    await _btService.startScan();
  }

  Future<void> _connectAndPlay(NearbyWaiterDevice device) async {
    setState(() => _connecting = true);
    await _btService.connectTo(device);
  }

  @override
  void dispose() {
    _sub?.cancel();
    _connSub?.cancel();
    if (!_launched) {
      _btService.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bgColor = LevelConfig.levels[widget.levelIndex].backgroundColor;

    return Scaffold(
      backgroundColor: bgColor,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.arrow_back, color: Colors.white),
                  ),
                  const SizedBox(width: 8),
                  const Icon(Icons.bluetooth, color: Colors.white, size: 26),
                  const SizedBox(width: 10),
                  const Text(
                    'BLUETOOTH MULTIJOUEUR',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 22,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 1.5,
                    ),
                  ),
                  const Spacer(),
                  OutlinedButton.icon(
                    onPressed: _scanning ? null : _startScan,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.white,
                      side: const BorderSide(color: Colors.white, width: 1.8),
                    ),
                    icon: const Icon(Icons.refresh, size: 18),
                    label: Text(_scanning ? 'RECHERCHE...' : 'ACTUALISER'),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Expanded(
                child: _connecting
                    ? const Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            CircularProgressIndicator(color: Colors.white),
                            SizedBox(height: 12),
                            Text('Connexion au serveur rival...', style: TextStyle(color: Colors.white)),
                          ],
                        ),
                      )
                    : _devices.isEmpty
                        ? Center(
                            child: Text(
                              _scanning
                                  ? 'Recherche de téléphones à proximité...'
                                  : 'Aucun appareil trouvé. Appuyez sur Actualiser.',
                              style: const TextStyle(color: Colors.white70, fontSize: 15),
                            ),
                          )
                        : ListView.separated(
                            itemCount: _devices.length,
                            separatorBuilder: (_, __) => const SizedBox(height: 10),
                            itemBuilder: (_, i) {
                              final d = _devices[i];
                              return ListTile(
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  side: const BorderSide(color: Colors.white, width: 1.8),
                                ),
                                tileColor: Colors.white.withOpacity(0.12),
                                leading: const Icon(Icons.phone_iphone, color: Colors.white),
                                title: Text(
                                  d.name,
                                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800),
                                ),
                                subtitle: Text(
                                  'Signal ${d.signalRssi} dBm • Prêt pour la course',
                                  style: const TextStyle(color: Colors.white70, fontSize: 12),
                                ),
                                trailing: ElevatedButton(
                                  onPressed: () => _connectAndPlay(d),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: Colors.white,
                                    foregroundColor: bgColor,
                                  ),
                                  child: const Text('DÉFIER', style: TextStyle(fontWeight: FontWeight.w900)),
                                ),
                              );
                            },
                          ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
