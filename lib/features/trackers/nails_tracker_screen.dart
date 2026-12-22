import 'package:flutter/material.dart';

import '../../core/i18n/app_localizations.dart';
import '../../core/storage/local_store.dart';
import '../../theme/app_colors.dart';
import 'parity_kit.dart';
import 'liver_tracker_screen.dart' show OmniGrid;

const _kCare = 'omni_nails';
const _kFungal = 'omni_fungal';

class NailsTrackerScreen extends StatefulWidget {
  const NailsTrackerScreen({super.key});

  @override
  State<NailsTrackerScreen> createState() => _NailsTrackerScreenState();
}

class _NailsTrackerScreenState extends State<NailsTrackerScreen> {
  List<Map<String, dynamic>> _care = [];
  List<Map<String, dynamic>> _fungal = [];
  bool _loaded = false;
  String _tab = 'care';
  String _date = todayYmd();

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    await LocalStore.instance.init();
    List<Map<String, dynamic>> s(String k, String key) => readList(k)..sort((a, b) => (b[key] ?? '').toString().compareTo((a[key] ?? '').toString()));
    if (mounted) setState(() { _care = s(_kCare, 'date'); _fungal = s(_kFungal, 'startDate'); _loaded = true; });
  }

  Future<void> _persist() async {
    await writeList(_kCare, _care);
    await writeList(_kFungal, _fungal);
  }

  List<FieldDef> _careFields() => [
        const FieldDef('date', FieldKind.date, labelKey: 'glucose.date_time'),
        const FieldDef('fingernailsTrimmed', FieldKind.toggle, labelKey: 'nails.fingernails_trimmed'),
        const FieldDef('toenailsTrimmed', FieldKind.toggle, labelKey: 'nails.toenails_trimmed'),
        FieldDef('fingernailsCondition', FieldKind.choice, labelKey: 'nails.fingernails_condition', options: prefixOptions('nails.conditions', ['healthy', 'brittle', 'yellowing', 'ridges', 'splitting'])),
        FieldDef('toenailsCondition', FieldKind.choice, labelKey: 'nails.toenails_condition', options: prefixOptions('nails.conditions', ['healthy', 'brittle', 'yellowing', 'ridges', 'splitting', 'thickened', 'discolored'])),
        const FieldDef('fungalInfection', FieldKind.toggle, labelKey: 'nails.fungal_infection'),
        const FieldDef('ingrownNail', FieldKind.toggle, labelKey: 'nails.ingrown_nail'),
        const FieldDef('infectedCuticle', FieldKind.toggle, labelKey: 'nails.infected_cuticle'),
        const FieldDef('professionalCare', FieldKind.toggle, labelKey: 'nails.professional_care'),
        const FieldDef('notes', FieldKind.text, labelKey: 'common.notes'),
      ];

  Future<void> _openCare({Map<String, dynamic>? edit}) async {
    Map<String, dynamic>? existing = edit;
    if (existing == null) {
      for (final e in _care) {
        if (e['date'] == _date) { existing = e; break; }
      }
    }
    final res = await showParityForm(
      context,
      titleKey: existing != null ? 'nails.edit' : 'nails.add_care',
      fields: _careFields(),
      initial: {
        'date': _date,
        'fingernailsTrimmed': false,
        'toenailsTrimmed': false,
        'fingernailsCondition': 'healthy',
        'toenailsCondition': 'healthy',
        'fungalInfection': false,
        'ingrownNail': false,
        'infectedCuticle': false,
        'professionalCare': false,
        if (existing != null) ...existing,
      },
      saveKey: 'nails.save',
    );
    if (res == null) return;
    final entry = <String, dynamic>{
      'id': existing?['id'] ?? newId(),
      'date': res['date'] ?? _date,
      'fingernailsTrimmed': res['fingernailsTrimmed'] == true,
      'toenailsTrimmed': res['toenailsTrimmed'] == true,
      'fingernailsCondition': res['fingernailsCondition'] ?? 'healthy',
      'toenailsCondition': res['toenailsCondition'] ?? 'healthy',
      'fungalInfection': res['fungalInfection'] == true,
      'ingrownNail': res['ingrownNail'] == true,
      'infectedCuticle': res['infectedCuticle'] == true,
      'professionalCare': res['professionalCare'] == true,
      if ((res['notes'] ?? '').toString().isNotEmpty) 'notes': res['notes'],
    };
    setState(() {
      _care.removeWhere((e) => e['id'] == entry['id'] || e['date'] == entry['date']);
      _care.insert(0, entry);
      _care.sort((a, b) => (b['date'] ?? '').toString().compareTo((a['date'] ?? '').toString()));
      _date = entry['date'].toString();
    });
    await _persist();
  }

  List<FieldDef> _fungalFields() => const [
        FieldDef('startDate', FieldKind.date, labelKey: 'nails.start_date', requiredField: true),
        FieldDef('location', FieldKind.choice, labelKey: 'nails.location', options: [
          FieldOption('fingernail', 'nails.fingernail'),
          FieldOption('toenail', 'nails.toenail'),
        ]),
        FieldDef('whichNail', FieldKind.text, labelKey: 'nails.which_nail', hintKey: 'nails.which_nail_placeholder'),
        FieldDef('treatment', FieldKind.text, labelKey: 'nails.treatment', hintKey: 'nails.treatment_placeholder'),
        FieldDef('resolved', FieldKind.toggle, labelKey: 'nails.issue_resolved'),
        FieldDef('notes', FieldKind.text, labelKey: 'common.notes'),
      ];

  Future<void> _openFungal({Map<String, dynamic>? edit}) async {
    final res = await showParityForm(
      context,
      titleKey: edit != null ? 'nails.edit' : 'nails.log_fungal_issue',
      fields: _fungalFields(),
      initial: {'startDate': todayYmd(), 'location': 'toenail', 'resolved': false, if (edit != null) ...edit},
      saveKey: 'nails.save',
    );
    if (res == null) return;
    final entry = <String, dynamic>{
      'id': edit?['id'] ?? newId(),
      'startDate': res['startDate'] ?? todayYmd(),
      'location': res['location'] ?? 'toenail',
      if ((res['whichNail'] ?? '').toString().isNotEmpty) 'whichNail': res['whichNail'],
      'treatment': (res['treatment'] ?? '').toString().isEmpty ? context.t('nails.not_specified') : res['treatment'],
      'resolved': res['resolved'] == true,
      if ((res['notes'] ?? '').toString().isNotEmpty) 'notes': res['notes'],
    };
    setState(() {
      if (edit != null) {
        final i = _fungal.indexWhere((e) => e['id'] == edit['id']);
        if (i >= 0) _fungal[i] = entry; else _fungal.insert(0, entry);
      } else {
        _fungal.insert(0, entry);
      }
      _fungal.sort((a, b) => (b['startDate'] ?? '').toString().compareTo((a['startDate'] ?? '').toString()));
    });
    await _persist();
  }

  Future<void> _deleteFrom(List<Map<String, dynamic>> list, Map<String, dynamic> e) async {
    if (!await confirmDelete(context, 'common.delete')) return;
    setState(() => list.removeWhere((x) => x['id'] == e['id']));
    await _persist();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    if (!_loaded) return const Padding(padding: EdgeInsets.symmetric(vertical: 60), child: Center(child: CircularProgressIndicator()));
    final activeFungal = _fungal.where((e) => e['resolved'] != true).length;
    final resolved = _fungal.where((e) => e['resolved'] == true).length;
    final success = _fungal.isEmpty ? 0 : (resolved * 100 / _fungal.length).round();
    final trimmed = _care.where((e) => e['fingernailsTrimmed'] == true || e['toenailsTrimmed'] == true);
    final lastTrim = trimmed.isEmpty ? null : trimmed.first['date'];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        parityHeader(context, titleKey: 'nails.title', icon: Icons.back_hand_outlined),
        const SizedBox(height: 14),
        OmniGrid(children: [
          parityStat(context, label: context.t('nails.active_fungal'), value: '$activeFungal'),
          parityStat(context, label: context.t('nails.last_trim'), value: lastTrim == null ? context.t('nails.not_logged') : fmtDateShort(context, lastTrim.toString())),
          parityStat(context, label: context.t('nails.treatment_success'), value: '$success%'),
          parityStat(context, label: context.t('nails.total_logs'), value: '${_care.length}'),
        ]),
        const SizedBox(height: 14),
        Row(
          children: [
            ChoiceChip(label: Text(context.t('nails.daily_care')), selected: _tab == 'care', onSelected: (_) => setState(() => _tab = 'care')),
            const SizedBox(width: 8),
            ChoiceChip(label: Text('${context.t('nails.fungal_issues')} ($activeFungal)'), selected: _tab == 'fungal', onSelected: (_) => setState(() => _tab = 'fungal')),
          ],
        ),
        const SizedBox(height: 12),
        if (_tab == 'care') ...[
          Row(
            children: [
              Expanded(child: OutlinedButton.icon(onPressed: () async {
                final p = await showDatePicker(context: context, initialDate: DateTime.tryParse(_date) ?? DateTime.now(), firstDate: DateTime(2000), lastDate: DateTime(2100));
                if (p != null) setState(() => _date = ymd(p));
              }, icon: const Icon(Icons.calendar_today_outlined, size: 15), label: Text(fmtDateShort(context, _date)))),
              const SizedBox(width: 8),
              Expanded(child: ElevatedButton.icon(onPressed: () => _openCare(), icon: const Icon(Icons.add, size: 17), label: Text(context.t('nails.log_today'), overflow: TextOverflow.ellipsis))),
            ],
          ),
          const SizedBox(height: 12),
          Text('${context.t('nails.nail_care_history')} (${_care.length} ${context.t('nails.entries')})', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: c.textPrimary)),
          const SizedBox(height: 8),
          if (_care.isEmpty)
            Padding(padding: const EdgeInsets.symmetric(vertical: 24), child: Center(child: Text(context.t('nails.no_care'), style: TextStyle(color: c.textMuted))))
          else
            for (final e in _care)
              parityLogRow(
                context,
                title: '${fmtDateShort(context, (e['date'] ?? '').toString())} · ${context.t('nails.fingernails_condition')}: ${context.t('nails.conditions.${e['fingernailsCondition'] ?? 'healthy'}')} · ${context.t('nails.toenails_condition')}: ${context.t('nails.conditions.${e['toenailsCondition'] ?? 'healthy'}')}',
                subtitle: '${e['fingernailsTrimmed'] == true ? '✓ ${context.t('nails.fingernails_trimmed')} · ' : ''}${e['toenailsTrimmed'] == true ? '✓ ${context.t('nails.toenails_trimmed')} · ' : ''}${e['fungalInfection'] == true ? '${context.t('nails.fungal_infection')} · ' : ''}${e['ingrownNail'] == true ? '${context.t('nails.ingrown_nail')} · ' : ''}${e['infectedCuticle'] == true ? '${context.t('nails.infected_cuticle')} · ' : ''}${e['professionalCare'] == true ? '${context.t('nails.professional_care')} ' : ''}${(e['notes'] ?? '').toString().isNotEmpty ? '\n${e['notes']}' : ''}',
                onEdit: () => _openCare(edit: e),
                onDelete: () => _deleteFrom(_care, e),
              ),
        ] else ...[
          SizedBox(width: double.infinity, child: ElevatedButton.icon(onPressed: () => _openFungal(), icon: const Icon(Icons.add, size: 18), label: Text(context.t('nails.log_issue')))),
          const SizedBox(height: 10),
          if (_fungal.isEmpty)
            Padding(padding: const EdgeInsets.symmetric(vertical: 24), child: Center(child: Text(context.t('nails.no_fungal'), style: TextStyle(color: c.textMuted))))
          else
            for (final e in _fungal)
              parityLogRow(
                context,
                title: '${context.t('nails.${e['location'] ?? 'toenail'}')}${(e['whichNail'] ?? '').toString().isNotEmpty ? ' · ${e['whichNail']}' : ''} · ${e['resolved'] == true ? context.t('nails.resolved') : context.t('nails.active')}',
                subtitle: '${fmtDateShort(context, (e['startDate'] ?? '').toString())} · ${context.t('nails.treatment')}: ${e['treatment'] ?? context.t('nails.not_specified')}${(e['notes'] ?? '').toString().isNotEmpty ? '\n${e['notes']}' : ''}',
                onEdit: () => _openFungal(edit: e),
                onDelete: () => _deleteFrom(_fungal, e),
              ),
        ],
        parityTip(context, 'nails'),
      ],
    );
  }
}
