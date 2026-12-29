import 'package:flutter/services.dart';

import 'storage_helper.dart';

/// Native Android opt-in morning reminder wrapper (zero external plugin deps).
class ReminderService {
  static const _channel = MethodChannel('app.ruella.mobile/reminders');
  static const _enabledKey = 'ruella_morning_reminder_enabled';
  static const _hourKey = 'ruella_morning_reminder_hour';
  static const _minuteKey = 'ruella_morning_reminder_minute';

  static bool get isEnabled => readLocalValue(_enabledKey) == 'true';

  static int get hour =>
      (int.tryParse(readLocalValue(_hourKey) ?? '') ?? 8).clamp(0, 23);

  static int get minute =>
      (int.tryParse(readLocalValue(_minuteKey) ?? '') ?? 0).clamp(0, 59);

  static String get formattedTime =>
      '${hour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')}';

  static Future<bool> setEnabled(bool enabled, {int? h, int? m}) async {
    final targetHour = (h ?? hour).clamp(0, 23);
    final targetMinute = (m ?? minute).clamp(0, 59);

    writeLocalValue(_hourKey, '$targetHour');
    writeLocalValue(_minuteKey, '$targetMinute');

    if (!enabled) {
      writeLocalValue(_enabledKey, 'false');
      try {
        await _channel.invokeMethod<bool>('cancelMorning');
      } catch (_) {}
      return true;
    }

    writeLocalValue(_enabledKey, 'true');
    try {
      final ok = await _channel.invokeMethod<bool>('scheduleMorning', {
        'hour': targetHour,
        'minute': targetMinute,
      });
      if (ok == false) {
        writeLocalValue(_enabledKey, 'false');
        return false;
      }
      return ok ?? true;
    } catch (_) {
      // Unsupported platform (web/desktop/unit test)
      return true;
    }
  }
}
