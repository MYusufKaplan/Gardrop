import 'package:web/web.dart' as web;

Future<void> initLocalStorage() async {}

String? readLocalValue(String key) {
  try {
    return web.window.localStorage.getItem(key);
  } catch (_) {
    return null;
  }
}

void writeLocalValue(String key, String value) {
  try {
    web.window.localStorage.setItem(key, value);
  } catch (_) {}
}

void removeLocalValue(String key) {
  try {
    web.window.localStorage.removeItem(key);
  } catch (_) {}
}
