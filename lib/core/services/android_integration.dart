import 'dart:io';

import 'package:flutter/services.dart';

/// Bridge to the Android host (MainActivity, Glance widget, quick settings
/// tile, Health Connect, Wear OS companion). All calls are no-ops on other
/// platforms and never throw.
class AndroidIntegration {
  AndroidIntegration._();

  static const MethodChannel _channel = MethodChannel('omni/native');
  static const MethodChannel _healthChannel = MethodChannel('omni/health_connect');
  static bool _listening = false;
  static void Function(String action)? _handler;

  static bool get isSupported => Platform.isAndroid;

  /// Returns the deep link action that started the app, if any.
  /// Examples: `quick-log`, `ai`, `body`, `settings`.
  static Future<String?> initialLink() async {
    if (!isSupported) return null;
    try {
      final link = await _channel.invokeMethod<String>('getInitialLink');
      return (link == null || link.isEmpty) ? null : link;
    } catch (_) {
      return null;
    }
  }

  /// Listens for deep links that arrive while the app is running.
  static void listen(void Function(String action) onAction) {
    if (!isSupported) return;
    _handler = onAction;
    if (_listening) return;
    _listening = true;
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'onLink') {
        final link = call.arguments?.toString();
        if (link != null && link.isNotEmpty) _handler?.call(link);
      }
      return null;
    });
  }

  /// Sends today's summary to the home screen widget.
  static Future<void> updateWidget({
    required int waterMl,
    required double sleepHours,
    required double glucoseMgDl,
  }) async {
    if (!isSupported) return;
    try {
      await _channel.invokeMethod('updateWidget', {
        'water': waterMl,
        'sleep': sleepHours,
        'glucose': glucoseMgDl,
      });
    } catch (_) {
      // Widget is optional; ignore failures.
    }
  }

  /// Sends task count and today's water to the Wear OS companion and tile.
  static Future<void> updateWearSummary({required int tasks, required int waterMl}) async {
    if (!isSupported) return;
    try {
      await _channel.invokeMethod('updateWearSummary', {'tasks': tasks, 'water': waterMl});
    } catch (_) {
      // Watch is optional; ignore failures.
    }
  }

  /// Returns log commands queued by the Watch app and clears the native queue.
  static Future<List<Map<String, dynamic>>> drainWearQueue() async {
    if (!isSupported) return const [];
    try {
      final raw = await _channel.invokeMethod<List>('drainWearQueue');
      if (raw == null) return const [];
      final out = <Map<String, dynamic>>[];
      for (final item in raw) {
        if (item is Map) out.add(Map<String, dynamic>.from(item));
      }
      return out;
    } catch (_) {
      return const [];
    }
  }

  /// Health Connect availability: `available`, `update_required`, `unavailable`
  /// or `unsupported` on non-Android hosts.
  static Future<Map<String, dynamic>> healthStatus() async {
    if (!isSupported) return {'status': 'unsupported'};
    try {
      final res = await _healthChannel.invokeMethod<Map>('status');
      return res == null ? {'status': 'unavailable'} : Map<String, dynamic>.from(res);
    } catch (_) {
      return {'status': 'unavailable'};
    }
  }

  /// Health permissions currently granted to Omni.
  static Future<List<String>> healthGranted() async {
    if (!isSupported) return const [];
    try {
      final res = await _healthChannel.invokeMethod<List>('granted');
      return res?.map((e) => e.toString()).toList() ?? const [];
    } catch (_) {
      return const [];
    }
  }

  /// Opens the Health Connect permission screen and returns granted permissions.
  static Future<List<String>> requestHealthPermissions() async {
    if (!isSupported) return const [];
    try {
      final res = await _healthChannel.invokeMethod<List>('requestPermissions');
      return res?.map((e) => e.toString()).toList() ?? const [];
    } catch (_) {
      return const [];
    }
  }

  /// Reads the last [days] days for the supported record types and returns a
  /// changes token for later incremental syncs.
  static Future<Map<String, dynamic>> healthInitialSync({int days = 30}) async {
    if (!isSupported) return {'error': 'unsupported'};
    try {
      final res = await _healthChannel.invokeMethod<Map>('initialSync', {'days': days});
      return res == null ? {'error': 'no_response'} : Map<String, dynamic>.from(res);
    } on PlatformException catch (e) {
      return {'error': e.code == 'permission' ? 'permission' : (e.message ?? e.code)};
    } catch (e) {
      return {'error': e.toString()};
    }
  }

  /// Fetches one page of incremental changes for [token].
  static Future<Map<String, dynamic>> healthChanges(String token) async {
    if (!isSupported) return {'error': 'unsupported'};
    try {
      final res = await _healthChannel.invokeMethod<Map>('changes', {'token': token});
      return res == null ? {'error': 'no_response'} : Map<String, dynamic>.from(res);
    } on PlatformException catch (e) {
      return {'error': e.message ?? e.code};
    } catch (e) {
      return {'error': e.toString()};
    }
  }
}
