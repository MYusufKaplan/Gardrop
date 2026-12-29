import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../design_system/gardrop_components.dart';
import '../../models/clothing_item.dart';
import '../../models/outfit.dart';
import '../../providers/auth_provider.dart';
import '../../providers/billing_provider.dart';
import '../../providers/custom_tags_provider.dart';
import '../../providers/wardrobe_provider.dart';
import '../../providers/calendar_provider.dart';
import '../../providers/outfit_provider.dart';
import '../../providers/profile_provider.dart';
import '../../services/api_service.dart';
import '../../services/backup_service.dart';
import '../../services/file_share_helper.dart';
import '../../services/legal_urls.dart';
import '../../services/reminder_service.dart';
import '../../services/weather_service.dart';
import '../../widgets/billing/billing_prompt_helper.dart';
import '../../widgets/billing/credit_badge.dart';
import '../../widgets/billing/credit_packs_sheet.dart';
import '../../widgets/billing/ruella_plus_sheet.dart';
import '../../widgets/tag_audit_review_sheet.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool _reminderEnabled = ReminderService.isEnabled;

  bool _needsBackfill(ClothingItem item) {
    if (item.isArchived) return false;
    return item.fit == null ||
        item.fit!.isEmpty ||
        item.fabric == null ||
        item.fabric!.isEmpty ||
        item.subCategory == null ||
        item.subCategory!.isEmpty ||
        item.colors.isEmpty ||
        item.patterns.isEmpty ||
        item.seasons.isEmpty ||
        item.occasions.isEmpty;
  }

  String _providerLabel(String? provider) {
    switch (provider) {
      case 'google.com':
        return 'Google ile bağlı';
      case 'apple.com':
        return 'Apple ile bağlı';
      default:
        return 'Aktif oturum';
    }
  }

  void _resetAllDataProviders() {
    try {
      context.read<WardrobeProvider>().reset();
    } catch (_) {}
    try {
      context.read<OutfitProvider>().reset();
    } catch (_) {}
    try {
      context.read<CalendarProvider>().reset();
    } catch (_) {}
    try {
      context.read<CustomTagsProvider>().reset();
    } catch (_) {}
    try {
      context.read<ProfileProvider>().reset();
    } catch (_) {}
    try {
      context.read<BillingProvider>().reset();
    } catch (_) {}
  }

  Future<void> _openLegalUrl(String rawUrl) async {
    final uri = Uri.tryParse(rawUrl);
    if (uri == null) return;
    try {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {}
  }

  Future<void> _confirmAndDeleteAccount() async {
    final cs = Theme.of(context).colorScheme;
    final hasIosSubscriptionNote =
        !kIsWeb &&
        defaultTargetPlatform == TargetPlatform.iOS &&
        (BillingProvider.maybeOf(context, listen: false)?.isPlus ?? false);
    final proceed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hesabını silmek istiyor musun?'),
        content: Text(
          hasIosSubscriptionNote
              ? 'Bu işlem geri alınamaz. Dolabındaki tüm kıyafetler, kombinler, takvim kayıtları ve yüklediğin tüm fotoğraflar kalıcı olarak silinir.\n\nNot: Aktif App Store aboneliğin varsa hesabını sildikten sonra iPhone Ayarlar → Apple Hesabı → Abonelikler bölümünden aboneliğini ayrıca iptal etmen gerekir.'
              : 'Bu işlem geri alınamaz. Dolabındaki tüm kıyafetler, kombinler, takvim kayıtları ve yüklediğin tüm fotoğraflar kalıcı olarak silinir.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Vazgeç'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: cs.error),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Devam Et'),
          ),
        ],
      ),
    );
    if (proceed != true || !mounted) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => const _ConfirmDeleteStep2Dialog(),
    );
    if (confirmed != true || !mounted) return;

    try {
      await context.read<AuthProvider>().deleteAccount();
      if (!mounted) return;
      _resetAllDataProviders();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Hesap silinemedi: ${e.toString().replaceFirst('Exception: ', '')}',
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final wardrobe = context.watch<WardrobeProvider>();
    final auth = context.watch<AuthProvider>();
    final displayName = auth.displayName?.trim() ?? '';
    final email = auth.email?.trim() ?? '';
    final provider = auth.provider?.trim();
    final primaryLabel = displayName.isNotEmpty
        ? displayName
        : email.isNotEmpty
            ? email
            : provider == 'apple.com'
                ? 'Apple Hesabı'
                : (auth.username?.trim() ?? '');
    final subtitleParts = <String>[
      if (email.isNotEmpty && primaryLabel != email) email,
      _providerLabel(provider),
    ];
    final missingCount = wardrobe.allItems.where(_needsBackfill).length;

    return Scaffold(
      appBar: AppBar(title: const Text('Ayarlar')),
      body: ListView(
        padding: EdgeInsets.fromLTRB(
          16,
          8,
          16,
          24 + MediaQuery.paddingOf(context).bottom,
        ),
        children: [
          const _SectionHeader(title: 'Hesap'),
          GardropSectionCard(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(
              children: [
                if (primaryLabel.isNotEmpty) ...[
                  ListTile(
                    leading: CircleAvatar(
                      backgroundColor: GardropStudioWell.defaultColor(context),
                      child: Text(
                        primaryLabel[0].toUpperCase(),
                        style: TextStyle(
                          color: cs.onSurface,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    title: Text(primaryLabel),
                    subtitle: Text(subtitleParts.join(' · ')),
                  ),
                  const Divider(height: 1),
                ],
                if (auth.isAdmin) ...[
                  ListTile(
                    leading: Icon(LucideIcons.barChart2, color: cs.secondary),
                    title: const Text('Yönetim Paneli (AI Maliyet)'),
                    subtitle: const Text(
                      'Kullanıcı bazlı AI kullanım ve maliyet takibi',
                    ),
                    trailing: const Icon(LucideIcons.chevronRight, size: 16),
                    onTap: () => context.push('/admin'),
                  ),
                  const Divider(height: 1),
                ],
                ListTile(
                  leading: const Icon(LucideIcons.logOut),
                  title: const Text('Çıkış Yap'),
                  subtitle: const Text('Oturumu kapat ve giriş ekranına dön'),
                  onTap: () {
                    _resetAllDataProviders();
                    context.read<AuthProvider>().logout();
                  },
                ),
              ],
            ),
          ),

          Builder(
            builder: (context) {
              final billing = BillingProvider.maybeOf(context);
              if (billing?.isUnlimited == true) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const _SectionHeader(title: 'Üyelik'),
                    GardropSectionCard(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: ListTile(
                        leading: Icon(LucideIcons.crown, color: cs.secondary),
                        title: const Row(
                          children: [
                            Text('Ruella Unlimited'),
                            SizedBox(width: 8),
                            PlusPill(label: 'Sınırsız'),
                          ],
                        ),
                        subtitle: const Text(
                          'Tüm stüdyo, manken ve AI stilist özellikleri sınırsız',
                        ),
                      ),
                    ),
                  ],
                );
              }
              final isPlus = billing?.isPlus ?? false;
              final monthly = billing?.monthlyCredits ?? 0;
              final pack = billing?.packCredits ?? 0;
              final total = billing?.totalCredits ?? 0;
              final welcomeStage = billing?.welcomeStage ?? 0;
              final itemsNeeded = billing?.itemsNeededForBonus ?? 0;
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const _SectionHeader(title: 'Ruella Plus & Krediler'),
                  GardropSectionCard(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Column(
                      children: [
                        ListTile(
                          leading: Icon(
                            isPlus ? LucideIcons.crown : LucideIcons.sparkles,
                            color: cs.secondary,
                          ),
                          title: Row(
                            children: [
                              Text(isPlus ? 'Ruella Plus' : 'Ücretsiz Plan'),
                              if (isPlus) ...[
                                const SizedBox(width: 8),
                                const PlusPill(label: 'Aktif'),
                              ],
                            ],
                          ),
                          subtitle: Text(
                            billing == null
                                ? 'Plan ve kredi bilgisi'
                                : 'Toplam $total Kredi · $monthly aylık · $pack paket',
                          ),
                        ),
                        if (billing != null &&
                            welcomeStage == 1 &&
                            itemsNeeded > 0) ...[
                          const Divider(height: 1),
                          ListTile(
                            leading: Icon(
                              LucideIcons.gift,
                              color: cs.secondary,
                            ),
                            title: const Text('Hoş Geldin Kredisi'),
                            subtitle: Text(
                              '$itemsNeeded parça daha eklediğinde +4 Hoş Geldin Kredisi açılır.',
                            ),
                          ),
                        ],
                        const Divider(height: 1),
                        ListTile(
                          leading: const Icon(LucideIcons.plusCircle),
                          title: const Text('Kredi Paketi Al'),
                          subtitle: const Text(
                            'Paket kredilerinin süresi dolmaz',
                          ),
                          trailing: const Icon(
                            LucideIcons.chevronRight,
                            size: 16,
                          ),
                          onTap: () => showCreditPacksSheet(context),
                        ),
                        const Divider(height: 1),
                        ListTile(
                          leading: const Icon(LucideIcons.crown),
                          title: Text(
                            isPlus ? 'Plan Detayları' : 'Ruella Plus\'a Geç',
                          ),
                          subtitle: const Text(
                            'Aylık 30 Kredi, Toplu Fotoğraf Ekle ve Stil DNA',
                          ),
                          trailing: const Icon(
                            LucideIcons.chevronRight,
                            size: 16,
                          ),
                          onTap: () => showRuellaPlusSheet(context),
                        ),
                        const Divider(height: 1),
                        ListTile(
                          leading: const Icon(LucideIcons.externalLink),
                          title: const Text('Aboneliği Yönet'),
                          subtitle: Text(
                            (!kIsWeb &&
                                    defaultTargetPlatform == TargetPlatform.iOS)
                                ? 'App Store abonelik ayarlarına git'
                                : 'Google Play abonelik ayarlarına git',
                          ),
                          trailing: const Icon(
                            LucideIcons.chevronRight,
                            size: 16,
                          ),
                          onTap: () => _openLegalUrl(
                            (!kIsWeb &&
                                    defaultTargetPlatform == TargetPlatform.iOS)
                                ? 'https://apps.apple.com/account/subscriptions'
                                : 'https://play.google.com/store/account/subscriptions?package=app.ruella.mobile',
                          ),
                        ),
                        const Divider(height: 1),
                        ListTile(
                          leading: const Icon(LucideIcons.rotateCcw),
                          title: const Text('Satın Alımları Geri Yükle'),
                          onTap: () async {
                            final b = BillingProvider.maybeOf(
                              context,
                              listen: false,
                            );
                            if (b == null) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text(
                                    'Mağaza bağlantısı şu anda kurulamadı. Lütfen tekrar dene.',
                                  ),
                                ),
                              );
                              return;
                            }
                            if (!b.isStoreConfigured) {
                              await b.refreshOfferings();
                              if (!context.mounted) return;
                            }
                            if (!b.isStoreConfigured) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text(
                                    'Mağaza bağlantısı şu anda kurulamadı. Lütfen tekrar dene.',
                                  ),
                                ),
                              );
                              return;
                            }
                            final res = await b.restorePurchases();
                            if (!context.mounted) return;
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  res.ok
                                      ? 'Satın alımlar kontrol edildi.'
                                      : (res.message ??
                                          'Satın alımlar geri yüklenemedi.'),
                                ),
                              ),
                            );
                          },
                        ),
                      ],
                    ),
                  ),
                ],
              );
            },
          ),

          const _SectionHeader(title: 'Stil & Tercihler'),
          GardropSectionCard(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(
              children: [
                Builder(
                  builder: (context) {
                    final profile = context.watch<ProfileProvider>();
                    return ListTile(
                      leading: const Icon(LucideIcons.user),
                      title: const Text('Stil Profili'),
                      subtitle: Text(
                        profile.isMen
                            ? 'Erkek (erkek manken, tesettür gizli)'
                            : profile.hijabiMode
                                ? 'Kadın (kadın manken, tesettür açık)'
                                : 'Kadın (kadın manken, tesettür kapalı)',
                      ),
                      trailing: SegmentedButton<String>(
                        showSelectedIcon: false,
                        segments: const [
                          ButtonSegment(value: 'women', label: Text('Kadın')),
                          ButtonSegment(value: 'men', label: Text('Erkek')),
                        ],
                        selected: {profile.gender},
                        onSelectionChanged: (s) async {
                          try {
                            await profile.setGender(s.first);
                          } catch (e) {
                            if (!context.mounted) return;
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text('Profil güncellenemedi: $e'),
                              ),
                            );
                          }
                        },
                      ),
                    );
                  },
                ),
                Builder(
                  builder: (context) {
                    final profile = context.watch<ProfileProvider>();
                    if (profile.isMen) return const SizedBox.shrink();
                    return Column(
                      children: [
                        const Divider(height: 1),
                        SwitchListTile(
                          secondary: const Icon(LucideIcons.sparkles),
                          title: const Text('Tesettür Modu (Varsayılan)'),
                          subtitle: const Text(
                            'Kombin önerilerinde otomatik açık',
                          ),
                          value: profile.hijabiMode,
                          onChanged: profile.setHijabiMode,
                        ),
                      ],
                    );
                  },
                ),
                const Divider(height: 1),
                Builder(
                  builder: (context) {
                    final profile = context.watch<ProfileProvider>();
                    final subtitle = switch (profile.paperToneMode) {
                      PaperToneMode.auto => 'Otomatik (20:00 sonrası sıcak ton)',
                      PaperToneMode.daylight => 'Gün Işığı (#FAF8F4)',
                      PaperToneMode.candlelight => 'Akşam Işığı (#F5EFE6)',
                    };
                    return Padding(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              Icon(
                                LucideIcons.sunMedium,
                                color: Theme.of(context).colorScheme.onSurfaceVariant,
                              ),
                              const SizedBox(width: 16),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Kağıt Tonu',
                                      style: Theme.of(context).textTheme.bodyLarge,
                                    ),
                                    Text(
                                      subtitle,
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodyMedium
                                          ?.copyWith(
                                            color: Theme.of(context)
                                                .colorScheme
                                                .onSurfaceVariant,
                                          ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          SegmentedButton<PaperToneMode>(
                            showSelectedIcon: false,
                            segments: const [
                              ButtonSegment(
                                value: PaperToneMode.auto,
                                label: Text('Oto'),
                              ),
                              ButtonSegment(
                                value: PaperToneMode.daylight,
                                label: Text('Gündüz'),
                              ),
                              ButtonSegment(
                                value: PaperToneMode.candlelight,
                                label: Text('Akşam'),
                              ),
                            ],
                            selected: {profile.paperToneMode},
                            onSelectionChanged: (s) =>
                                profile.setPaperToneMode(s.first),
                          ),
                        ],
                      ),
                    );
                  },
                ),
                const Divider(height: 1),
                SwitchListTile(
                  secondary: const Icon(LucideIcons.bell),
                  title: const Text('Sabah Kombin Hatırlatıcısı'),
                  subtitle: Text(
                    _reminderEnabled
                        ? 'Her sabah ${ReminderService.formattedTime} — 3 hazır kombin'
                        : 'Günün havasına göre sabah bildirimi al',
                  ),
                  value: _reminderEnabled,
                  onChanged: (v) async {
                    final ok = await ReminderService.setEnabled(v);
                    if (!mounted) return;
                    setState(() => _reminderEnabled = v && ok);
                    if (v && !ok) {
                      ScaffoldMessenger.of(this.context).showSnackBar(
                        const SnackBar(
                          content: Text(
                            'Bildirim izni kapalı — Ayarlar uygulamasından Ruella bildirimlerini açabilirsin',
                          ),
                        ),
                      );
                    }
                  },
                ),
                if (_reminderEnabled) ...[
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(LucideIcons.clock),
                    title: const Text('Hatırlatma Saati'),
                    subtitle: Text(ReminderService.formattedTime),
                    trailing: const Icon(LucideIcons.chevronRight, size: 16),
                    onTap: () async {
                      final picked = await showTimePicker(
                        context: context,
                        initialTime: TimeOfDay(
                          hour: ReminderService.hour,
                          minute: ReminderService.minute,
                        ),
                      );
                      if (picked != null) {
                        await ReminderService.setEnabled(
                          true,
                          h: picked.hour,
                          m: picked.minute,
                        );
                        if (mounted) setState(() {});
                      }
                    },
                  ),
                ],
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(LucideIcons.cloudSun),
                  title: const Text('Hava Durumu Şehri'),
                  subtitle: Text(WeatherService.getSavedCity()),
                  trailing: const Icon(LucideIcons.chevronRight, size: 16),
                  onTap: _editWeatherCity,
                ),
                const Divider(height: 1),
                Builder(
                  builder: (context) {
                    final cal = context.watch<CalendarProvider>();
                    return ListTile(
                      leading: const Icon(LucideIcons.repeat),
                      title: const Text('Tekrar Giyim Uyarısı'),
                      subtitle: Text(
                        cal.noRepeatDays == 0
                            ? 'Kapalı'
                            : 'Son ${cal.noRepeatDays} günde giyilen ana parçalar',
                      ),
                      trailing: DropdownButton<int>(
                        value: [0, 3, 5, 7, 14].contains(cal.noRepeatDays)
                            ? cal.noRepeatDays
                            : 7,
                        underline: const SizedBox.shrink(),
                        items: const [
                          DropdownMenuItem(value: 0, child: Text('Kapalı')),
                          DropdownMenuItem(value: 3, child: Text('3 gün')),
                          DropdownMenuItem(value: 5, child: Text('5 gün')),
                          DropdownMenuItem(value: 7, child: Text('7 gün')),
                          DropdownMenuItem(value: 14, child: Text('14 gün')),
                        ],
                        onChanged: (v) {
                          if (v != null) cal.setNoRepeatDays(v);
                        },
                      ),
                    );
                  },
                ),
              ],
            ),
          ),

          const _SectionHeader(title: 'Akıllı Dolap Araçları'),
          GardropSectionCard(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(
              children: [
                ListTile(
                  leading: Icon(LucideIcons.sparkles, color: cs.secondary),
                  title: Row(
                    children: [
                      const Flexible(
                        child: Text('Eksik Bilgileri AI ile Doldur'),
                      ),
                      Builder(
                        builder: (ctx) {
                          final b = BillingProvider.maybeOf(ctx);
                          if (b == null || b.isPlus) {
                            return const SizedBox.shrink();
                          }
                          return const Padding(
                            padding: EdgeInsets.only(left: 6),
                            child: PlusPill(),
                          );
                        },
                      ),
                    ],
                  ),
                  subtitle: Text(
                    missingCount == 0
                        ? 'Tüm kıyafetlerin bilgileri tam'
                        : '$missingCount kıyafette eksik alan var',
                  ),
                  onTap: missingCount == 0
                      ? null
                      : () => _runAiBackfill(missingCount),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: Icon(LucideIcons.shieldAlert, color: cs.secondary),
                  title: Row(
                    children: [
                      const Flexible(
                        child: Text('Etiket Tutarlılık Denetimi'),
                      ),
                      Builder(
                        builder: (ctx) {
                          final b = BillingProvider.maybeOf(ctx);
                          if (b == null || b.isPlus) {
                            return const SizedBox.shrink();
                          }
                          return const Padding(
                            padding: EdgeInsets.only(left: 6),
                            child: PlusPill(),
                          );
                        },
                      ),
                    ],
                  ),
                  subtitle: const Text(
                    'Olası yanlış sezon, kumaş veya kesim etiketlerini gözden geçir',
                  ),
                  onTap: _runTagAudit,
                ),
                const Divider(height: 1),
                Builder(
                  builder: (context) {
                    final outfits = context.watch<OutfitProvider>().allOutfits;
                    final wishlist =
                        context.watch<WardrobeProvider>().wishlistUids;
                    final missingMannequins = outfits
                        .where(
                          (o) =>
                              !o.clothingItemUids.any(wishlist.contains) &&
                              (o.mannequinImagePath == null ||
                                  o.mannequinImagePath!.trim().isEmpty),
                        )
                        .toList();
                    final b = BillingProvider.maybeOf(context);
                    return ListTile(
                      leading: Icon(LucideIcons.shirt, color: cs.secondary),
                      title: Row(
                        children: [
                          const Flexible(
                            child: Text('Mankensiz Kombinlere Manken Üret'),
                          ),
                          if (b != null && !b.isPlus)
                            const Padding(
                              padding: EdgeInsets.only(left: 6),
                              child: PlusPill(),
                            ),
                        ],
                      ),
                      subtitle: Text(
                        missingMannequins.isEmpty
                            ? 'Tüm kayıtlı kombinlerin manken fotoğrafı hazır'
                            : (b?.isUnlimited == true
                                ? '${missingMannequins.length} kombinde manken fotoğrafı eksik'
                                : '${missingMannequins.length} kombinde manken fotoğrafı eksik · 2 Kredi/kombin'),
                      ),
                      onTap: missingMannequins.isEmpty
                          ? null
                          : () => _runBatchMannequins(missingMannequins),
                    );
                  },
                ),
              ],
            ),
          ),

          const _SectionHeader(title: 'Veri Yönetimi'),
          GardropSectionCard(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(
              children: [
                Builder(
                  builder: (tileCtx) => ListTile(
                    leading: const Icon(LucideIcons.upload),
                    title: const Text('Yedeği Dışa Aktar'),
                    subtitle: const Text('Dolabının yedeğini dosya olarak kaydet'),
                    onTap: () => _exportBackup(tileCtx),
                  ),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(LucideIcons.download),
                  title: const Text('Yedeği İçe Aktar'),
                  subtitle: const Text(
                    'Kaydedilmiş yedek dosyasından geri yükle',
                  ),
                  onTap: _importBackup,
                ),
              ],
            ),
          ),

          const _SectionHeader(title: 'Hakkında'),
          GardropSectionCard(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(
              children: [
                const ListTile(
                  leading: Icon(LucideIcons.info),
                  title: Text('Ruella'),
                  subtitle: Text('Sürüm 1.0.0'),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(LucideIcons.compass),
                  title: const Text('Karşılama Rehberini Gör'),
                  subtitle: const Text(
                    'İlk kurulum ve stil tercihleri tanıtımına dön',
                  ),
                  trailing: const Icon(LucideIcons.chevronRight, size: 16),
                  onTap: () => context.push('/welcome'),
                ),
                const Divider(height: 1),
                Builder(
                  builder: (context) {
                    final profile = context.watch<ProfileProvider>();
                    return SwitchListTile(
                      secondary: Icon(LucideIcons.sparkles, color: cs.secondary),
                      title: const Text('Yapay Zeka Veri İzni'),
                      subtitle: const Text(
                        'Kıyafet görselleri ve stil istekleri Google Vertex AI (Gemini) ile işlenir',
                      ),
                      value: profile.aiConsentGranted,
                      onChanged: (v) => profile.setAiConsent(v),
                    );
                  },
                ),
                const Divider(height: 1),
                const ListTile(
                  leading: Icon(LucideIcons.shieldCheck),
                  title: Text('Gizlilik'),
                  subtitle: Text(
                    'Dolabın gizli tutulur ve yalnızca sana özeldir.',
                  ),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(LucideIcons.mail),
                  title: const Text('Destek & İletişim'),
                  subtitle: const Text('engineermyusuf@gmail.com'),
                  trailing: const Icon(LucideIcons.externalLink, size: 16),
                  onTap: () => _openLegalUrl(
                    'mailto:engineermyusuf@gmail.com?subject=Ruella%20Destek',
                  ),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(LucideIcons.shield),
                  title: const Text('Gizlilik Politikası'),
                  trailing: const Icon(LucideIcons.externalLink, size: 16),
                  onTap: () => _openLegalUrl(LegalUrls.privacyPolicy),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(LucideIcons.fileText),
                  title: const Text('Kullanım Koşulları'),
                  trailing: const Icon(LucideIcons.externalLink, size: 16),
                  onTap: () => _openLegalUrl(LegalUrls.termsOfService),
                ),
              ],
            ),
          ),

          const SizedBox(height: 28),
          const Divider(height: 1),
          const SizedBox(height: 12),
          Center(
            child: TextButton.icon(
              style: TextButton.styleFrom(
                foregroundColor: cs.onSurfaceVariant,
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
              ),
              onPressed: _confirmAndDeleteAccount,
              icon: Icon(
                LucideIcons.trash2,
                size: 15,
                color: cs.onSurfaceVariant.withValues(alpha: 0.8),
              ),
              label: Text(
                'Hesabımı Sil',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: cs.onSurfaceVariant,
                  decoration: TextDecoration.underline,
                  decorationColor: cs.outlineVariant,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _exportBackup(BuildContext originContext) async {
    try {
      await BackupService.exportBackup(
        sharePositionOrigin: FileShareHelper.originFromContext(originContext),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Yedekleme hatası: $e')));
    }
  }

  Future<void> _importBackup() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Yedeği İçe Aktar'),
        content: const Text(
          'Kaydedilmiş bir yedek dosyası seçerek verilerini geri yükleyebilirsin. '
          'Mevcut veriler korunur, yeni veriler eklenir.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('İptal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Dosya Seç'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    try {
      final count = await BackupService.importBackup();
      if (!mounted) return;
      if (count > 0) {
        final wardrobeProvider = context.read<WardrobeProvider>();
        final outfitProvider = context.read<OutfitProvider>();
        await wardrobeProvider.loadItems();
        if (!mounted) return;
        await outfitProvider.loadOutfits();
        if (!mounted) return;
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('$count öğe içe aktarıldı ✓')));
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Dosya seçilmedi veya veri bulunamadı')),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('İçe aktarma hatası: $e')));
    }
  }

  Future<void> _editWeatherCity() async {
    final controller = TextEditingController(
      text: WeatherService.getSavedCity(),
    );
    final result = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hava Durumu Şehri'),
        content: TextField(
          controller: controller,
          decoration: const InputDecoration(
            labelText: 'Şehir adı',
            hintText: 'ör. Istanbul, Ankara, Izmir',
            border: OutlineInputBorder(),
          ),
          autofocus: true,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('İptal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, controller.text.trim()),
            child: const Text('Kaydet'),
          ),
        ],
      ),
    );
    WidgetsBinding.instance.addPostFrameCallback((_) => controller.dispose());
    if (result != null && result.isNotEmpty && mounted) {
      WeatherService.setSavedCity(result);
      setState(() {});
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Şehir "$result" olarak güncellendi ✓')),
      );
    }
  }

  Future<void> _runAiBackfill(int totalMissing) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Eksik Bilgileri Doldur'),
        content: Text(
          '$totalMissing kıyafetin fotoğrafları AI ile incelenip yalnızca boş bırakılmış alanlar '
          '(kesim, kumaş, alt kategori, renk, desen, mevsim, kullanım) doldurulacak.\n\n'
          'Halihazırda girilmiş bilgilerin üzerine yazılmaz.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('İptal'),
          ),
          FilledButton.icon(
            onPressed: () => Navigator.pop(ctx, true),
            icon: const Icon(LucideIcons.sparkles, size: 16),
            label: const Text('Başlat'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    final progressNotifier = ValueNotifier<String>(
      '0 / $totalMissing kıyafet işleniyor...',
    );
    bool cancelled = false;

    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => PopScope(
        canPop: false,
        child: AlertDialog(
          title: const Text('AI Doldurma Devam Ediyor'),
          content: ValueListenableBuilder<String>(
            valueListenable: progressNotifier,
            builder: (_, msg, _) => Row(
              children: [
                const SizedBox(
                  width: 24,
                  height: 24,
                  child: CircularProgressIndicator(strokeWidth: 2.5),
                ),
                const SizedBox(width: 16),
                Expanded(child: Text(msg)),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () {
                cancelled = true;
                progressNotifier.value = 'Mevcut grup tamamlanınca durdurulacak...';
              },
              child: const Text('Durdur'),
            ),
          ],
        ),
      ),
    );

    final visitedUids = <String>[];
    int totalUpdated = 0;
    int totalProcessed = 0;
    String? errorMsg;

    try {
      while (!cancelled) {
        final res = await ApiService.backfillMissingFields(
          limit: 3,
          skipUids: visitedUids,
        );
        final processed = (res['processed'] as num?)?.toInt() ?? 0;
        final updated = (res['updated'] as num?)?.toInt() ?? 0;
        final remaining = (res['remaining'] as num?)?.toInt() ?? 0;
        final uids = (res['processedUids'] as List<dynamic>? ?? const [])
            .map((e) => e.toString())
            .toList();

        visitedUids.addAll(uids);
        totalUpdated += updated;
        totalProcessed += processed;

        progressNotifier.value =
            '$totalProcessed / $totalMissing kıyafet işlendi ($totalUpdated güncellendi)...';

        if (remaining <= 0 || processed == 0 || cancelled) break;
      }

      if (mounted) {
        await context.read<WardrobeProvider>().loadItems();
      }
    } catch (e) {
      if (e is BillingException) {
        if (mounted) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) handleBillingException(context, e);
          });
        }
        return;
      }
      errorMsg = e.toString();
    } finally {
      progressNotifier.dispose();
      if (mounted) {
        Navigator.of(context, rootNavigator: true).pop();
      }
    }

    if (!mounted) return;
    if (errorMsg != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Hata ($totalUpdated güncellendi): $errorMsg')),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            cancelled
                ? 'Durduruldu ($totalUpdated kıyafet güncellendi)'
                : '$totalUpdated kıyafetin eksik bilgileri dolduruldu ✓',
          ),
        ),
      );
    }
  }

  /// #9 Her düzeltme için onay isteyen etiket tutarlılık denetimi.
  Future<void> _runBatchMannequins(List<Outfit> targets) async {
    final billing = BillingProvider.maybeOf(context, listen: false);
    if (billing != null && billing.isEnforced && !billing.isPlus) {
      showRuellaPlusSheet(context, highlightFeature: 'batch_mannequins');
      return;
    }

    final isUnlimited = billing?.isUnlimited ?? false;
    int? runCount;
    if (isUnlimited) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Manken Fotoğrafları Oluştur'),
          content: Text(
            '${targets.length} kombin için manken fotoğrafı oluşturulsun mu?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Vazgeç'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Başlat'),
            ),
          ],
        ),
      );
      runCount = ok == true ? targets.length : null;
    } else {
      final balance = billing?.totalCredits ?? 0;
      final enforced = billing?.isEnforced ?? false;
      final totalCost = targets.length * 2;
      final maxAffordable = balance ~/ 2;
      runCount = await showDialog<int>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Toplu Manken Kredi Önizlemesi'),
          content: Text(
            '${targets.length} kombin × 2 Kredi = $totalCost Kredi\n'
            '${billing != null ? 'Bakiyen: $balance Kredi' : ''}',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, null),
              child: const Text('Vazgeç'),
            ),
            if (enforced && maxAffordable > 0 && maxAffordable < targets.length)
              FilledButton.tonal(
                onPressed: () => Navigator.pop(ctx, maxAffordable),
                child: Text('İlk $maxAffordable Kombini Üret'),
              ),
            if (!enforced || balance >= totalCost)
              FilledButton(
                onPressed: () => Navigator.pop(ctx, targets.length),
                child: Text('$totalCost Kredi ile Başlat'),
              )
            else
              FilledButton(
                onPressed: () {
                  Navigator.pop(ctx, null);
                  showCreditPacksSheet(context, requiredCredits: totalCost);
                },
                child: const Text('Kredi Paketi Al'),
              ),
          ],
        ),
      );
    }
    if (runCount == null || runCount <= 0 || !mounted) return;
    final selectedTargets = targets.take(runCount).toList();

    final outfitProvider = context.read<OutfitProvider>();
    final total = selectedTargets.length;
    int done = 0;
    int failed = 0;
    bool cancelled = false;
    bool started = false;
    BillingException? billingErr;
    StateSetter? dialogSetState;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          dialogSetState = setDialogState;
          if (!started) {
            started = true;
            Future(() async {
              for (final o in selectedTargets) {
                if (cancelled || !mounted) break;
                try {
                  final path = await ApiService.generateMannequin(
                    pieceUids: o.clothingItemUids,
                    occasion: o.occasion,
                    season: o.season,
                  );
                  await outfitProvider.setMannequinImage(o, path);
                } on BillingException catch (be) {
                  billingErr = be;
                  break;
                } catch (_) {
                  failed++;
                }
                done++;
                if (ctx.mounted) {
                  dialogSetState?.call(() {});
                }
              }
              if (ctx.mounted) Navigator.pop(ctx);
              if (mounted) {
                BillingProvider.maybeOf(context, listen: false)?.load();
                if (billingErr != null) {
                  handleBillingException(context, billingErr!);
                  return;
                }
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      cancelled
                          ? 'Durduruldu ($done/$total işlendi, $failed hata)'
                          : 'Tamamlandı: ${done - failed}/$total manken fotoğrafı oluşturuldu ✓',
                    ),
                  ),
                );
              }
            });
          }

          return AlertDialog(
            title: const Text('Manken Fotoğrafları Oluşturuluyor'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                LinearProgressIndicator(value: total > 0 ? done / total : null),
                const SizedBox(height: 12),
                Text('$done / $total kombin işlendi${failed > 0 ? ' ($failed hata)' : ''}'),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () {
                  cancelled = true;
                },
                child: const Text('Durdur'),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _runTagAudit() async {
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const AlertDialog(
        content: Row(
          children: [
            CircularProgressIndicator(),
            SizedBox(width: 16),
            Expanded(child: Text('Gardırop etiketleri denetleniyor...')),
          ],
        ),
      ),
    );

    List<Map<String, dynamic>> issues = [];
    String? error;
    BillingException? billingErr;
    try {
      final res = await ApiService.auditWardrobe();
      issues = (res['issues'] as List<dynamic>? ?? const [])
          .whereType<Map<String, dynamic>>()
          .toList();
    } on BillingException catch (be) {
      billingErr = be;
    } catch (e) {
      error = e.toString();
    } finally {
      if (mounted) Navigator.of(context, rootNavigator: true).pop();
    }

    if (!mounted) return;
    if (billingErr != null) {
      handleBillingException(context, billingErr);
      return;
    }
    if (error != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Denetim hatası: $error')),
      );
      return;
    }

    final byUid = <String, ClothingItem>{
      for (final i in context.read<WardrobeProvider>().allItems) i.uid: i,
    };
    final actionable = filterActionableAuditIssues(issues, byUid);

    if (actionable.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Tutarsız etiket bulunamadı, harika görünüyor ✓'),
        ),
      );
      return;
    }

    await showTagAuditReviewSheet(context, initialIssues: issues);
  }
}

class _ConfirmDeleteStep2Dialog extends StatefulWidget {
  const _ConfirmDeleteStep2Dialog();

  @override
  State<_ConfirmDeleteStep2Dialog> createState() =>
      _ConfirmDeleteStep2DialogState();
}

class _ConfirmDeleteStep2DialogState extends State<_ConfirmDeleteStep2Dialog> {
  final _ctrl = TextEditingController();

  bool get _matches {
    final v = _ctrl.text.trim().toUpperCase();
    return v == 'SİL' || v == 'SIL';
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return AlertDialog(
      title: const Text('Son onay'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Kalıcı silme işlemini onaylamak için aşağıya SİL yaz:',
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _ctrl,
            autofocus: true,
            textCapitalization: TextCapitalization.characters,
            decoration: const InputDecoration(
              hintText: 'SİL',
              border: OutlineInputBorder(),
            ),
            onChanged: (_) => setState(() {}),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('Vazgeç'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: cs.error),
          onPressed: _matches ? () => Navigator.of(context).pop(true) : null,
          child: const Text('Hesabımı Kalıcı Olarak Sil'),
        ),
      ],
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final String title;

  const _SectionHeader({required this.title});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 18, 4, 8),
      child: Text(
        title,
        style: Theme.of(context).textTheme.labelLarge?.copyWith(
          color: Theme.of(context).colorScheme.onSurfaceVariant,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
