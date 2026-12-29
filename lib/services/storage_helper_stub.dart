final Map<String, String> _memoryStore = {};

Future<void> initLocalStorage() async {}

String? readLocalValue(String key) => _memoryStore[key];

void writeLocalValue(String key, String value) {
  _memoryStore[key] = value;
}

void removeLocalValue(String key) {
  _memoryStore.remove(key);
}
