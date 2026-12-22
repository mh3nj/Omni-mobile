import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/i18n/app_localizations.dart';
import '../../core/storage/local_store.dart';
import '../../theme/app_colors.dart';
import '../../widgets/omni_card.dart';

const _kStoreKey = 'omni_dental';
const _kTeethIssuesKey = 'omni_teeth_issues';
const _kDentistVisitsKey = 'omni_dentist_visits';

class _ToothIssue {
  final int toothNumber; // 1..32
  final String issue;
  final int severity; // 1..5
  final bool treated;

  _ToothIssue({
    required this.toothNumber,
    required this.issue,
    this.severity = 3,
    this.treated = false,
  });

  Map<String, dynamic> toJson() => {
        'toothNumber': toothNumber,
        'issue': issue,
        'severity': severity,
        'treated': treated,
      };

  factory _ToothIssue.fromJson(Map<String, dynamic> j) => _ToothIssue(
        toothNumber: (j['toothNumber'] as num?)?.toInt() ?? 1,
        issue: j['issue'] as String? ?? '',
        severity: (j['severity'] as num?)?.toInt() ?? 3,
        treated: (j['treated'] as bool?) ?? false,
      );
}

class DentalTrackerScreen extends StatefulWidget {
  const DentalTrackerScreen({super.key});

  @override
  State<DentalTrackerScreen> createState() => _DentalTrackerScreenState();
}

class _DentalTrackerScreenState extends State<DentalTrackerScreen> {
  Map<String, Set<String>> _habitLog = {};
  List<_ToothIssue> _teethIssues = [];
  List<Map<String, dynamic>> _dentistVisits = [];
  bool _loaded = false;
  int? _selectedToothNum;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    await LocalStore.instance.init();
    final rawHabits = LocalStore.instance.getString(_kStoreKey);
    final rawIssues = LocalStore.instance.getList(_kTeethIssuesKey);
    final rawVisits = LocalStore.instance.getList(_kDentistVisitsKey);

    final Map<String, Set<String>> parsedHabits = {};
    if (rawHabits != null && rawHabits.isNotEmpty) {
      try {
        final decoded = jsonDecode(rawHabits) as Map<String, dynamic>;
        decoded.forEach((k, v) {
          parsedHabits[k] = Set<String>.from((v as List).map((e) => e.toString()));
        });
      } catch (_) {}
    }

    setState(() {
      _habitLog = parsedHabits;
      _teethIssues = rawIssues.map((i) => _ToothIssue.fromJson(i)).toList();
      _dentistVisits = rawVisits;
      _loaded = true;
    });
  }

  Future<void> _persistHabits() async {
    final asMap = _habitLog.map((k, v) => MapEntry(k, v.toList()));
    await LocalStore.instance.setString(_kStoreKey, jsonEncode(asMap));
  }

  Future<void> _persistIssues() => LocalStore.instance.setList(_kTeethIssuesKey, _teethIssues.map((i) => i.toJson()).toList());
  Future<void> _persistVisits() => LocalStore.instance.setList(_kDentistVisitsKey, _dentistVisits);

  String get _todayKey => DateFormat('yyyy-MM-dd').format(DateTime.now());

  bool _isDoneToday(String taskId) => _habitLog[taskId]?.contains(_todayKey) ?? false;

  int _streakFor(String taskId) {
    final dates = _habitLog[taskId];
    if (dates == null || dates.isEmpty) return 0;
    var streak = 0;
    var cursor = DateTime.now();
    if (!dates.contains(DateFormat('yyyy-MM-dd').format(cursor))) {
      cursor = cursor.subtract(const Duration(days: 1));
    }
    while (dates.contains(DateFormat('yyyy-MM-dd').format(cursor))) {
      streak++;
      cursor = cursor.subtract(const Duration(days: 1));
    }
    return streak;
  }

  Future<void> _toggleToday(String taskId) async {
    setState(() {
      final set = _habitLog.putIfAbsent(taskId, () => <String>{});
      if (set.contains(_todayKey)) {
        set.remove(_todayKey);
      } else {
        set.add(_todayKey);
      }
    });
    await _persistHabits();
  }

  Future<void> _addTeethIssue(int toothNum, String issue, int severity) async {
    setState(() {
      _teethIssues.add(_ToothIssue(toothNumber: toothNum, issue: issue, severity: severity));
    });
    await _persistIssues();
  }

  Future<void> _deleteTeethIssue(int index) async {
    setState(() => _teethIssues.removeAt(index));
    await _persistIssues();
  }

  Future<void> _addDentistVisit(String doctor, String findings, String dateStr) async {
    setState(() {
      _dentistVisits.insert(0, {
        'doctor': doctor,
        'findings': findings,
        'date': dateStr,
      });
    });
    await _persistVisits();
  }

  void _openAddIssueSheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _AddTeethIssueSheet(
        selectedTooth: _selectedToothNum,
        onSubmit: _addTeethIssue,
      ),
    );
  }

  void _openAddDentistVisitSheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _AddDentistVisitSheet(onSubmit: _addDentistVisit),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    if (!_loaded) {
      return const Padding(padding: EdgeInsets.symmetric(vertical: 60), child: Center(child: CircularProgressIndicator()));
    }

    final brushStreak = math.min(_streakFor('brushed_morning'), _streakFor('brushed_evening'));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(color: c.bgTertiary, borderRadius: BorderRadius.circular(12)),
              child: Icon(Icons.sentiment_satisfied_outlined, color: c.brand, size: 19),
            ),
            const SizedBox(width: 12),
            Text(context.t('dental.title'), style: TextStyle(fontSize: 19, fontWeight: FontWeight.w700, color: c.textPrimary)),
          ],
        ),
        const SizedBox(height: 18),
        Row(
          children: [
            Expanded(
              child: OmniCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(context.t('dental.brushing_streak'), style: TextStyle(fontSize: 11.5, color: c.textTertiary)),
                    const SizedBox(height: 6),
                    Text(context.t('common.days_count', {'count': '$brushStreak'}), style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: c.brand)),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: OmniCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(context.t('dental.flossing_streak'), style: TextStyle(fontSize: 11.5, color: c.textTertiary)),
                    const SizedBox(height: 6),
                    Text(context.t('common.days_count', {'count': '${_streakFor('flossed')}'}), style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: c.statusGood)),
                  ],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),

        // Daily Habit Checklist
        Text(context.t('common.today'), style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: c.textPrimary)),
        const SizedBox(height: 10),
        for (final task in [
          {'id': 'brushed_morning', 'label': context.t('dental.brushed_morning'), 'icon': Icons.wb_sunny_outlined},
          {'id': 'brushed_evening', 'label': context.t('dental.brushed_evening'), 'icon': Icons.nights_stay_outlined},
          {'id': 'flossed', 'label': context.t('dental.flossed'), 'icon': Icons.linear_scale},
          {'id': 'mouthwash', 'label': context.t('dental.mouthwash'), 'icon': Icons.water_drop_outlined},
        ])
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: OmniCard(
              onTap: () => _toggleToday(task['id'] as String),
              child: Row(
                children: [
                  Icon(task['icon'] as IconData, size: 18, color: c.textSecondary),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(task['label'] as String, style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5, color: c.textPrimary)),
                  ),
                  Icon(
                    _isDoneToday(task['id'] as String) ? Icons.check_circle_rounded : Icons.circle_outlined,
                    color: _isDoneToday(task['id'] as String) ? c.statusGood : c.borderMedium,
                    size: 22,
                  ),
                ],
              ),
            ),
          ),
        const SizedBox(height: 22),

        // Visual Upper & Lower Jaw Dental Numbering Guide
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(context.t('dental.tooth_map_title'), style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: c.textPrimary)),
            ElevatedButton.icon(
              onPressed: _openAddIssueSheet,
              icon: const Icon(Icons.add, size: 15),
              label: Text(context.t('dental.add_issue'), style: TextStyle(fontSize: 11.5)),
              style: ElevatedButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6)),
            ),
          ],
        ),
        const SizedBox(height: 10),
        OmniCard(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(context.t('dental.upper_jaw'), style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: c.textMuted)),
              const SizedBox(height: 6),
              SizedBox(
                height: 40,
                child: ListView.builder(
                  scrollDirection: Axis.horizontal,
                  itemCount: 16,
                  itemBuilder: (context, index) {
                    final toothNum = index + 1;
                    final isSelected = _selectedToothNum == toothNum;
                    final hasIssue = _teethIssues.any((i) => i.toothNumber == toothNum);
                    return Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: GestureDetector(
                        onTap: () => setState(() => _selectedToothNum = isSelected ? null : toothNum),
                        child: Container(
                          width: 36,
                          decoration: BoxDecoration(
                            color: isSelected ? c.brand : (hasIssue ? c.statusWarn.withValues(alpha: 0.2) : c.bgSecondary),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: isSelected ? c.brand : (hasIssue ? c.statusWarn : c.border)),
                          ),
                          child: Center(
                            child: Text(
                              '#$toothNum',
                              style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: isSelected ? c.brandInk : (hasIssue ? c.statusWarn : c.textSecondary)),
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 14),
              Text(context.t('dental.lower_jaw'), style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: c.textMuted)),
              const SizedBox(height: 6),
              SizedBox(
                height: 40,
                child: ListView.builder(
                  scrollDirection: Axis.horizontal,
                  itemCount: 16,
                  itemBuilder: (context, index) {
                    final toothNum = index + 17;
                    final isSelected = _selectedToothNum == toothNum;
                    final hasIssue = _teethIssues.any((i) => i.toothNumber == toothNum);
                    return Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: GestureDetector(
                        onTap: () => setState(() => _selectedToothNum = isSelected ? null : toothNum),
                        child: Container(
                          width: 36,
                          decoration: BoxDecoration(
                            color: isSelected ? c.brand : (hasIssue ? c.statusWarn.withValues(alpha: 0.2) : c.bgSecondary),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: isSelected ? c.brand : (hasIssue ? c.statusWarn : c.border)),
                          ),
                          child: Center(
                            child: Text(
                              '#$toothNum',
                              style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: isSelected ? c.brandInk : (hasIssue ? c.statusWarn : c.textSecondary)),
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        if (_teethIssues.isNotEmpty) ...[
          Text(context.t('dental.flagged_issues'), style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: c.textPrimary)),
          const SizedBox(height: 6),
          for (var i = 0; i < _teethIssues.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: OmniCard(
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(color: c.statusWarn.withValues(alpha: 0.15), borderRadius: BorderRadius.circular(6)),
                      child: Text('#${_teethIssues[i].toothNumber}', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: c.statusWarn)),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(_teethIssues[i].issue, style: TextStyle(fontSize: 13, color: c.textPrimary)),
                    ),
                    IconButton(icon: Icon(Icons.close, size: 16, color: c.textMuted), onPressed: () => _deleteTeethIssue(i)),
                  ],
                ),
              ),
            ),
        ],
        const SizedBox(height: 22),

        // Dentist Visit Records
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(context.t('dental.dentist_visit'), style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: c.textPrimary)),
            OutlinedButton.icon(
              onPressed: _openAddDentistVisitSheet,
              icon: const Icon(Icons.medical_services_outlined, size: 14),
              label: Text(context.t('dental.log_visit'), style: TextStyle(fontSize: 11.5)),
              style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6)),
            ),
          ],
        ),
        const SizedBox(height: 10),
        if (_dentistVisits.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: Text(context.t('dental.no_visits'), style: TextStyle(color: c.textMuted, fontSize: 12)),
          )
        else
          for (final v in _dentistVisits)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: OmniCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(v['doctor']?.toString() ?? context.t('dental.dentist_visit'), style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: c.textPrimary)),
                    const SizedBox(height: 2),
                    Text('${v['date']} · ${v['findings'] ?? ''}', style: TextStyle(fontSize: 12, color: c.textSecondary)),
                  ],
                ),
              ),
            ),
      ],
    );
  }
}

class _AddTeethIssueSheet extends StatefulWidget {
  final int? selectedTooth;
  final Future<void> Function(int toothNum, String issue, int severity) onSubmit;

  const _AddTeethIssueSheet({this.selectedTooth, required this.onSubmit});

  @override
  State<_AddTeethIssueSheet> createState() => _AddTeethIssueSheetState();
}

class _AddTeethIssueSheetState extends State<_AddTeethIssueSheet> {
  late int _toothNum;
  final _issueController = TextEditingController();
  int _severity = 3;

  @override
  void initState() {
    super.initState();
    _toothNum = widget.selectedTooth ?? 1;
  }

  @override
  void dispose() {
    _issueController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: Container(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
        decoration: BoxDecoration(color: c.surface, borderRadius: const BorderRadius.vertical(top: Radius.circular(24))),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(child: Container(width: 36, height: 4, decoration: BoxDecoration(color: c.border, borderRadius: BorderRadius.circular(4)))),
            const SizedBox(height: 18),
            Text(context.t('dental.add_tooth_issue'), style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: c.textPrimary)),
            const SizedBox(height: 16),

            DropdownButtonFormField<int>(
              value: _toothNum,
              decoration: InputDecoration(labelText: context.t('dental.select_tooth')),
              items: List.generate(32, (i) => i + 1).map((n) => DropdownMenuItem(value: n, child: Text(context.t('dental.tooth_option', {'n': '$n', 'jaw': context.t(n <= 16 ? 'dental.jaw_upper' : 'dental.jaw_lower')})))).toList(),
              onChanged: (v) => setState(() => _toothNum = v ?? 1),
            ),
            const SizedBox(height: 14),

            TextField(controller: _issueController, autofocus: true, decoration: InputDecoration(labelText: context.t('dental.issue_placeholder'))),
            const SizedBox(height: 14),

            Text(context.t('dental.severity_hint'), style: TextStyle(fontSize: 12, color: c.textSecondary)),
            Slider(value: _severity.toDouble(), min: 1, max: 5, divisions: 4, onChanged: (v) => setState(() => _severity = v.round())),
            const SizedBox(height: 18),

            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () async {
                  final text = _issueController.text.trim();
                  if (text.isEmpty) return;
                  await widget.onSubmit(_toothNum, text, _severity);
                  if (context.mounted) Navigator.of(context).pop();
                },
                child: Text(context.t('common.save')),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AddDentistVisitSheet extends StatefulWidget {
  final Future<void> Function(String doctor, String findings, String dateStr) onSubmit;

  const _AddDentistVisitSheet({required this.onSubmit});

  @override
  State<_AddDentistVisitSheet> createState() => _AddDentistVisitSheetState();
}

class _AddDentistVisitSheetState extends State<_AddDentistVisitSheet> {
  final _doctorController = TextEditingController();
  final _findingsController = TextEditingController();
  DateTime _date = DateTime.now();

  @override
  void dispose() {
    _doctorController.dispose();
    _findingsController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: Container(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
        decoration: BoxDecoration(color: c.surface, borderRadius: const BorderRadius.vertical(top: Radius.circular(24))),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(child: Container(width: 36, height: 4, decoration: BoxDecoration(color: c.border, borderRadius: BorderRadius.circular(4)))),
            const SizedBox(height: 18),
            Text(context.t('dental.log_dentist_visit'), style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: c.textPrimary)),
            const SizedBox(height: 16),

            TextField(controller: _doctorController, autofocus: true, decoration: InputDecoration(labelText: context.t('dental.dentist_clinic'))),
            const SizedBox(height: 14),
            TextField(controller: _findingsController, decoration: InputDecoration(labelText: context.t('dental.findings_details'))),
            const SizedBox(height: 18),

            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () async {
                  final doctor = _doctorController.text.trim();
                  if (doctor.isEmpty) return;
                  final dateStr = DateFormat('yyyy-MM-dd').format(_date);
                  await widget.onSubmit(doctor, _findingsController.text.trim(), dateStr);
                  if (context.mounted) Navigator.of(context).pop();
                },
                child: Text(context.t('common.save')),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
