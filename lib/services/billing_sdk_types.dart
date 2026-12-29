/// Platform-agnostic store package metadata shared across web stub and native SDK.
class BillingPackageInfo {
  final String id;
  final String productId;
  final String title;
  final String priceString;
  final bool isAnnual;
  final bool isSubscription;
  final int credits;

  const BillingPackageInfo({
    required this.id,
    required this.productId,
    required this.title,
    required this.priceString,
    this.isAnnual = false,
    this.isSubscription = false,
    this.credits = 0,
  });
}

/// Outcome of a purchase or restore call.
class BillingSdkResult {
  final bool ok;
  final bool cancelled;
  final String? message;

  const BillingSdkResult({
    required this.ok,
    this.cancelled = false,
    this.message,
  });
}
