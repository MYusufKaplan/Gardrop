import 'billing_sdk_stub.dart'
    if (dart.library.io) 'billing_sdk_mobile.dart' as impl;
import 'billing_sdk_types.dart';

export 'billing_sdk_types.dart';

/// Web-safe facade over RevenueCat (`purchases_flutter`).
class BillingSdk {
  static bool get isConfigured => impl.billingSdkIsConfigured;

  static Future<void> configureForUser(String uid) =>
      impl.billingSdkConfigureForUser(uid);

  static Future<void> logOut() => impl.billingSdkLogOut();

  static Future<List<BillingPackageInfo>> fetchOfferings() =>
      impl.billingSdkFetchOfferings();

  static Future<BillingSdkResult> purchaseProduct(String productId) =>
      impl.billingSdkPurchaseProduct(productId);

  static Future<BillingSdkResult> restorePurchases() =>
      impl.billingSdkRestorePurchases();
}
