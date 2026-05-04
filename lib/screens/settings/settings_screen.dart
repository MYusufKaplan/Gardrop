import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../providers/wardrobe_provider.dart';
import '../../providers/outfit_provider.dart';
import '../../services/backup_service.dart';
import '../../services/seed_service.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Ayarlar')),
      body: ListView(
        children: [
          const _SectionHeader(title: 'Veri Yönetimi'),
          ListTile(
            leading: const Icon(Icons.backup),
            title: const Text('Yedeği Dışa Aktar'),
            subtitle: const Text('Tüm verileri JSON dosyası olarak kaydet'),
            onTap: () => _exportBackup(context),
          ),
          const Divider(),

          const _SectionHeader(title: 'Geliştirici'),
          ListTile(
            leading: const Icon(Icons.dataset),
            title: const Text('Test Verisi Yükle'),
            subtitle: const Text('Örnek kıyafetler ve kombinler ekle'),
            onTap: () => _loadSeedData(context),
          ),
          const Divider(),

          const _SectionHeader(title: 'Hakkında'),
          ListTile(
            leading: const Icon(Icons.info_outline),
            title: const Text('Gardırop'),
            subtitle: const Text('Sürüm 1.0.0'),
          ),
          ListTile(
            leading: const Icon(Icons.privacy_tip_outlined),
            title: const Text('Gizlilik'),
            subtitle: const Text(
              'Tüm veriler telefonunda saklanır. '
              'Hiçbir veri internete gönderilmez.',
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _exportBackup(BuildContext context) async {
    try {
      await BackupService.exportBackup();
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Yedekleme hatası: $e')));
      }
    }
  }

  Future<void> _loadSeedData(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Test Verisi Yükle'),
        content: const Text(
          'Örnek kıyafetler ve kombinler eklenecek. Devam etmek istiyor musun?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('İptal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Yükle'),
          ),
        ],
      ),
    );

    if (confirmed != true || !context.mounted) return;

    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('Test verisi yükleniyor...')));

    try {
      await SeedService.seed();
      if (!context.mounted) return;
      await context.read<WardrobeProvider>().loadItems();
      await context.read<OutfitProvider>().loadOutfits();
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Test verisi yüklendi ✓')));
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Hata: $e')));
    }
  }
}

class _SectionHeader extends StatelessWidget {
  final String title;

  const _SectionHeader({required this.title});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 24, 16, 8),
      child: Text(
        title,
        style: Theme.of(context).textTheme.titleSmall?.copyWith(
          color: Theme.of(context).colorScheme.primary,
        ),
      ),
    );
  }
}
