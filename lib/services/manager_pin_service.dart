import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Manages the local EDR manager PIN.
class ManagerPinService {
  static const _storage = FlutterSecureStorage();
  static const _pinKey = 'edr_manager_pin_v1';

  /// Checks whether a manager PIN has been configured.
  Future<bool> isConfigured() async {
    final storedPin = await _storage.read(key: _pinKey);
    return storedPin != null;
  }

  /// Saves a four-digit manager PIN.
  Future<void> setPin(String pin) async {
    if (!RegExp(r'^[0-9]{4}$').hasMatch(pin)) {
      throw ArgumentError('Manager PIN must contain exactly four digits.');
    }

    await _storage.write(key: _pinKey, value: pin);
  }

  /// Checks whether the entered PIN is correct.
  Future<bool> verifyPin(String pin) async {
    if (!RegExp(r'^[0-9]{4}$').hasMatch(pin)) {
      return false;
    }

    final storedPin = await _storage.read(key: _pinKey);
    return storedPin != null && storedPin == pin;
  }
}
