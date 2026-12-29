import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:url_launcher/url_launcher.dart';

import '../design_system/gardrop_theme.dart';
import '../services/legal_urls.dart';

/// Explicit third-party AI data-sharing disclosure dialog.
/// Returns `true` only when the user actively taps "İzin Ver ve Devam Et".
/// Dismissing via back navigation or outside taps is disabled so silence never
/// counts as consent (Apple 5.1.2(i) & Google Play Prominent Disclosure).
Future<bool> showAiConsentDialog(BuildContext context) async {
  final result = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (_) => const AiConsentDialog(),
  );
  return result == true;
}

class AiConsentDialog extends StatelessWidget {
  const AiConsentDialog({super.key});

  Future<void> _openPrivacyPolicy() async {
    final uri = Uri.tryParse(LegalUrls.privacyPolicy);
    if (uri == null) return;
    try {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;

    return PopScope(
      canPop: false,
      child: AlertDialog(
        title: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: cs.secondary.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(LucideIcons.sparkles, size: 17, color: cs.secondary),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'Yapay Zeka Veri İzni',
                style: GardropTypography.editorial(
                  context,
                  fontSize: 20,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ],
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Bu özellik, yüklediğin kıyafet fotoğraflarını, stil notlarını ve kombin isteklerini üçüncü taraf yapay zeka sağlayıcısı olan Google Cloud Vertex AI (Gemini) servisine Avrupa (europe-west1) bölgesinde güvenli olarak iletir.',
                style: tt.bodyMedium?.copyWith(height: 1.45),
              ),
              const SizedBox(height: 10),
              Text(
                '• Verilerin yalnızca talep ettiğin etiketleme, stüdyo düzenleme, manken görseli ve kombin önerisi için işlenir.\n'
                '• Reklam veya genel yapay zeka modeli eğitimi amacıyla kullanılmaz.\n'
                '• İzin vermezsen dolap, kombin ve takvim özelliklerini manuel olarak kullanmaya devam edebilirsin.\n'
                '• İznini dilediğin zaman Ayarlar → Yapay Zeka Veri İzni bölümünden kapatabilirsin.',
                style: tt.bodySmall?.copyWith(
                  color: cs.onSurfaceVariant,
                  height: 1.48,
                ),
              ),
              const SizedBox(height: 8),
              TextButton.icon(
                style: TextButton.styleFrom(
                  padding: EdgeInsets.zero,
                  visualDensity: VisualDensity.compact,
                ),
                onPressed: _openPrivacyPolicy,
                icon: const Icon(LucideIcons.externalLink, size: 14),
                label: const Text('Gizlilik Politikası'),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            key: const ValueKey('ai_consent_decline_button'),
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Vazgeç'),
          ),
          FilledButton(
            key: const ValueKey('ai_consent_grant_button'),
            style: FilledButton.styleFrom(
              backgroundColor: cs.secondary,
              foregroundColor: cs.onSecondary,
            ),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('İzin Ver ve Devam Et'),
          ),
        ],
      ),
    );
  }
}
