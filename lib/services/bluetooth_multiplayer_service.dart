import 'dart:async';
import 'dart:convert';
import 'package:flutter/services.dart';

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
  final bool sendGust;
  final bool sendPigeon;
  final bool ready;

  const RemoteWaiterPacket({
    required this.x,
    required this.y,
    required this.speed,
    required this.trayAngle,
    required this.cupsRemaining,
    required this.finished,
    this.sendBanana = false,
    this.sendGust = false,
    this.sendPigeon = false,
    this.ready = false,
  });

  String toJsonString() => jsonEncode({
        'x': x,
        'y': y,
        's': speed,
        'a': trayAngle,
        'c': cupsRemaining,
        'f': finished,
        'b': sendBanana,
        'g': sendGust,
        'p': sendPigeon,
        'r': ready,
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
      sendGust: (map['g'] as bool?) ?? false,
      sendPigeon: (map['p'] as bool?) ?? false,
      ready: (map['r'] as bool?) ?? false,
    );
  }
}

/// Service multijoueur de proximité via iOS MultipeerConnectivity (Bluetooth + Wi-Fi P2P).
class BluetoothMultiplayerService {
  static const MethodChannel _channel = MethodChannel('garcon_panique_terrasse/multipeer');

  BluetoothConnectionState state = BluetoothConnectionState.idle;
  NearbyWaiterDevice? connectedDevice;

  final _devicesController = StreamController<List<NearbyWaiterDevice>>.broadcast();
  final _connectedController = StreamController<NearbyWaiterDevice>.broadcast();
  final _packetController = StreamController<RemoteWaiterPacket>.broadcast();

  Stream<List<NearbyWaiterDevice>> get devicesStream => _devicesController.stream;
  Stream<NearbyWaiterDevice> get connectedStream => _connectedController.stream;
  Stream<RemoteWaiterPacket> get incomingPackets => _packetController.stream;

  BluetoothMultiplayerService() {
    _channel.setMethodCallHandler(_handleNativeCall);
  }

  Future<dynamic> _handleNativeCall(MethodCall call) async {
    switch (call.method) {
      case 'onPeersChanged':
        final rawList = (call.arguments as List<dynamic>? ?? []);
        final devices = rawList.map((item) {
          final m = Map<String, dynamic>.from(item as Map);
          return NearbyWaiterDevice(
            id: m['id'] as String? ?? '',
            name: m['name'] as String? ?? 'Joueur',
            signalRssi: -50,
          );
        }).toList();
        _devicesController.add(devices);
        break;
      case 'onConnected':
        final m = Map<String, dynamic>.from(call.arguments as Map);
        final device = NearbyWaiterDevice(
          id: m['id'] as String? ?? '',
          name: m['name'] as String? ?? 'Joueur 2',
          signalRssi: -45,
        );
        connectedDevice = device;
        state = BluetoothConnectionState.connected;
        _connectedController.add(device);
        break;
      case 'onDisconnected':
        connectedDevice = null;
        state = BluetoothConnectionState.idle;
        break;
      case 'onDataReceived':
        final raw = call.arguments as String?;
        if (raw != null) {
          try {
            _packetController.add(RemoteWaiterPacket.fromJsonString(raw));
          } catch (_) {}
        }
        break;
    }
  }

  Future<void> startScan() async {
    state = BluetoothConnectionState.scanning;
    _devicesController.add([]);
    try {
      await _channel.invokeMethod('startDiscovery');
    } catch (_) {}
  }

  Future<void> connectTo(NearbyWaiterDevice device) async {
    state = BluetoothConnectionState.connecting;
    try {
      await _channel.invokeMethod('connectToPeer', {'id': device.id});
    } catch (_) {}
  }

  void sendPacket(RemoteWaiterPacket packet) {
    try {
      _channel.invokeMethod('sendData', {'data': packet.toJsonString()});
    } catch (_) {}
  }

  void disconnect() {
    connectedDevice = null;
    state = BluetoothConnectionState.idle;
    try {
      _channel.invokeMethod('disconnect');
    } catch (_) {}
  }

  void dispose() {
    disconnect();
    _devicesController.close();
    _connectedController.close();
    _packetController.close();
  }
}
