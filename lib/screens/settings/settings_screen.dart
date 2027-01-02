import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../design_system/gardrop_components.dart';
import '../../l10n/l10n_helper.dart';
import '../../models/clothing_item.dart';
import '../../models/outfit.dart';
import '../../providers/auth_provider.dart';
import '../../providers/billing_provider.dart';
import '../../providers/custom_tags_provider.dart';
import '../../providers/wardrobe_provider.dart';
import '../../providers/calendar_provider.dart';
import '../../providers/outfit_provider.dart';
import '../../providers/profile_provider.dart';
import '../../services/analytics_service.dart';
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

  String _providerLabel(BuildContext context, String? provider) {
    switch (provider) {
      case 'google.com':
        return context.l10n.settingsConnectedGoogle;
      case 'apple.com':
        return context.l10n.settingsConnectedApple;
      default:
        return context.l10n.settingsActiveSession;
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
        title: Text(ctx.l10n.settingsDeleteTitle),
        content: Text(
          hasIosSubscriptionNote
              ? '${ctx.l10n.settingsDeleteBody}${ctx.l10n.settingsDeleteIosSubNote}'
              : ctx.l10n.settingsDeleteBody,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(ctx.l10n.commonDismiss),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: cs.error),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(ctx.l10n.commonContinue),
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
    AnalyticsService.logEvent('backup_imported', category: 'data');

    try {
      await context.read<AuthProvider>().deleteAccount();
      if (!mounted) return;
      _resetAllDataProviders();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            context.l10n.settingsDeleteFailed(
              e.toString().replaceFirst('Exception: ', ''),
            ),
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
                ? context.l10n.settingsAppleAccount
                : (auth.username?.trim() ?? '');
    final subtitleParts = <String>[
      if (email.isNotEmpty && primaryLabel != email) email,
      _providerLabel(context, provider),
    ];
    final missingCount = wardrobe.allItems.where(_needsBackfill).length;

    return Scaffold(
      appBar: AppBar(title: Text(context.l10n.settingsTitle)),
      body: ListView(
        padding: EdgeInsets.fromLTRB(
          16,
          8,
          16,
          24 + MediaQuery.paddingOf(context).bottom,
        ),
        children: [
          _SectionHeader(title: context.l10n.settingsSectionAccount),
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
                    title: Text(context.l10n.settingsAdminTitle),
                    subtitle: Text(context.l10n.settingsAdminSub),
                    trailing: const Icon(LucideIcons.chevronRight, size: 16),
                    onTap: () => context.push('/admin'),
                  ),
                  const Divider(height: 1),
                ],
                ListTile(
                  leading: const Icon(LucideIcons.logOut),
                  title: Text(context.l10n.settingsSignOut),
                  subtitle: Text(context.l10n.settingsSignOutSub),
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
                    _SectionHeader(title: context.l10n.settingsSectionMembership),
                    GardropSectionCard(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: ListTile(
                        leading: Icon(LucideIcons.crown, color: cs.secondary),
                        title: Row(
                          children: [
                            const Text('Ruella Unlimited'),
                            const SizedBox(width: 8),
                            PlusPill(label: context.l10n.commonUnlimited),
                          ],
                        ),
                        subtitle: Text(context.l10n.settingsUnlimitedSub),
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
                  _SectionHeader(title: context.l10n.settingsSectionBilling),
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
                              Text(
                                isPlus
                                    ? context.l10n.plusTitle
                                    : context.l10n.settingsFreePlan,
                              ),
                              if (isPlus) ...[
                                const SizedBox(width: 8),
                                PlusPill(label: context.l10n.commonActive),
                              ],
                            ],
                          ),
                          subtitle: Text(
                            billing == null
                                ? context.l10n.settingsPlanFallbackSub
                                : context.l10n.settingsPlanCreditsSub(
                                    total,
                                    monthly,
                                    pack,
                                  ),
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
                            title: Text(
                              context.l10n.settingsWelcomeCreditsTitle,
                            ),
                            subtitle: Text(
                              context.l10n.settingsWelcomeCreditsSub(
                                itemsNeeded,
                              ),
                            ),
                          ),
                        ],
                        const Divider(height: 1),
                        ListTile(
                          leading: const Icon(LucideIcons.plusCircle),
                          title: Text(context.l10n.settingsBuyCredits),
                          subtitle: Text(context.l10n.settingsBuyCreditsSub),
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
                            isPlus
                                ? context.l10n.settingsPlanDetails
                                : context.l10n.settingsUpgradePlus,
                          ),
                          subtitle: Text(context.l10n.settingsUpgradePlusSub),
                          trailing: const Icon(
                            LucideIcons.chevronRight,
                            size: 16,
                          ),
                          onTap: () => showRuellaPlusSheet(context),
                        ),
                        const Divider(height: 1),
                        ListTile(
                          leading: const Icon(LucideIcons.externalLink),
                          title: Text(context.l10n.settingsManageSub),
                          subtitle: Text(
                            (!kIsWeb &&
                                    defaultTargetPlatform == TargetPlatform.iOS)
                                ? context.l10n.settingsManageSubIos
                                : context.l10n.settingsManageSubAndroid,
                          ),
                          trailing: const Icon(
                            LucideIcons.chevronRight,
                            size: 16,
                          ),
                          onTap: () {
                            AnalyticsService.logEvent(
                              'manage_subscription_clicked',
                              category: 'billing',
                            );
                            _openLegalUrl(
                              (!kIsWeb &&
                                      defaultTargetPlatform == TargetPlatform.iOS)
                                  ? 'https://apps.apple.com/account/subscriptions'
                                  : 'https://play.google.com/store/account/subscriptions?package=app.ruella.mobile',
                            );
                          },
                        ),
                        const Divider(height: 1),
                        ListTile(
                          leading: const Icon(LucideIcons.rotateCcw),
                          title: Text(context.l10n.plusRestore),
                          onTap: () async {
                            final b = BillingProvider.maybeOf(
                              context,
                              listen: false,
                            );
                            if (b == null) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    context.l10n.commonStoreConnectError,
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
                                SnackBar(
                                  content: Text(
                                    context.l10n.commonStoreConnectError,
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
                                      ? context.l10n.commonRestoreChecked
                                      : (res.message ??
                                          context.l10n.commonRestoreFailed),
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

          _SectionHeader(title: context.l10n.settingsSectionPreferences),
          GardropSectionCard(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(
              children: [
                Builder(
                  builder: (context) {
                    final profile = context.watch<ProfileProvider>();
                    return Padding(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              Icon(
                                LucideIcons.globe,
                                color: cs.onSurfaceVariant,
                              ),
                              const SizedBox(width: 16),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      context.l10n.settingsLanguage,
                                      style: Theme.of(
                                        context,
                                      ).textTheme.bodyLarge,
                                    ),
                                    Text(
                                      context.l10n.settingsLanguageSub,
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodyMedium
                                          ?.copyWith(
                                            color: cs.onSurfaceVariant,
                                          ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          SegmentedButton<AppLanguageMode>(
                            key: const ValueKey('language_mode_selector'),
                            showSelectedIcon: false,
                            segments: [
                              ButtonSegment(
                                value: AppLanguageMode.system,
                                label: Text(
                                  context.l10n.settingsLanguageSystem,
                                ),
                              ),
                              ButtonSegment(
                                value: AppLanguageMode.tr,
                                label: Text(context.l10n.settingsLanguageTr),
                              ),
                              ButtonSegment(
                                value: AppLanguageMode.en,
                                label: Text(context.l10n.settingsLanguageEn),
                              ),
                            ],
                            selected: {profile.languageMode},
                            onSelectionChanged: (s) =>
                                profile.setLanguageMode(s.first),
                          ),
                        ],
                      ),
                    );
                  },
                ),
                const Divider(height: 1),
                Builder(
                  builder: (context) {
                    final profile = context.watch<ProfileProvider>();
                    return ListTile(
                      leading: const Icon(LucideIcons.user),
                      title: Text(context.l10n.settingsStyleProfile),
                      subtitle: Text(
                        profile.isMen
                            ? context.l10n.settingsProfileMen
                            : profile.hijabiMode
                                ? context.l10n.settingsProfileWomenOn
                                : context.l10n.settingsProfileWomenOff,
                      ),
                      trailing: SegmentedButton<String>(
                        showSelectedIcon: false,
                        segments: [
                          ButtonSegment(
                            value: 'women',
                            label: Text(context.l10n.commonWomen),
                          ),
                          ButtonSegment(
                            value: 'men',
                            label: Text(context.l10n.commonMen),
                          ),
                        ],
                        selected: {profile.gender},
                        onSelectionChanged: (s) async {
                          try {
                            await profile.setGender(s.first);
                          } catch (e) {
                            if (!context.mounted) return;
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  context.l10n.settingsProfileError('$e'),
                                ),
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
                          title: Text(context.l10n.onboardingHijabiTitle),
                          subtitle: Text(context.l10n.onboardingHijabiSub),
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
                      PaperToneMode.auto => context.l10n.settingsPaperAuto,
                      PaperToneMode.daylight => context.l10n.settingsPaperDay,
                      PaperToneMode.candlelight =>
                        context.l10n.settingsPaperCandle,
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
                                      context.l10n.settingsPaperTone,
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
                            segments: [
                              ButtonSegment(
                                value: PaperToneMode.auto,
                                label: Text(context.l10n.commonAuto),
                              ),
                              ButtonSegment(
                                value: PaperToneMode.daylight,
                                label: Text(
                                  context.l10n.settingsPaperDayShort,
                                ),
                              ),
                              ButtonSegment(
                                value: PaperToneMode.candlelight,
                                label: Text(
                                  context.l10n.settingsPaperCandleShort,
                                ),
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
                  title: Text(context.l10n.settingsMorningReminder),
                  subtitle: Text(
                    _reminderEnabled
                        ? context.l10n.settingsMorningReminderOn(
                            ReminderService.formattedTime,
                          )
                        : context.l10n.settingsMorningReminderOff,
                  ),
                  value: _reminderEnabled,
                  onChanged: (v) async {
                    final ok = await ReminderService.setEnabled(v);
                    if (!mounted) return;
                    setState(() => _reminderEnabled = v && ok);
                    AnalyticsService.logEvent(
                      'reminder_toggled',
                      category: 'settings',
                      params: {'enabled': v && ok},
                    );
                    if (v && !ok) {
                      ScaffoldMessenger.of(this.context).showSnackBar(
                        SnackBar(
                          content: Text(
                            this.context.l10n.settingsReminderPermDenied,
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
                    title: Text(context.l10n.settingsReminderTime),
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
                  title: Text(context.l10n.settingsWeatherCity),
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
                      title: Text(context.l10n.settingsNoRepeatTitle),
                      subtitle: Text(
                        cal.noRepeatDays == 0
                            ? context.l10n.commonOff
                            : context.l10n.settingsNoRepeatSub(
                                cal.noRepeatDays,
                              ),
                      ),
                      trailing: DropdownButton<int>(
                        value: [0, 3, 5, 7, 14].contains(cal.noRepeatDays)
                            ? cal.noRepeatDays
                            : 7,
                        underline: const SizedBox.shrink(),
                        items: [
                          DropdownMenuItem(
                            value: 0,
                            child: Text(context.l10n.commonOff),
                          ),
                          DropdownMenuItem(
                            value: 3,
                            child: Text(context.l10n.commonDaysLabel(3)),
                          ),
                          DropdownMenuItem(
                            value: 5,
                            child: Text(context.l10n.commonDaysLabel(5)),
                          ),
                          DropdownMenuItem(
                            value: 7,
                            child: Text(context.l10n.commonDaysLabel(7)),
                          ),
                          DropdownMenuItem(
                            value: 14,
                            child: Text(context.l10n.commonDaysLabel(14)),
                          ),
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

          _SectionHeader(title: context.l10n.settingsSectionSmartTools),
          GardropSectionCard(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(
              children: [
                ListTile(
                  leading: Icon(LucideIcons.sparkles, color: cs.secondary),
                  title: Row(
                    children: [
                      Flexible(
                        child: Text(context.l10n.settingsBackfillTitle),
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
                        ? context.l10n.settingsBackfillDone
                        : context.l10n.settingsBackfillPending(missingCount),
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
                      Flexible(
                        child: Text(context.l10n.settingsAuditTitle),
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
                  subtitle: Text(context.l10n.settingsAuditSub),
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
                          Flexible(
                            child: Text(
                              context.l10n.settingsBatchMannequinTitle,
                            ),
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
                            ? context.l10n.settingsBatchMannequinDone
                            : (b?.isUnlimited == true
                                ? context.l10n.settingsBatchMannequinMissing(
                                    missingMannequins.length,
                                  )
                                : context.l10n.settingsBatchMannequinMissingCost(
                                    missingMannequins.length,
                                  )),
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

          _SectionHeader(title: context.l10n.settingsSectionData),
          GardropSectionCard(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(
              children: [
                Builder(
                  builder: (tileCtx) => ListTile(
                    leading: const Icon(LucideIcons.upload),
                    title: Text(context.l10n.settingsExportTitle),
                    subtitle: Text(context.l10n.settingsExportSub),
                    onTap: () => _exportBackup(tileCtx),
                  ),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(LucideIcons.download),
                  title: Text(context.l10n.settingsImportTitle),
                  subtitle: Text(context.l10n.settingsImportSub),
                  onTap: _importBackup,
                ),
              ],
            ),
          ),

          _SectionHeader(title: context.l10n.settingsSectionAbout),
          GardropSectionCard(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(LucideIcons.info),
                  title: Text(context.l10n.appName),
                  subtitle: Text(context.l10n.settingsVersion),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(LucideIcons.compass),
                  title: Text(context.l10n.settingsReplayOnboarding),
                  subtitle: Text(context.l10n.settingsReplayOnboardingSub),
                  trailing: const Icon(LucideIcons.chevronRight, size: 16),
                  onTap: () => context.push('/welcome'),
                ),
                const Divider(height: 1),
                Builder(
                  builder: (context) {
                    final profile = context.watch<ProfileProvider>();
                    return SwitchListTile(
                      secondary: Icon(LucideIcons.sparkles, color: cs.secondary),
                      title: Text(context.l10n.settingsAiConsentTitle),
                      subtitle: Text(context.l10n.settingsAiConsentSub),
                      value: profile.aiConsentGranted,
                      onChanged: (v) => profile.setAiConsent(v),
                    );
                  },
                ),
                const Divider(height: 1),
                Builder(
                  builder: (context) {
                    final profile = context.watch<ProfileProvider>();
                    return SwitchListTile(
                      secondary: const Icon(LucideIcons.activity),
                      title: Text(context.l10n.settingsAnalyticsTitle),
                      subtitle: Text(context.l10n.settingsAnalyticsSub),
                      value: !profile.analyticsOptOut,
                      onChanged: (v) => profile.setAnalyticsOptOut(!v),
                    );
                  },
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(LucideIcons.shieldCheck),
                  title: Text(context.l10n.settingsPrivacyTitle),
                  subtitle: Text(context.l10n.settingsPrivacySub),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(LucideIcons.mail),
                  title: Text(context.l10n.settingsSupportTitle),
                  subtitle: const Text('ruella.app'),
                  trailing: const Icon(LucideIcons.externalLink, size: 16),
                  onTap: () => _openLegalUrl(
                    'https://ruella.app/',
                  ),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(LucideIcons.shield),
                  title: Text(context.l10n.commonPrivacyPolicy),
                  trailing: const Icon(LucideIcons.externalLink, size: 16),
                  onTap: () => _openLegalUrl(LegalUrls.privacyPolicy),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(LucideIcons.fileText),
                  title: Text(context.l10n.commonTermsOfService),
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
                context.l10n.settingsDeleteAccount,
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
    AnalyticsService.logEvent('backup_exported', category: 'data');
    try {
      await BackupService.exportBackup(
        sharePositionOrigin: FileShareHelper.originFromContext(originContext),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(
        SnackBar(content: Text(context.l10n.settingsExportError('$e'))),
      );
    }
  }

  Future<void> _importBackup() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(ctx.l10n.settingsImportTitle),
        content: Text(ctx.l10n.settingsImportBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(ctx.l10n.commonCancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(ctx.l10n.settingsImportPick),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;
    AnalyticsService.logEvent('backup_imported', category: 'data');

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
        ).showSnackBar(
          SnackBar(content: Text(context.l10n.settingsImportSuccess(count))),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.l10n.settingsImportEmpty)),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(
        SnackBar(content: Text(context.l10n.settingsImportError('$e'))),
      );
    }
  }

  Future<void> _editWeatherCity() async {
    final controller = TextEditingController(
      text: WeatherService.getSavedCity(),
    );
    final result = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(ctx.l10n.settingsWeatherCity),
        content: TextField(
          controller: controller,
          decoration: InputDecoration(
            labelText: ctx.l10n.settingsCityLabel,
            hintText: ctx.l10n.settingsCityHint,
            border: const OutlineInputBorder(),
          ),
          autofocus: true,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(ctx.l10n.commonCancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, controller.text.trim()),
            child: Text(ctx.l10n.commonSave),
          ),
        ],
      ),
    );
    WidgetsBinding.instance.addPostFrameCallback((_) => controller.dispose());
    if (result != null && result.isNotEmpty && mounted) {
      WeatherService.setSavedCity(result);
      AnalyticsService.logEvent('weather_city_changed', category: 'settings');
      setState(() {});
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.l10n.settingsCityUpdated(result))),
      );
    }
  }

  Future<void> _runAiBackfill(int totalMissing) async {
    AnalyticsService.logEvent(
      'ai_backfill_run',
      category: 'ai',
      params: {'missing_count': totalMissing},
    );
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(ctx.l10n.settingsBackfillDialogTitle),
        content: Text(ctx.l10n.settingsBackfillDialogBody(totalMissing)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(ctx.l10n.commonCancel),
          ),
          FilledButton.icon(
            onPressed: () => Navigator.pop(ctx, true),
            icon: const Icon(LucideIcons.sparkles, size: 16),
            label: Text(ctx.l10n.commonStart),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    final progressNotifier = ValueNotifier<String>(
      context.l10n.settingsBackfillProgress(0, totalMissing, 0),
    );
    bool cancelled = false;

    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dCtx) => PopScope(
        canPop: false,
        child: AlertDialog(
          title: Text(dCtx.l10n.settingsBackfillRunningTitle),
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
                progressNotifier.value = dCtx.l10n.settingsBackfillStopping;
              },
              child: Text(dCtx.l10n.commonStop),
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

        progressNotifier.value = AppLocale.current.settingsBackfillProgress(
          totalProcessed,
          totalMissing,
          totalUpdated,
        );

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
        SnackBar(
          content: Text(
            context.l10n.settingsBackfillPartialErr(totalUpdated, errorMsg),
          ),
        ),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            cancelled
                ? context.l10n.settingsBackfillStopped(totalUpdated)
                : context.l10n.settingsBackfillComplete(totalUpdated),
          ),
        ),
      );
    }
  }

  /// #9 Her düzeltme için onay isteyen etiket tutarlılık denetimi.
  Future<void> _runBatchMannequins(List<Outfit> targets) async {
    AnalyticsService.logEvent(
      'batch_mannequins_run',
      category: 'ai',
      params: {'target_count': targets.length},
    );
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
          title: Text(ctx.l10n.settingsBatchMannequinUnlimitedTitle),
          content: Text(
            ctx.l10n.settingsBatchMannequinUnlimitedBody(targets.length),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(ctx.l10n.commonDismiss),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(ctx.l10n.commonStart),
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
          title: Text(ctx.l10n.settingsBatchMannequinPreviewTitle),
          content: Text(
            '${ctx.l10n.settingsBatchMannequinPreviewBody(targets.length, totalCost)}\n'
            '${billing != null ? ctx.l10n.settingsBatchMannequinBalance(balance) : ''}',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, null),
              child: Text(ctx.l10n.commonDismiss),
            ),
            if (enforced && maxAffordable > 0 && maxAffordable < targets.length)
              FilledButton.tonal(
                onPressed: () => Navigator.pop(ctx, maxAffordable),
                child: Text(
                  ctx.l10n.settingsBatchMannequinFirstN(maxAffordable),
                ),
              ),
            if (!enforced || balance >= totalCost)
              FilledButton(
                onPressed: () => Navigator.pop(ctx, targets.length),
                child: Text(ctx.l10n.settingsBatchMannequinStart(totalCost)),
              )
            else
              FilledButton(
                onPressed: () {
                  Navigator.pop(ctx, null);
                  showCreditPacksSheet(context, requiredCredits: totalCost);
                },
                child: Text(ctx.l10n.settingsBuyCredits),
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
                          ? context.l10n.settingsBatchMannequinStopped(
                              done,
                              total,
                              failed,
                            )
                          : context.l10n.settingsBatchMannequinDoneSnack(
                              done - failed,
                              total,
                            ),
                    ),
                  ),
                );
              }
            });
          }

          return AlertDialog(
            title: Text(ctx.l10n.settingsBatchMannequinProgressTitle),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                LinearProgressIndicator(value: total > 0 ? done / total : null),
                const SizedBox(height: 12),
                Text(
                  '${ctx.l10n.settingsBatchMannequinProgress(done, total)}${failed > 0 ? ctx.l10n.settingsBatchMannequinFailedSuffix(failed) : ''}',
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () {
                  cancelled = true;
                },
                child: Text(ctx.l10n.commonStop),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _runTagAudit() async {
    AnalyticsService.logEvent('ai_tag_audit_run', category: 'ai');
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dCtx) => AlertDialog(
        content: Row(
          children: [
            const CircularProgressIndicator(),
            const SizedBox(width: 16),
            Expanded(child: Text(dCtx.l10n.settingsAuditRunning)),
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
        SnackBar(content: Text(context.l10n.settingsAuditError(error))),
      );
      return;
    }

    final byUid = <String, ClothingItem>{
      for (final i in context.read<WardrobeProvider>().allItems) i.uid: i,
    };
    final actionable = filterActionableAuditIssues(issues, byUid);

    if (actionable.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.l10n.settingsAuditClean)),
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
    return v == 'SİL' || v == 'SIL' || v == 'DELETE';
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
      title: Text(context.l10n.settingsDeleteStep2Title),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(context.l10n.settingsDeleteStep2Prompt),
          const SizedBox(height: 12),
          TextField(
            controller: _ctrl,
            autofocus: true,
            textCapitalization: TextCapitalization.characters,
            decoration: InputDecoration(
              hintText: context.l10n.settingsDeleteStep2Word,
              border: const OutlineInputBorder(),
            ),
            onChanged: (_) => setState(() {}),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: Text(context.l10n.commonDismiss),
        ),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: cs.error),
          onPressed: _matches ? () => Navigator.of(context).pop(true) : null,
          child: Text(context.l10n.settingsDeleteStep2Button),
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
