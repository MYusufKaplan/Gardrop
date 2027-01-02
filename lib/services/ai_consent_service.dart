import 'dart:async';

import 'package:flutter/material.dart';

import '../widgets/ai_consent_dialog.dart';
import 'analytics_service.dart';
import 'storage_helper.dart';

/// Persists and coordinates explicit user consent before sending garment photos
/// or styling prompts to Google Cloud Vertex AI (Gemini).
/// Complies with Apple Guideline 5.1.2(i) and Google Play Prominent Disclosure.
class AiConsentService {
  static const _storageKey = 'ruella_ai_consent';
  static Completer<bool>? _pendingPrompt;

  static String? get status {
    final raw = readLocalValue(_storageKey)?.trim().toLowerCase();
    if (raw == 'granted' || raw == 'declined') return raw;
    return null;
  }

  static bool get isGranted => status == 'granted';
  static bool get isDeclined => status == 'declined';

  static void setLocalStatus(String? value) {
    final clean = value?.trim().toLowerCase();
    if (clean == 'granted' || clean == 'declined') {
      writeLocalValue(_storageKey, clean!);
    } else {
      removeLocalValue(_storageKey);
    }
  }

  static void syncFromServer(String? serverStatus) {
    final clean = serverStatus?.trim().toLowerCase();
    if (clean == 'granted' || clean == 'declined') {
      writeLocalValue(_storageKey, clean!);
    }
  }

  static void clearLocal() {
    removeLocalValue(_storageKey);
  }

  /// Ensures explicit opt-in consent before any third-party AI call.
  /// Concurrent foreground calls coalesce into a single modal dialog.
  static Future<bool> ensureConsent({
    required GlobalKey<NavigatorState> navigatorKey,
    bool isBackground = false,
    Future<void> Function(bool granted)? onDecision,
  }) async {
    if (isGranted) return true;
    if (isBackground) return false;

    final existing = _pendingPrompt;
    if (existing != null && !existing.isCompleted) {
      return existing.future;
    }

    final context = navigatorKey.currentContext;
    if (context == null) return false;

    final completer = Completer<bool>();
    _pendingPrompt = completer;

    try {
      AnalyticsService.logEvent('ai_consent_prompted', category: 'privacy');
      final accepted = await showAiConsentDialog(context);
      setLocalStatus(accepted ? 'granted' : 'declined');
      AnalyticsService.logEvent(
        'ai_consent_decision',
        category: 'privacy',
        params: {'granted': accepted},
      );
      if (onDecision != null) {
        try {
          await onDecision(accepted);
        } catch (_) {}
      }
      completer.complete(accepted);
      return accepted;
    } catch (_) {
      completer.complete(false);
      return false;
    } finally {
      _pendingPrompt = null;
    }
  }
}
