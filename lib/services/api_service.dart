import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:flutter_dotenv/flutter_dotenv.dart';

import 'analytics_service.dart';

enum BillingErrorKind {
  insufficientCredits,
  plusRequired,
  quotaExceeded,
  concurrentGeneration,
  dailyBudgetExceeded,
}

/// Typed exception thrown on HTTP 402 / 403 / 429 / 503 billing responses.
class BillingException implements Exception {
  final BillingErrorKind kind;
  final int? requiredCredits;
  final int? balance;
  final String? feature;
  final String? bucket;
  final int? limit;
  final String? resetsAt;
  final String message;

  const BillingException({
    required this.kind,
    this.requiredCredits,
    this.balance,
    this.feature,
    this.bucket,
    this.limit,
    this.resetsAt,
    required this.message,
  });

  @override
  String toString() => message;
}

/// Result of `/api/ai/touch-up`, carrying the optional signed token that waives
/// the paired `auto_tag` call inside `Stüdyo + AI Doldur`.
class TouchUpResult {
  final String imagePath;
  final String? touchUpToken;

  const TouchUpResult({required this.imagePath, this.touchUpToken});
}

/// Thrown when third-party AI data-sharing consent has not been granted or was withdrawn.
class AiConsentDeclinedException implements Exception {
  final String message;

  const AiConsentDeclinedException([
    this.message =
        'Yapay zeka veri izni kapalı — Ayarlar ekranından dilediğin zaman açabilirsin.',
  ]);

  @override
  String toString() => message;
}

/// Central API client for communicating with the Go backend.
class ApiService {
  static const _envApiUrl = String.fromEnvironment('API_URL');
  static const defaultMobileBaseUrl = 'https://api.ruella.app';

  static String? _customBaseUrl;
  static String? _authToken;
  static String _languageCode = 'tr';
  static VoidCallback? onUnauthorized;
  static Future<String?> Function({bool forceRefresh})? tokenProvider;
  static Future<bool> Function({required bool isBackground})? aiConsentGate;

  static void setLanguageCode(String code) {
    _languageCode = code.toLowerCase().startsWith('en') ? 'en' : 'tr';
  }

  static String get languageCode => _languageCode;

  static String _pick(String tr, String en) => _languageCode == 'en' ? en : tr;

  @visibleForTesting
  static http.Client? httpClient;

  static void setAuthToken(String? token) {
    final trimmed = token?.trim();
    _authToken = (trimmed == null || trimmed.isEmpty) ? null : trimmed;
  }

  static String? get authToken => _authToken;

  static void setCustomBaseUrl(String? url) {
    final trimmed = url?.trim().replaceAll(RegExp(r'/+$'), '');
    _customBaseUrl = (trimmed == null || trimmed.isEmpty) ? null : trimmed;
  }

  static String get baseUrl {
    if (_envApiUrl.isNotEmpty) {
      return _envApiUrl.replaceAll(RegExp(r'/+$'), '');
    }
    if (_customBaseUrl != null && _customBaseUrl!.isNotEmpty) {
      return _customBaseUrl!;
    }
    final dotEnvUrl = dotenv.isInitialized ? (dotenv.env['API_URL'] ?? '').trim() : '';
    if (dotEnvUrl.isNotEmpty) {
      return dotEnvUrl.replaceAll(RegExp(r'/+$'), '');
    }
    return kIsWeb ? '' : defaultMobileBaseUrl;
  }

  /// Extracts the signed `gardrop_session` value from a `Set-Cookie` header
  /// so mobile clients work against older servers that only emit session cookies.
  @visibleForTesting
  static String? extractSessionCookie(String? setCookieHeader) {
    if (setCookieHeader == null || setCookieHeader.isEmpty) return null;
    final match = RegExp(
      r'(?:^|,\s*|;\s*)gardrop_session=([^;\s,]+)',
    ).firstMatch(setCookieHeader);
    final value = match?.group(1)?.trim();
    return (value == null || value.isEmpty) ? null : value;
  }

  static Map<String, String> authHeaders({bool jsonContent = false}) {
    final headers = <String, String>{
      'Accept-Language': _languageCode,
    };
    if (jsonContent) {
      headers['Content-Type'] = 'application/json';
    }
    if (_authToken != null && _authToken!.isNotEmpty) {
      headers['Authorization'] = 'Bearer $_authToken';
      if (!kIsWeb) {
        headers['Cookie'] = 'gardrop_session=$_authToken';
      }
    }
    return headers;
  }

  static void _checkAuth(http.Response response) {
    if (!kIsWeb &&
        (response.statusCode == 401 || response.request?.url.path == '/login')) {
      onUnauthorized?.call();
    }
  }

  static Future<void> _ensureFreshToken({bool forceRefresh = false}) async {
    final provider = tokenProvider;
    if (provider == null) return;
    try {
      final token = await provider(forceRefresh: forceRefresh);
      if (token != null && token.trim().isNotEmpty) {
        setAuthToken(token);
      }
    } catch (_) {}
  }

  static Future<http.Response> _runWithAuthRetry(
    Future<http.Response> Function() execute,
  ) async {
    await _ensureFreshToken();
    var res = await execute();
    if (!kIsWeb && res.statusCode == 401 && tokenProvider != null) {
      await _ensureFreshToken(forceRefresh: true);
      res = await execute();
    }
    if (res.statusCode >= 500 &&
        res.request?.url.path != '/api/analytics/events') {
      AnalyticsService.recordError(
        Exception('HTTP ${res.statusCode} on ${res.request?.url.path ?? ''}'),
        null,
        reason: 'api_5xx',
      );
    }
    _checkAuth(res);
    return res;
  }

  static Future<http.StreamedResponse> _sendMultipart(
    http.MultipartRequest request,
  ) {
    final client = httpClient;
    return client != null ? client.send(request) : request.send();
  }

  static Future<http.Response> _get(String path) {
    return _runWithAuthRetry(() {
      final uri = Uri.parse('$baseUrl$path');
      final headers = authHeaders();
      final client = httpClient;
      return client != null
          ? client.get(uri, headers: headers)
          : http.get(uri, headers: headers);
    });
  }

  static Future<http.Response> _post(
    String path, {
    Object? body,
    Duration? timeout,
  }) {
    return _runWithAuthRetry(() async {
      final uri = Uri.parse('$baseUrl$path');
      final headers = authHeaders(jsonContent: true);
      final client = httpClient;
      final future = client != null
          ? client.post(uri, headers: headers, body: body)
          : http.post(uri, headers: headers, body: body);
      return timeout != null ? await future.timeout(timeout) : await future;
    });
  }

  static Future<http.Response> _put(String path, {Object? body}) {
    return _runWithAuthRetry(() {
      final uri = Uri.parse('$baseUrl$path');
      final headers = authHeaders(jsonContent: true);
      final client = httpClient;
      return client != null
          ? client.put(uri, headers: headers, body: body)
          : http.put(uri, headers: headers, body: body);
    });
  }

  static Future<http.Response> _delete(
    String path, {
    Map<String, String>? extraHeaders,
  }) {
    return _runWithAuthRetry(() {
      final uri = Uri.parse('$baseUrl$path');
      final headers = <String, String>{
        ...authHeaders(),
        ...?extraHeaders,
      };
      final client = httpClient;
      return client != null
          ? client.delete(uri, headers: headers)
          : http.delete(uri, headers: headers);
    });
  }

  // ─── Auth ───

  static Future<({String user, String token, bool isAdmin})> login({
    required String username,
    required String password,
  }) async {
    final response = await http
        .post(
          Uri.parse('$baseUrl/api/login'),
          headers: const {'Content-Type': 'application/json'},
          body: json.encode({'user': username, 'pass': password}),
        )
        .timeout(const Duration(seconds: 15));
    if (response.statusCode == 200) {
      Map<String, dynamic> data = const {};
      if (response.body.trim().isNotEmpty) {
        try {
          final decoded = json.decode(response.body);
          if (decoded is Map<String, dynamic>) {
            data = decoded;
          }
        } catch (_) {}
      }
      var token = (data['token'] as String? ?? '').trim();
      if (token.isEmpty) {
        token = extractSessionCookie(response.headers['set-cookie']) ?? '';
      }
      final user = (data['user'] as String? ?? username).trim();
      final isAdmin = (data['isAdmin'] as bool?) ?? false;
      if (token.isEmpty) {
        throw Exception(
          _pick(
            'Sunucu oturum anahtarı döndürmedi',
            'Server did not return a session token',
          ),
        );
      }
      return (user: user, token: token, isAdmin: isAdmin);
    }
    String msg = _pick(
      'Giriş başarısız (${response.statusCode})',
      'Sign-in failed (${response.statusCode})',
    );
    try {
      final err = json.decode(response.body) as Map<String, dynamic>;
      if (err['error'] is String && (err['error'] as String).isNotEmpty) {
        msg = err['error'] as String;
      }
    } catch (_) {}
    throw Exception(msg);
  }

  static Future<
      ({
        String uid,
        String user,
        String displayName,
        String email,
        String provider,
        bool isAdmin,
      })?> fetchSessionInfo() async {
    final response = await _get('/api/me');
    if (response.statusCode == 200) {
      try {
        final data = json.decode(response.body);
        if (data is Map<String, dynamic>) {
          final uid = (data['uid'] as String? ?? data['user'] as String? ?? '')
              .trim();
          final user = (data['user'] as String? ?? uid).trim();
          if (uid.isNotEmpty || user.isNotEmpty) {
            return (
              uid: uid.isNotEmpty ? uid : user,
              user: user.isNotEmpty ? user : uid,
              displayName: (data['displayName'] as String? ?? '').trim(),
              email: (data['email'] as String? ?? '').trim(),
              provider: (data['provider'] as String? ?? '').trim(),
              isAdmin: (data['isAdmin'] as bool?) ?? false,
            );
          }
        }
      } catch (_) {}
    }
    return null;
  }

  static Future<void> deleteAccount() async {
    final response = await _delete(
      '/api/account',
      extraHeaders: const {'X-Confirm-Delete': 'DELETE'},
    );
    if (response.statusCode == 200) {
      return;
    }
    String msg = _pick(
      'Hesap silinemedi (${response.statusCode})',
      'Account could not be deleted (${response.statusCode})',
    );
    try {
      final err = json.decode(response.body);
      if (err is Map<String, dynamic> &&
          err['error'] is String &&
          (err['error'] as String).trim().isNotEmpty) {
        msg = (err['error'] as String).trim();
      }
    } catch (_) {}
    throw Exception(msg);
  }

  static Future<String?> checkSession() async {
    final info = await fetchSessionInfo();
    return info?.user;
  }

  static Future<Map<String, dynamic>> getAdminAiUsage({
    String range = 'month',
    String? month,
  }) async {
    final params = <String, String>{'range': range};
    if (range == 'month' && month != null && month.trim().isNotEmpty) {
      params['month'] = month.trim();
    }
    final qs = Uri(queryParameters: params).query;
    final response = await _get('/api/admin/ai-usage?$qs');
    if (response.statusCode == 200) {
      try {
        final decoded = json.decode(response.body);
        if (decoded is Map<String, dynamic>) {
          return decoded;
        }
      } catch (_) {}
      throw Exception(
        _pick(
          'Sunucu henüz AI kullanım takibini desteklemiyor',
          'Server does not support AI usage tracking yet',
        ),
      );
    }
    if (response.statusCode == 403) {
      throw Exception(
        _pick('Yönetici yetkisi gerekli', 'Admin access required'),
      );
    }
    if (response.statusCode == 404) {
      throw Exception(
        _pick(
          'Sunucu henüz AI kullanım takibini desteklemiyor',
          'Server does not support AI usage tracking yet',
        ),
      );
    }
    throw Exception(
      _pick(
        'AI kullanım verisi yüklenemedi (${response.statusCode})',
        'Could not load AI usage data (${response.statusCode})',
      ),
    );
  }

  static Future<Map<String, dynamic>> getAdminProductAnalytics({
    String range = 'month',
    String? month,
  }) async {
    final params = <String, String>{'range': range};
    if (range == 'month' && month != null && month.trim().isNotEmpty) {
      params['month'] = month.trim();
    }
    final qs = Uri(queryParameters: params).query;
    final response = await _get('/api/admin/product-analytics?$qs');
    if (response.statusCode == 200) {
      final decoded = json.decode(response.body);
      if (decoded is Map<String, dynamic>) return decoded;
      throw Exception(
        _pick(
          'Geçersiz analitik yanıtı',
          'Invalid analytics response',
        ),
      );
    }
    if (response.statusCode == 403) {
      throw Exception(
        _pick('Yönetici yetkisi gerekli', 'Admin access required'),
      );
    }
    throw Exception(
      _pick(
        'Ürün analitiği yüklenemedi (${response.statusCode})',
        'Could not load product analytics (${response.statusCode})',
      ),
    );
  }

  /// Sends batched first-party analytics events and client errors. Never throws.
  static Future<bool> sendAnalyticsBatch({
    required List<Map<String, dynamic>> events,
    required List<Map<String, dynamic>> errors,
  }) async {
    try {
      final uri = Uri.parse('$baseUrl/api/analytics/events');
      final headers = authHeaders(jsonContent: true);
      final body = json.encode({'events': events, 'errors': errors});
      final client = httpClient;
      final res = await (client != null
              ? client.post(uri, headers: headers, body: body)
              : http.post(uri, headers: headers, body: body))
          .timeout(const Duration(seconds: 10));
      return res.statusCode >= 200 && res.statusCode < 300;
    } catch (_) {
      return false;
    }
  }

  // ─── Clothing Items ───

  static Future<List<Map<String, dynamic>>> getAllClothingItems() async {
    final response = await _get('/api/clothing');
    if (response.statusCode == 200) {
      final List<dynamic> data = json.decode(response.body);
      return data.cast<Map<String, dynamic>>();
    }
    throw Exception('Failed to load clothing items: ${response.statusCode}');
  }

  static Future<Map<String, dynamic>?> getClothingItemByUid(String uid) async {
    final response = await _get('/api/clothing/$uid');
    if (response.statusCode == 200) {
      return json.decode(response.body) as Map<String, dynamic>;
    }
    if (response.statusCode == 404) return null;
    throw Exception('Failed to get clothing item: ${response.statusCode}');
  }

  static Future<Map<String, dynamic>> saveClothingItemWithSync(
    Map<String, dynamic> item,
  ) async {
    final uid = item['uid'] as String;
    final id = item['id'] as int?;

    if (id != null) {
      // Update
      final response = await _put(
        '/api/clothing/$uid',
        body: json.encode(item),
      );
      if (response.statusCode == 200) {
        return json.decode(response.body) as Map<String, dynamic>;
      }
      throw Exception('Failed to update clothing item: ${response.statusCode}');
    } else {
      // Create
      final response = await _post(
        '/api/clothing',
        body: json.encode(item),
      );
      if (response.statusCode == 201) {
        return json.decode(response.body) as Map<String, dynamic>;
      }
      throw Exception('Failed to create clothing item: ${response.statusCode}');
    }
  }

  static Future<int> saveClothingItem(Map<String, dynamic> item) async {
    final data = await saveClothingItemWithSync(item);
    return (data['id'] as num?)?.toInt() ?? (item['id'] as int);
  }

  static Future<void> deleteClothingItem(String uid) async {
    final response = await _delete('/api/clothing/$uid');
    if (response.statusCode != 204) {
      throw Exception('Failed to delete clothing item: ${response.statusCode}');
    }
  }

  // ─── Outfits ───

  static Future<List<Map<String, dynamic>>> getAllOutfits() async {
    final response = await _get('/api/outfits');
    if (response.statusCode == 200) {
      final List<dynamic> data = json.decode(response.body);
      return data.cast<Map<String, dynamic>>();
    }
    throw Exception('Failed to load outfits: ${response.statusCode}');
  }

  static Future<int> saveOutfit(Map<String, dynamic> outfit) async {
    final uid = outfit['uid'] as String;
    final id = outfit['id'] as int?;

    if (id != null) {
      final response = await _put(
        '/api/outfits/$uid',
        body: json.encode(outfit),
      );
      if (response.statusCode == 200) return id;
      throw Exception('Failed to update outfit: ${response.statusCode}');
    } else {
      final response = await _post(
        '/api/outfits',
        body: json.encode(outfit),
      );
      if (response.statusCode == 201) {
        final data = json.decode(response.body) as Map<String, dynamic>;
        return data['id'] as int;
      }
      throw Exception('Failed to create outfit: ${response.statusCode}');
    }
  }

  static Future<void> deleteOutfit(String uid) async {
    final response = await _delete('/api/outfits/$uid');
    if (response.statusCode != 204) {
      throw Exception('Failed to delete outfit: ${response.statusCode}');
    }
  }

  // ─── Calendar ───

  static Future<List<Map<String, dynamic>>> getCalendarEntries() async {
    final response = await _get('/api/calendar');
    if (response.statusCode == 200) {
      final List<dynamic> data = json.decode(response.body);
      return data.cast<Map<String, dynamic>>();
    }
    throw Exception('Failed to load calendar entries: ${response.statusCode}');
  }

  static Future<int> saveCalendarEntry(Map<String, dynamic> entry) async {
    final response = await _post(
      '/api/calendar',
      body: json.encode(entry),
    );
    if (response.statusCode == 201) {
      final data = json.decode(response.body) as Map<String, dynamic>;
      return data['id'] as int;
    }
    throw Exception('Failed to create calendar entry: ${response.statusCode}');
  }

  static Future<void> deleteCalendarEntry(String uid) async {
    final response = await _delete('/api/calendar/$uid');
    if (response.statusCode != 204) {
      throw Exception(
        'Failed to delete calendar entry: ${response.statusCode}',
      );
    }
  }

  // ─── Custom Tags ───

  static Future<Map<String, dynamic>> getCustomTags() async {
    final response = await _get('/api/custom-tags');
    if (response.statusCode == 200) {
      return json.decode(response.body) as Map<String, dynamic>;
    }
    throw Exception('Failed to load custom tags: ${response.statusCode}');
  }

  static Future<void> addCustomColor(String name, String hex) async {
    await _post(
      '/api/custom-tags/colors',
      body: json.encode({'name': name, 'hex': hex}),
    );
  }

  static Future<void> removeCustomColor(String name) async {
    await _delete('/api/custom-tags/colors/${Uri.encodeComponent(name)}');
  }

  static Future<void> addCustomPattern(String name) async {
    await _post(
      '/api/custom-tags/patterns',
      body: json.encode({'name': name}),
    );
  }

  static Future<void> removeCustomPattern(String name) async {
    await _delete('/api/custom-tags/patterns/${Uri.encodeComponent(name)}');
  }

  static Future<void> addCustomCategory(String name) async {
    await _post(
      '/api/custom-tags/categories',
      body: json.encode({'name': name}),
    );
  }

  static Future<void> removeCustomCategory(String name) async {
    await _delete('/api/custom-tags/categories/${Uri.encodeComponent(name)}');
  }

  // ─── Images ───

  /// Upload image bytes and return the server image path.
  static Future<String> uploadImage(Uint8List bytes, String filename) async {
    final response = await _runWithAuthRetry(() async {
      final uri = Uri.parse('$baseUrl/api/images/upload');
      final request = http.MultipartRequest('POST', uri)
        ..headers.addAll(authHeaders());
      request.files.add(
        http.MultipartFile.fromBytes('image', bytes, filename: filename),
      );
      final streamedResponse = await _sendMultipart(request);
      return http.Response.fromStream(streamedResponse);
    });

    if (response.statusCode == 201) {
      final data = json.decode(response.body) as Map<String, dynamic>;
      return data['imagePath'] as String;
    }
    throw Exception('Failed to upload image: ${response.statusCode}');
  }

  /// Get the full URL for an image path stored in the DB.
  static String getImageUrl(String imagePath, {bool thumbnail = false}) {
    if (imagePath.startsWith('http')) return imagePath;
    if (thumbnail) return '$baseUrl/uploads/$imagePath?thumb=1';
    return '$baseUrl/uploads/$imagePath';
  }

  // ─── Profil ───

  static Future<Map<String, dynamic>> getProfile() async {
    final response = await _get('/api/profile');
    if (response.statusCode == 200) {
      return json.decode(response.body) as Map<String, dynamic>;
    }
    throw Exception('Failed to load profile: ${response.statusCode}');
  }

  static Future<Map<String, dynamic>> updateProfile({
    String? gender,
    String? aiConsent,
    bool? analyticsOptOut,
  }) async {
    final payload = <String, dynamic>{};
    if (gender != null && gender.trim().isNotEmpty) {
      payload['gender'] = gender.trim();
    }
    if (aiConsent != null && aiConsent.trim().isNotEmpty) {
      payload['aiConsent'] = aiConsent.trim();
    }
    if (analyticsOptOut != null) {
      payload['analyticsOptOut'] = analyticsOptOut;
    }
    final response = await _put(
      '/api/profile',
      body: json.encode(payload),
    );
    if (response.statusCode == 200) {
      return json.decode(response.body) as Map<String, dynamic>;
    }
    throw Exception('Failed to update profile: ${response.statusCode}');
  }

  static Future<void> _ensureAiConsent({bool isBackground = false}) async {
    final gate = aiConsentGate;
    if (gate == null) return;
    final granted = await gate(isBackground: isBackground);
    if (!granted) {
      throw const AiConsentDeclinedException();
    }
  }

  static Future<void> reportAiContent({
    required String feature,
    required String reason,
    String? details,
    String? contentSnippet,
  }) async {
    final response = await _post(
      '/api/ai/report',
      body: json.encode({
        'feature': feature,
        'reason': reason,
        'details': details ?? '',
        'contentSnippet': contentSnippet ?? '',
      }),
    );
    if (response.statusCode != 200 && response.statusCode != 201) {
      throw Exception(
        _pick(
          'Bildirim gönderilemedi (${response.statusCode})',
          'Could not submit report (${response.statusCode})',
        ),
      );
    }
  }

  static BillingException? parseBillingException(int statusCode, String body) {
    if (statusCode != 402 &&
        statusCode != 403 &&
        statusCode != 429 &&
        statusCode != 503) {
      return null;
    }
    try {
      final decoded = json.decode(body);
      if (decoded is! Map<String, dynamic>) return null;
      final code = (decoded['code'] as String?) ?? (decoded['error'] as String?);
      switch (code) {
        case 'insufficient_credits':
          return BillingException(
            kind: BillingErrorKind.insufficientCredits,
            requiredCredits: (decoded['required'] as num?)?.toInt(),
            balance: (decoded['balance'] as num?)?.toInt(),
            message: _pick('Yetersiz kredi.', 'Not enough credits.'),
          );
        case 'plus_required':
          return BillingException(
            kind: BillingErrorKind.plusRequired,
            feature: decoded['feature'] as String?,
            message: _pick(
              'Bu özellik Ruella Plus ile açılır.',
              'This feature requires Ruella Plus.',
            ),
          );
        case 'quota_exceeded':
          return BillingException(
            kind: BillingErrorKind.quotaExceeded,
            bucket: decoded['bucket'] as String?,
            limit: (decoded['limit'] as num?)?.toInt(),
            resetsAt: decoded['resetsAt'] as String?,
            message: _pick(
              'Bu dönem için kullanım limitine ulaşıldı.',
              'Usage limit reached for this period.',
            ),
          );
        case 'concurrent_generation':
          return BillingException(
            kind: BillingErrorKind.concurrentGeneration,
            message: _pick(
              'Önceki görsel hazırlanıyor, birazdan tekrar dene.',
              'Previous image is still generating — please try again shortly.',
            ),
          );
        case 'daily_budget_exceeded':
          return BillingException(
            kind: BillingErrorKind.dailyBudgetExceeded,
            message: _pick(
              'Stüdyo servisi geçici olarak yoğun.',
              'Studio service is temporarily busy.',
            ),
          );
        default:
          return null;
      }
    } catch (_) {
      return null;
    }
  }

  static void _throwIfBillingError(http.Response response) {
    if (response.statusCode == 403) {
      try {
        final decoded = json.decode(response.body);
        if (decoded is Map<String, dynamic> &&
            decoded['code'] == 'ai_consent_required') {
          throw AiConsentDeclinedException(
            _pick(
              'Yapay zeka veri izni kapalı — Ayarlar ekranından dilediğin zaman açabilirsin.',
              'AI data permission is off — you can turn it on anytime in Settings.',
            ),
          );
        }
      } catch (e) {
        if (e is AiConsentDeclinedException) rethrow;
      }
    }
    final ex = parseBillingException(response.statusCode, response.body);
    if (ex != null) {
      AnalyticsService.logEvent(
        'billing_gate_hit',
        category: 'billing',
        params: {
          'kind': ex.kind.name,
          if (ex.feature != null) 'feature': ex.feature,
          if (ex.bucket != null) 'bucket': ex.bucket,
          if (ex.requiredCredits != null) 'required_credits': ex.requiredCredits,
        },
      );
      throw ex;
    }
  }

  // ─── Billing ───

  static Future<Map<String, dynamic>> getBillingStatus() async {
    final response = await _get('/api/billing/status');
    if (response.statusCode == 200) {
      return json.decode(response.body) as Map<String, dynamic>;
    }
    throw Exception('Billing status failed: ${response.statusCode}');
  }

  static Future<Map<String, dynamic>> verifyPlayPurchase({
    required String productId,
    required String purchaseToken,
  }) async {
    final response = await _post(
      '/api/billing/verify/play',
      body: json.encode({
        'productId': productId,
        'purchaseToken': purchaseToken,
      }),
      timeout: const Duration(seconds: 30),
    );
    if (response.statusCode == 200) {
      return json.decode(response.body) as Map<String, dynamic>;
    }
    _throwIfBillingError(response);
    throw Exception(
      response.body.isNotEmpty
          ? response.body
          : _pick(
              'Google Play doğrulaması başarısız (${response.statusCode})',
              'Google Play verification failed (${response.statusCode})',
            ),
    );
  }

  static Future<Map<String, dynamic>> verifyApplePurchase({
    required String productId,
    required String transactionId,
  }) async {
    final response = await _post(
      '/api/billing/verify/apple',
      body: json.encode({
        'productId': productId,
        'transactionId': transactionId,
      }),
      timeout: const Duration(seconds: 30),
    );
    if (response.statusCode == 200) {
      return json.decode(response.body) as Map<String, dynamic>;
    }
    _throwIfBillingError(response);
    throw Exception(
      response.body.isNotEmpty
          ? response.body
          : _pick(
              'App Store doğrulaması başarısız (${response.statusCode})',
              'App Store verification failed (${response.statusCode})',
            ),
    );
  }

  // ─── AI Servisleri ───

  static Future<Map<String, dynamic>> recreateOutfitFromImage({
    required String imagePath,
    required bool hijabiMode,
  }) async {
    await _ensureAiConsent();
    final response = await _post(
      '/api/ai/recreate-outfit',
      body: json.encode({
        'imagePath': imagePath,
        'hijabiMode': hijabiMode,
      }),
      timeout: const Duration(seconds: 45),
    );
    if (response.statusCode == 200) {
      return json.decode(response.body) as Map<String, dynamic>;
    }
    _throwIfBillingError(response);
    throw Exception(
      response.body.isNotEmpty
          ? response.body
          : _pick(
              'Kombin eşleştirme başarısız (${response.statusCode})',
              'Outfit recreation failed (${response.statusCode})',
            ),
    );
  }

  static Future<Map<String, dynamic>> autoTagImage(
    String imagePath, {
    String? touchUpToken,
  }) async {
    await _ensureAiConsent();
    final payload = <String, dynamic>{'imagePath': imagePath};
    if (touchUpToken != null && touchUpToken.trim().isNotEmpty) {
      payload['touchUpToken'] = touchUpToken.trim();
    }
    final response = await _post(
      '/api/ai/auto-tag',
      body: json.encode(payload),
    );
    if (response.statusCode == 200) {
      return json.decode(response.body) as Map<String, dynamic>;
    }
    _throwIfBillingError(response);
    throw Exception(
      response.body.isNotEmpty
          ? response.body
          : _pick(
              'Auto-tag başarısız (${response.statusCode})',
              'Auto-tag failed (${response.statusCode})',
            ),
    );
  }

  static Future<TouchUpResult> touchUpImageDetailed(String imagePath) async {
    await _ensureAiConsent();
    final response = await _post(
      '/api/ai/touch-up',
      body: json.encode({'imagePath': imagePath}),
      timeout: const Duration(seconds: 60),
    );
    if (response.statusCode == 200) {
      final data = json.decode(response.body) as Map<String, dynamic>;
      return TouchUpResult(
        imagePath: data['imagePath'] as String,
        touchUpToken: data['touchUpToken'] as String?,
      );
    }
    _throwIfBillingError(response);
    throw Exception(
      response.body.isNotEmpty
          ? response.body
          : _pick(
              'Stüdyo fotoğrafı oluşturulamadı (${response.statusCode})',
              'Could not generate studio photo (${response.statusCode})',
            ),
    );
  }

  static Future<String> touchUpImage(String imagePath) async {
    final res = await touchUpImageDetailed(imagePath);
    return res.imagePath;
  }

  static Future<String> generateMannequin({
    required List<String> pieceUids,
    String? occasion,
    String? season,
  }) async {
    await _ensureAiConsent();
    final response = await _post(
      '/api/ai/mannequin',
      body: json.encode({
        'pieceUids': pieceUids,
        'occasion': occasion ?? '',
        'season': season ?? '',
      }),
      timeout: const Duration(seconds: 75),
    );
    if (response.statusCode == 200) {
      final data = json.decode(response.body) as Map<String, dynamic>;
      return data['imagePath'] as String;
    }
    _throwIfBillingError(response);
    throw Exception(
      response.body.isNotEmpty
          ? response.body
          : _pick(
              'Manken fotoğrafı oluşturulamadı (${response.statusCode})',
              'Could not generate mannequin look (${response.statusCode})',
            ),
    );
  }

  static Future<List<Map<String, dynamic>>> extractColors(
    String imagePath, {
    String? name,
    String? category,
  }) async {
    await _ensureAiConsent();
    final response = await _post(
      '/api/ai/extract-colors',
      body: json.encode({
        'imagePath': imagePath,
        'name': name ?? '',
        'category': category ?? '',
      }),
    );
    if (response.statusCode == 200) {
      final data = json.decode(response.body) as Map<String, dynamic>;
      final list = data['colors'] as List<dynamic>? ?? const [];
      return list.whereType<Map<String, dynamic>>().toList();
    }
    _throwIfBillingError(response);
    throw Exception(
      response.body.isNotEmpty
          ? response.body
          : _pick(
              'Renk analizi başarısız (${response.statusCode})',
              'Color analysis failed (${response.statusCode})',
            ),
    );
  }

  static Future<Map<String, dynamic>> critiqueOutfit({
    required List<String> outfitItemUids,
    String? occasion,
    String? season,
  }) async {
    await _ensureAiConsent();
    final response = await _post(
      '/api/ai/critique-outfit',
      body: json.encode({
        'outfitItemUids': outfitItemUids,
        'occasion': occasion ?? '',
        'season': season ?? '',
      }),
    );
    if (response.statusCode == 200) {
      return json.decode(response.body) as Map<String, dynamic>;
    }
    _throwIfBillingError(response);
    throw Exception(
      response.body.isNotEmpty
          ? response.body
          : _pick(
              'AI yorumu alınamadı (${response.statusCode})',
              'Could not get AI critique (${response.statusCode})',
            ),
    );
  }

  static Future<Map<String, dynamic>> outfitChat({
    required List<Map<String, String>> messages,
    required bool hijabiMode,
    Map<String, dynamic>? weather,
  }) async {
    await _ensureAiConsent();
    final response = await _post(
      '/api/ai/outfit-chat',
      body: json.encode({
        'messages': messages,
        'hijabiMode': hijabiMode,
        'weather': weather,
      }),
    );
    if (response.statusCode == 200) {
      return json.decode(response.body) as Map<String, dynamic>;
    }
    _throwIfBillingError(response);
    throw Exception(
      response.body.isNotEmpty
          ? response.body
          : _pick(
              'AI sohbet hatası (${response.statusCode})',
              'AI chat error (${response.statusCode})',
            ),
    );
  }

  static Future<Map<String, dynamic>> scrapeWishlist({
    String? url,
    String? imagePath,
  }) async {
    await _ensureAiConsent();
    final response = await _post(
      '/api/ai/scrape-wishlist',
      body: json.encode({
        'url': url ?? '',
        'imagePath': imagePath ?? '',
      }),
    );
    if (response.statusCode == 200) {
      return json.decode(response.body) as Map<String, dynamic>;
    }
    _throwIfBillingError(response);
    throw Exception(
      response.body.isNotEmpty
          ? response.body
          : _pick(
              'Ürün çekilemedi (${response.statusCode})',
              'Could not fetch product (${response.statusCode})',
            ),
    );
  }

  static Future<Map<String, dynamic>> analyzeWardrobeGaps() async {
    await _ensureAiConsent();
    final response = await _post('/api/ai/wardrobe-gaps', body: '{}');
    if (response.statusCode == 200) {
      return json.decode(response.body) as Map<String, dynamic>;
    }
    _throwIfBillingError(response);
    throw Exception(
      response.body.isNotEmpty
          ? response.body
          : _pick(
              'Gardırop analizi başarısız (${response.statusCode})',
              'Wardrobe analysis failed (${response.statusCode})',
            ),
    );
  }

  static Future<Map<String, dynamic>> backfillMissingFields({
    int limit = 10,
    List<String> skipUids = const [],
  }) async {
    await _ensureAiConsent();
    final response = await _post(
      '/api/ai/backfill-missing',
      body: json.encode({'limit': limit, 'skipUids': skipUids}),
    );
    if (response.statusCode == 200) {
      return json.decode(response.body) as Map<String, dynamic>;
    }
    _throwIfBillingError(response);
    throw Exception(
      response.body.isNotEmpty
          ? response.body
          : _pick(
              'Toplu AI doldurma başarısız (${response.statusCode})',
              'Bulk AI fill failed (${response.statusCode})',
            ),
    );
  }

  static Future<String> nameOutfit({
    required List<String> pieceUids,
    String? occasion,
    String? season,
  }) async {
    await _ensureAiConsent(isBackground: true);
    final response = await _post(
      '/api/ai/name-outfit',
      body: json.encode({
        'pieceUids': pieceUids,
        'occasion': occasion ?? '',
        'season': season ?? '',
      }),
    );
    if (response.statusCode == 200) {
      final data = json.decode(response.body) as Map<String, dynamic>;
      return (data['name'] as String?) ?? '';
    }
    _throwIfBillingError(response);
    throw Exception(
      _pick(
        'Kombin adlandırılamadı (${response.statusCode})',
        'Could not name outfit (${response.statusCode})',
      ),
    );
  }

  static Future<Map<String, dynamic>> voiceSession({
    required String utterance,
    required List<Map<String, String>> history,
    required Map<String, dynamic> currentState,
    required bool hijabiMode,
    Map<String, dynamic>? weather,
  }) async {
    await _ensureAiConsent();
    final response = await _post(
      '/api/ai/voice-session',
      body: json.encode({
        'utterance': utterance,
        'history': history,
        'currentState': currentState,
        'hijabiMode': hijabiMode,
        'weather': weather,
      }),
    );
    if (response.statusCode == 200) {
      return json.decode(response.body) as Map<String, dynamic>;
    }
    _throwIfBillingError(response);
    throw Exception(
      response.body.isNotEmpty
          ? response.body
          : _pick(
              'Sesli stilist hatası (${response.statusCode})',
              'Voice stylist error (${response.statusCode})',
            ),
    );
  }

  static Future<Map<String, dynamic>> getStyleDna() async {
    await _ensureAiConsent();
    final response = await _post('/api/ai/style-dna', body: '{}');
    if (response.statusCode == 200) {
      return json.decode(response.body) as Map<String, dynamic>;
    }
    _throwIfBillingError(response);
    throw Exception(
      response.body.isNotEmpty
          ? response.body
          : _pick(
              'Stil DNA hatası (${response.statusCode})',
              'Style DNA error (${response.statusCode})',
            ),
    );
  }

  static Future<Map<String, dynamic>> auditWardrobe() async {
    await _ensureAiConsent();
    final response = await _post('/api/ai/audit-wardrobe', body: '{}');
    if (response.statusCode == 200) {
      return json.decode(response.body) as Map<String, dynamic>;
    }
    _throwIfBillingError(response);
    throw Exception(
      response.body.isNotEmpty
          ? response.body
          : _pick(
              'Denetim hatası (${response.statusCode})',
              'Audit error (${response.statusCode})',
            ),
    );
  }

  static Future<Map<String, dynamic>> organizeFolders() async {
    await _ensureAiConsent();
    final response = await _post('/api/ai/organize-folders', body: '{}');
    if (response.statusCode == 200) {
      return json.decode(response.body) as Map<String, dynamic>;
    }
    _throwIfBillingError(response);
    throw Exception(
      response.body.isNotEmpty
          ? response.body
          : _pick(
              'Klasörleme hatası (${response.statusCode})',
              'Folder organization error (${response.statusCode})',
            ),
    );
  }

  static Future<Map<String, dynamic>> evaluateWardrobeAddition({
    required Uint8List imageBytes,
    required String filename,
    required bool hijabiMode,
    double? price,
    String? note,
    String? season,
  }) async {
    await _ensureAiConsent();
    final response = await _runWithAuthRetry(() async {
      final uri = Uri.parse('$baseUrl/api/ai/evaluate-addition');
      final request = http.MultipartRequest('POST', uri)
        ..headers.addAll(authHeaders())
        ..fields['hijabiMode'] = hijabiMode.toString()
        ..files.add(
          http.MultipartFile.fromBytes('image', imageBytes, filename: filename),
        );
      if (price != null && price > 0) {
        request.fields['price'] = price.toStringAsFixed(2);
      }
      if (note != null && note.trim().isNotEmpty) {
        request.fields['note'] = note.trim();
      }
      if (season != null && season.trim().isNotEmpty) {
        request.fields['season'] = season.trim();
      }

      final streamed = await _sendMultipart(request)
          .timeout(const Duration(seconds: 60));
      return http.Response.fromStream(streamed);
    });
    if (response.statusCode == 200) {
      return json.decode(response.body) as Map<String, dynamic>;
    }
    _throwIfBillingError(response);
    throw Exception(
      response.body.isNotEmpty
          ? response.body
          : _pick(
              'Değerlendirme başarısız (${response.statusCode})',
              'Evaluation failed (${response.statusCode})',
            ),
    );
  }

  static Future<Uint8List> touchUpEphemeralImage({
    required Uint8List imageBytes,
    required String filename,
    String? category,
    String? subCategory,
    String? name,
  }) async {
    await _ensureAiConsent();
    final response = await _runWithAuthRetry(() async {
      final uri = Uri.parse('$baseUrl/api/ai/evaluate-addition/touch-up');
      final request = http.MultipartRequest('POST', uri)
        ..headers.addAll(authHeaders())
        ..files.add(
          http.MultipartFile.fromBytes('image', imageBytes, filename: filename),
        );
      if (category != null && category.trim().isNotEmpty) {
        request.fields['category'] = category.trim();
      }
      if (subCategory != null && subCategory.trim().isNotEmpty) {
        request.fields['subCategory'] = subCategory.trim();
      }
      if (name != null && name.trim().isNotEmpty) {
        request.fields['name'] = name.trim();
      }

      final streamed = await _sendMultipart(request)
          .timeout(const Duration(seconds: 60));
      return http.Response.fromStream(streamed);
    });
    if (response.statusCode == 200) {
      final data = json.decode(response.body) as Map<String, dynamic>;
      final b64 = data['imageBase64'] as String? ?? '';
      return base64Decode(b64);
    }
    _throwIfBillingError(response);
    throw Exception(
      response.body.isNotEmpty
          ? response.body
          : _pick(
              'Stüdyo fotoğrafı oluşturulamadı (${response.statusCode})',
              'Could not generate studio photo (${response.statusCode})',
            ),
    );
  }

  static Future<Uint8List> generateEphemeralMannequin({
    required Uint8List candidateBytes,
    required String candidateFilename,
    required String candidateName,
    required String candidateCategory,
    String? candidateColors,
    String? candidateFabric,
    required List<String> pieceUids,
    String? occasion,
    String? season,
  }) async {
    await _ensureAiConsent();
    final response = await _runWithAuthRetry(() async {
      final uri = Uri.parse('$baseUrl/api/ai/evaluate-addition/mannequin');
      final request = http.MultipartRequest('POST', uri)
        ..headers.addAll(authHeaders())
        ..fields['candidateName'] = candidateName
        ..fields['candidateCategory'] = candidateCategory
        ..fields['pieceUids'] = json.encode(pieceUids)
        ..files.add(
          http.MultipartFile.fromBytes(
            'image',
            candidateBytes,
            filename: candidateFilename,
          ),
        );
      if (candidateColors != null && candidateColors.trim().isNotEmpty) {
        request.fields['candidateColors'] = candidateColors.trim();
      }
      if (candidateFabric != null && candidateFabric.trim().isNotEmpty) {
        request.fields['candidateFabric'] = candidateFabric.trim();
      }
      if (occasion != null && occasion.trim().isNotEmpty) {
        request.fields['occasion'] = occasion.trim();
      }
      if (season != null && season.trim().isNotEmpty) {
        request.fields['season'] = season.trim();
      }

      final streamed = await _sendMultipart(request)
          .timeout(const Duration(seconds: 75));
      return http.Response.fromStream(streamed);
    });
    if (response.statusCode == 200) {
      final data = json.decode(response.body) as Map<String, dynamic>;
      final b64 = data['imageBase64'] as String? ?? '';
      return base64Decode(b64);
    }
    _throwIfBillingError(response);
    throw Exception(
      response.body.isNotEmpty
          ? response.body
          : _pick(
              'Manken fotoğrafı oluşturulamadı (${response.statusCode})',
              'Could not generate mannequin look (${response.statusCode})',
            ),
    );
  }
}
