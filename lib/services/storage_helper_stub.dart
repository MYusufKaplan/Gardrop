final Map<String, String> _memoryStore = {};

String? readLocalValue(String key) => _memoryStore[key];

void writeLocalValue(String key, String value) {
  _memoryStore[key] = value;
}
