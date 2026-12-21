import 'dart:convert';

import 'package:flutter/material.dart';

import '../../core/i18n/app_localizations.dart';
import '../../core/storage/local_store.dart';
import '../../theme/app_colors.dart';
import '../../widgets/section_teaser.dart';
import '../../widgets/stat_card.dart';

/// Home dashboard that mirrors the web app's Dashboard: computes a real
/// health score from the latest glucose / BP / water / sleep / activity
/// records, a habit streak, and greets the user by name.
class HomeScreen extends StatefulWidget {
  final VoidCallback onGoBody;
  final VoidCallback onGoLifestyle;
  final VoidCallback onGoMedical;
  final ValueChanged<String> onOpenOrgan;
  final VoidCallback onOpenSettings;

  const HomeScreen({
    super.key,
    required this.onGoBody,
    required this.onGoLifestyle,
    required this.onGoMedical,
    required this.onOpenOrgan,
    required this.onOpenSettings,
  });

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  bool _loaded = false;
  String _userName = '';
  bool _showNameDialog = false;
  final TextEditingController _nameController = TextEditingController();

  int _healthScore = 0;
  int _streak = 0;
  double? _lastGlucose;
  String? _lastBp;
  int _todayWaterMl = 0;
  double? _lastSleepHours;
  int _weeklyActivityMin = 0;
  DateTime _now = DateTime.now();

  @override
  void initState() {
    super.initState();
    _load();
    _now = DateTime.now();
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    await LocalStore.instance.init();
    final savedName = LocalStore.instance.getString('omni_user_name');
    setState(() {
      _userName = savedName ?? '';
      _showNameDialog = savedName == null || savedName.isEmpty;
    });

    final glucose = LocalStore.instance.getList('omni_glucose');
    final bp = LocalStore.instance.getList('omni_bp');
    final water = LocalStore.instance.getList('omni_water');
    final sleep = LocalStore.instance.getList('omni_sleep');
    final activity = LocalStore.instance.getList('omni_activity');
    final habits = LocalStore.instance.getString('omni_habits');

    int score = 100;

    if (glucose.isNotEmpty) {
      final v = (glucose.first['value'] as num).toDouble();
      _lastGlucose = v;
      if (v > 140) {
        score -= 10;
      } else if (v < 70) {
        score -= 15;
      }
    }

    if (bp.isNotEmpty) {
      final sys = (bp.first['systolic'] as num).toInt();
      final dia = (bp.first['diastolic'] as num).toInt();
      _lastBp = '$sys/$dia';
      if (sys >= 140 || dia >= 90) {
        score -= 15;
      } else if (sys >= 130 || dia >= 80) {
        score -= 10;
      } else if (sys >= 120 || dia >= 80) {
        score -= 5;
      }
    }

    final now = DateTime.now();
    _todayWaterMl = water
        .where((e) {
          final t = DateTime.tryParse((e['time'] as String?) ?? '');
          if (t == null) return false;
          return t.year == now.year && t.month == now.month && t.day == now.day;
        })
        .fold<int>(0, (sum, e) => sum + ((e['amountMl'] as num?) ?? 0).toInt());

    if (_todayWaterMl >= 2000) {
      // no deduction
    } else if (_todayWaterMl >= 1500) {
      score -= 5;
    } else if (_todayWaterMl >= 1000) {
      score -= 10;
    } else {
      score -= 15;
    }

    if (sleep.isNotEmpty) {
      final bed = DateTime.tryParse((sleep.first['bedtime'] as String?) ?? '');
      final wake = DateTime.tryParse((sleep.first['waketime'] as String?) ?? '');
      if (bed != null && wake != null) {
        final hours = wake.difference(bed).inMinutes / 60.0;
        _lastSleepHours = hours;
        if (hours >= 7 && hours <= 9) {
          // no deduction
        } else if (hours >= 6) {
          score -= 5;
        } else {
          score -= 10;
        }
      }
    }

    final weekAgo = now.subtract(const Duration(days: 7));
    _weeklyActivityMin = activity
        .where((e) {
          final t = DateTime.tryParse((e['time'] as String?) ?? '');
          if (t == null) return false;
          return !t.isBefore(weekAgo);
        })
        .fold<int>(0, (sum, e) => sum + ((e['durationMin'] as num?) ?? 0).toInt());

    if (_weeklyActivityMin >= 150) {
      // no deduction
    } else if (_weeklyActivityMin >= 75) {
      score -= 5;
    } else if (_weeklyActivityMin > 0) {
      score -= 10;
    } else {
      score -= 15;
    }

    _healthScore = score.clamp(0, 100);

    _streak = _calcStreak(habits);

    if (mounted) setState(() => _loaded = true);
  }

  int _calcStreak(String? raw) {
    if (raw == null || raw.isEmpty) return 0;
    try {
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      final noSmoking = (decoded['no_smoking'] as List?)?.map((e) => e.toString()).toSet() ?? <String>{};
      final noAlcohol = (decoded['no_alcohol'] as List?)?.map((e) => e.toString()).toSet() ?? <String>{};
      final both = noSmoking.intersection(noAlcohol).toList()..sort();
      if (both.isEmpty) return 0;
      var streak = 0;
      var cursor = DateTime.now();
      // Walk backwards counting consecutive days where both habits are done.
      while (true) {
        final key = '${cursor.year}-${cursor.month.toString().padLeft(2, '0')}-${cursor.day.toString().padLeft(2, '0')}';
        if (both.contains(key)) {
          streak++;
          cursor = cursor.subtract(const Duration(days: 1));
        } else {
          break;
        }
      }
      return streak;
    } catch (_) {
      return 0;
    }
  }

  String _greetingKey() {
    final hour = _now.hour;
    if (hour < 12) return 'dashboard.greeting_morning';
    if (hour < 18) return 'dashboard.greeting_afternoon';
    return 'dashboard.greeting_evening';
  }

  String _scoreLabel() {
    if (_healthScore >= 80) return 'dashboard.excellent';
    if (_healthScore >= 60) return 'dashboard.good';
    if (_healthScore >= 40) return 'dashboard.fair';
    return 'dashboard.poor';
  }

  String _fmtSleep(double hours) {
    final h = hours.floor();
    final m = ((hours - h) * 60).round();
    return '${h}h ${m}m';
  }

  void _saveName() {
    final name = _nameController.text.trim();
    if (name.isEmpty) return;
    LocalStore.instance.setString('omni_user_name', name);
    setState(() {
      _userName = name;
      _showNameDialog = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    if (!_loaded) {
      return const Padding(padding: EdgeInsets.symmetric(vertical: 60), child: Center(child: CircularProgressIndicator()));
    }

    final streakText = _streak == 1 ? context.t('common.day') : context.t('common.days');

    return Stack(
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        context.t(_greetingKey()),
                        style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, letterSpacing: 0.5, color: c.textTertiary),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        _userName.isEmpty
                            ? context.t('dashboard.welcome_title')
                            : context.t('dashboard.welcome_back_name').replaceAll('{{name}}', _userName),
                        style: Theme.of(context).textTheme.headlineSmall,
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: context.t('nav.settings'),
                  icon: Icon(Icons.settings_outlined, color: c.textSecondary),
                  onPressed: widget.onOpenSettings,
                ),
              ],
            ),
            const SizedBox(height: 12),

            // Health score hero
            Container(
              padding: const EdgeInsets.all(22),
              decoration: BoxDecoration(
                gradient: LinearGradient(colors: c.brandGradient, begin: Alignment.topLeft, end: Alignment.bottomRight),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    context.t('dashboard.health_score').toUpperCase(),
                    style: TextStyle(color: c.brandInk.withValues(alpha: 0.85), fontSize: 11.5, fontWeight: FontWeight.w700, letterSpacing: 0.6),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      Text('$_healthScore', style: TextStyle(color: c.brandInk, fontSize: 44, fontWeight: FontWeight.w800, height: 1)),
                      const SizedBox(width: 8),
                      Text('/ 100 · ${context.t(_scoreLabel())}',
                          style: TextStyle(color: c.brandInk.withValues(alpha: 0.85), fontSize: 13)),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(context.t('dashboard.health_score_desc'),
                      style: TextStyle(color: c.brandInk.withValues(alpha: 0.75), fontSize: 11.5)),
                  const SizedBox(height: 14),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(99),
                    child: LinearProgressIndicator(
                      value: _healthScore / 100,
                      minHeight: 7,
                      backgroundColor: c.brandInk.withValues(alpha: 0.25),
                      valueColor: AlwaysStoppedAnimation(c.brandInk),
                    ),
                  ),
                  if (_streak > 0) ...[
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        const Icon(Icons.local_fire_department, color: Colors.white, size: 16),
                        const SizedBox(width: 6),
                        Text('$_streak $streakText ${context.t('dashboard.current_streak').toLowerCase()}',
                            style: TextStyle(color: c.brandInk.withValues(alpha: 0.9), fontSize: 13)),
                      ],
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 14),

            // Vitals quick buttons
            Row(
              children: [
                Expanded(
                  child: _VitalButton(
                    label: context.t('dashboard.glucose'),
                    value: _lastGlucose == null ? '—' : '${_lastGlucose!.toStringAsFixed(0)} ${context.t('common.mg_dl')}',
                    icon: Icons.water_drop_outlined,
                    onTap: () => widget.onOpenOrgan('pancreas'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _VitalButton(
                    label: context.t('dashboard.blood_pressure'),
                    value: _lastBp ?? '—',
                    icon: Icons.favorite_outline,
                    onTap: () => widget.onOpenOrgan('heart'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),

            // Quick stats grid
            LayoutBuilder(builder: (context, constraints) {
              final cols = constraints.maxWidth > 560 ? 4 : 2;
              final stats = [
                StatCard(icon: Icons.water_drop_outlined, value: '${(_todayWaterMl / 1000).toStringAsFixed(1)}L', label: context.t('dashboard.water')),
                StatCard(icon: Icons.bedtime_outlined, value: _lastSleepHours == null ? '—' : _fmtSleep(_lastSleepHours!), label: context.t('dashboard.sleep')),
                StatCard(icon: Icons.directions_run_outlined, value: '$_weeklyActivityMin${context.t('common.minutes_abbr')}', label: context.t('dashboard.sport')),
                StatCard(icon: Icons.local_fire_department_outlined, value: '$_streak', label: context.t('dashboard.current_streak')),
              ];
              return GridView.count(
                crossAxisCount: cols,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: 12,
                crossAxisSpacing: 12,
                childAspectRatio: 1.25,
                children: stats,
              );
            }),
            const SizedBox(height: 26),

            Text(context.t('dashboard.explore'), style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15, color: c.textPrimary)),
            const SizedBox(height: 12),
            SectionTeaser(
              icon: Icons.accessibility_new_outlined,
              title: context.t('nav.body'),
              subtitle: context.t('dashboard.body_teaser'),
              onTap: widget.onGoBody,
            ),
            const SizedBox(height: 10),
            SectionTeaser(
              icon: Icons.eco_outlined,
              title: context.t('nav.lifestyle'),
              subtitle: context.t('dashboard.lifestyle_teaser'),
              onTap: widget.onGoLifestyle,
            ),
            const SizedBox(height: 10),
            SectionTeaser(
              icon: Icons.medical_services_outlined,
              title: context.t('nav.medical'),
              subtitle: context.t('dashboard.medical_teaser'),
              onTap: widget.onGoMedical,
            ),
          ],
        ),

        if (_showNameDialog)
          Positioned.fill(
            child: Container(
              color: Colors.black54,
              child: Center(
                child: Container(
                  margin: const EdgeInsets.all(24),
                  padding: const EdgeInsets.all(22),
                  decoration: BoxDecoration(
                    color: c.surface,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.person_outline, color: c.brand, size: 20),
                          const SizedBox(width: 8),
                          Text(context.t('dashboard.welcome_title'),
                              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: c.textPrimary)),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(context.t('dashboard.welcome_message'),
                          style: TextStyle(fontSize: 13.5, color: c.textSecondary)),
                      const SizedBox(height: 16),
                      TextField(
                        controller: _nameController,
                        autofocus: true,
                        decoration: InputDecoration(labelText: context.t('dashboard.name_placeholder')),
                        onSubmitted: (_) => _saveName(),
                      ),
                      const SizedBox(height: 16),
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton(
                          onPressed: _saveName,
                          child: Text(context.t('common.save')),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _VitalButton extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final VoidCallback onTap;
  const _VitalButton({required this.label, required this.value, required this.icon, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Material(
      color: c.surface,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(16), border: Border.all(color: c.border)),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(label, style: TextStyle(fontSize: 11.5, color: c.textTertiary)),
                    const SizedBox(height: 4),
                    Text(value, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: c.textPrimary)),
                  ],
                ),
              ),
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(color: c.bgTertiary, borderRadius: BorderRadius.circular(10)),
                child: Icon(icon, size: 16, color: c.brand),
              ),
            ],
          ),
        ),
      ),
    );
  }
}