import 'package:flutter/material.dart';

import '../../core/i18n/app_localizations.dart';
import '../../core/services/reminder_notifications.dart';
import '../../core/storage/local_store.dart';
import '../../theme/app_colors.dart';
import '../../widgets/omni_card.dart';

/// Local reminders list. Stores entries under `omni_reminders` so backups
/// and LAN sync carry them like other Omni data, and schedules Android
/// notifications with sound through AlarmManager.
class RemindersScreen extends StatefulWidget {
  const RemindersScreen({super.key});

  @override
  State<RemindersScreen> createState() => _RemindersScreenState();
}

class _RemindersScreenState extends State<RemindersScreen> {
  List<Map<String, dynamic>> _items = [];
  bool _loaded = false;

  static const String _storeKey = 'omni_reminders';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    await LocalStore.instance.init();
    final items = LocalStore.instance
        .getList(_storeKey)
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
    if (!mounted) return;
    setState(() {
      _items = items;
      _loaded = true;
    });
    // Re-arm alarms after an app update/reinstall.
    await ReminderNotifications.syncAll(items);
  }

  Future<void> _persist() async {
    await LocalStore.instance.setList(_storeKey, _items);
  }

  Future<void> _addReminder() async {
    final result = await showDialog<Map<String, String>>(
      context: context,
      builder: (_) => const _AddReminderDialog(),
    );
    if (result == null || !mounted) return;
    final title = (result['label'] ?? '').trim();
    final time = result['time'] ?? '09:00';
    if (title.isEmpty) return;
    final now = DateTime.now();
    final entry = <String, dynamic>{
      'id': now.millisecondsSinceEpoch.toString(),
      'label': title,
      'title': title,
      'time': time,
      'enabled': true,
      'createdAt': now.toIso8601String(),
    };
    setState(() => _items.insert(0, entry));
    await _persist();
    await ReminderNotifications.requestPermission();
    await ReminderNotifications.schedule(entry);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('${context.t('reminders.save')}: $title · $time')),
    );
  }

  Future<void> _toggle(int index, bool value) async {
    setState(() => _items[index]['enabled'] = value);
    await _persist();
    final item = _items[index];
    if (value) {
      await ReminderNotifications.requestPermission();
      await ReminderNotifications.schedule(item);
    } else {
      await ReminderNotifications.cancel(item['id']?.toString() ?? '');
    }
  }

  Future<void> _delete(int index) async {
    final item = _items[index];
    setState(() => _items.removeAt(index));
    await _persist();
    await ReminderNotifications.cancel(item['id']?.toString() ?? '');
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Scaffold(
      backgroundColor: c.bgPrimary,
      appBar: AppBar(title: Text(context.t('reminders.title'))),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _addReminder,
        icon: const Icon(Icons.alarm_add_outlined),
        label: Text(context.t('reminders.add')),
        backgroundColor: c.brand,
        foregroundColor: c.brandInk,
      ),
      body: !_loaded
          ? Center(child: CircularProgressIndicator(color: c.brand))
          : _items.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(32),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 72,
                          height: 72,
                          decoration: BoxDecoration(
                              color: c.bgTertiary,
                              borderRadius: BorderRadius.circular(20)),
                          child: Icon(Icons.alarm_outlined,
                              size: 30, color: c.textSecondary),
                        ),
                        const SizedBox(height: 16),
                        Text(
                          context.t('reminders.empty'),
                          style:
                              TextStyle(color: c.textSecondary, fontSize: 14),
                        ),
                      ],
                    ),
                  ),
                )
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
                  itemCount: _items.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    final item = _items[index];
                    final enabled = item['enabled'] != false;
                    return OmniCard(
                      child: Row(
                        children: [
                          Icon(Icons.alarm_on_outlined,
                              size: 20, color: enabled ? c.brand : c.textMuted),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  (item['label'] ?? item['title'] ?? '')
                                      .toString(),
                                  style: TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w700,
                                    color:
                                        enabled ? c.textPrimary : c.textMuted,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '${item['time'] ?? ''} · ${context.t(enabled ? 'reminders.enabled' : 'reminders.disabled')}',
                                  style: TextStyle(
                                      fontSize: 11.5, color: c.textSecondary),
                                ),
                              ],
                            ),
                          ),
                          Switch(
                            value: enabled,
                            activeThumbColor: c.brand,
                            onChanged: (v) => _toggle(index, v),
                          ),
                          IconButton(
                            tooltip: context.t('reminders.delete'),
                            icon: Icon(Icons.delete_outline,
                                color: c.statusBad, size: 20),
                            onPressed: () => _delete(index),
                          ),
                        ],
                      ),
                    );
                  },
                ),
    );
  }
}

class _AddReminderDialog extends StatefulWidget {
  const _AddReminderDialog();

  @override
  State<_AddReminderDialog> createState() => _AddReminderDialogState();
}

class _AddReminderDialogState extends State<_AddReminderDialog> {
  final _titleCtrl = TextEditingController();
  TimeOfDay _time = const TimeOfDay(hour: 9, minute: 0);

  @override
  void dispose() {
    _titleCtrl.dispose();
    super.dispose();
  }

  String get _timeText =>
      '${_time.hour.toString().padLeft(2, '0')}:${_time.minute.toString().padLeft(2, '0')}';

  Future<void> _pickTime() async {
    final picked = await showTimePicker(context: context, initialTime: _time);
    if (picked != null && mounted) setState(() => _time = picked);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return AlertDialog(
      title: Text(context.t('reminders.add')),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: _titleCtrl,
            autofocus: true,
            textInputAction: TextInputAction.done,
            decoration: InputDecoration(
              labelText: context.t('reminders.label_hint'),
              border:
                  OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
            ),
          ),
          const SizedBox(height: 12),
          InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: _pickTime,
            child: InputDecorator(
              decoration: InputDecoration(
                labelText: context.t('reminders.time'),
                border:
                    OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                suffixIcon: Icon(Icons.access_time, color: c.brand),
              ),
              child: Text(_timeText,
                  style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: c.textPrimary)),
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(context.t('common.cancel')),
        ),
        TextButton(
          onPressed: () {
            final title = _titleCtrl.text.trim();
            if (title.isEmpty) return;
            Navigator.of(context).pop({'label': title, 'time': _timeText});
          },
          child: Text(context.t('reminders.save')),
        ),
      ],
    );
  }
}
