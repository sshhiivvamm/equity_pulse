import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Abstraction over key-value persistence so repositories remain decoupled
/// from [SharedPreferences] and are trivially testable in-memory.
abstract interface class KeyValueStore {
  String? getString(String key);
  Future<void> setString(String key, String value);
  int? getInt(String key);
  Future<void> setInt(String key, int value);
  Future<void> remove(String key);
}

/// Production [KeyValueStore] backed by [SharedPreferences].
class SharedPreferencesKvStore implements KeyValueStore {
  SharedPreferencesKvStore(this._prefs);

  final SharedPreferences _prefs;

  @override
  String? getString(String key) => _prefs.getString(key);

  @override
  Future<void> setString(String key, String value) =>
      _prefs.setString(key, value);

  @override
  int? getInt(String key) => _prefs.getInt(key);

  @override
  Future<void> setInt(String key, int value) => _prefs.setInt(key, value);

  @override
  Future<void> remove(String key) => _prefs.remove(key);
}

/// Pure Dart in-memory [KeyValueStore] for unit and widget tests.
class InMemoryKvStore implements KeyValueStore {
  final Map<String, Object> _data = <String, Object>{};

  @override
  String? getString(String key) => _data[key] as String?;

  @override
  Future<void> setString(String key, String value) async {
    _data[key] = value;
  }

  @override
  int? getInt(String key) => _data[key] as int?;

  @override
  Future<void> setInt(String key, int value) async {
    _data[key] = value;
  }

  @override
  Future<void> remove(String key) async {
    _data.remove(key);
  }
}

/// Overridden in `main.dart` with a pre-loaded [SharedPreferencesKvStore].
final kvStoreProvider = Provider<KeyValueStore>((ref) {
  return InMemoryKvStore();
});
