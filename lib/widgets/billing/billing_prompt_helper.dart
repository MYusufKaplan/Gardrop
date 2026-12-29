import 'package:flutter/material.dart';

import '../../l10n/l10n_helper.dart';
import '../../providers/billing_provider.dart';
import '../../services/api_service.dart';
import 'credit_packs_sheet.dart';
import 'ruella_plus_sheet.dart';

/// Calm pre-tap confirmation before regenerating an AI visual from an icon/menu.
/// Always skips the dialog for hidden `Ruella Unlimited` accounts.
Future<bool> confirmCreditAction(
  BuildContext context, {
  required int credits,
  required String actionLabel,
}) async {
  final billing = BillingProvider.maybeOf(context, listen: false);
  if (billing?.isUnlimited == true) return true;
  final result = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(ctx.l10n.billingConfirmTitle(credits)),
      content: Text(
        '$actionLabel${billing != null ? '\n${ctx.l10n.billingConfirmBalance(billing.totalCredits)}' : ''}',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(false),
          child: Text(ctx.l10n.commonDismiss),
        ),
        FilledButton(
          onPressed: () => Navigator.of(ctx).pop(true),
          child: Text(ctx.l10n.billingConfirmAction(credits)),
        ),
      ],
    ),
  );
  return result == true;
}

/// Handles structured billing errors (402/403/429/503) and AI consent denials
/// using Quiet-Luxury sheets/snackbars.
/// Returns true if [error] was handled.
bool handleBillingException(BuildContext context, Object error) {
  if (error is AiConsentDeclinedException) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(error.message)),
    );
    return true;
  }
  if (error is! BillingException) return false;
  switch (error.kind) {
    case BillingErrorKind.insufficientCredits:
      showCreditPacksSheet(context, requiredCredits: error.requiredCredits);
      return true;
    case BillingErrorKind.plusRequired:
      showRuellaPlusSheet(context, highlightFeature: error.feature);
      return true;
    case BillingErrorKind.quotaExceeded:
      final msg = error.bucket == 'auto_fill'
          ? context.l10n.billingQuotaAutoFill
          : context.l10n.billingQuotaFairUse;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(msg),
          action: SnackBarAction(
            label: context.l10n.commonPlus,
            onPressed: () => showRuellaPlusSheet(context),
          ),
        ),
      );
      return true;
    case BillingErrorKind.concurrentGeneration:
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.l10n.billingConcurrentError)),
      );
      return true;
    case BillingErrorKind.dailyBudgetExceeded:
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.l10n.billingDailyBudgetError)),
      );
      return true;
  }
}
