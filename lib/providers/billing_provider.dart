import 'package:flutter/widgets.dart';
import 'package:provider/provider.dart';

import '../services/analytics_service.dart';
import '../services/api_service.dart';
import '../services/billing_sdk.dart';

class BillingQuota {
  final int used;
  final int limit;
  final int remaining;
  final String resetsAt;

  const BillingQuota({
    required this.used,
    required this.limit,
    required this.remaining,
    required this.resetsAt,
  });

  factory BillingQuota.fromMap(Map<String, dynamic> map) => BillingQuota(
    used: (map['used'] as num?)?.toInt() ?? 0,
    limit: (map['limit'] as num?)?.toInt() ?? 0,
    remaining: (map['remaining'] as num?)?.toInt() ?? 0,
    resetsAt: (map['resetsAt'] as String?) ?? '',
  );
}

/// Manages Ruella Plus subscription state, Credit balances, welcome drip progress,
/// monthly fair-use quotas, and localized App Store / Google Play products.
class BillingProvider extends ChangeNotifier {
  String _plan = 'free';
  String _enforcementMode = 'off';
  int _monthlyCredits = 0;
  int _packCredits = 0;
  int _totalCredits = 0;
  String _monthlyCycleEnd = '';
  int _welcomeStage = 0;
  int _itemsNeededForBonus = 0;
  bool _bulkUploadAllowed = false;
  String _billingAccountToken = '';
  Map<String, BillingQuota> _quotas = {};
  List<BillingPackageInfo> _packages = const [];
  bool _loading = false;
  bool _hasLoaded = false;

  String get plan => _plan;
  String get enforcementMode => _enforcementMode;
  int get monthlyCredits => _monthlyCredits;
  int get packCredits => _packCredits;
  int get totalCredits => _totalCredits;
  String get monthlyCycleEnd => _monthlyCycleEnd;
  int get welcomeStage => _welcomeStage;
  int get itemsNeededForBonus => _itemsNeededForBonus;
  bool get bulkUploadAllowed => _bulkUploadAllowed || isUnlimited;
  Map<String, BillingQuota> get quotas => _quotas;
  List<BillingPackageInfo> get packages => _packages;
  bool get loading => _loading;
  bool get hasLoaded => _hasLoaded;

  bool get isUnlimited => _plan == 'unlimited';
  bool get isPlus => _plan == 'plus' || _plan == 'unlimited';
  bool get isEnforced => _enforcementMode == 'on';
  bool get isStoreConfigured => BillingSdk.isConfigured;

  BillingQuota? quota(String key) => _quotas[key];

  int get autoFillRemaining => _quotas['autoFill']?.remaining ?? 10;
  int get autoFillLimit => _quotas['autoFill']?.limit ?? 10;
  int get stylistRemaining => _quotas['stylistChat']?.remaining ?? 15;
  int get fitCheckRemaining => _quotas['fitCheck']?.remaining ?? 5;

  BillingPackageInfo? packageForProduct(String productId) {
    for (final p in _packages) {
      if (p.productId == productId) return p;
    }
    return null;
  }

  /// Safe lookup so isolated widget tests without BillingProvider never throw.
  static BillingProvider? maybeOf(
    BuildContext context, {
    bool listen = true,
  }) {
    try {
      return Provider.of<BillingProvider>(context, listen: listen);
    } catch (_) {
      return null;
    }
  }

  @visibleForTesting
  void applyStatusMap(Map<String, dynamic> data) {
    _plan = (data['plan'] as String?) ?? 'free';
    _enforcementMode = (data['enforcementMode'] as String?) ?? 'off';
    _monthlyCredits = (data['monthlyCredits'] as num?)?.toInt() ?? 0;
    _packCredits = (data['packCredits'] as num?)?.toInt() ?? 0;
    _totalCredits =
        (data['totalCredits'] as num?)?.toInt() ??
        (_monthlyCredits + _packCredits);
    _monthlyCycleEnd = (data['monthlyCycleEnd'] as String?) ?? '';
    _welcomeStage = (data['welcomeStage'] as num?)?.toInt() ?? 0;
    _itemsNeededForBonus = (data['itemsNeededForBonus'] as num?)?.toInt() ?? 0;
    _bulkUploadAllowed = (data['bulkUploadAllowed'] as bool?) ?? isPlus;
    _billingAccountToken = (data['billingAccountToken'] as String?) ?? '';

    final rawQuotas = data['quotas'];
    if (rawQuotas is Map<String, dynamic>) {
      final parsed = <String, BillingQuota>{};
      rawQuotas.forEach((key, value) {
        if (value is Map<String, dynamic>) {
          parsed[key] = BillingQuota.fromMap(value);
        }
      });
      _quotas = parsed;
    }
    _hasLoaded = true;
    AnalyticsService.syncUserProperties(plan: _plan);
    notifyListeners();
  }

  Future<void> load() async {
    _loading = true;
    notifyListeners();
    try {
      final data = await ApiService.getBillingStatus();
      applyStatusMap(data);
    } catch (_) {
      // Keep previous snapshot silently on transient network issues.
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  Future<void> refreshOfferings() async {
    try {
      final fetched = await BillingSdk.fetchOfferings();
      if (fetched.isNotEmpty) {
        _packages = fetched;
        notifyListeners();
      }
    } catch (_) {}
  }

  Future<void> syncUser(String uid) async {
    await load();
    if (uid.trim().isNotEmpty) {
      try {
        await BillingSdk.configureForUser(
          uid,
          billingAccountToken: _billingAccountToken,
        );
      } catch (_) {}
    }
    await refreshOfferings();
  }

  Future<BillingSdkResult> purchasePackage(String productId) async {
    final result = await BillingSdk.purchaseProduct(productId);
    if (result.ok) {
      await load();
    }
    return result;
  }

  Future<BillingSdkResult> restorePurchases() async {
    final result = await BillingSdk.restorePurchases();
    if (result.ok) {
      await load();
    }
    return result;
  }

  void reset() {
    _plan = 'free';
    _enforcementMode = 'off';
    _monthlyCredits = 0;
    _packCredits = 0;
    _totalCredits = 0;
    _monthlyCycleEnd = '';
    _welcomeStage = 0;
    _itemsNeededForBonus = 0;
    _bulkUploadAllowed = false;
    _billingAccountToken = '';
    _quotas = {};
    _packages = const [];
    _loading = false;
    _hasLoaded = false;
    BillingSdk.logOut();
    notifyListeners();
  }
}
