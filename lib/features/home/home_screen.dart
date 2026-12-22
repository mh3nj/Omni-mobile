import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/i18n/app_localizations.dart';
import '../../core/storage/local_store.dart';
import '../../core/storage/omni_data.dart';
import '../../theme/app_colors.dart';
import '../../widgets/section_teaser.dart';
import '../../widgets/stat_card.dart';

/// Home dashboard — ported 1:1 from the web/desktop `Dashboard.tsx`:
/// focus-profile selector, real health score with an honest empty state,
/// sparkline-backed vital cards, quick stats and exploration teasers.
class HomeScreen extends StatefulWidget {
  final VoidCallback onGoBody;
  final VoidCallback onGoLifestyle;
  final VoidCallback onGoMedical;
  final ValueChanged<String> onOpenOrgan;
  final VoidCallback onOpenSettings;
  final VoidCallback? onOpenQuickLog;

  const HomeScreen({
    super.key,
    required this.onGoBody,
    required this.onGoLifestyle,
    required this.onGoMedical,
    required this.onOpenOrgan,
    required this.onOpenSettings,
    this.onOpenQuickLog,
  });

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  bool _loaded = false;
  String _userName = '';
  bool _showNameDialog = false;
  final TextEditingController _nameController = TextEditingController();

  String _focusProfile = 'universal';

  int? _healthScore;
  int _streak = 0;
  double? _lastGlucose;
  String? _lastBp;
  int _todayWaterMl = 0;
  double? _lastSleepHours;
  double? _lastSleepQuality;
  int _weeklyActivityMin = 0;
  DateTime _now = DateTime.now();

  List<double> _glucoseSeries = [];
  List<double> _bpSeries = [];
  List<double> _waterSeries = [];
  List<double> _sleepSeries = [];
  List<double> _activitySeries = [];

  static const _profileKeys = [
    {'id': 'universal', 'label': 'profiles.universal', 'icon': Icons.explore_outlined},
    {'id': 'ergonomic', 'label': 'profiles.ergonomic', 'icon': Icons.laptop_mac_outlined},
    {'id': 'athletic', 'label': 'profiles.athletic', 'icon': Icons.directions_run_outlined},
    {'id': 'metabolic', 'label': 'profiles.metabolic', 'icon': Icons.monitor_heart_outlined},
  ];

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    await LocalStore.instance.init();
    final savedName = LocalStore.instance.getString('omni_user_name');
    final savedProfile = LocalStore.instance.getString('omni_focus_profile') ?? 'universal';
    _now = DateTime.now();

    final glucose = OmniData.sortedNewest(LocalStore.instance.getList('omni_glucose'));
    final bp = OmniData.sortedNewest(LocalStore.instance.getList('omni_bp'));
    final water = OmniData.sortedNewest(LocalStore.instance.getList('omni_water'));
    final sleep = OmniData.sortedNewest(LocalStore.instance.getList('omni_sleep'));
    final activity = OmniData.sortedNewest(LocalStore.instance.getList('omni_activity'));
    final habits = LocalStore.instance.getString('omni_habits');

    final today = OmniData.todayYmd(_now);
    final weekAgo = _now.subtract(const Duration(days: 7));

    List<double> latestSeries(Iterable<double> values) {
      final list = values.toList();
      if (list.length > 12) return list.sublist(list.length - 12);
      return list;
    }

    _glucoseSeries = latestSeries(
      glucose.map((e) => OmniData.glucoseMgDl(e).toDouble()).where((v) => v > 0).toList().reversed,
    );
    _bpSeries = latestSeries(
      bp.map((e) => OmniData.entryTime(e) != null ? ((e['systolic'] as num?)?.toDouble() ?? 0.0) : 0.0).where((v) => v > 0).toList().reversed,
    );

    final waterByDay = <String, double>{};
    for (final w in water) {
      final d = OmniData.entryDate(w);
      if (d.isEmpty) continue;
      waterByDay[d] = (waterByDay[d] ?? 0) + OmniData.waterMl(w);
    }
    final waterSortedDays = waterByDay.keys.toList()..sort();
    _waterSeries = latestSeries(waterSortedDays.map((d) => waterByDay[d] ?? 0));
    _todayWaterMl = water
        .where((e) => OmniData.entryDate(e) == today)
        .fold<int>(0, (sum, e) => sum + OmniData.waterMl(e).round());

    _sleepSeries = latestSeries(
      sleep.map((e) => OmniData.sleepHours(e) ?? 0).where((v) => v > 0).toList().reversed,
    );

    _weeklyActivityMin = 0;
    final activityByDay = <String, double>{};
    for (final a in activity) {
      final t = OmniData.entryTime(a);
      if (t == null) continue;
      final mins = OmniData.activityMin(a);
      if (!t.isBefore(weekAgo) && !t.isAfter(_now)) _weeklyActivityMin += mins.round();
      final d = OmniData.entryDate(a);
      if (d.isNotEmpty) activityByDay[d] = (activityByDay[d] ?? 0) + mins;
    }
    _activitySeries = latestSeries(
      (activityByDay.keys.toList()..sort()).map((d) => activityByDay[d] ?? 0),
    );

    _lastGlucose = glucose.isEmpty ? null : (OmniData.glucoseMgDl(glucose.first) > 0 ? OmniData.glucoseMgDl(glucose.first) : null);
    if (bp.isNotEmpty) {
      final sys = (bp.first['systolic'] as num?)?.toInt() ?? 0;
      final dia = (bp.first['diastolic'] as num?)?.toInt() ?? 0;
      if (sys > 0 && dia > 0) _lastBp = '$sys/$dia';
    }
    _lastSleepHours = sleep.isEmpty ? null : OmniData.sleepHours(sleep.first);
    _lastSleepQuality = sleep.isEmpty ? null : OmniData.sleepQualityPct(sleep.first);

    var hasScoreData = false;
    var score = 100;

    if (_lastGlucose != null) {
      hasScoreData = true;
      if (_lastGlucose! > 140) {
        score -= 10;
      } else if (_lastGlucose! < 70) {
        score -= 15;
      }
    }
    if (_lastBp != null) {
      hasScoreData = true;
      final parts = _lastBp!.split('/');
      final sys = int.tryParse(parts.first) ?? 0;
      final dia = parts.length > 1 ? int.tryParse(parts[1]) ?? 0 : 0;
      if (sys >= 140 || dia >= 90) {
        score -= 15;
      } else if (sys >= 130 || dia >= 85) {
        score -= 10;
      } else if (sys >= 120 || dia >= 80) {
        score -= 5;
      }
    }
    if (_todayWaterMl > 0) {
      hasScoreData = true;
      if (_todayWaterMl >= 2000) {
        // optimal
      } else if (_todayWaterMl >= 1500) {
        score -= 5;
      } else if (_todayWaterMl >= 1000) {
        score -= 10;
      } else {
        score -= 15;
      }
    }
    if (_lastSleepHours != null) {
      hasScoreData = true;
      final h = _lastSleepHours!;
      if (h >= 7 && h <= 9) {
        // optimal
      } else if (h >= 6) {
        score -= 5;
      } else {
        score -= 10;
      }
    }
    if (activity.isNotEmpty) {
      hasScoreData = true;
      if (_weeklyActivityMin >= 150) {
        // optimal
      } else if (_weeklyActivityMin >= 75) {
        score -= 5;
      } else {
        score -= 10;
      }
    }

    if (!mounted) return;
    setState(() {
      _userName = savedName ?? '';
      _showNameDialog = savedName == null || savedName.isEmpty;
      _focusProfile = savedProfile;
      _healthScore = hasScoreData ? score.clamp(0, 100) : null;
      _streak = _calcStreak(habits);
      _loaded = true;
    });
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
      while (true) {
        final key = OmniData.ymd(cursor);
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

  void _setProfile(String id) {
    LocalStore.instance.setString('omni_focus_profile', id);
    setState(() => _focusProfile = id);
  }

  String _greetingKey() {
    final hour = _now.hour;
    if (hour < 12) return 'dashboard.greeting_morning';
    if (hour < 18) return 'dashboard.greeting_afternoon';
    return 'dashboard.greeting_evening';
  }

  String _scoreLabel(int score) {
    if (score >= 80) return 'dashboard.excellent';
    if (score >= 60) return 'dashboard.good';
    if (score >= 40) return 'dashboard.fair';
    return 'dashboard.poor';
  }

  String _fmtHours(double hours) {
    final h = hours.floor();
    final m = ((hours - h) * 60).round();
    return m == 0 ? '${h}h' : '${h}h ${m}m';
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
    final score = _healthScore;

    return Stack(
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Greeting header
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        context.t(_greetingKey()).toUpperCase(),
                        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: 0.8, color: c.textTertiary),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        _userName.isEmpty
                            ? context.t('dashboard.welcome_title')
                            : context.t('dashboard.welcome_back_name').replaceAll('{{name}}', _userName),
                        style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800, letterSpacing: -0.4),
                      ),
                    ],
                  ),
                ),
                if (widget.onOpenQuickLog != null)
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: ElevatedButton.icon(
                      onPressed: widget.onOpenQuickLog,
                      icon: const Icon(Icons.bolt_rounded, size: 16),
                      label: Text(context.t('quick_log.title'), style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                      style: ElevatedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        elevation: 2,
                        shadowColor: c.brand.withValues(alpha: 0.4),
                      ),
                    ),
                  ),
                IconButton(
                  tooltip: context.t('nav.settings'),
                  icon: Icon(Icons.settings_outlined, color: c.textSecondary),
                  onPressed: widget.onOpenSettings,
                ),
              ],
            ),
            const SizedBox(height: 14),

            // Focus profile selector
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: c.surface,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: c.border.withValues(alpha: 0.8)),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: c.isDark ? 0.25 : 0.04),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.tune_rounded, size: 14, color: c.brand),
                      const SizedBox(width: 6),
                      Text(
                        context.t('profiles.label').toUpperCase(),
                        style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, letterSpacing: 0.6, color: c.textMuted),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final p in _profileKeys)
                        GestureDetector(
                          onTap: () => _setProfile(p['id'] as String),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 180),
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                            decoration: BoxDecoration(
                              color: _focusProfile == p['id'] ? c.brand : c.bgSecondary,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: _focusProfile == p['id'] ? c.brand : c.border),
                              boxShadow: _focusProfile == p['id']
                                  ? [BoxShadow(color: c.brand.withValues(alpha: 0.35), blurRadius: 8, offset: const Offset(0, 3))]
                                  : null,
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  p['icon'] as IconData,
                                  size: 14,
                                  color: _focusProfile == p['id'] ? c.brandInk : c.textSecondary,
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  context.t(p['label'] as String),
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                    color: _focusProfile == p['id'] ? c.brandInk : c.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),

            // Health score hero
            Container(
              padding: const EdgeInsets.all(22),
              decoration: BoxDecoration(
                gradient: LinearGradient(colors: [c.brand, c.brandHover], begin: Alignment.topLeft, end: Alignment.bottomRight),
                borderRadius: BorderRadius.circular(22),
                boxShadow: [
                  BoxShadow(
                    color: c.brand.withValues(alpha: 0.38),
                    blurRadius: 18,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    context.t('dashboard.health_score').toUpperCase(),
                    style: TextStyle(color: c.brandInk.withValues(alpha: 0.85), fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: 0.8),
                  ),
                  const SizedBox(height: 6),
                  if (score == null)
                    Text(
                      context.t('synergy.empty_title'),
                      style: TextStyle(color: c.brandInk, fontSize: 20, fontWeight: FontWeight.w800, height: 1.15),
                    )
                  else
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      children: [
                        Text('$score', style: TextStyle(color: c.brandInk, fontSize: 46, fontWeight: FontWeight.w800, height: 1)),
                        const SizedBox(width: 8),
                        Text(
                          '/ 100 · ${context.t(_scoreLabel(score))}',
                          style: TextStyle(color: c.brandInk.withValues(alpha: 0.88), fontSize: 13.5, fontWeight: FontWeight.w700),
                        ),
                      ],
                    ),
                  const SizedBox(height: 6),
                  Text(
                    score == null ? context.t('synergy.empty_desc') : context.t('dashboard.health_score_desc'),
                    style: TextStyle(color: c.brandInk.withValues(alpha: 0.82), fontSize: 12, height: 1.35),
                  ),
                  if (score != null) ...[
                    const SizedBox(height: 14),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(99),
                      child: LinearProgressIndicator(
                        value: score / 100,
                        minHeight: 8,
                        backgroundColor: c.brandInk.withValues(alpha: 0.22),
                        valueColor: AlwaysStoppedAnimation(c.brandInk),
                      ),
                    ),
                  ],
                  if (_streak > 0) ...[
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Icon(Icons.local_fire_department_rounded, color: c.brandInk, size: 17),
                        const SizedBox(width: 6),
                        Text(
                          '$_streak $streakText ${context.t('dashboard.current_streak').toLowerCase()}',
                          style: TextStyle(color: c.brandInk.withValues(alpha: 0.95), fontSize: 13, fontWeight: FontWeight.w700),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 14),

            // Sparkline vital cards
            Row(
              children: [
                Expanded(child: _profilePrimaryCard(context)),
                const SizedBox(width: 12),
                Expanded(child: _profileSecondaryCard(context)),
              ],
            ),
            const SizedBox(height: 14),

            // Quick stats grid
            LayoutBuilder(builder: (context, constraints) {
              final cols = constraints.maxWidth > 560 ? 4 : 2;
              final stats = [
                StatCard(icon: Icons.water_drop_outlined, value: '${(_todayWaterMl / 1000).toStringAsFixed(1)}L', label: context.t('dashboard.water')),
                StatCard(icon: Icons.bedtime_outlined, value: _lastSleepHours == null ? '—' : _fmtHours(_lastSleepHours!), label: context.t('dashboard.sleep')),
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
            const SizedBox(height: 24),

            Text(context.t('dashboard.explore'), style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: c.textPrimary, letterSpacing: -0.2)),
            const SizedBox(height: 12),
            SectionTeaser(
              icon: Icons.accessibility_new_rounded,
              title: context.t('nav.body'),
              subtitle: context.t('dashboard.body_teaser'),
              onTap: widget.onGoBody,
            ),
            const SizedBox(height: 10),
            SectionTeaser(
              icon: Icons.eco_rounded,
              title: context.t('nav.lifestyle'),
              subtitle: context.t('dashboard.lifestyle_teaser'),
              onTap: widget.onGoLifestyle,
            ),
            const SizedBox(height: 10),
            SectionTeaser(
              icon: Icons.medical_services_rounded,
              title: context.t('nav.medical'),
              subtitle: context.t('dashboard.medical_teaser'),
              onTap: widget.onGoMedical,
            ),
          ],
        ),
        if (_showNameDialog) _buildNameDialog(context),
      ],
    );
  }

  Widget _profilePrimaryCard(BuildContext context) {
    if (_focusProfile == 'metabolic') {
      return _vitalSparkCard(
        context,
        label: context.t('dashboard.glucose'),
        value: _lastGlucose == null ? '—' : '${_lastGlucose!.toStringAsFixed(0)} ${context.t('common.mg_dl')}',
        icon: Icons.water_drop_outlined,
        series: _glucoseSeries,
        onTap: () => widget.onOpenOrgan('pancreas'),
      );
    }
    if (_focusProfile == 'athletic') {
      return _vitalSparkCard(
        context,
        label: context.t('dashboard.sport'),
        value: '$_weeklyActivityMin ${context.t('common.minutes_abbr')}',
        icon: Icons.directions_run_outlined,
        series: _activitySeries,
        onTap: () => widget.onOpenOrgan('muscles'),
      );
    }
    return _vitalSparkCard(
      context,
      label: context.t('dashboard.blood_pressure'),
      value: _lastBp == null ? '—' : '$_lastBp ${context.t('common.mmhg')}',
      icon: Icons.favorite_outline,
      series: _bpSeries,
      onTap: () => widget.onOpenOrgan('heart'),
    );
  }

  Widget _profileSecondaryCard(BuildContext context) {
    if (_focusProfile == 'ergonomic') {
      return _vitalSparkCard(
        context,
        label: context.t('dashboard.water'),
        value: '${(_todayWaterMl / 1000).toStringAsFixed(1)} L',
        icon: Icons.water_drop_outlined,
        series: _waterSeries,
        onTap: () => widget.onOpenOrgan('kidneys'),
      );
    }
    return _vitalSparkCard(
      context,
      label: context.t('dashboard.sleep'),
      value: _lastSleepHours == null
          ? '—'
          : '${_fmtHours(_lastSleepHours!)}${_lastSleepQuality != null ? ' · ${_lastSleepQuality!.round()}%' : ''}',
      icon: Icons.bedtime_outlined,
      series: _sleepSeries,
      onTap: () => widget.onOpenOrgan('brain'),
    );
  }

  Widget _vitalSparkCard(
    BuildContext context, {
    required String label,
    required String value,
    required IconData icon,
    required List<double> series,
    required VoidCallback onTap,
  }) {
    final c = context.colors;
    return Material(
      color: c.surface,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: c.border.withValues(alpha: 0.8)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: c.isDark ? 0.25 : 0.04),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 11.5, color: c.textTertiary, fontWeight: FontWeight.w600),
                    ),
                  ),
                  Icon(icon, size: 15, color: c.brand),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: c.textPrimary,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              const SizedBox(height: 8),
              SizedBox(
                height: 28,
                width: double.infinity,
                child: series.length >= 2
                    ? CustomPaint(painter: _SparklinePainter(values: series, color: c.brand, track: c.border))
                    : Row(
                        children: [
                          Expanded(child: Container(height: 1, color: c.border)),
                        ],
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildNameDialog(BuildContext context) {
    final c = context.colors;
    return Positioned.fill(
      child: Container(
        color: Colors.black54,
        child: Center(
          child: Container(
            margin: const EdgeInsets.all(24),
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(
              color: c.surface,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: c.border),
              boxShadow: [
                BoxShadow(color: Colors.black.withValues(alpha: 0.35), blurRadius: 24),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.person_outline_rounded, color: c.brand, size: 22),
                    const SizedBox(width: 8),
                    Text(
                      context.t('dashboard.welcome_title'),
                      style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: c.textPrimary),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(context.t('dashboard.welcome_message'), style: TextStyle(fontSize: 13.5, color: c.textSecondary, height: 1.35)),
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
    );
  }
}

class _SparklinePainter extends CustomPainter {
  final List<double> values;
  final Color color;
  final Color track;
  const _SparklinePainter({required this.values, required this.color, required this.track});

  @override
  void paint(Canvas canvas, Size size) {
    if (values.length < 2) return;
    final minV = values.reduce(math.min);
    final maxV = values.reduce(math.max);
    final span = (maxV - minV).abs() < 0.001 ? 1.0 : (maxV - minV);
    const pad = 3.0;
    double xAt(int i) => (i / (values.length - 1)) * size.width;
    double yAt(double v) => pad + (size.height - pad * 2) * (1 - (v - minV) / span);

    final path = Path();
    for (var i = 0; i < values.length; i++) {
      final x = xAt(i);
      final y = yAt(values[i]);
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }
    final fill = Path.from(path)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(
      fill,
      Paint()..color = color.withValues(alpha: 0.12),
    );
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
    canvas.drawCircle(Offset(size.width, yAt(values.last)), 2.6, Paint()..color = color);
  }

  @override
  bool shouldRepaint(covariant _SparklinePainter oldDelegate) =>
      oldDelegate.values != values || oldDelegate.color != color;
}
