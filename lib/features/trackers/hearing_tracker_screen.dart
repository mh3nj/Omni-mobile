import 'package:flutter/material.dart';

import '../../core/i18n/app_localizations.dart';
import '../../core/storage/local_store.dart';
import '../../theme/app_colors.dart';
import 'parity_kit.dart';
import 'liver_tracker_screen.dart' show OmniGrid;

const _kTests = 'omni_hearing_tests';
const _kTinnitus = 'omni_tinnitus';
const _kNoise = 'omni_noise_exposure';

class HearingTrackerScreen extends StatefulWidget {
  const HearingTrackerScreen({super.key});

  @override
  State<HearingTrackerScreen> createState() => _HearingTrackerScreenState();
}

class _HearingTrackerScreenState extends State<HearingTrackerScreen> {
  List<Map<String, dynamic>> _tests = [];
  List<Map<String, dynamic>> _tinnitus = [];
  List<Map<String, dynamic>> _noise = [];
  bool _loaded = false;
  String _tab = 'tests';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    await LocalStore.instance.init();
    List<Map<String, dynamic>> s(String k) => readList(k)..sort((a, b) => (b['date'] ?? '').toString().compareTo((a['date'] ?? '').toString()));
    if (mounted) {
      setState(() {
        _tests = s(_kTests);
        _tinnitus = s(_kTinnitus);
        _noise = s(_kNoise);
        _loaded = true;
      });
    }
  }

  Future<void> _persist() async {
    await writeList(_kTests, _tests);
    await writeList(_kTinnitus, _tinnitus);
    await writeList(_kNoise, _noise);
  }

  Future<void> _saveTo(List<Map<String, dynamic>> list, Map<String, dynamic>? edit, Map<String, dynamic> entry) async {
    setState(() {
      if (edit != null) {
        final i = list.indexWhere((e) => e['id'] == edit['id']);
        if (i >= 0) list[i] = entry; else list.insert(0, entry);
      } else {
        list.insert(0, entry);
      }
      list.sort((a, b) => (b['date'] ?? '').toString().compareTo((a['date'] ?? '').toString()));
    });
    await _persist();
  }

  Future<void> _deleteFrom(List<Map<String, dynamic>> list, Map<String, dynamic> e) async {
    if (!await confirmDelete(context, 'common.delete')) return;
    setState(() => list.removeWhere((x) => x['id'] == e['id']));
    await _persist();
  }

  Future<void> _openTest({Map<String, dynamic>? edit}) async {
    final res = await showParityForm(
      context,
      titleKey: edit != null ? 'hearing.edit' : 'hearing.add_test',
      fields: [
        const FieldDef('date', FieldKind.date, labelKey: 'glucose.date_time'),
        const FieldDef('leftEarLoss', FieldKind.integer, labelKey: 'hearing.left_ear', requiredField: true),
        const FieldDef('rightEarLoss', FieldKind.integer, labelKey: 'hearing.right_ear', requiredField: true),
        const FieldDef('frequencyTested', FieldKind.choice, labelKey: 'hearing.frequency', options: [
          FieldOption('250', 'hearing.low_bass'),
          FieldOption('500', 'hearing.low_bass'),
          FieldOption('1000', 'hearing.speech'),
          FieldOption('2000', 'hearing.speech'),
          FieldOption('4000', 'hearing.high'),
          FieldOption('8000', 'hearing.very_high'),
        ]),
        const FieldDef('clinic', FieldKind.text, labelKey: 'hearing.clinic'),
        const FieldDef('audiologist', FieldKind.text, labelKey: 'hearing.audiologist'),
        const FieldDef('notes', FieldKind.text, labelKey: 'hearing.notes'),
      ],
      initial: {'date': todayYmd(), 'frequencyTested': '1000', if (edit != null) ...edit},
      saveKey: 'hearing.save',
    );
    if (res == null) return;
    final entry = <String, dynamic>{
      'id': edit?['id'] ?? newId(),
      'date': res['date'] ?? todayYmd(),
      'leftEarLoss': res['leftEarLoss'],
      'rightEarLoss': res['rightEarLoss'],
      'frequencyTested': res['frequencyTested'] ?? '1000',
      'clinic': res['clinic'] ?? '',
      'audiologist': res['audiologist'] ?? '',
      if ((res['notes'] ?? '').toString().isNotEmpty) 'notes': res['notes'],
    };
    await _saveTo(_tests, edit, entry);
  }

  Future<void> _openTinnitus({Map<String, dynamic>? edit}) async {
    final res = await showParityForm(
      context,
      titleKey: edit != null ? 'hearing.edit' : 'hearing.add_tinnitus',
      fields: [
        const FieldDef('date', FieldKind.date, labelKey: 'glucose.date_time'),
        const FieldDef('severity', FieldKind.slider, labelKey: 'hearing.severity', min: 1, max: 10, divisions: 9),
        const FieldDef('duration', FieldKind.choice, labelKey: 'hearing.duration', options: [
          FieldOption('constant', 'hearing.durations.constant'),
          FieldOption('intermittent', 'hearing.durations.intermittent'),
          FieldOption('occasional', 'hearing.durations.occasional'),
        ]),
        const FieldDef('pitch', FieldKind.choice, labelKey: 'hearing.pitch', options: [
          FieldOption('low', 'hearing.pitches.low'),
          FieldOption('medium', 'hearing.pitches.medium'),
          FieldOption('high', 'hearing.pitches.high'),
        ]),
        FieldDef('triggers', FieldKind.multiChoice, labelKey: 'hearing.triggers.loud_noise', storeLabel: true, options: [
          for (final t in ['loud_noise', 'medications', 'stress', 'caffeine', 'alcohol', 'high_bp', 'high_blood_sugar', 'lack_of_sleep']) FieldOption(t, 'hearing.triggers.$t'),
        ]),
        const FieldDef('notes', FieldKind.text, labelKey: 'hearing.notes'),
      ],
      initial: {'date': todayYmd(), 'severity': 3, 'duration': 'occasional', 'pitch': 'medium', 'triggers': <String>[], if (edit != null) ...edit},
      saveKey: 'hearing.save',
    );
    if (res == null) return;
    final entry = <String, dynamic>{
      'id': edit?['id'] ?? newId(),
      'date': res['date'] ?? todayYmd(),
      'severity': res['severity'] ?? 3,
      'duration': res['duration'] ?? 'occasional',
      'pitch': res['pitch'] ?? 'medium',
      if (((res['triggers'] as List?) ?? const []).isNotEmpty) 'triggers': res['triggers'],
      if ((res['notes'] ?? '').toString().isNotEmpty) 'notes': res['notes'],
    };
    await _saveTo(_tinnitus, edit, entry);
  }

  Future<void> _openNoise({Map<String, dynamic>? edit}) async {
    final res = await showParityForm(
      context,
      titleKey: edit != null ? 'hearing.edit' : 'hearing.add_noise',
      fields: [
        const FieldDef('date', FieldKind.date, labelKey: 'glucose.date_time'),
        FieldDef('activity', FieldKind.choice, labelKey: 'hearing.activity', options: [
          for (final a in ['concert', 'nightclub', 'construction', 'factory', 'headphones', 'lawn_mowing', 'power_tools', 'sporting_event']) FieldOption(a, 'hearing.noise_activities.$a'),
        ]),
        const FieldDef('durationMinutes', FieldKind.integer, labelKey: 'hearing.duration', requiredField: true),
        const FieldDef('estimatedDecibels', FieldKind.integer, labelKey: 'hearing.estimated_db', requiredField: true),
        const FieldDef('usedProtection', FieldKind.toggle, labelKey: 'hearing.ear_protection'),
        const FieldDef('notes', FieldKind.text, labelKey: 'hearing.notes'),
      ],
      initial: {'date': todayYmd(), 'activity': 'headphones', 'usedProtection': false, if (edit != null) ...edit},
      saveKey: 'hearing.save',
    );
    if (res == null) return;
    final entry = <String, dynamic>{
      'id': edit?['id'] ?? newId(),
      'date': res['date'] ?? todayYmd(),
      'activity': res['activity'] ?? 'headphones',
      'durationMinutes': res['durationMinutes'] ?? 0,
      'estimatedDecibels': res['estimatedDecibels'] ?? 0,
      'usedProtection': res['usedProtection'] == true,
      if ((res['notes'] ?? '').toString().isNotEmpty) 'notes': res['notes'],
    };
    await _saveTo(_noise, edit, entry);
  }

  String _lossLabel(BuildContext context, num db) {
    if (db < 25) return context.t('hearing.normal');
    if (db < 40) return context.t('hearing.mild_loss');
    if (db < 70) return context.t('hearing.moderate_loss');
    return context.t('hearing.severe_loss');
  }

  int _n(dynamic v) => (v as num?)?.round() ?? 0;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    if (!_loaded) return const Padding(padding: EdgeInsets.symmetric(vertical: 60), child: Center(child: CircularProgressIndicator()));
    final latest = _tests.isEmpty ? null : _tests.first;
    final activeTin = _tinnitus.where((e) => _n(e['severity']) >= 4).length;
    final loudNoise = _noise.where((e) => _n(e['estimatedDecibels']) >= 85 && e['usedProtection'] != true).length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        parityHeader(context, titleKey: 'hearing.title', icon: Icons.hearing_outlined),
        const SizedBox(height: 14),
        OmniGrid(children: [
          parityStat(context, label: context.t('hearing.hearing'), value: latest == null ? context.t('hearing.no_recent_test') : 'L ${_lossLabel(context, _n(latest['leftEarLoss']))} · R ${_lossLabel(context, _n(latest['rightEarLoss']))}'),
          parityStat(context, label: context.t('hearing.tinnitus'), value: '${_tinnitus.length}'),
          parityStat(context, label: context.t('hearing.noise_events'), value: '${_noise.length}'),
          parityStat(context, label: context.t('hearing.protection'), value: '${loudNoise == 0 ? context.t('hearing.protected') : loudNoise}'),
        ]),
        const SizedBox(height: 10),
        Text('${context.t('hearing.tests')}: ${_tests.length} · ${context.t('hearing.active')}: $activeTin', style: TextStyle(fontSize: 12, color: c.textSecondary)),
        const SizedBox(height: 14),
        Wrap(
          spacing: 8,
          children: [
            ChoiceChip(label: Text(context.t('hearing.tests')), selected: _tab == 'tests', onSelected: (_) => setState(() => _tab = 'tests')),
            ChoiceChip(label: Text(context.t('hearing.tinnitus')), selected: _tab == 'tinnitus', onSelected: (_) => setState(() => _tab = 'tinnitus')),
            ChoiceChip(label: Text(context.t('hearing.noise_exposure')), selected: _tab == 'noise', onSelected: (_) => setState(() => _tab = 'noise')),
          ],
        ),
        const SizedBox(height: 12),
        if (_tab == 'tests') ...[
          SizedBox(width: double.infinity, child: ElevatedButton.icon(onPressed: () => _openTest(), icon: const Icon(Icons.add, size: 18), label: Text(context.t('hearing.add_test')))),
          const SizedBox(height: 10),
          if (_tests.isEmpty)
            Padding(padding: const EdgeInsets.symmetric(vertical: 24), child: Center(child: Text(context.t('hearing.no_tests'), style: TextStyle(color: c.textMuted))))
          else
            for (final e in _tests)
              parityLogRow(
                context,
                title: '${fmtDateShort(context, (e['date'] ?? '').toString())} · ${context.t('hearing.left_ear')}: ${_n(e['leftEarLoss'])} dB · ${context.t('hearing.right_ear')}: ${_n(e['rightEarLoss'])} dB',
                subtitle: '${_lossLabel(context, _n(e['leftEarLoss']))} / ${_lossLabel(context, _n(e['rightEarLoss']))} · ${e['frequencyTested'] ?? ''} Hz${(e['clinic'] ?? '').toString().isNotEmpty ? ' · ${e['clinic']}' : ''}${(e['audiologist'] ?? '').toString().isNotEmpty ? ' · ${e['audiologist']}' : ''}${(e['notes'] ?? '').toString().isNotEmpty ? '\n${e['notes']}' : ''}',
                onEdit: () => _openTest(edit: e),
                onDelete: () => _deleteFrom(_tests, e),
              ),
        ] else if (_tab == 'tinnitus') ...[
          SizedBox(width: double.infinity, child: ElevatedButton.icon(onPressed: () => _openTinnitus(), icon: const Icon(Icons.add, size: 18), label: Text(context.t('hearing.add_tinnitus')))),
          const SizedBox(height: 10),
          if (_tinnitus.isEmpty)
            Padding(padding: const EdgeInsets.symmetric(vertical: 24), child: Center(child: Text(context.t('hearing.no_tinnitus'), style: TextStyle(color: c.textMuted))))
          else
            for (final e in _tinnitus)
              parityLogRow(
                context,
                title: '${fmtDateShort(context, (e['date'] ?? '').toString())} · ${context.t('hearing.severity')}: ${_n(e['severity'])}/10',
                subtitle: '${context.t('hearing.durations.${e['duration'] ?? 'occasional'}')} · ${context.t('hearing.pitches.${e['pitch'] ?? 'medium'}')}${((e['triggers'] as List?) ?? const []).isNotEmpty ? '\n${(e['triggers'] as List).join(', ')}' : ''}${(e['notes'] ?? '').toString().isNotEmpty ? '\n${e['notes']}' : ''}',
                onEdit: () => _openTinnitus(edit: e),
                onDelete: () => _deleteFrom(_tinnitus, e),
              ),
        ] else ...[
          SizedBox(width: double.infinity, child: ElevatedButton.icon(onPressed: () => _openNoise(), icon: const Icon(Icons.add, size: 18), label: Text(context.t('hearing.add_noise')))),
          const SizedBox(height: 10),
          if (_noise.isEmpty)
            Padding(padding: const EdgeInsets.symmetric(vertical: 24), child: Center(child: Text(context.t('hearing.no_noise'), style: TextStyle(color: c.textMuted))))
          else
            for (final e in _noise)
              parityLogRow(
                context,
                title: '${fmtDateShort(context, (e['date'] ?? '').toString())} · ${context.t('hearing.noise_activities.${e['activity'] ?? 'headphones'}')}',
                subtitle: '${_n(e['durationMinutes'])} ${context.t('hearing.minutes')} · ${_n(e['estimatedDecibels'])} dB · ${context.t('hearing.ear_protection')}: ${e['usedProtection'] == true ? context.t('gallbladder.yes') : context.t('gallbladder.no')}${(e['notes'] ?? '').toString().isNotEmpty ? '\n${e['notes']}' : ''}',
                onEdit: () => _openNoise(edit: e),
                onDelete: () => _deleteFrom(_noise, e),
              ),
        ],
        parityTip(context, 'hearing'),
      ],
    );
  }
}
