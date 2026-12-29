import 'dart:async';
import 'dart:io';

import 'package:in_app_purchase/in_app_purchase.dart';

import 'api_service.dart';
import 'billing_sdk_types.dart';

const Set<String> _allProductIds = <String>{
  'ruella_plus_monthly',
  'ruella_plus_annual',
  'ruella_credits_20',
  'ruella_credits_60',
  'ruella_credits_150',
};

const Set<String> _consumableProductIds = <String>{
  'ruella_credits_20',
  'ruella_credits_60',
  'ruella_credits_150',
};

bool _available = false;
String _accountToken = '';
StreamSubscription<List<PurchaseDetails>>? _purchaseSub;
Map<String, ProductDetails> _productsById = {};
Completer<BillingSdkResult>? _pendingAction;
String? _pendingProductId;
int _restoredCount = 0;

String _canonicalProductId(String raw) => raw.split(':').first.trim();

bool get billingSdkIsConfigured =>
    (Platform.isAndroid || Platform.isIOS) && _available;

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

void _resolvePending(BillingSdkResult res, {String? matchProductId}) {
  final completer = _pendingAction;
  if (completer == null || completer.isCompleted) return;
  if (matchProductId != null &&
      _pendingProductId != null &&
      _canonicalProductId(matchProductId) != _pendingProductId) {
    return;
  }
  completer.complete(res);
  _pendingAction = null;
  _pendingProductId = null;
}

Future<void> _onPurchaseUpdates(List<PurchaseDetails> updates) async {
  for (final details in updates) {
    final pid = _canonicalProductId(details.productID);
    switch (details.status) {
      case PurchaseStatus.pending:
        break;

      case PurchaseStatus.canceled:
        _resolvePending(
          const BillingSdkResult(ok: false, cancelled: true),
          matchProductId: pid,
        );
        break;

      case PurchaseStatus.error:
        _resolvePending(
          BillingSdkResult(
            ok: false,
            message: details.error?.message ?? 'Satın alma tamamlanamadı.',
          ),
          matchProductId: pid,
        );
        break;

      case PurchaseStatus.purchased:
      case PurchaseStatus.restored:
        bool verified = false;
        String? errMsg;
        try {
          if (Platform.isAndroid) {
            final token = details.verificationData.serverVerificationData.trim();
            if (token.isNotEmpty) {
              await ApiService.verifyPlayPurchase(
                productId: pid,
                purchaseToken: token,
              );
              verified = true;
            } else {
              errMsg = 'Google Play doğrulama anahtarı alınamadı.';
            }
          } else if (Platform.isIOS) {
            final txId = (details.purchaseID ?? '').trim();
            if (txId.isNotEmpty) {
              await ApiService.verifyApplePurchase(
                productId: pid,
                transactionId: txId,
              );
              verified = true;
            } else {
              errMsg = 'App Store işlem numarası alınamadı.';
            }
          }
        } catch (e) {
          errMsg = e.toString().replaceFirst('Exception: ', '');
        }

        if (verified) {
          if (details.pendingCompletePurchase) {
            try {
              await InAppPurchase.instance.completePurchase(details);
            } catch (_) {}
          }
          if (details.status == PurchaseStatus.restored) {
            _restoredCount++;
          } else {
            _resolvePending(
              const BillingSdkResult(ok: true),
              matchProductId: pid,
            );
          }
        } else if (details.status == PurchaseStatus.purchased) {
          _resolvePending(
            BillingSdkResult(
              ok: false,
              message: errMsg ?? 'Satın alma doğrulanamadı.',
            ),
            matchProductId: pid,
          );
        }
        break;
    }
  }
}

Future<void> billingSdkConfigureForUser(
  String uid, {
  String billingAccountToken = '',
}) async {
  if (!Platform.isAndroid && !Platform.isIOS) return;
  final cleanToken = billingAccountToken.trim();
  if (cleanToken.isNotEmpty) {
    _accountToken = cleanToken;
  }
  try {
    _available = await InAppPurchase.instance.isAvailable();
  } catch (_) {
    _available = false;
  }
  if (!_available) return;
  _purchaseSub ??= InAppPurchase.instance.purchaseStream.listen(
    _onPurchaseUpdates,
    onError: (Object err) {
      _resolvePending(BillingSdkResult(ok: false, message: err.toString()));
    },
  );
}

Future<void> billingSdkLogOut() async {
  _accountToken = '';
  _resolvePending(const BillingSdkResult(ok: false, cancelled: true));
}

Future<List<BillingPackageInfo>> billingSdkFetchOfferings() async {
  if (!Platform.isAndroid && !Platform.isIOS) {
    return const <BillingPackageInfo>[];
  }
  if (!_available) {
    try {
      _available = await InAppPurchase.instance.isAvailable();
    } catch (_) {
      return const <BillingPackageInfo>[];
    }
  }
  if (!_available) return const <BillingPackageInfo>[];

  try {
    final resp = await InAppPurchase.instance.queryProductDetails(
      _allProductIds,
    );
    final map = <String, ProductDetails>{};
    final out = <BillingPackageInfo>[];
    for (final prod in resp.productDetails) {
      final pid = _canonicalProductId(prod.id);
      map[pid] = prod;
      map[prod.id] = prod;
      final isSub =
          pid == 'ruella_plus_monthly' || pid == 'ruella_plus_annual';
      out.add(
        BillingPackageInfo(
          id: pid,
          productId: pid,
          title: prod.title,
          priceString: prod.price,
          isAnnual: pid == 'ruella_plus_annual',
          isSubscription: isSub,
          credits: _creditsForProduct(pid),
        ),
      );
    }
    _productsById = map;
    return out;
  } catch (_) {
    return const <BillingPackageInfo>[];
  }
}

Future<BillingSdkResult> billingSdkPurchaseProduct(String productId) async {
  if (!Platform.isAndroid && !Platform.isIOS) {
    return const BillingSdkResult(
      ok: false,
      message: 'Satın alımlar yalnızca mobil uygulamada kullanılabilir.',
    );
  }
  final canon = _canonicalProductId(productId);
  var details = _productsById[productId] ?? _productsById[canon];
  if (details == null) {
    await billingSdkFetchOfferings();
    details = _productsById[productId] ?? _productsById[canon];
  }
  if (details == null) {
    return const BillingSdkResult(
      ok: false,
      message: 'Seçilen paket şu anda mağazada bulunamadı.',
    );
  }
  if (_pendingAction != null && !_pendingAction!.isCompleted) {
    return const BillingSdkResult(
      ok: false,
      message: 'Devam eden bir satın alma işlemi var.',
    );
  }

  final completer = Completer<BillingSdkResult>();
  _pendingAction = completer;
  _pendingProductId = canon;

  final param = PurchaseParam(
    productDetails: details,
    applicationUserName: _accountToken.isNotEmpty ? _accountToken : null,
  );
  try {
    final launched = _consumableProductIds.contains(canon)
        ? await InAppPurchase.instance.buyConsumable(
            purchaseParam: param,
            autoConsume: false,
          )
        : await InAppPurchase.instance.buyNonConsumable(purchaseParam: param);
    if (!launched) {
      _resolvePending(
        const BillingSdkResult(
          ok: false,
          message: 'Mağaza satın alma ekranı açılamadı.',
        ),
      );
    }
    return await completer.future.timeout(
      const Duration(minutes: 3),
      onTimeout: () {
        _pendingAction = null;
        _pendingProductId = null;
        return const BillingSdkResult(
          ok: false,
          message: 'İşlem zaman aşımına uğradı. Satın alımın birkaç dakika içinde hesabına yansıyabilir.',
        );
      },
    );
  } catch (e) {
    _pendingAction = null;
    _pendingProductId = null;
    return BillingSdkResult(
      ok: false,
      message: e.toString().replaceFirst('Exception: ', ''),
    );
  }
}

Future<BillingSdkResult> billingSdkRestorePurchases() async {
  if (!Platform.isAndroid && !Platform.isIOS) {
    return const BillingSdkResult(
      ok: false,
      message: 'Satın alımları geri yükleme yalnızca mobil uygulamada kullanılabilir.',
    );
  }
  if (!_available) {
    return const BillingSdkResult(
      ok: false,
      message: 'Mağaza bağlantısı kurulamadı.',
    );
  }
  try {
    _restoredCount = 0;
    await InAppPurchase.instance.restorePurchases(
      applicationUserName: _accountToken.isNotEmpty ? _accountToken : null,
    );
    await Future<void>.delayed(const Duration(seconds: 3));
    return BillingSdkResult(
      ok: true,
      message: _restoredCount > 0
          ? 'Satın alımlar başarıyla geri yüklendi.'
          : 'Geri yüklenecek aktif satın alım bulunamadı.',
    );
  } catch (e) {
    return BillingSdkResult(
      ok: false,
      message: e.toString().replaceFirst('Exception: ', ''),
    );
  }
}
