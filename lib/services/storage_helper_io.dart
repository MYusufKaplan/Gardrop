import 'package:shared_preferences/shared_preferences.dart';

SharedPreferences? _prefs;
final Map<String, String> _cache = {};

Future<void> initLocalStorage() async {
  try {
    _prefs = await SharedPreferences.getInstance();
    for (final key in _prefs!.getKeys()) {
      final val = _prefs!.getString(key);
      if (val != null) {
        _cache[key] = val;
      }
    }
  } catch (_) {
    // Tests or restricted contexts fall back to in-memory cache.
  }
}

String? readLocalValue(String key) => _cache[key];

void writeLocalValue(String key, String value) {
  _cache[key] = value;
  _prefs?.setString(key, value);
}

void removeLocalValue(String key) {
  _cache.remove(key);
  _prefs?.remove(key);
}
