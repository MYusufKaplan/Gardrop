import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../design_system/gardrop_components.dart';
import '../../design_system/gardrop_theme.dart';
import '../../l10n/l10n_helper.dart';
import '../../providers/billing_provider.dart';
import '../../services/analytics_service.dart';
import '../../services/legal_urls.dart';
import 'ruella_plus_sheet.dart';

Future<void> showCreditPacksSheet(
  BuildContext context, {
  int? requiredCredits,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    useSafeArea: true,
    builder: (_) => CreditPacksSheet(requiredCredits: requiredCredits),
  );
}

class CreditPacksSheet extends StatefulWidget {
  final int? requiredCredits;

  const CreditPacksSheet({super.key, this.requiredCredits});

  @override
  State<CreditPacksSheet> createState() => _CreditPacksSheetState();
}

class _CreditPacksSheetState extends State<CreditPacksSheet> {
  String? _buyingId;

  @override
  void initState() {
    super.initState();
    AnalyticsService.logEvent(
      'paywall_viewed',
      category: 'billing',
      params: {
        'kind': 'credits',
        if (widget.requiredCredits != null)
          'required_credits': widget.requiredCredits,
      },
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final billing = BillingProvider.maybeOf(context, listen: false);
      if (billing != null && billing.packages.isEmpty) {
        billing.refreshOfferings();
      }
    });
  }

  bool _isTurkishLocale(BuildContext context) => !context.isEn;

  Future<void> _openUrl(String raw) async {
    final uri = Uri.tryParse(raw);
    if (uri == null) return;
    try {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {}
  }

  Future<void> _buyPack(String productId) async {
    final billing = BillingProvider.maybeOf(context, listen: false);
    if (billing == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.l10n.commonStoreLoadError)),
      );
      return;
    }
    if (!billing.isStoreConfigured) {
      await billing.refreshOfferings();
      if (!mounted) return;
    }
    if (!billing.isStoreConfigured) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.l10n.commonStoreLoadError)),
      );
      return;
    }
    setState(() => _buyingId = productId);
    AnalyticsService.logEvent(
      'begin_checkout',
      category: 'billing',
      params: {'kind': 'credits', 'product_id': productId},
    );
    final res = await billing.purchasePackage(productId);
    if (!mounted) return;
    setState(() => _buyingId = null);
    if (res.ok) {
      AnalyticsService.logPurchase(productId: productId);
      Navigator.of(context).pop();
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(context.l10n.creditsAddedSnack)));
    } else if (res.cancelled) {
      AnalyticsService.logEvent(
        'purchase_cancelled',
        category: 'billing',
        params: {'product_id': productId},
      );
    } else if (res.message != null) {
      AnalyticsService.logEvent(
        'purchase_failed',
        category: 'billing',
        params: {'product_id': productId},
      );
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(res.message!)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final billing = BillingProvider.maybeOf(context);
    final isTr = _isTurkishLocale(context);
    final l = context.l10n;
    final monthly = billing?.monthlyCredits ?? 0;
    final pack = billing?.packCredits ?? 0;

    final packs = <(String, String, int, String, String)>[
      (
        'ruella_credits_20',
        l.creditsPackMini,
        20,
        billing?.packageForProduct('ruella_credits_20')?.priceString ??
            (isTr ? '₺99,99' : '\$2.99'),
        l.creditsPackMiniSub,
      ),
      (
        'ruella_credits_60',
        l.creditsPackStudio,
        60,
        billing?.packageForProduct('ruella_credits_60')?.priceString ??
            (isTr ? '₺269,99' : '\$6.99'),
        l.creditsPackStudioSub,
      ),
      (
        'ruella_credits_150',
        l.creditsPackCloset,
        150,
        billing?.packageForProduct('ruella_credits_150')?.priceString ??
            (isTr ? '₺599,99' : '\$14.99'),
        l.creditsPackClosetSub,
      ),
    ];

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              const SizedBox(width: 40),
              Expanded(
                child: Text(
                  l.creditsTitle,
                  style: GardropTypography.editorial(context, fontSize: 26),
                  textAlign: TextAlign.center,
                ),
              ),
              IconButton(
                tooltip: l.commonClose,
                onPressed: () => Navigator.of(context).pop(),
                icon: const Icon(LucideIcons.x, size: 20),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            widget.requiredCredits != null
                ? l.creditsSubRequired(widget.requiredCredits!)
                : l.creditsSubDefault,
            style: tt.bodyMedium?.copyWith(color: cs.onSurfaceVariant),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 14),
          GardropSectionCard(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    children: [
                      Text('$monthly', style: tt.titleLarge),
                      Text(
                        l.creditsMonthlyLabel,
                        style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant),
                      ),
                    ],
                  ),
                ),
                Container(width: 1, height: 28, color: cs.outlineVariant),
                Expanded(
                  child: Column(
                    children: [
                      Text('$pack', style: tt.titleLarge),
                      Text(
                        l.creditsPackLabel,
                        style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          ...packs.map(
            (p) => Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: GardropSectionCard(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
                child: Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: cs.secondary.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(
                        LucideIcons.sparkles,
                        size: 18,
                        color: cs.secondary,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            l.creditsPackTitleRow(p.$2, p.$3),
                            style: tt.titleSmall,
                          ),
                          Text(
                            p.$5,
                            style: tt.bodySmall?.copyWith(
                              color: cs.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                    FilledButton.tonal(
                      onPressed: _buyingId != null ? null : () => _buyPack(p.$1),
                      child: _buyingId == p.$1
                          ? const SizedBox(
                              width: 14,
                              height: 14,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : Text(p.$4),
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (billing == null || !billing.isPlus) ...[
            const SizedBox(height: 6),
            TextButton.icon(
              onPressed: () {
                Navigator.of(context).pop();
                showRuellaPlusSheet(context);
              },
              icon: const Icon(LucideIcons.crown, size: 15),
              label: Text(l.creditsCheckPlus),
            ),
          ],
          const SizedBox(height: 6),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              TextButton(
                onPressed: () => _openUrl(LegalUrls.termsOfService),
                child: Text(l.commonTermsOfService),
              ),
              const Text('·'),
              TextButton(
                onPressed: () => _openUrl(LegalUrls.privacyPolicy),
                child: Text(l.commonPrivacyPolicy),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
