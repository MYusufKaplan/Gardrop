import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../design_system/gardrop_components.dart';
import '../../models/clothing_item.dart';
import '../../models/outfit.dart';
import '../../providers/auth_provider.dart';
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
import '../../widgets/server_image.dart';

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
    final proceed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hesabını silmek istiyor musun?'),
        content: const Text(
          'Bu işlem geri alınamaz. Dolabındaki tüm kıyafetler, kombinler, takvim kayıtları ve yüklediğin tüm fotoğraflar kalıcı olarak silinir.',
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
                const Divider(height: 1),
                ListTile(
                  leading: Icon(LucideIcons.trash2, color: cs.error),
                  title: Text(
                    'Hesabımı Sil',
                    style: TextStyle(color: cs.error),
                  ),
                  subtitle: const Text(
                    'Tüm dolabını, fotoğraflarını ve hesabını kalıcı olarak sil',
                  ),
                  onTap: _confirmAndDeleteAccount,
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
                            'Kombin önerilerinde ve atölye araçlarında otomatik açık',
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

          const _SectionHeader(title: 'AI Atölye Araçları'),
          GardropSectionCard(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(
              children: [
                ListTile(
                  leading: Icon(LucideIcons.sparkles, color: cs.secondary),
                  title: const Text('Eksik Bilgileri AI ile Doldur'),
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
                  title: const Text('Etiket Tutarlılık Denetimi'),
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
                    return ListTile(
                      leading: Icon(LucideIcons.shirt, color: cs.secondary),
                      title: const Text('Mankensiz Kombinlere Manken Üret'),
                      subtitle: Text(
                        missingMannequins.isEmpty
                            ? 'Tüm kayıtlı kombinlerin manken fotoğrafı hazır'
                            : '${missingMannequins.length} kombinde manken fotoğrafı eksik',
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
                    subtitle: const Text(
                      'Tüm verileri JSON dosyası olarak kaydet',
                    ),
                    onTap: () => _exportBackup(tileCtx),
                  ),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(LucideIcons.download),
                  title: const Text('Yedeği İçe Aktar'),
                  subtitle: const Text(
                    'JSON yedek dosyasından verileri geri yükle',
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
                  subtitle: Text('Sürüm 1.0.0 • ruella.app'),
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
                const ListTile(
                  leading: Icon(LucideIcons.shieldCheck),
                  title: Text('Gizlilik'),
                  subtitle: Text(
                    'Verilerin sunucuda saklanır. Sadece sen erişebilirsin.',
                  ),
                ),
              ],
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
          'Bir JSON yedek dosyası seçerek verileri geri yükleyebilirsin. '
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
    final outfitProvider = context.read<OutfitProvider>();
    final total = targets.length;
    int done = 0;
    int failed = 0;
    bool cancelled = false;
    bool started = false;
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
              for (final o in targets) {
                if (cancelled || !mounted) break;
                try {
                  final path = await ApiService.generateMannequin(
                    pieceUids: o.clothingItemUids,
                    occasion: o.occasion,
                    season: o.season,
                  );
                  await outfitProvider.setMannequinImage(o, path);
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
    try {
      final res = await ApiService.auditWardrobe();
      issues = (res['issues'] as List<dynamic>? ?? const [])
          .whereType<Map<String, dynamic>>()
          .toList();
    } catch (e) {
      error = e.toString();
    } finally {
      if (mounted) Navigator.of(context, rootNavigator: true).pop();
    }

    if (!mounted) return;
    if (error != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Denetim hatası: $error')),
      );
      return;
    }

    if (issues.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Tutarsız etiket bulunamadı, harika görünüyor ✓'),
        ),
      );
      return;
    }

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => _TagAuditReviewSheet(initialIssues: issues),
    );
  }
}

class _TagAuditReviewSheet extends StatefulWidget {
  final List<Map<String, dynamic>> initialIssues;

  const _TagAuditReviewSheet({required this.initialIssues});

  @override
  State<_TagAuditReviewSheet> createState() => _TagAuditReviewSheetState();
}

class _TagAuditReviewSheetState extends State<_TagAuditReviewSheet> {
  late List<Map<String, dynamic>> _issues;

  @override
  void initState() {
    super.initState();
    _issues = List.from(widget.initialIssues);
  }

  @override
  Widget build(BuildContext context) {
    final wardrobe = context.watch<WardrobeProvider>();
    final byUid = <String, ClothingItem>{
      for (final i in wardrobe.allItems) i.uid: i,
    };

    return SafeArea(
      child: DraggableScrollableSheet(
        initialChildSize: 0.75,
        minChildSize: 0.4,
        maxChildSize: 0.92,
        expand: false,
        builder: (_, controller) => Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'Etiket Denetimi (${_issues.length} öneri)',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ),
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Kapat'),
                  ),
                ],
              ),
            ),
            Expanded(
              child: _issues.isEmpty
                  ? const Center(child: Text('Tüm öneriler incelendi ✓'))
                  : ListView.builder(
                      controller: controller,
                      padding: const EdgeInsets.all(16),
                      itemCount: _issues.length,
                      itemBuilder: (_, idx) {
                        final iss = _issues[idx];
                        final item = byUid[iss['itemUid'] as String? ?? ''];
                        if (item == null) return const SizedBox.shrink();
                        final field = iss['field'] as String? ?? '';
                        final currentVal =
                            iss['currentValue'] as String? ?? '(boş)';
                        final suggestedVal =
                            iss['suggestedValue'] as String? ?? '';
                        final reason = iss['reason'] as String? ?? '';

                        return Card(
                          margin: const EdgeInsets.only(bottom: 12),
                          child: Padding(
                            padding: const EdgeInsets.all(12),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    ClipRRect(
                                      borderRadius: BorderRadius.circular(8),
                                      child: ServerImage(
                                        imagePath: item.imagePath,
                                        width: 48,
                                        height: 48,
                                        fit: BoxFit.cover,
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            item.name,
                                            style: Theme.of(
                                              context,
                                            ).textTheme.titleSmall,
                                          ),
                                          Text(
                                            '$field: $currentVal → $suggestedVal',
                                            style: Theme.of(context)
                                                .textTheme
                                                .bodySmall
                                                ?.copyWith(
                                                  color: Theme.of(
                                                    context,
                                                  ).colorScheme.primary,
                                                  fontWeight: FontWeight.w600,
                                                ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                                if (reason.isNotEmpty) ...[
                                  const SizedBox(height: 6),
                                  Text(
                                    reason,
                                    style: Theme.of(
                                      context,
                                    ).textTheme.bodySmall,
                                  ),
                                ],
                                const SizedBox(height: 8),
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.end,
                                  children: [
                                    TextButton(
                                      onPressed: () {
                                        setState(() => _issues.removeAt(idx));
                                      },
                                      child: const Text('Reddet'),
                                    ),
                                    const SizedBox(width: 8),
                                    FilledButton.tonal(
                                      onPressed: () =>
                                          _applyFix(idx, item, field, suggestedVal),
                                      child: const Text('Onayla'),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _applyFix(
    int idx,
    ClothingItem item,
    String field,
    String suggestedVal,
  ) async {
    final provider = context.read<WardrobeProvider>();
    switch (field) {
      case 'subCategory':
        item.subCategory = suggestedVal;
        break;
      case 'fit':
        item.fit = suggestedVal;
        break;
      case 'fabric':
        item.fabric = suggestedVal;
        break;
      case 'season':
        item.seasons = suggestedVal
            .split(',')
            .map((s) => s.trim())
            .where((s) => s.isNotEmpty)
            .toList();
        break;
      case 'occasion':
        item.occasions = suggestedVal
            .split(',')
            .map((s) => s.trim())
            .where((s) => s.isNotEmpty)
            .toList();
        break;
      case 'pattern':
        item.patterns = suggestedVal
            .split(',')
            .map((s) => s.trim())
            .where((s) => s.isNotEmpty)
            .toList();
        break;
    }
    await provider.updateItem(item);
    if (mounted) {
      setState(() => _issues.removeAt(idx));
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${item.name} güncellendi ✓')),
      );
    }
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
