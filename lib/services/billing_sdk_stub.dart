import 'billing_sdk_types.dart';

bool get billingSdkIsConfigured => false;

Future<void> billingSdkConfigureForUser(
  String uid, {
  String billingAccountToken = '',
}) async {}

Future<void> billingSdkLogOut() async {}

Future<List<BillingPackageInfo>> billingSdkFetchOfferings() async =>
    const <BillingPackageInfo>[];

Future<BillingSdkResult> billingSdkPurchaseProduct(String productId) async =>
    const BillingSdkResult(
      ok: false,
      message: 'Satın alımlar yalnızca mobil uygulamada kullanılabilir.',
    );

Future<BillingSdkResult> billingSdkRestorePurchases() async =>
    const BillingSdkResult(
      ok: false,
      message: 'Satın alımları geri yükleme yalnızca mobil uygulamada kullanılabilir.',
    );
