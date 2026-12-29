import 'storage_helper_stub.dart'
    if (dart.library.io) 'storage_helper_io.dart'
    if (dart.library.js_interop) 'storage_helper_web.dart' as impl;

Future<void> initLocalStorage() => impl.initLocalStorage();
String? readLocalValue(String key) => impl.readLocalValue(key);
void writeLocalValue(String key, String value) =>
    impl.writeLocalValue(key, value);
void removeLocalValue(String key) => impl.removeLocalValue(key);
