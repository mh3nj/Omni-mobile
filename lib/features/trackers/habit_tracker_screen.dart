import 'dart:convert';

import 'package:flutter/material.dart';

import '../../core/i18n/app_localizations.dart';
import '../../core/storage/local_store.dart';
import '../../theme/app_colors.dart';
import '../../widgets/omni_card.dart';

const _kStoreKey = 'omni_habits';

class _HabitDef {
  final String id;
  final String labelKey;
  final IconData icon;
  const _HabitDef(this.id, this.labelKey, this.icon);
}

const _kHabits = [
  _HabitDef('no_smoking', 'habits.no_smoking', Icons.smoke_free_outlined),
  _HabitDef('no_alcohol', 'habits.no_alcohol', Icons.no_drinks_outlined),
  _HabitDef('meditation', 'habits.meditation', Icons.self_improvement_outlined),
  _HabitDef('reading', 'habits.reading', Icons.menu_book_outlined),
  _HabitDef('did_sports', 'habits.did_sports', Icons.directions_run_outlined),
  _HabitDef('no_fast_food', 'habits.no_fast_food', Icons.no_food_outlined),
];

String _dateKey(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

class HabitTrackerScreen extends StatefulWidget {
  const HabitTrackerScreen({super.key});

  @override
  State<HabitTrackerScreen> createState() => _HabitTrackerScreenState();
}

class _HabitTrackerScreenState extends State<HabitTrackerScreen> {
  // habitId -> set of "yyyy-M-d" date keys marked done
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

  bool _isDoneToday(String habitId) {
    final today = _dateKey(DateTime.now());
    return _log[habitId]?.contains(today) ?? false;
  }

  int _streakFor(String habitId) {
    final dates = _log[habitId];
    if (dates == null || dates.isEmpty) return 0;
    var streak = 0;
    var cursor = DateTime.now();
    // if today isn't logged yet, streak counts from yesterday backward
    if (!dates.contains(_dateKey(cursor))) {
      cursor = cursor.subtract(const Duration(days: 1));
    }
    while (dates.contains(_dateKey(cursor))) {
      streak++;
      cursor = cursor.subtract(const Duration(days: 1));
    }
    return streak;
  }

  Future<void> _toggleToday(String habitId) async {
    final today = _dateKey(DateTime.now());
    setState(() {
      final set = _log.putIfAbsent(habitId, () => <String>{});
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
    return Scaffold(
      backgroundColor: c.bgPrimary,
      appBar: AppBar(title: Text(context.t('habits.title'))),
      body: !_loaded
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final h in _kHabits)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: _HabitRow(
                        icon: h.icon,
                        label: context.t(h.labelKey),
                        streak: _streakFor(h.id),
                        done: _isDoneToday(h.id),
                        onToggle: () => _toggleToday(h.id),
                      ),
                    ),
                ],
              ),
            ),
    );
  }
}

class _HabitRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final int streak;
  final bool done;
  final VoidCallback onToggle;

  const _HabitRow({
    required this.icon,
    required this.label,
    required this.streak,
    required this.done,
    required this.onToggle,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return OmniCard(
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(color: c.bgTertiary, borderRadius: BorderRadius.circular(12)),
            child: Icon(icon, size: 18, color: c.textSecondary),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14, color: c.textPrimary)),
                const SizedBox(height: 2),
                Row(
                  children: [
                    Icon(Icons.local_fire_department, size: 13, color: streak > 0 ? c.brand : c.textMuted),
                    const SizedBox(width: 3),
                    Text(
                      '$streak ${context.t('habits.streak').toLowerCase()}',
                      style: TextStyle(fontSize: 12, color: c.textTertiary),
                    ),
                  ],
                ),
              ],
            ),
          ),
          GestureDetector(
            onTap: onToggle,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 150),
              width: 28,
              height: 28,
              decoration: BoxDecoration(
                color: done ? c.brand : Colors.transparent,
                border: Border.all(color: done ? c.brand : c.borderMedium, width: 1.6),
                borderRadius: BorderRadius.circular(9),
              ),
              child: done ? Icon(Icons.check, size: 17, color: c.brandInk) : null,
            ),
          ),
        ],
      ),
    );
  }
}
