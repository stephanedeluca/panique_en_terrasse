import 'dart:async';
import 'dart:convert';

enum BluetoothConnectionState {
  idle,
  scanning,
  connecting,
  connected,
}

class NearbyWaiterDevice {
  final String id;
  final String name;
  final int signalRssi;

  const NearbyWaiterDevice({
    required this.id,
    required this.name,
    required this.signalRssi,
  });
}

class RemoteWaiterPacket {
  final double x;
  final double y;
  final double speed;
  final double trayAngle;
  final int cupsRemaining;
  final bool finished;
  final bool sendBanana;

  const RemoteWaiterPacket({
    required this.x,
    required this.y,
    required this.speed,
    required this.trayAngle,
    required this.cupsRemaining,
    required this.finished,
    this.sendBanana = false,
  });

  String toJsonString() => jsonEncode({
        'x': x,
        'y': y,
        's': speed,
        'a': trayAngle,
        'c': cupsRemaining,
        'f': finished,
        'b': sendBanana,
      });

  factory RemoteWaiterPacket.fromJsonString(String raw) {
    final map = jsonDecode(raw) as Map<String, dynamic>;
    return RemoteWaiterPacket(
      x: (map['x'] as num).toDouble(),
      y: (map['y'] as num).toDouble(),
      speed: (map['s'] as num).toDouble(),
      trayAngle: (map['a'] as num).toDouble(),
      cupsRemaining: (map['c'] as num).toInt(),
      finished: map['f'] as bool,
      sendBanana: (map['b'] as bool?) ?? false,
    );
  }
}

/// Service d'abstraction Bluetooth Multijoueur.
/// Prêt à être branché sur `flutter_nearby_connections` ou `flutter_blue_plus`.
/// Fournit un mode découverte + simulation locale pour tester le lobby sans 2 appareils.
class BluetoothMultiplayerService {
  BluetoothConnectionState state = BluetoothConnectionState.idle;
  NearbyWaiterDevice? connectedDevice;

  final _devicesController = StreamController<List<NearbyWaiterDevice>>.broadcast();
  final _packetController = StreamController<RemoteWaiterPacket>.broadcast();

  Stream<List<NearbyWaiterDevice>> get devicesStream => _devicesController.stream;
  Stream<RemoteWaiterPacket> get incomingPackets => _packetController.stream;

  Future<void> startScan() async {
    state = BluetoothConnectionState.scanning;
    _devicesController.add([]);

    await Future<void>.delayed(const Duration(milliseconds: 700));
    if (state != BluetoothConnectionState.scanning) return;

    _devicesController.add(const [
      NearbyWaiterDevice(id: 'bt-01', name: 'iPhone de Léa (Serveur 2)', signalRssi: -48),
      NearbyWaiterDevice(id: 'bt-02', name: 'Pixel de Marco (Bistrot)', signalRssi: -63),
    ]);
  }

  Future<void> connectTo(NearbyWaiterDevice device) async {
    state = BluetoothConnectionState.connecting;
    await Future<void>.delayed(const Duration(milliseconds: 600));
    connectedDevice = device;
    state = BluetoothConnectionState.connected;
  }

  void sendPacket(RemoteWaiterPacket packet) {
    // Point d'intégration BLE GATT / Nearby Connections :
    // Ici on sérialise `packet.toJsonString()` vers la caractéristique BLE ou le endpoint Nearby.
  }

  void disconnect() {
    connectedDevice = null;
    state = BluetoothConnectionState.idle;
  }

  void dispose() {
    _devicesController.close();
    _packetController.close();
  }
}
