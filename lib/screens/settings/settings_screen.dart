import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../providers/wardrobe_provider.dart';
import '../../providers/outfit_provider.dart';
import '../../services/backup_service.dart';
import '../../services/seed_service.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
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
            onTap: _exportBackup,
          ),
          ListTile(
            leading: const Icon(Icons.restore),
            title: const Text('Yedeği İçe Aktar'),
            subtitle: const Text('JSON yedek dosyasından verileri geri yükle'),
            onTap: _importBackup,
          ),
          const Divider(),

          const _SectionHeader(title: 'Geliştirici'),
          ListTile(
            leading: const Icon(Icons.dataset),
            title: const Text('Test Verisi Yükle'),
            subtitle: const Text('Örnek kıyafetler ve kombinler ekle'),
            onTap: _loadSeedData,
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

  Future<void> _exportBackup() async {
    try {
      await BackupService.exportBackup();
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

  Future<void> _loadSeedData() async {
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

    if (confirmed != true || !mounted) return;

    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('Test verisi yükleniyor...')));

    try {
      await SeedService.seed();
      if (!mounted) return;
      final wardrobeProvider = context.read<WardrobeProvider>();
      final outfitProvider = context.read<OutfitProvider>();
      await wardrobeProvider.loadItems();
      if (!mounted) return;
      await outfitProvider.loadOutfits();
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Test verisi yüklendi ✓')));
    } catch (e) {
      if (!mounted) return;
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
