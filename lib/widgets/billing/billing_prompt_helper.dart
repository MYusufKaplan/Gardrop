import 'package:flutter/material.dart';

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
      title: Text('$credits Kredi Kullanılacak'),
      content: Text(
        '$actionLabel${billing != null ? '\nMevcut bakiyen: ${billing.totalCredits} Kredi' : ''}',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(false),
          child: const Text('Vazgeç'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(ctx).pop(true),
          child: Text('$credits Kredi ile Devam Et'),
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
          ? 'Bu ayki ücretsiz AI doldurma hakkını kullandın · Manuel ekleme her zaman sınırsız.'
          : 'Bu dönem için adil kullanım limitine ulaştın.';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(msg),
          action: SnackBarAction(
            label: 'Plus',
            onPressed: () => showRuellaPlusSheet(context),
          ),
        ),
      );
      return true;
    case BillingErrorKind.concurrentGeneration:
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Önceki görsel hazırlanıyor, birkaç saniye sonra tekrar dene.',
          ),
        ),
      );
      return true;
    case BillingErrorKind.dailyBudgetExceeded:
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Stüdyo servisi geçici olarak yoğun, birazdan tekrar dene.',
          ),
        ),
      );
      return true;
  }
}
