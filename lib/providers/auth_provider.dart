import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:sign_in_with_apple/sign_in_with_apple.dart';

import '../firebase_options.dart';
import '../l10n/l10n_helper.dart';
import '../services/ai_consent_service.dart';
import '../services/analytics_service.dart';
import '../services/api_service.dart';
import '../services/web_nav_helper.dart';

class AuthProvider extends ChangeNotifier {
  static const _uidKey = 'ruella_auth_uid';
  static const _displayNameKey = 'ruella_auth_display_name';
  static const _emailKey = 'ruella_auth_email';
  static const _providerKey = 'ruella_auth_provider';
  static const _urlKey = 'gardrop_api_url';
  static const _isAdminKey = 'gardrop_auth_is_admin';

  // Legacy keys cleaned up on logout/deletion
  static const _legacyTokenKey = 'gardrop_auth_token';
  static const _legacyUserKey = 'gardrop_auth_user';

  final FlutterSecureStorage _storage = const FlutterSecureStorage();
  final Future<bool> Function()? _onGoogleSignIn;
  final Future<bool> Function()? _onAppleSignIn;
  final Future<void> Function()? _onDeleteAccount;

  bool _isInitialized = false;
  bool _isAuthenticated;
  bool _isAdmin = false;
  String? _uid;
  String? _displayName;
  String? _email;
  String? _provider;

  AuthProvider({
    @visibleForTesting Future<bool> Function()? onGoogleSignIn,
    @visibleForTesting Future<bool> Function()? onAppleSignIn,
    @visibleForTesting Future<void> Function()? onDeleteAccount,
    @visibleForTesting bool? initialAuthenticated,
    @visibleForTesting String? initialUid,
    @visibleForTesting String? initialDisplayName,
    @visibleForTesting String? initialEmail,
    @visibleForTesting String? initialProvider,
    @visibleForTesting bool initialIsAdmin = false,
  })  : _onGoogleSignIn = onGoogleSignIn,
        _onAppleSignIn = onAppleSignIn,
        _onDeleteAccount = onDeleteAccount,
        _isAuthenticated = initialAuthenticated ?? kIsWeb,
        _uid = initialUid,
        _displayName = initialDisplayName,
        _email = initialEmail,
        _provider = initialProvider,
        _isAdmin = initialIsAdmin;

  bool get isInitialized => _isInitialized;
  bool get isAuthenticated => _isAuthenticated;
  bool get isAdmin => _isAdmin;
  String? get uid => _uid;
  String? get displayName => _displayName;
  String? get email => _email;
  String? get provider => _provider;

  /// Backward-compatible label used by existing screens.
  String? get username {
    final name = _displayName?.trim() ?? '';
    if (name.isNotEmpty) return name;
    final mail = _email?.trim() ?? '';
    if (mail.isNotEmpty) return mail;
    final id = _uid?.trim() ?? '';
    return id.isNotEmpty ? id : null;
  }

  bool get _firebaseReady => Firebase.apps.isNotEmpty;

  String _extractProvider(User user) {
    for (final info in user.providerData) {
      final p = info.providerId.trim();
      if (p.isNotEmpty && p != 'firebase') return p;
    }
    return '';
  }

  Future<void> _persistMetadata() async {
    if (kIsWeb) return;
    try {
      if (_uid != null && _uid!.isNotEmpty) {
        await _storage.write(key: _uidKey, value: _uid);
      }
      if (_displayName != null && _displayName!.isNotEmpty) {
        await _storage.write(key: _displayNameKey, value: _displayName);
      }
      if (_email != null && _email!.isNotEmpty) {
        await _storage.write(key: _emailKey, value: _email);
      }
      if (_provider != null && _provider!.isNotEmpty) {
        await _storage.write(key: _providerKey, value: _provider);
      }
      await _storage.write(
        key: _isAdminKey,
        value: _isAdmin ? 'true' : 'false',
      );
    } catch (_) {}
  }

  Future<void> _clearStoredMetadata() async {
    if (kIsWeb) return;
    try {
      await _storage.delete(key: _uidKey);
      await _storage.delete(key: _displayNameKey);
      await _storage.delete(key: _emailKey);
      await _storage.delete(key: _providerKey);
      await _storage.delete(key: _isAdminKey);
      await _storage.delete(key: _legacyTokenKey);
      await _storage.delete(key: _legacyUserKey);
    } catch (_) {}
  }

  Future<void> _applyServerUrl(String? serverUrl) async {
    if (kIsWeb || serverUrl == null) return;
    final cleanUrl = serverUrl.trim().replaceAll(RegExp(r'/+$'), '');
    if (cleanUrl.isNotEmpty) {
      ApiService.setCustomBaseUrl(cleanUrl);
      await _storage.write(key: _urlKey, value: cleanUrl);
    } else {
      ApiService.setCustomBaseUrl(null);
      await _storage.delete(key: _urlKey);
    }
  }

  Future<void> initialize() async {
    if (kIsWeb) {
      _isAuthenticated = true;
      _isInitialized = true;
      notifyListeners();
      return;
    }

    ApiService.onUnauthorized = handleUnauthorized;

    try {
      if (kDebugMode) {
        final savedUrl = await _storage.read(key: _urlKey);
        if (savedUrl != null && savedUrl.trim().isNotEmpty) {
          ApiService.setCustomBaseUrl(savedUrl);
        }
      }

      if (_firebaseReady) {
        ApiService.tokenProvider = ({bool forceRefresh = false}) async {
          final current = FirebaseAuth.instance.currentUser;
          if (current == null) return null;
          return current.getIdToken(forceRefresh);
        };

        final fbUser = FirebaseAuth.instance.currentUser;
        if (fbUser != null) {
          final idToken = await fbUser.getIdToken();
          if (idToken != null && idToken.trim().isNotEmpty) {
            ApiService.setAuthToken(idToken);
            final savedName = await _storage.read(key: _displayNameKey);
            final savedAdmin = await _storage.read(key: _isAdminKey);
            _uid = fbUser.uid;
            _displayName = (fbUser.displayName?.trim().isNotEmpty ?? false)
                ? fbUser.displayName!.trim()
                : savedName;
            _email = fbUser.email?.trim();
            _provider = _extractProvider(fbUser);
            _isAdmin = savedAdmin == 'true';
            _isAuthenticated = true;
            return;
          }
        }
      }

      _isAdmin = false;
      _isAuthenticated = false;
    } catch (_) {
      _isAdmin = false;
      _isAuthenticated = false;
    } finally {
      _isInitialized = true;
      notifyListeners();
    }
  }

  /// Syncs role and identity metadata from `/api/me`.
  Future<void> refreshSessionRole() async {
    if (!_isAuthenticated) return;
    try {
      final info = await ApiService.fetchSessionInfo();
      if (info == null) return;
      final nextName = info.displayName.isNotEmpty
          ? info.displayName
          : _displayName;
      final nextEmail = info.email.isNotEmpty ? info.email : _email;
      final nextProvider = info.provider.isNotEmpty ? info.provider : _provider;
      final changed = _isAdmin != info.isAdmin ||
          _uid != info.uid ||
          _displayName != nextName ||
          _email != nextEmail ||
          _provider != nextProvider;
      _uid = info.uid;
      _displayName = nextName;
      _email = nextEmail;
      _provider = nextProvider;
      _isAdmin = info.isAdmin;
      await _persistMetadata();
      if (changed) notifyListeners();
    } catch (_) {}
  }

  GoogleSignIn _newGoogleSignIn() {
    return GoogleSignIn(
      scopes: const ['email', 'profile'],
      serverClientId: (!kIsWeb && defaultTargetPlatform == TargetPlatform.android)
          ? DefaultFirebaseOptions.googleServerClientId
          : null,
    );
  }

  Future<bool> signInWithGoogle({String? serverUrl}) async {
    if (_onGoogleSignIn != null) {
      final ok = await _onGoogleSignIn();
      if (ok) {
        _isAuthenticated = true;
        notifyListeners();
      }
      return ok;
    }
    if (!_firebaseReady) {
      throw Exception(
        AppLocale.pick(
          'Firebase başlatılamadı.',
          'Could not initialize Firebase.',
        ),
      );
    }

    await _applyServerUrl(serverUrl);

    final googleUser = await _newGoogleSignIn().signIn();
    if (googleUser == null) return false;

    final googleAuth = await googleUser.authentication;
    final credential = GoogleAuthProvider.credential(
      accessToken: googleAuth.accessToken,
      idToken: googleAuth.idToken,
    );
    final userCred = await FirebaseAuth.instance.signInWithCredential(credential);
    final fbUser = userCred.user;
    if (fbUser == null) {
      throw Exception(
        AppLocale.pick(
          'Google oturumu oluşturulamadı.',
          'Could not create Google session.',
        ),
      );
    }

    final idToken = await fbUser.getIdToken(true);
    if (idToken == null || idToken.trim().isEmpty) {
      throw Exception(
        AppLocale.pick(
          'Oturum belirteci alınamadı.',
          'Could not retrieve session token.',
        ),
      );
    }

    ApiService.setAuthToken(idToken);
    _uid = fbUser.uid;
    _displayName = fbUser.displayName?.trim() ?? googleUser.displayName?.trim();
    _email = fbUser.email?.trim() ?? googleUser.email.trim();
    _provider = 'google.com';
    _isAdmin = false;
    _isAuthenticated = true;

    await refreshSessionRole();
    await _persistMetadata();
    await AnalyticsService.identify(_uid);
    AnalyticsService.logEvent(
      'login',
      category: 'auth',
      params: {'method': 'google'},
    );
    AnalyticsService.syncUserProperties(authProvider: 'google.com');
    notifyListeners();
    return true;
  }

  String _generateNonce([int length = 32]) {
    const charset =
        '0123456789ABCDEFGHIJKLMNOPQRSTUVXYZabcdefghijklmnopqrstuvwxyz-._';
    final random = Random.secure();
    return List.generate(
      length,
      (_) => charset[random.nextInt(charset.length)],
    ).join();
  }

  Future<bool> signInWithApple({String? serverUrl}) async {
    if (_onAppleSignIn != null) {
      final ok = await _onAppleSignIn();
      if (ok) {
        _isAuthenticated = true;
        notifyListeners();
      }
      return ok;
    }
    if (!_firebaseReady) {
      throw Exception(
        AppLocale.pick(
          'Firebase başlatılamadı.',
          'Could not initialize Firebase.',
        ),
      );
    }

    await _applyServerUrl(serverUrl);

    final rawNonce = _generateNonce();
    final hashedNonce = sha256.convert(utf8.encode(rawNonce)).toString();

    AuthorizationCredentialAppleID appleCredential;
    try {
      appleCredential = await SignInWithApple.getAppleIDCredential(
        scopes: const [
          AppleIDAuthorizationScopes.email,
          AppleIDAuthorizationScopes.fullName,
        ],
        nonce: hashedNonce,
      );
    } on SignInWithAppleAuthorizationException catch (e) {
      if (e.code == AuthorizationErrorCode.canceled) {
        return false;
      }
      rethrow;
    }

    final oauthCredential = OAuthProvider('apple.com').credential(
      idToken: appleCredential.identityToken,
      rawNonce: rawNonce,
      accessToken: appleCredential.authorizationCode,
    );
    final userCred =
        await FirebaseAuth.instance.signInWithCredential(oauthCredential);
    final fbUser = userCred.user;
    if (fbUser == null) {
      throw Exception(
        AppLocale.pick(
          'Apple oturumu oluşturulamadı.',
          'Could not create Apple session.',
        ),
      );
    }

    // Apple only provides the user's full name on the very first authorization.
    final fullName = [
      appleCredential.givenName?.trim() ?? '',
      appleCredential.familyName?.trim() ?? '',
    ].where((s) => s.isNotEmpty).join(' ');
    if (fullName.isNotEmpty && (fbUser.displayName?.trim().isEmpty ?? true)) {
      await fbUser.updateDisplayName(fullName);
    }

    final idToken = await fbUser.getIdToken(true);
    if (idToken == null || idToken.trim().isEmpty) {
      throw Exception(
        AppLocale.pick(
          'Oturum belirteci alınamadı.',
          'Could not retrieve session token.',
        ),
      );
    }

    ApiService.setAuthToken(idToken);
    _uid = fbUser.uid;
    _displayName = fullName.isNotEmpty ? fullName : fbUser.displayName?.trim();
    _email = fbUser.email?.trim() ?? appleCredential.email?.trim();
    _provider = 'apple.com';
    _isAdmin = false;
    _isAuthenticated = true;

    await refreshSessionRole();
    await _persistMetadata();
    await AnalyticsService.identify(_uid);
    AnalyticsService.logEvent(
      'login',
      category: 'auth',
      params: {'method': 'apple'},
    );
    AnalyticsService.syncUserProperties(authProvider: 'apple.com');
    notifyListeners();
    return true;
  }

  Future<void> deleteAccount() async {
    if (_onDeleteAccount != null) {
      await _onDeleteAccount();
      AiConsentService.clearLocal();
      _resetLocalState();
      notifyListeners();
      return;
    }

    // Apple Guideline 5.1.1(v): revoke Sign in with Apple token on account deletion.
    if (!kIsWeb &&
        defaultTargetPlatform == TargetPlatform.iOS &&
        _provider == 'apple.com' &&
        _firebaseReady) {
      AuthorizationCredentialAppleID appleCred;
      try {
        appleCred = await SignInWithApple.getAppleIDCredential(
          scopes: const [],
        );
      } on SignInWithAppleAuthorizationException catch (e) {
        if (e.code == AuthorizationErrorCode.canceled) {
          throw Exception(
            AppLocale.pick(
              'Apple doğrulaması iptal edildi; hesap silinmedi.',
              'Apple verification cancelled; account was not deleted.',
            ),
          );
        }
        rethrow;
      }
      final authCode = appleCred.authorizationCode.trim();
      if (authCode.isNotEmpty) {
        try {
          await FirebaseAuth.instance
              .revokeTokenWithAuthorizationCode(authCode);
        } catch (e) {
          debugPrint('Apple token revocation warning: $e');
        }
      }
    }

    await ApiService.deleteAccount();
    AnalyticsService.logEvent('account_deleted', category: 'auth');
    await AnalyticsService.resetOnAccountDelete();

    if (!kIsWeb && _firebaseReady) {
      try {
        await _newGoogleSignIn().signOut();
      } catch (_) {}
      try {
        await FirebaseAuth.instance.signOut();
      } catch (_) {}
    }

    AiConsentService.clearLocal();
    await _clearStoredMetadata();
    _resetLocalState();
    notifyListeners();
  }

  void _resetLocalState() {
    ApiService.setAuthToken(null);
    _uid = null;
    _displayName = null;
    _email = null;
    _provider = null;
    _isAdmin = false;
    _isAuthenticated = false;
  }

  Future<void> handleUnauthorized() async {
    if (kIsWeb || !_isAuthenticated) return;
    await _clearStoredMetadata();
    _resetLocalState();
    notifyListeners();
  }

  Future<void> logout() async {
    AnalyticsService.logEvent('logout', category: 'auth');
    await AnalyticsService.flush();
    await AnalyticsService.clearIdentity();
    if (kIsWeb) {
      redirectToLogout();
      return;
    }
    if (_firebaseReady) {
      try {
        await _newGoogleSignIn().signOut();
      } catch (_) {}
      try {
        await FirebaseAuth.instance.signOut();
      } catch (_) {}
    }
    AiConsentService.clearLocal();
    await _clearStoredMetadata();
    _resetLocalState();
    notifyListeners();
  }
}
