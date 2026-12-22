import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/i18n/app_localizations.dart';
import '../../core/storage/local_store.dart';
import '../../theme/app_colors.dart';
import '../../widgets/omni_card.dart';

const _kReadKey = 'omni_notifications_read';

class _NotificationItem {
  final String id;
  final IconData icon;
  final String titleKey;
  final String detail;
  final DateTime when;
  const _NotificationItem({required this.id, required this.icon, required this.titleKey, required this.detail, required this.when});
}

/// Like Smart Alerts, this screen owns no data of its own — it reads
/// the Pill and Doctor Appointment trackers' storage and turns
/// upcoming doses/visits into a notification-style list. Real push
/// notifications need a scheduling plugin and OS-level permissions
/// that can't be wired up (or tested) in this environment; this is
/// the in-app equivalent, showing the same information without
/// depending on it.
class NotificationCenterScreen extends StatefulWidget {
  const NotificationCenterScreen({super.key});

  @override
  State<NotificationCenterScreen> createState() => _NotificationCenterScreenState();
}

class _NotificationCenterScreenState extends State<NotificationCenterScreen> {
  List<_NotificationItem> _items = [];
  Set<String> _readIds = {};
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _compute();
  }

  Future<void> _compute() async {
    await LocalStore.instance.init();
    final items = <_NotificationItem>[];
    final now = DateTime.now();

    // Active medications due later today
    final pills = LocalStore.instance.getList('omni_pills');
    for (final p in pills) {
      if (p['active'] != true) continue;
      final name = p['name'] as String? ?? '';
      final times = List<String>.from((p['times'] as List?) ?? const []);
      for (final t in times) {
        final parts = t.split(':');
        if (parts.length != 2) continue;
        final hour = int.tryParse(parts[0]);
        final minute = int.tryParse(parts[1]);
        if (hour == null || minute == null) continue;
        final when = DateTime(now.year, now.month, now.day, hour, minute);
        if (when.isAfter(now)) {
          items.add(_NotificationItem(
            id: 'pill-${p['id']}-$t',
            icon: Icons.medication_outlined,
            titleKey: 'notifications.pill_reminder',
            detail: '$name · $t',
            when: when,
          ));
        }
      }
    }

    // Appointments in the next 7 days
    final appts = LocalStore.instance.getList('omni_appointments');
    for (final a in appts) {
      final date = DateTime.parse(a['date'] as String);
      if (date.isAfter(now) && date.difference(now).inDays <= 7) {
        items.add(_NotificationItem(
          id: 'appt-${a['id']}',
          icon: Icons.medical_services_outlined,
          titleKey: 'notifications.appointment_reminder',
          detail: '${a['doctorName']} · ${DateFormat('MMM d, HH:mm').format(date)}',
          when: date,
        ));
      }
    }

    items.sort((a, b) => a.when.compareTo(b.when));

    final readRaw = LocalStore.instance.getString(_kReadKey);
    final read = readRaw == null || readRaw.isEmpty ? <String>{} : readRaw.split(',').toSet();

    setState(() {
      _items = items;
      _readIds = read;
      _loaded = true;
    });
  }

  Future<void> _markAllRead() async {
    setState(() => _readIds = _items.map((i) => i.id).toSet());
    await LocalStore.instance.setString(_kReadKey, _readIds.join(','));
  }

  Future<void> _markRead(String id) async {
    setState(() => _readIds.add(id));
    await LocalStore.instance.setString(_kReadKey, _readIds.join(','));
  }

  Future<void> _deleteNotification(String id) async {
    setState(() {
      _items.removeWhere((i) => i.id == id);
      _readIds.remove(id);
    });
    await LocalStore.instance.setString(_kReadKey, _readIds.join(','));
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    if (!_loaded) {
      return Scaffold(
        backgroundColor: c.bgPrimary,
        appBar: AppBar(title: Text(context.t('notifications.title'))),
        body: const Center(child: CircularProgressIndicator()),
      );
    }
    final unread = _items.where((i) => !_readIds.contains(i.id)).length;

    return Scaffold(
      backgroundColor: c.bgPrimary,
      appBar: AppBar(
        title: Text(context.t('notifications.title')),
        actions: [
          if (unread > 0)
            TextButton(onPressed: _markAllRead, child: Text(context.t('notifications.mark_all_read'), style: const TextStyle(fontSize: 13))),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: _items.isEmpty
            ? Padding(
                padding: const EdgeInsets.symmetric(vertical: 60),
                child: Center(
                  child: Column(
                    children: [
                      Icon(Icons.notifications_none, size: 40, color: c.textMuted),
                      const SizedBox(height: 12),
                      Text(context.t('notifications.all_caught_up'), style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15, color: c.textPrimary)),
                      const SizedBox(height: 4),
                      Text(context.t('notifications.no_notifications'), style: TextStyle(fontSize: 12.5, color: c.textTertiary)),
                    ],
                  ),
                ),
              )
            : Column(
                children: [
                  for (final item in _items)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Opacity(
                        opacity: _readIds.contains(item.id) ? 0.55 : 1,
                        child: OmniCard(
                          child: InkWell(
                            borderRadius: BorderRadius.circular(12),
                            onTap: () {
                              _markRead(item.id);
                              if (item.id.startsWith('pill-')) {
                                Navigator.of(context).pushNamed('/pill');
                              } else if (item.id.startsWith('appt-')) {
                                Navigator.of(context).pushNamed('/doctor');
                              }
                            },
                            child: Row(
                              children: [
                                Container(
                                  width: 38,
                                  height: 38,
                                  decoration: BoxDecoration(color: c.bgTertiary, borderRadius: BorderRadius.circular(11)),
                                  child: Icon(item.icon, size: 17, color: c.brand),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(context.t(item.titleKey), style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5, color: c.textPrimary)),
                                      Text(item.detail, style: TextStyle(fontSize: 12, color: c.textTertiary)),
                                    ],
                                  ),
                                ),
                                if (!_readIds.contains(item.id))
                                  Container(width: 7, height: 7, decoration: BoxDecoration(color: c.brand, shape: BoxShape.circle)),
                                IconButton(
                                  icon: const Icon(Icons.check_circle_outline, size: 18),
                                  color: c.statusGood,
                                  onPressed: () => _markRead(item.id),
                                  tooltip: context.t('notifications.mark_read'),
                                ),
                                IconButton(
                                  icon: const Icon(Icons.delete_outline, size: 18),
                                  color: c.statusBad,
                                  onPressed: () => _deleteNotification(item.id),
                                  tooltip: context.t('notifications.delete_notification'),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
      ),
    );
  }
}
