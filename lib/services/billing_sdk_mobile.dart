import 'dart:io';

import 'package:flutter/services.dart';
import 'package:purchases_flutter/purchases_flutter.dart';

import 'billing_sdk_types.dart';

const String _rcAndroidKey = String.fromEnvironment('REVENUECAT_ANDROID_KEY');
const String _rcIosKey = String.fromEnvironment('REVENUECAT_IOS_KEY');

bool _configured = false;
String? _configuredUid;
Map<String, Package> _packagesByProductId = {};

String _platformKey() {
  if (Platform.isAndroid) return _rcAndroidKey.trim();
  if (Platform.isIOS) return _rcIosKey.trim();
  return '';
}

bool get billingSdkIsConfigured => _platformKey().isNotEmpty;

String _canonicalProductId(String raw) => raw.split(':').first.trim();

int _creditsForProduct(String productId) {
  switch (_canonicalProductId(productId)) {
    case 'ruella_credits_20':
      return 20;
    case 'ruella_credits_60':
      return 60;
    case 'ruella_credits_150':
      return 150;
    case 'ruella_plus_monthly':
    case 'ruella_plus_annual':
      return 30;
    default:
      return 0;
  }
}

Future<void> billingSdkConfigureForUser(String uid) async {
  final key = _platformKey();
  final cleanUid = uid.trim();
  if (key.isEmpty || cleanUid.isEmpty) return;

  if (!_configured) {
    final config = PurchasesConfiguration(key)..appUserID = cleanUid;
    await Purchases.configure(config);
    _configured = true;
    _configuredUid = cleanUid;
    return;
  }

  if (_configuredUid != cleanUid) {
    await Purchases.logIn(cleanUid);
    _configuredUid = cleanUid;
  }
}

Future<void> billingSdkLogOut() async {
  if (!_configured) return;
  try {
    await Purchases.logOut();
    _configuredUid = null;
  } catch (_) {}
}

Future<List<BillingPackageInfo>> billingSdkFetchOfferings() async {
  if (!_configured) return const <BillingPackageInfo>[];
  try {
    final offerings = await Purchases.getOfferings();
    final current = offerings.current;
    if (current == null) return const <BillingPackageInfo>[];

    final map = <String, Package>{};
    final out = <BillingPackageInfo>[];
    for (final pkg in current.availablePackages) {
      final prod = pkg.storeProduct;
      final pid = _canonicalProductId(prod.identifier);
      map[pid] = pkg;
      map[prod.identifier] = pkg;
      final isSub =
          pid == 'ruella_plus_monthly' || pid == 'ruella_plus_annual';
      out.add(
        BillingPackageInfo(
          id: pkg.identifier,
          productId: pid,
          title: prod.title,
          priceString: prod.priceString,
          isAnnual: pid == 'ruella_plus_annual',
          isSubscription: isSub,
          credits: _creditsForProduct(pid),
        ),
      );
    }
    _packagesByProductId = map;
    return out;
  } catch (_) {
    return const <BillingPackageInfo>[];
  }
}

Future<BillingSdkResult> billingSdkPurchaseProduct(String productId) async {
  if (!_configured) {
    return const BillingSdkResult(
      ok: false,
      message: 'Mağaza abonelikleri mağaza yayınıyla aktif olacak.',
    );
  }
  var pkg = _packagesByProductId[productId] ??
      _packagesByProductId[_canonicalProductId(productId)];
  if (pkg == null) {
    await billingSdkFetchOfferings();
    pkg = _packagesByProductId[productId] ??
        _packagesByProductId[_canonicalProductId(productId)];
  }
  if (pkg == null) {
    return const BillingSdkResult(
      ok: false,
      message: 'Seçilen paket şu anda mağazada bulunamadı.',
    );
  }
  try {
    await Purchases.purchasePackage(pkg);
    return const BillingSdkResult(ok: true);
  } on PlatformException catch (e) {
    final code = PurchasesErrorHelper.getErrorCode(e);
    if (code == PurchasesErrorCode.purchaseCancelledError) {
      return const BillingSdkResult(ok: false, cancelled: true);
    }
    return BillingSdkResult(
      ok: false,
      message: e.message ?? 'Satın alma tamamlanamadı.',
    );
  } catch (e) {
    return BillingSdkResult(ok: false, message: e.toString());
  }
}

Future<BillingSdkResult> billingSdkRestorePurchases() async {
  if (!_configured) {
    return const BillingSdkResult(
      ok: false,
      message: 'Mağaza abonelikleri mağaza yayınıyla aktif olacak.',
    );
  }
  try {
    await Purchases.restorePurchases();
    return const BillingSdkResult(ok: true);
  } on PlatformException catch (e) {
    return BillingSdkResult(
      ok: false,
      message: e.message ?? 'Satın alımlar geri yüklenemedi.',
    );
  } catch (e) {
    return BillingSdkResult(ok: false, message: e.toString());
  }
}
