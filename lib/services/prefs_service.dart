import 'package:flutter/services.dart';

class PrefsService {
  PrefsService._();
  static final PrefsService instance = PrefsService._();

  static const MethodChannel _channel = MethodChannel('garcon_panique_terrasse/prefs');

  bool muted = false;
  int selectedLevelIndex = 0;
  int totalMoney = 0;

  Future<void> load() async {
    try {
      final savedMuted = await _channel.invokeMethod<bool>('getBool', {'key': 'muted'});
      if (savedMuted != null) muted = savedMuted;
      final savedLevel = await _channel.invokeMethod<int>('getInt', {'key': 'selectedLevelIndex'});
      if (savedLevel != null) selectedLevelIndex = savedLevel;
      final savedMoney = await _channel.invokeMethod<int>('getInt', {'key': 'totalMoney'});
      if (savedMoney != null) totalMoney = savedMoney;
    } catch (_) {
      // Ignorer en environnement de test unitaire
    }
  }

  Future<void> addMoney(int amount) async {
    if (amount <= 0) return;
    totalMoney += amount;
    try {
      await _channel.invokeMethod('setInt', {'key': 'totalMoney', 'value': totalMoney});
    } catch (_) {}
  }

  Future<void> setMuted(bool value) async {
    muted = value;
    try {
      await _channel.invokeMethod('setBool', {'key': 'muted', 'value': value});
    } catch (_) {}
  }

  Future<void> setSelectedLevelIndex(int value) async {
    selectedLevelIndex = value;
    try {
      await _channel.invokeMethod('setInt', {'key': 'selectedLevelIndex', 'value': value});
    } catch (_) {}
  }
}
