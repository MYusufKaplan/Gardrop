import 'package:flutter/foundation.dart';

import '../services/api_service.dart';
import '../services/storage_helper.dart';

/// Kullanıcının stil profilini (`women` / `men`) ve varsayılan tesettür tercihini yönetir.
class ProfileProvider extends ChangeNotifier {
  static const _hijabiKey = 'ruella_hijabi_mode';

  String _username = '';
  String _gender = 'women';
  bool _hijabiMode = false;
  bool _loaded = false;

  ProfileProvider() {
    _hijabiMode = readLocalValue(_hijabiKey) == 'true';
  }

  String get username => _username;
  String get gender => _gender;
  bool get isMen => _gender == 'men';
  bool get hijabiMode => !isMen && _hijabiMode;
  bool get loaded => _loaded;

  void setHijabiMode(bool value) {
    if (_hijabiMode == value) return;
    _hijabiMode = value;
    writeLocalValue(_hijabiKey, value ? 'true' : 'false');
    notifyListeners();
  }

  Future<void> load() async {
    try {
      final data = await ApiService.getProfile();
      _username = (data['user'] as String? ?? '').trim();
      final g = (data['gender'] as String? ?? '').trim().toLowerCase();
      if (g == 'men' || g == 'women') {
        _gender = g;
      }
      _loaded = true;
      notifyListeners();
    } catch (_) {
      // Varsayılan olarak devam et
    }
  }

  Future<void> setGender(String newGender) async {
    if (newGender != 'men' && newGender != 'women') return;
    if (_gender == newGender) return;
    final prev = _gender;
    _gender = newGender;
    notifyListeners();
    try {
      final data = await ApiService.updateProfile(newGender);
      final g = (data['gender'] as String? ?? newGender).trim().toLowerCase();
      _gender = (g == 'men' || g == 'women') ? g : newGender;
      notifyListeners();
    } catch (_) {
      _gender = prev;
      notifyListeners();
      rethrow;
    }
  }
}
