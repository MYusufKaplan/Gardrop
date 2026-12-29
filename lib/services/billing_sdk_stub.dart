import '../l10n/l10n_helper.dart';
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
    BillingSdkResult(
      ok: false,
      message: AppLocale.pick(
        'Satın alımlar yalnızca mobil uygulamada kullanılabilir.',
        'Purchases are only available in the mobile app.',
      ),
    );

Future<BillingSdkResult> billingSdkRestorePurchases() async =>
    BillingSdkResult(
      ok: false,
      message: AppLocale.pick(
        'Satın alımları geri yükleme yalnızca mobil uygulamada kullanılabilir.',
        'Restoring purchases is only available in the mobile app.',
      ),
    );
