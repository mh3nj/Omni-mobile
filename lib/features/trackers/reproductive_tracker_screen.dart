import 'package:flutter/material.dart';

import '../../core/i18n/app_localizations.dart';
import '../../core/storage/local_store.dart';
import '../../theme/app_colors.dart';
import 'parity_kit.dart';
import 'liver_tracker_screen.dart' show OmniGrid;

const _kCycles = 'omni_cycles';
const _kSexual = 'omni_sexual';

class ReproductiveTrackerScreen extends StatefulWidget {
  const ReproductiveTrackerScreen({super.key});

  @override
  State<ReproductiveTrackerScreen> createState() => _ReproductiveTrackerScreenState();
}

class _ReproductiveTrackerScreenState extends State<ReproductiveTrackerScreen> {
  List<Map<String, dynamic>> _cycles = [];
  List<Map<String, dynamic>> _sexual = [];
  bool _loaded = false;
  String _tab = 'cycle';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    await LocalStore.instance.init();
    List<Map<String, dynamic>> s(String k) => readList(k)..sort((a, b) {
          final ka = (a['startDate'] ?? a['date'] ?? '').toString();
          final kb = (b['startDate'] ?? b['date'] ?? '').toString();
          return kb.compareTo(ka);
        });
    if (mounted) setState(() { _cycles = s(_kCycles); _sexual = s(_kSexual); _loaded = true; });
  }

  Future<void> _persist() async {
    await writeList(_kCycles, _cycles);
    await writeList(_kSexual, _sexual);
  }

  List<FieldDef> _cycleFields() => [
        const FieldDef('startDate', FieldKind.date, labelKey: 'reproductive.start_date', requiredField: true),
        const FieldDef('endDate', FieldKind.date, labelKey: 'reproductive.end_date'),
        const FieldDef('flowIntensity', FieldKind.choice, labelKey: 'reproductive.flow_intensity', options: [
          FieldOption('light', 'reproductive.light'),
          FieldOption('medium', 'reproductive.medium'),
          FieldOption('heavy', 'reproductive.heavy'),
        ]),
        FieldDef('symptoms', FieldKind.multiChoice, labelKey: 'reproductive.symptoms', storeLabel: true, options: [
          for (final s in ['cramps', 'bloating', 'headache', 'fatigue', 'mood_swings', 'breast_tenderness', 'back_pain', 'nausea', 'acne', 'insomnia']) FieldOption(s, 'reproductive.symptoms_list.$s'),
        ]),
        const FieldDef('notes', FieldKind.text, labelKey: 'reproductive.notes'),
      ];

  Future<void> _openCycle({Map<String, dynamic>? edit}) async {
    final res = await showParityForm(
      context,
      titleKey: edit != null ? 'reproductive.edit' : 'reproductive.add_cycle',
      fields: _cycleFields(),
      initial: {'startDate': todayYmd(), 'endDate': todayYmd(), 'flowIntensity': 'medium', 'symptoms': <String>[], if (edit != null) ...edit},
      saveKey: 'reproductive.save',
    );
    if (res == null) return;
    final entry = <String, dynamic>{
      'id': edit?['id'] ?? newId(),
      'startDate': res['startDate'] ?? todayYmd(),
      'endDate': res['endDate'] ?? res['startDate'] ?? todayYmd(),
      'flowIntensity': res['flowIntensity'] ?? 'medium',
      if (((res['symptoms'] as List?) ?? const []).isNotEmpty) 'symptoms': res['symptoms'],
      if ((res['notes'] ?? '').toString().isNotEmpty) 'notes': res['notes'],
    };
    setState(() {
      if (edit != null) {
        final i = _cycles.indexWhere((e) => e['id'] == edit['id']);
        if (i >= 0) _cycles[i] = entry; else _cycles.insert(0, entry);
      } else {
        _cycles.insert(0, entry);
      }
      _cycles.sort((a, b) => (b['startDate'] ?? '').toString().compareTo((a['startDate'] ?? '').toString()));
    });
    await _persist();
  }

  List<FieldDef> _sexualFields() => const [
        FieldDef('date', FieldKind.date, labelKey: 'glucose.date_time'),
        FieldDef('active', FieldKind.toggle, labelKey: 'reproductive.active_today'),
        FieldDef('libidoLevel', FieldKind.slider, labelKey: 'reproductive.libido_level', min: 1, max: 5, divisions: 4),
        FieldDef('satisfaction', FieldKind.slider, labelKey: 'reproductive.satisfaction_level', min: 1, max: 5, divisions: 4),
        FieldDef('discomfort', FieldKind.toggle, labelKey: 'reproductive.experienced_discomfort'),
        FieldDef('protectionUsed', FieldKind.toggle, labelKey: 'reproductive.used_protection'),
        FieldDef('notes', FieldKind.text, labelKey: 'reproductive.notes'),
      ];

  Future<void> _openSexual({Map<String, dynamic>? edit}) async {
    final res = await showParityForm(
      context,
      titleKey: edit != null ? 'reproductive.edit' : 'reproductive.add_sexual',
      fields: _sexualFields(),
      initial: {'date': todayYmd(), 'active': false, 'libidoLevel': 3, 'satisfaction': 3, 'discomfort': false, 'protectionUsed': false, if (edit != null) ...edit},
      saveKey: 'reproductive.save',
    );
    if (res == null) return;
    final entry = <String, dynamic>{
      'id': edit?['id'] ?? newId(),
      'date': res['date'] ?? todayYmd(),
      'active': res['active'] == true,
      'libidoLevel': res['libidoLevel'] ?? 3,
      'satisfaction': res['satisfaction'] ?? 3,
      'discomfort': res['discomfort'] == true,
      'protectionUsed': res['protectionUsed'] == true,
      if ((res['notes'] ?? '').toString().isNotEmpty) 'notes': res['notes'],
    };
    setState(() {
      if (edit != null) {
        final i = _sexual.indexWhere((e) => e['id'] == edit['id']);
        if (i >= 0) _sexual[i] = entry; else _sexual.insert(0, entry);
      } else {
        _sexual.insert(0, entry);
      }
      _sexual.sort((a, b) => (b['date'] ?? '').toString().compareTo((a['date'] ?? '').toString()));
    });
    await _persist();
  }

  Future<void> _deleteFrom(List<Map<String, dynamic>> list, Map<String, dynamic> e) async {
    if (!await confirmDelete(context, 'common.delete')) return;
    setState(() => list.removeWhere((x) => x['id'] == e['id']));
    await _persist();
  }

  int get _cycleDay {
    if (_cycles.isEmpty) return 0;
    final start = DateTime.tryParse((_cycles.first['startDate'] ?? '').toString());
    if (start == null) return 0;
    return DateTime.now().difference(start).inDays + 1;
  }

  int get _avgCycle {
    if (_cycles.length < 2) return 0;
    final dates = _cycles.map((e) => DateTime.tryParse((e['startDate'] ?? '').toString())).whereType<DateTime>().toList();
    var total = 0;
    for (var i = 0; i < dates.length - 1; i++) {
      total += dates[i].difference(dates[i + 1]).inDays;
    }
    return dates.length < 2 ? 0 : (total / (dates.length - 1)).round();
  }

  String _libido(BuildContext context, dynamic v) {
    final n = (v as num?)?.toInt() ?? 3;
    return context.t(n <= 2 ? 'reproductive.libido_low' : (n == 3 ? 'reproductive.libido_moderate' : 'reproductive.libido_high'));
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    if (!_loaded) return const Padding(padding: EdgeInsets.symmetric(vertical: 60), child: Center(child: CircularProgressIndicator()));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        parityHeader(context, titleKey: 'reproductive.title', icon: Icons.female_outlined),
        const SizedBox(height: 14),
        Row(
          children: [
            ChoiceChip(label: Text(context.t('reproductive.menstrual_cycle')), selected: _tab == 'cycle', onSelected: (_) => setState(() => _tab = 'cycle')),
            const SizedBox(width: 8),
            ChoiceChip(label: Text(context.t('reproductive.sexual_health')), selected: _tab == 'sexual', onSelected: (_) => setState(() => _tab = 'sexual')),
          ],
        ),
        const SizedBox(height: 12),
        if (_tab == 'cycle') ...[
          OmniGrid(children: [
            parityStat(context, label: context.t('reproductive.last_period'), value: _cycles.isEmpty ? '—' : fmtDateShort(context, (_cycles.first['startDate'] ?? '').toString())),
            parityStat(context, label: context.t('reproductive.cycle_day'), value: '$_cycleDay ${context.t('common.days')}'),
            parityStat(context, label: context.t('reproductive.cycles_tracked'), value: '${_cycles.length}'),
            parityStat(context, label: context.t('reproductive.avg_cycle'), value: '$_avgCycle ${context.t('common.days')}'),
          ]),
          const SizedBox(height: 12),
          SizedBox(width: double.infinity, child: ElevatedButton.icon(onPressed: () => _openCycle(), icon: const Icon(Icons.add, size: 18), label: Text(context.t('reproductive.add_cycle')))),
          const SizedBox(height: 12),
          Text('${context.t('reproductive.cycle_history')} (${_cycles.length} ${context.t('reproductive.cycles')})', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: c.textPrimary)),
          const SizedBox(height: 8),
          if (_cycles.isEmpty)
            Padding(padding: const EdgeInsets.symmetric(vertical: 24), child: Center(child: Text(context.t('reproductive.no_cycles'), style: TextStyle(color: c.textMuted))))
          else
            for (final e in _cycles)
              Builder(builder: (ctx) {
                final s = DateTime.tryParse((e['startDate'] ?? '').toString());
                final en = DateTime.tryParse((e['endDate'] ?? '').toString());
                final dur = s != null && en != null ? en.difference(s).inDays + 1 : 0;
                return parityLogRow(
                  ctx,
                  title: '${fmtDateShort(ctx, (e['startDate'] ?? '').toString())} · ${dur > 0 ? '$dur ${ctx.t('common.days')} · ' : ''}${ctx.t('reproductive.${e['flowIntensity'] ?? 'medium'}')}',
                  subtitle: '${((e['symptoms'] as List?) ?? const []).isNotEmpty ? '${(e['symptoms'] as List).join(', ')}' : ''}${(e['notes'] ?? '').toString().isNotEmpty ? '\n${e['notes']}' : ''}',
                  onEdit: () => _openCycle(edit: e),
                  onDelete: () => _deleteFrom(_cycles, e),
                );
              }),
        ] else ...[
          SizedBox(width: double.infinity, child: ElevatedButton.icon(onPressed: () => _openSexual(), icon: const Icon(Icons.add, size: 18), label: Text(context.t('reproductive.add_sexual')))),
          const SizedBox(height: 12),
          Text('${context.t('reproductive.sexual_history')} (${_sexual.length} ${context.t('reproductive.entries')})', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: c.textPrimary)),
          const SizedBox(height: 8),
          if (_sexual.isEmpty)
            Padding(padding: const EdgeInsets.symmetric(vertical: 24), child: Center(child: Text(context.t('reproductive.no_sexual'), style: TextStyle(color: c.textMuted))))
          else
            for (final e in _sexual)
              parityLogRow(
                context,
                title: '${fmtDateShort(context, (e['date'] ?? '').toString())} · ${e['active'] == true ? context.t('reproductive.active_yes') : context.t('reproductive.active_no')}',
                subtitle: '${context.t('reproductive.libido')}: ${_libido(context, e['libidoLevel'])} (${e['libidoLevel'] ?? 3}/5) · ${context.t('reproductive.satisfaction')}: ${e['satisfaction'] ?? 3}/5 · ${context.t('reproductive.discomfort')}: ${e['discomfort'] == true ? context.t('gallbladder.yes') : context.t('gallbladder.no')} · ${context.t('reproductive.protection')}: ${e['protectionUsed'] == true ? context.t('gallbladder.yes') : context.t('gallbladder.no')}${(e['notes'] ?? '').toString().isNotEmpty ? '\n${e['notes']}' : ''}',
                onEdit: () => _openSexual(edit: e),
                onDelete: () => _deleteFrom(_sexual, e),
              ),
        ],
        parityTip(context, 'reproductive'),
      ],
    );
  }
}
