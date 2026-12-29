import 'billing_sdk_stub.dart'
    if (dart.library.io) 'billing_sdk_mobile.dart' as impl;
import 'billing_sdk_types.dart';

export 'billing_sdk_types.dart';

/// Web-safe facade over direct store billing (`in_app_purchase`: Google Play Billing & StoreKit 2).
class BillingSdk {
  static bool get isConfigured => impl.billingSdkIsConfigured;

  static Future<void> configureForUser(
    String uid, {
    String billingAccountToken = '',
  }) =>
      impl.billingSdkConfigureForUser(
        uid,
        billingAccountToken: billingAccountToken,
      );

  static Future<void> logOut() => impl.billingSdkLogOut();

  static Future<List<BillingPackageInfo>> fetchOfferings() =>
      impl.billingSdkFetchOfferings();

  static Future<BillingSdkResult> purchaseProduct(String productId) =>
      impl.billingSdkPurchaseProduct(productId);

  static Future<BillingSdkResult> restorePurchases() =>
      impl.billingSdkRestorePurchases();
}
