import 'package:flutter/material.dart';

import '../../core/i18n/app_localizations.dart';
import '../../core/storage/local_store.dart';
import '../../theme/app_colors.dart';
import '../../widgets/omni_card.dart';
import 'parity_kit.dart';
import 'liver_tracker_screen.dart' show OmniGrid;

const _kUrine = 'omni_urination';
const _kUti = 'omni_uti';

class BladderTrackerScreen extends StatefulWidget {
  const BladderTrackerScreen({super.key});

  @override
  State<BladderTrackerScreen> createState() => _BladderTrackerScreenState();
}

class _BladderTrackerScreenState extends State<BladderTrackerScreen> {
  List<Map<String, dynamic>> _urine = [];
  List<Map<String, dynamic>> _uti = [];
  bool _loaded = false;
  String _tab = 'urine';
  String _date = todayYmd();

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    await LocalStore.instance.init();
    List<Map<String, dynamic>> s(String k, String key) => readList(k)..sort((a, b) => (b[key] ?? '').toString().compareTo((a[key] ?? '').toString()));
    if (mounted) setState(() { _urine = s(_kUrine, 'date'); _uti = s(_kUti, 'startDate'); _loaded = true; });
  }

  Future<void> _persist() async {
    await writeList(_kUrine, _urine);
    await writeList(_kUti, _uti);
  }

  int _n(dynamic v) => (v as num?)?.round() ?? 0;

  List<FieldDef> _urineFields() => const [
        FieldDef('date', FieldKind.date, labelKey: 'glucose.date_time'),
        FieldDef('time', FieldKind.time, labelKey: 'bladder.time_of_last_log'),
        FieldDef('frequency', FieldKind.integer, labelKey: 'bladder.times_urinated_today', hintKey: 'bladder.times_urinated_placeholder', requiredField: true),
        FieldDef('nightTimeUrination', FieldKind.integer, labelKey: 'bladder.night_urination', hintKey: 'bladder.night_urination_placeholder'),
        FieldDef('urgency', FieldKind.slider, labelKey: 'bladder.urgency_level', min: 1, max: 5, divisions: 4),
        FieldDef('pain', FieldKind.toggle, labelKey: 'bladder.pain_during_urination'),
        FieldDef('burning', FieldKind.toggle, labelKey: 'bladder.burning_sensation'),
        FieldDef('bloodInUrine', FieldKind.toggle, labelKey: 'bladder.blood_in_urine'),
        FieldDef('cloudyUrine', FieldKind.toggle, labelKey: 'bladder.cloudy_urine'),
        FieldDef('notes', FieldKind.text, labelKey: 'common.notes'),
      ];

  Map<String, dynamic> _urineDefaults() => {
        'date': _date,
        'time': hhmm(DateTime.now()),
        'frequency': 6,
        'nightTimeUrination': 0,
        'urgency': 1,
        'pain': false,
        'burning': false,
        'bloodInUrine': false,
        'cloudyUrine': false,
        'notes': '',
      };

  Future<void> _openUrine({Map<String, dynamic>? edit}) async {
    Map<String, dynamic>? existing = edit;
    if (existing == null) {
      for (final e in _urine) {
        if (e['date'] == _date) { existing = e; break; }
      }
    }
    final res = await showParityForm(
      context,
      titleKey: existing != null ? 'bladder.edit' : 'bladder.add_urination',
      fields: _urineFields(),
      initial: {..._urineDefaults(), if (existing != null) ...existing},
      saveKey: 'bladder.save',
    );
    if (res == null) return;
    final entry = <String, dynamic>{
      'id': existing?['id'] ?? newId(),
      'date': res['date'] ?? _date,
      'time': res['time'] ?? hhmm(DateTime.now()),
      'frequency': res['frequency'] ?? 0,
      'nightTimeUrination': res['nightTimeUrination'] ?? 0,
      'urgency': res['urgency'] ?? 1,
      'pain': res['pain'] == true,
      'burning': res['burning'] == true,
      'bloodInUrine': res['bloodInUrine'] == true,
      'cloudyUrine': res['cloudyUrine'] == true,
      if ((res['notes'] ?? '').toString().isNotEmpty) 'notes': res['notes'],
    };
    setState(() {
      _urine.removeWhere((e) => e['id'] == entry['id'] || e['date'] == entry['date']);
      _urine.insert(0, entry);
      _urine.sort((a, b) => (b['date'] ?? '').toString().compareTo((a['date'] ?? '').toString()));
      _date = entry['date'].toString();
    });
    await _persist();
  }

  List<FieldDef> _utiFields() => [
        const FieldDef('startDate', FieldKind.date, labelKey: 'bladder.start_date', requiredField: true),
        const FieldDef('endDate', FieldKind.date, labelKey: 'bladder.end_date'),
        FieldDef('symptoms', FieldKind.multiChoice, labelKey: 'bladder.symptoms', storeLabel: true, options: [
          for (final s in ['frequent_urination', 'burning', 'cloudy_urine', 'strong_odor', 'pelvic_pain', 'blood', 'fever', 'nausea', 'back_pain', 'blood_in_stool']) FieldOption(s, 'bladder.symptoms_list.$s'),
        ]),
        const FieldDef('treatment', FieldKind.text, labelKey: 'bladder.treatment', hintKey: 'bladder.treatment_placeholder'),
        const FieldDef('doctorVisited', FieldKind.toggle, labelKey: 'bladder.doctor_visited'),
        const FieldDef('notes', FieldKind.text, labelKey: 'common.notes'),
      ];

  Future<void> _openUti({Map<String, dynamic>? edit}) async {
    final res = await showParityForm(
      context,
      titleKey: edit != null ? 'bladder.edit' : 'bladder.add_uti',
      fields: _utiFields(),
      initial: {'startDate': todayYmd(), 'endDate': '', 'symptoms': <String>[], 'doctorVisited': false, if (edit != null) ...edit},
      saveKey: 'bladder.save',
    );
    if (res == null) return;
    final entry = <String, dynamic>{
      'id': edit?['id'] ?? newId(),
      'startDate': res['startDate'] ?? todayYmd(),
      if ((res['endDate'] ?? '').toString().isNotEmpty) 'endDate': res['endDate'],
      if (((res['symptoms'] as List?) ?? const []).isNotEmpty) 'symptoms': res['symptoms'],
      if ((res['treatment'] ?? '').toString().isNotEmpty) 'treatment': res['treatment'],
      'doctorVisited': res['doctorVisited'] == true,
      if ((res['notes'] ?? '').toString().isNotEmpty) 'notes': res['notes'],
    };
    setState(() {
      if (edit != null) {
        final i = _uti.indexWhere((e) => e['id'] == edit['id']);
        if (i >= 0) _uti[i] = entry; else _uti.insert(0, entry);
      } else {
        _uti.insert(0, entry);
      }
      _uti.sort((a, b) => (b['startDate'] ?? '').toString().compareTo((a['startDate'] ?? '').toString()));
    });
    await _persist();
  }

  Future<void> _deleteFrom(List<Map<String, dynamic>> list, Map<String, dynamic> e) async {
    if (!await confirmDelete(context, 'common.delete')) return;
    setState(() => list.removeWhere((x) => x['id'] == e['id']));
    await _persist();
  }

  bool _utiActive(Map<String, dynamic> e) => (e['endDate'] ?? '').toString().isEmpty;
  bool _utiRecent(Map<String, dynamic> e) {
    final start = DateTime.tryParse((e['startDate'] ?? '').toString());
    if (start == null) return false;
    return DateTime.now().difference(start).inDays <= 14 && _utiActive(e);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    if (!_loaded) return const Padding(padding: EdgeInsets.symmetric(vertical: 60), child: Center(child: CircularProgressIndicator()));
    final avgDaily = _urine.isEmpty ? 0.0 : _urine.fold<double>(0, (a, e) => a + _n(e['frequency'])) / _urine.length;
    final avgNight = _urine.isEmpty ? 0.0 : _urine.fold<double>(0, (a, e) => a + _n(e['nightTimeUrination'])) / _urine.length;
    final activeUti = _uti.where(_utiActive).length;
    final recentUti = _uti.where(_utiRecent).toList();
    final todayUrine = _urine.where((e) => e['date'] == _date).cast<Map<String, dynamic>?>().firstWhere((e) => true, orElse: () => null);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        parityHeader(context, titleKey: 'organs.bladder', icon: Icons.inbox_outlined),
        const SizedBox(height: 14),
        OmniGrid(children: [
          parityStat(context, label: context.t('bladder.avg_daily'), value: '${avgDaily.toStringAsFixed(1)} ${context.t('common.times')}'),
          parityStat(context, label: context.t('bladder.avg_night'), value: '${avgNight.toStringAsFixed(1)} ${context.t('common.times')}'),
          parityStat(context, label: context.t('bladder.uti_episodes'), value: '${_uti.length}'),
          parityStat(context, label: context.t('bladder.active_uti'), value: '$activeUti', valueColor: activeUti > 0 ? c.statusWarn : c.textPrimary),
        ]),
        if (recentUti.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: c.statusWarn.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(12), border: Border.all(color: c.statusWarn.withValues(alpha: 0.4))),
              child: Text('⚠ ${context.t('bladder.recent_uti')} · ${fmtDateShort(context, (recentUti.first['startDate'] ?? '').toString())}', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: c.statusWarn)),
            ),
          ),
        const SizedBox(height: 14),
        Row(
          children: [
            ChoiceChip(label: Text(context.t('bladder.daily_urination')), selected: _tab == 'urine', onSelected: (_) => setState(() => _tab = 'urine')),
            const SizedBox(width: 8),
            ChoiceChip(label: Text(context.t('bladder.uti_history')), selected: _tab == 'uti', onSelected: (_) => setState(() => _tab = 'uti')),
          ],
        ),
        const SizedBox(height: 12),
        if (_tab == 'urine') ...[
          Row(
            children: [
              Expanded(child: OutlinedButton.icon(onPressed: () async {
                final p = await showDatePicker(context: context, initialDate: DateTime.tryParse(_date) ?? DateTime.now(), firstDate: DateTime(2000), lastDate: DateTime(2100));
                if (p != null) setState(() => _date = ymd(p));
              }, icon: const Icon(Icons.calendar_today_outlined, size: 15), label: Text(fmtDateShort(context, _date)))),
              const SizedBox(width: 8),
              Expanded(child: ElevatedButton.icon(onPressed: () => _openUrine(), icon: const Icon(Icons.add, size: 17), label: Text(context.t('bladder.log_today'), overflow: TextOverflow.ellipsis))),
            ],
          ),
          const SizedBox(height: 10),
          OmniCard(
            child: todayUrine == null
                ? Text(context.t('bladder.no_urination'), style: TextStyle(color: c.textMuted, fontSize: 13))
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('${fmtDateShort(context, _date)} · ${context.t('bladder.last_log')}: ${todayUrine['time'] ?? '--:--'}', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5, color: c.textPrimary)),
                      const SizedBox(height: 8),
                      Text('${context.t('bladder.total_day')}: ${todayUrine['frequency'] ?? 0} · ${context.t('bladder.night_time')}: ${todayUrine['nightTimeUrination'] ?? 0} · ${context.t('bladder.urgency')}: ${todayUrine['urgency'] ?? 1}/5', style: TextStyle(fontSize: 12.5, color: c.textSecondary)),
                      if (todayUrine['pain'] == true || todayUrine['burning'] == true || todayUrine['bloodInUrine'] == true || todayUrine['cloudyUrine'] == true)
                        Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Text([
                            if (todayUrine['pain'] == true) context.t('bladder.pain_during_urination'),
                            if (todayUrine['burning'] == true) context.t('bladder.burning_sensation'),
                            if (todayUrine['bloodInUrine'] == true) context.t('bladder.blood_in_urine'),
                            if (todayUrine['cloudyUrine'] == true) context.t('bladder.cloudy_urine'),
                          ].join(' · '), style: TextStyle(fontSize: 12, color: c.statusWarn)),
                        ),
                      if ((todayUrine['notes'] ?? '').toString().isNotEmpty) Padding(padding: const EdgeInsets.only(top: 6), child: Text(todayUrine['notes'].toString(), style: TextStyle(fontSize: 12, color: c.textSecondary))),
                      Row(
                        children: [
                          TextButton(onPressed: () => _openUrine(edit: todayUrine), child: Text(context.t('common.edit'))),
                          TextButton(onPressed: () => _deleteFrom(_urine, todayUrine), child: Text(context.t('common.delete'), style: const TextStyle(color: Colors.red))),
                        ],
                      ),
                    ],
                  ),
          ),
          const SizedBox(height: 14),
          Text('${context.t('bladder.urination_history')} (${_urine.length} ${context.t('bladder.entries')})', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: c.textPrimary)),
          const SizedBox(height: 8),
          if (_urine.isEmpty)
            Padding(padding: const EdgeInsets.symmetric(vertical: 24), child: Center(child: Text(context.t('bladder.no_urination'), style: TextStyle(color: c.textMuted))))
          else
            for (final e in _urine)
              parityLogRow(
                context,
                title: '${fmtDateShort(context, (e['date'] ?? '').toString())} · ${e['time'] ?? '--:--'}',
                subtitle: '${context.t('bladder.total_day')}: ${e['frequency'] ?? 0} · ${context.t('bladder.night_time')}: ${e['nightTimeUrination'] ?? 0} · ${context.t('bladder.urgency')}: ${e['urgency'] ?? 1}/5',
                onEdit: () => _openUrine(edit: e),
                onDelete: () => _deleteFrom(_urine, e),
              ),
        ] else ...[
          SizedBox(width: double.infinity, child: ElevatedButton.icon(onPressed: () => _openUti(), icon: const Icon(Icons.add, size: 18), label: Text(context.t('bladder.log_uti')))),
          const SizedBox(height: 10),
          if (_uti.isEmpty)
            Padding(padding: const EdgeInsets.symmetric(vertical: 24), child: Center(child: Text(context.t('bladder.no_uti'), style: TextStyle(color: c.textMuted))))
          else
            for (final e in _uti)
              parityLogRow(
                context,
                title: '${fmtDateShort(context, (e['startDate'] ?? '').toString())}${(e['endDate'] ?? '').toString().isNotEmpty ? ' → ${fmtDateShort(context, e['endDate'].toString())}' : ' · ${context.t('bladder.active_uti')}'}',
                subtitle: '${((e['symptoms'] as List?) ?? const []).isNotEmpty ? '${(e['symptoms'] as List).join(', ')} · ' : ''}${context.t('bladder.treatment')}: ${(e['treatment'] ?? '').toString().isNotEmpty ? e['treatment'] : context.t('bladder.not_specified')} · ${context.t('bladder.doctor_visited')}: ${e['doctorVisited'] == true ? context.t('gallbladder.yes') : context.t('gallbladder.no')}${(e['notes'] ?? '').toString().isNotEmpty ? '\n${e['notes']}' : ''}',
                onEdit: () => _openUti(edit: e),
                onDelete: () => _deleteFrom(_uti, e),
              ),
        ],
        parityTip(context, 'bladder'),
      ],
    );
  }
}
