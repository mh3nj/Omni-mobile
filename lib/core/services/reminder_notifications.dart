import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Bridges saved reminders to Android AlarmManager + notification channel.
/// Safe no-op on web, desktop and in tests.
class ReminderNotifications {
  ReminderNotifications._();

  static const MethodChannel _channel = MethodChannel('omni/native');
  static bool get _supported => !kIsWeb && Platform.isAndroid;

  static (int, int) _parseTime(String time) {
    final parts = time.split(':');
    final hour = parts.isNotEmpty ? int.tryParse(parts[0]) ?? 9 : 9;
    final minute = parts.length > 1 ? int.tryParse(parts[1]) ?? 0 : 0;
    return (hour.clamp(0, 23), minute.clamp(0, 59));
  }

  static Future<void> requestPermission() async {
    if (!_supported) return;
    try {
      await _channel.invokeMethod('requestReminderPermission');
    } catch (_) {}
  }

  static Future<void> schedule(Map<String, dynamic> item) async {
    if (!_supported) return;
    final id = item['id']?.toString() ?? '';
    if (id.isEmpty) return;
    final (hour, minute) = _parseTime(item['time']?.toString() ?? '09:00');
    try {
      await _channel.invokeMethod('scheduleReminder', {
        'id': id,
        'title': item['label']?.toString() ??
            item['title']?.toString() ??
            'Omni reminder',
        'hour': hour,
        'minute': minute,
      });
    } catch (_) {}
  }

  static Future<void> cancel(String id) async {
    if (!_supported || id.isEmpty) return;
    try {
      await _channel.invokeMethod('cancelReminder', {'id': id});
    } catch (_) {}
  }

  static Future<void> syncAll(List<Map<String, dynamic>> items) async {
    if (!_supported) return;
    for (final item in items) {
      final id = item['id']?.toString() ?? '';
      if (id.isEmpty) continue;
      if (item['enabled'] == false) {
        await cancel(id);
      } else {
        await schedule(item);
      }
    }
  }
}
