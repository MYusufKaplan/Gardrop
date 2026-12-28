import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../services/api_service.dart';
import '../services/web_nav_helper.dart';

class AuthProvider extends ChangeNotifier {
  static const _tokenKey = 'gardrop_auth_token';
  static const _userKey = 'gardrop_auth_user';
  static const _urlKey = 'gardrop_api_url';

  final FlutterSecureStorage _storage = const FlutterSecureStorage();

  bool _isInitialized = false;
  bool _isAuthenticated = kIsWeb;
  String? _username;

  bool get isInitialized => _isInitialized;
  bool get isAuthenticated => _isAuthenticated;
  String? get username => _username;

  Future<void> initialize() async {
    if (kIsWeb) {
      _isAuthenticated = true;
      _isInitialized = true;
      notifyListeners();
      return;
    }

    ApiService.onUnauthorized = handleUnauthorized;

    try {
      final savedUrl = await _storage.read(key: _urlKey);
      if (savedUrl != null && savedUrl.trim().isNotEmpty) {
        ApiService.setCustomBaseUrl(savedUrl);
      }
      final savedToken = await _storage.read(key: _tokenKey);
      final savedUser = await _storage.read(key: _userKey);
      if (savedToken != null && savedToken.trim().isNotEmpty) {
        ApiService.setAuthToken(savedToken);
        _username = savedUser;
        _isAuthenticated = true;
      } else {
        _isAuthenticated = false;
      }
    } catch (_) {
      _isAuthenticated = false;
    } finally {
      _isInitialized = true;
      notifyListeners();
    }
  }

  Future<void> login({
    required String username,
    required String password,
    String? serverUrl,
  }) async {
    final cleanUrl = serverUrl?.trim().replaceAll(RegExp(r'/+$'), '');
    if (!kIsWeb && cleanUrl != null) {
      if (cleanUrl.isNotEmpty) {
        ApiService.setCustomBaseUrl(cleanUrl);
      } else {
        ApiService.setCustomBaseUrl(null);
      }
    }

    final result = await ApiService.login(
      username: username.trim(),
      password: password,
    );

    ApiService.setAuthToken(result.token);
    _username = result.user;
    _isAuthenticated = true;

    if (!kIsWeb) {
      await _storage.write(key: _tokenKey, value: result.token);
      await _storage.write(key: _userKey, value: result.user);
      if (cleanUrl != null && cleanUrl.isNotEmpty) {
        await _storage.write(key: _urlKey, value: cleanUrl);
      } else {
        await _storage.delete(key: _urlKey);
      }
    }

    notifyListeners();
  }

  Future<void> handleUnauthorized() async {
    if (kIsWeb || !_isAuthenticated) return;
    ApiService.setAuthToken(null);
    _username = null;
    _isAuthenticated = false;
    try {
      await _storage.delete(key: _tokenKey);
      await _storage.delete(key: _userKey);
    } catch (_) {}
    notifyListeners();
  }

  Future<void> logout() async {
    if (kIsWeb) {
      redirectToLogout();
      return;
    }
    ApiService.setAuthToken(null);
    _username = null;
    _isAuthenticated = false;
    try {
      await _storage.delete(key: _tokenKey);
      await _storage.delete(key: _userKey);
    } catch (_) {}
    notifyListeners();
  }
}
