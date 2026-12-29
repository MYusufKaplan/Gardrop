import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../services/api_service.dart';
import '../services/web_nav_helper.dart';

class AuthProvider extends ChangeNotifier {
  static const _tokenKey = 'gardrop_auth_token';
  static const _userKey = 'gardrop_auth_user';
  static const _urlKey = 'gardrop_api_url';
  static const _isAdminKey = 'gardrop_auth_is_admin';

  final FlutterSecureStorage _storage = const FlutterSecureStorage();

  bool _isInitialized = false;
  bool _isAuthenticated = kIsWeb;
  bool _isAdmin = false;
  String? _username;

  bool get isInitialized => _isInitialized;
  bool get isAuthenticated => _isAuthenticated;
  bool get isAdmin => _isAdmin;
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
      final savedAdmin = await _storage.read(key: _isAdminKey);
      if (savedToken != null && savedToken.trim().isNotEmpty) {
        ApiService.setAuthToken(savedToken);
        _username = savedUser;
        _isAdmin = savedAdmin == 'true';
        _isAuthenticated = true;
      } else {
        _isAdmin = false;
        _isAuthenticated = false;
      }
    } catch (_) {
      _isAdmin = false;
      _isAuthenticated = false;
    } finally {
      _isInitialized = true;
      notifyListeners();
    }
  }

  /// Refreshes the user's role from `/api/me` when authenticated (safe no-op on older servers).
  Future<void> refreshSessionRole() async {
    if (!_isAuthenticated) return;
    try {
      final info = await ApiService.fetchSessionInfo();
      if (info == null) return;
      final changed = _isAdmin != info.isAdmin || _username != info.user;
      _username = info.user;
      _isAdmin = info.isAdmin;
      if (!kIsWeb) {
        await _storage.write(key: _userKey, value: info.user);
        await _storage.write(key: _isAdminKey, value: info.isAdmin ? 'true' : 'false');
      }
      if (changed) notifyListeners();
    } catch (_) {}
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
    _isAdmin = result.isAdmin;
    _isAuthenticated = true;

    if (!kIsWeb) {
      await _storage.write(key: _tokenKey, value: result.token);
      await _storage.write(key: _userKey, value: result.user);
      await _storage.write(
        key: _isAdminKey,
        value: result.isAdmin ? 'true' : 'false',
      );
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
    _isAdmin = false;
    _isAuthenticated = false;
    try {
      await _storage.delete(key: _tokenKey);
      await _storage.delete(key: _userKey);
      await _storage.delete(key: _isAdminKey);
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
    _isAdmin = false;
    _isAuthenticated = false;
    try {
      await _storage.delete(key: _tokenKey);
      await _storage.delete(key: _userKey);
      await _storage.delete(key: _isAdminKey);
    } catch (_) {}
    notifyListeners();
  }
}
