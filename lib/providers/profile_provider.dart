import 'package:flutter/foundation.dart';

import '../services/api_service.dart';

/// Kullanıcının stil profilini (`women` / `men`) yönetir.
class ProfileProvider extends ChangeNotifier {
  String _username = '';
  String _gender = 'women';
  bool _loaded = false;

  String get username => _username;
  String get gender => _gender;
  bool get isMen => _gender == 'men';
  bool get loaded => _loaded;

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
