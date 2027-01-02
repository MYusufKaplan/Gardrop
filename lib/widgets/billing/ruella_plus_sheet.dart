import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../design_system/gardrop_components.dart';
import '../../design_system/gardrop_theme.dart';
import '../../l10n/l10n_helper.dart';
import '../../providers/billing_provider.dart';
import '../../services/analytics_service.dart';
import '../../services/legal_urls.dart';

Future<void> showRuellaPlusSheet(
  BuildContext context, {
  String? highlightFeature,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    useSafeArea: true,
    builder: (_) => RuellaPlusSheet(highlightFeature: highlightFeature),
  );
}

class RuellaPlusSheet extends StatefulWidget {
  final String? highlightFeature;

  const RuellaPlusSheet({super.key, this.highlightFeature});

  @override
  State<RuellaPlusSheet> createState() => _RuellaPlusSheetState();
}

class _RuellaPlusSheetState extends State<RuellaPlusSheet> {
  bool _annual = true;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    AnalyticsService.logEvent(
      'paywall_viewed',
      category: 'billing',
      params: {
        'kind': 'plus',
        if (widget.highlightFeature != null)
          'trigger_feature': widget.highlightFeature,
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

  String get _storeName {
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.iOS) {
      return 'App Store';
    }
    return 'Google Play';
  }

  String _featureHeadline(BuildContext context, String? key) {
    final l = context.l10n;
    switch (key) {
      case 'bulk_upload':
        return l.plusHeadlineBulk;
      case 'style_dna':
        return l.plusHeadlineDna;
      case 'wardrobe_gaps':
        return l.plusHeadlineGaps;
      case 'audit_wardrobe':
        return l.plusHeadlineAudit;
      case 'organize_folders':
        return l.plusHeadlineFolders;
      case 'backfill_items':
        return l.plusHeadlineBackfill;
      case 'batch_mannequins':
        return l.plusHeadlineMannequins;
      default:
        return l.plusHeadlineDefault;
    }
  }

  Future<void> _openUrl(String raw) async {
    final uri = Uri.tryParse(raw);
    if (uri == null) return;
    try {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {}
  }

  Future<void> _subscribe() async {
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
    setState(() => _busy = true);
    final productId = _annual ? 'ruella_plus_annual' : 'ruella_plus_monthly';
    AnalyticsService.logEvent(
      'begin_checkout',
      category: 'billing',
      params: {'kind': 'plus', 'product_id': productId},
    );
    final res = await billing.purchasePackage(productId);
    if (!mounted) return;
    setState(() => _busy = false);
    if (res.ok) {
      AnalyticsService.logPurchase(productId: productId);
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.l10n.plusWelcomeSnack)),
      );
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

  Future<void> _restore() async {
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
    setState(() => _busy = true);
    final res = await billing.restorePurchases();
    if (!mounted) return;
    setState(() => _busy = false);
    if (res.ok) {
      AnalyticsService.logEvent('purchase_restored', category: 'billing');
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(context.l10n.commonRestoreChecked)));
    } else if (res.message != null) {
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

    final annualPkg = billing?.packageForProduct('ruella_plus_annual');
    final monthlyPrice =
        billing?.packageForProduct('ruella_plus_monthly')?.priceString ??
        (isTr ? '₺179,99' : '\$5.99');
    final annualPrice =
        annualPkg?.priceString ?? (isTr ? '₺1.599,99' : '\$49.99');
    final annualSavings = l.plusAnnualSave(isTr ? 26 : 30);

    final perks = <(IconData, String, String)>[
      (LucideIcons.sparkles, l.plusPerk1Title, l.plusPerk1Sub),
      (LucideIcons.layers, l.plusPerk2Title, l.plusPerk2Sub),
      (LucideIcons.fingerprint, l.plusPerk3Title, l.plusPerk3Sub),
      (LucideIcons.messageCircle, l.plusPerk4Title, l.plusPerk4Sub),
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
                  l.plusTitle,
                  style: GardropTypography.editorial(context, fontSize: 28),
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
            _featureHeadline(context, widget.highlightFeature),
            style: tt.bodyMedium?.copyWith(color: cs.onSurfaceVariant),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 18),
          GardropPillSegment<bool>(
            selected: _annual,
            onChanged: (v) {
              setState(() => _annual = v);
              AnalyticsService.logEvent(
                'paywall_plan_toggled',
                category: 'billing',
                params: {'plan': v ? 'annual' : 'monthly'},
              );
            },
            segments: [
              (value: true, label: l.plusAnnualSegment(annualSavings), icon: null),
              (value: false, label: l.plusMonthlySegment, icon: null),
            ],
          ),
          const SizedBox(height: 12),
          GardropSectionCard(
            color: cs.secondaryContainer.withValues(alpha: 0.28),
            borderColor: cs.secondary.withValues(alpha: 0.35),
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                Text(
                  _annual
                      ? l.plusPerYear(annualPrice)
                      : l.plusPerMonth(monthlyPrice),
                  style: GardropTypography.editorial(
                    context,
                    fontSize: 26,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  _annual
                      ? (annualPkg != null
                          ? l.plusAnnualBilled
                          : l.plusAnnualApprox(isTr ? '₺133,33' : '\$4.17'))
                      : l.plusMonthlyNote,
                  style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          ...perks.map(
            (p) => Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      color: cs.secondary.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(9),
                    ),
                    child: Icon(p.$1, size: 16, color: cs.secondary),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(p.$2, style: tt.titleSmall),
                        Text(
                          p.$3,
                          style: tt.bodySmall?.copyWith(
                            color: cs.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: cs.secondary,
              foregroundColor: cs.onSecondary,
              minimumSize: const Size.fromHeight(50),
            ),
            onPressed: _busy ? null : _subscribe,
            child: _busy
                ? SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: cs.onSecondary,
                    ),
                  )
                : Text(
                    _annual
                        ? l.plusCtaAnnual(annualPrice)
                        : l.plusCtaMonthly(monthlyPrice),
                  ),
          ),
          const SizedBox(height: 8),
          TextButton(
            onPressed: _busy ? null : _restore,
            child: Text(l.plusRestore),
          ),
          const SizedBox(height: 4),
          Text(
            l.plusLegalDisclaimer(_storeName),
            style: tt.bodySmall?.copyWith(
              color: cs.onSurfaceVariant,
              fontSize: 11,
            ),
            textAlign: TextAlign.center,
          ),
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
