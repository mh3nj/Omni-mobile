import 'dart:convert';

import 'package:flutter/material.dart';

import '../../core/i18n/app_localizations.dart';
import '../../core/storage/local_store.dart';
import '../../theme/app_colors.dart';
import '../../widgets/omni_card.dart';

const _kStoreKey = 'omni_hygiene';

class _HygieneTask {
  final String id;
  final String labelKey;
  final IconData icon;
  const _HygieneTask(this.id, this.labelKey, this.icon);
}

const _kTasks = [
  _HygieneTask('shower', 'hygiene.shower', Icons.shower_outlined),
  _HygieneTask('deodorant', 'hygiene.deodorant', Icons.air_outlined),
  _HygieneTask('perfume', 'hygiene.perfume', Icons.spa_outlined),
  _HygieneTask('teeth', 'hygiene.teeth', Icons.sentiment_satisfied_outlined),
];

String _dateKey(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

class HygieneTrackerScreen extends StatefulWidget {
  const HygieneTrackerScreen({super.key});

  @override
  State<HygieneTrackerScreen> createState() => _HygieneTrackerScreenState();
}

class _HygieneTrackerScreenState extends State<HygieneTrackerScreen> {
  Map<String, Set<String>> _log = {};
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    await LocalStore.instance.init();
    final raw = LocalStore.instance.getString(_kStoreKey);
    final Map<String, Set<String>> parsed = {};
    if (raw != null && raw.isNotEmpty) {
      try {
        final decoded = jsonDecode(raw) as Map<String, dynamic>;
        decoded.forEach((k, v) {
          parsed[k] = Set<String>.from((v as List).map((e) => e.toString()));
        });
      } catch (_) {}
    }
    setState(() {
      _log = parsed;
      _loaded = true;
    });
  }

  Future<void> _persist() async {
    final asMap = _log.map((k, v) => MapEntry(k, v.toList()));
    await LocalStore.instance.setString(_kStoreKey, jsonEncode(asMap));
  }

  bool _isDoneToday(String taskId) => _log[taskId]?.contains(_dateKey(DateTime.now())) ?? false;

  int _streakFor(String taskId) {
    final dates = _log[taskId];
    if (dates == null || dates.isEmpty) return 0;
    var streak = 0;
    var cursor = DateTime.now();
    if (!dates.contains(_dateKey(cursor))) cursor = cursor.subtract(const Duration(days: 1));
    while (dates.contains(_dateKey(cursor))) {
      streak++;
      cursor = cursor.subtract(const Duration(days: 1));
    }
    return streak;
  }

  Future<void> _toggleToday(String taskId) async {
    final today = _dateKey(DateTime.now());
    setState(() {
      final set = _log.putIfAbsent(taskId, () => <String>{});
      if (set.contains(today)) {
        set.remove(today);
      } else {
        set.add(today);
      }
    });
    await _persist();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    if (!_loaded) {
      return Scaffold(
        backgroundColor: c.bgPrimary,
        appBar: AppBar(title: Text(context.t('hygiene.title'))),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    return Scaffold(
      backgroundColor: c.bgPrimary,
      appBar: AppBar(title: Text(context.t('hygiene.title'))),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(context.t('common.today'), style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5, color: c.textPrimary)),
            const SizedBox(height: 10),
            for (final task in _kTasks)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: OmniCard(
                  child: Row(
                    children: [
                      Icon(task.icon, size: 18, color: c.textSecondary),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(context.t(task.labelKey), style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5, color: c.textPrimary)),
                            Text('${_streakFor(task.id)} ${context.t('common.days')}', style: TextStyle(fontSize: 11.5, color: c.textTertiary)),
                          ],
                        ),
                      ),
                      GestureDetector(
                        onTap: () => _toggleToday(task.id),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 150),
                          width: 28,
                          height: 28,
                          decoration: BoxDecoration(
                            color: _isDoneToday(task.id) ? c.brand : Colors.transparent,
                            border: Border.all(color: _isDoneToday(task.id) ? c.brand : c.borderMedium, width: 1.6),
                            borderRadius: BorderRadius.circular(9),
                          ),
                          child: _isDoneToday(task.id) ? Icon(Icons.check, size: 17, color: c.brandInk) : null,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
