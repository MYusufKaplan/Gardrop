import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../design_system/gardrop_components.dart';
import '../../design_system/gardrop_theme.dart';
import '../../providers/billing_provider.dart';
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
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final billing = BillingProvider.maybeOf(context, listen: false);
      if (billing != null && billing.packages.isEmpty) {
        billing.refreshOfferings();
      }
    });
  }

  bool _isTurkishLocale(BuildContext context) {
    final code = Localizations.localeOf(context).languageCode.toLowerCase();
    return code == 'tr';
  }

  String get _storeName {
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.iOS) {
      return 'App Store';
    }
    return 'Google Play';
  }

  String _featureHeadline(String? key) {
    switch (key) {
      case 'bulk_upload':
        return 'Toplu Fotoğraf Ekle özelliği Ruella Plus ile açılır.';
      case 'style_dna':
        return 'Stil DNA analizi Ruella Plus ile açılır.';
      case 'wardrobe_gaps':
        return 'Gardırop eksikleri analizi Ruella Plus ile açılır.';
      case 'audit_wardrobe':
        return 'Etiket tutarlılık denetimi Ruella Plus ile açılır.';
      case 'organize_folders':
        return 'Otomatik klasörleme Ruella Plus ile açılır.';
      case 'backfill_items':
        return 'Eksik bilgileri toplu doldurma Ruella Plus ile açılır.';
      case 'batch_mannequins':
        return 'Toplu manken oluşturma Ruella Plus ile açılır.';
      default:
        return 'Dolabının tamamını sakin ve akıllı bir atölyeye dönüştür.';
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
        const SnackBar(
          content: Text(
            'Mağaza ürün bilgileri şu anda yüklenemedi. Lütfen internet bağlantını kontrol edip tekrar dene.',
          ),
        ),
      );
      return;
    }
    if (!billing.isStoreConfigured) {
      await billing.refreshOfferings();
      if (!mounted) return;
    }
    if (!billing.isStoreConfigured) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Mağaza ürün bilgileri şu anda yüklenemedi. Lütfen internet bağlantını kontrol edip tekrar dene.',
          ),
        ),
      );
      return;
    }
    setState(() => _busy = true);
    final productId = _annual ? 'ruella_plus_annual' : 'ruella_plus_monthly';
    final res = await billing.purchasePackage(productId);
    if (!mounted) return;
    setState(() => _busy = false);
    if (res.ok) {
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Ruella Plus aktif — hoş geldin.')),
      );
    } else if (!res.cancelled && res.message != null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(res.message!)));
    }
  }

  Future<void> _restore() async {
    final billing = BillingProvider.maybeOf(context, listen: false);
    if (billing == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Mağaza ürün bilgileri şu anda yüklenemedi. Lütfen internet bağlantını kontrol edip tekrar dene.',
          ),
        ),
      );
      return;
    }
    if (!billing.isStoreConfigured) {
      await billing.refreshOfferings();
      if (!mounted) return;
    }
    if (!billing.isStoreConfigured) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Mağaza ürün bilgileri şu anda yüklenemedi. Lütfen internet bağlantını kontrol edip tekrar dene.',
          ),
        ),
      );
      return;
    }
    setState(() => _busy = true);
    final res = await billing.restorePurchases();
    if (!mounted) return;
    setState(() => _busy = false);
    if (res.ok) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Satın alımlar kontrol edildi.')));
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

    final annualPkg = billing?.packageForProduct('ruella_plus_annual');
    final monthlyPrice =
        billing?.packageForProduct('ruella_plus_monthly')?.priceString ??
        (isTr ? '₺179,99' : '\$5.99');
    final annualPrice =
        annualPkg?.priceString ?? (isTr ? '₺1.599,99' : '\$49.99');
    final annualSavings = isTr ? '%26 avantaj' : '%30 avantaj';

    final perks = <(IconData, String, String)>[
      (LucideIcons.sparkles, 'Aylık 30 Kredi', 'Stüdyo ve manken görselleri için her ay yenilenir (+10 devir).'),
      (LucideIcons.layers, 'Toplu Fotoğraf Ekle', 'Birden fazla parçayı sırayla yükleyip etiketle.'),
      (LucideIcons.fingerprint, 'Stil DNA & Gardırop Analizi', 'Eksik parça önerileri, denetim ve otomatik klasörleme.'),
      (LucideIcons.messageCircle, 'Sınırsız AI Stilist', 'Kombin sohbeti, sesli stilist ve alışveriş kontrolleri (adil kullanım).'),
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
                  'Ruella Plus',
                  style: GardropTypography.editorial(context, fontSize: 28),
                  textAlign: TextAlign.center,
                ),
              ),
              IconButton(
                tooltip: 'Kapat',
                onPressed: () => Navigator.of(context).pop(),
                icon: const Icon(LucideIcons.x, size: 20),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            _featureHeadline(widget.highlightFeature),
            style: tt.bodyMedium?.copyWith(color: cs.onSurfaceVariant),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 18),
          GardropPillSegment<bool>(
            selected: _annual,
            onChanged: (v) => setState(() => _annual = v),
            segments: [
              (value: true, label: 'Yıllık · $annualSavings', icon: null),
              (value: false, label: 'Aylık', icon: null),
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
                  _annual ? '$annualPrice / yıl' : '$monthlyPrice / ay',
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
                          ? 'Yıllık faturalandırılır · İstediğin zaman iptal et'
                          : (isTr
                              ? 'Aylık yaklaşık ₺133,33 · İstediğin zaman iptal et'
                              : 'Aylık yaklaşık \$4.17 · İstediğin zaman iptal et'))
                      : 'Taahhütsüz · İstediğin zaman iptal et',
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
                        ? 'Ruella Plus Yıllık Başlat ($annualPrice)'
                        : 'Ruella Plus Aylık Başlat ($monthlyPrice)',
                  ),
          ),
          const SizedBox(height: 8),
          TextButton(
            onPressed: _busy ? null : _restore,
            child: const Text('Satın Alımları Geri Yükle'),
          ),
          const SizedBox(height: 4),
          Text(
            'Abonelik, dönem bitiminden en az 24 saat önce iptal edilmediği sürece otomatik yenilenir. '
            'Yenileme ve iptal işlemleri $_storeName hesap ayarlarından yönetilir.',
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
                child: const Text('Kullanım Koşulları'),
              ),
              const Text('·'),
              TextButton(
                onPressed: () => _openUrl(LegalUrls.privacyPolicy),
                child: const Text('Gizlilik Politikası'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
