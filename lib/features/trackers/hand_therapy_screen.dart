import 'package:flutter/material.dart';

import '../../core/i18n/app_localizations.dart';
import '../../core/storage/local_store.dart';
import '../../theme/app_colors.dart';
import '../../widgets/omni_card.dart';
import 'parity_kit.dart';
import 'liver_tracker_screen.dart' show OmniGrid;

const _kStore = 'omni_hand_gesture';

class HandTherapyScreen extends StatefulWidget {
  const HandTherapyScreen({super.key});

  @override
  State<HandTherapyScreen> createState() => _HandTherapyScreenState();
}

class _HandTherapyScreenState extends State<HandTherapyScreen> {
  List<Map<String, dynamic>> _entries = [];
  bool _loaded = false;

  static const _exercises = ['wrist_circles', 'finger_stretches', 'fist_clenches', 'thumb_touches', 'prayer_stretch', 'wrist_flex_extend'];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    await LocalStore.instance.init();
    final raw = readList(_kStore);
    raw.sort((a, b) => (b['date'] ?? '').toString().compareTo((a['date'] ?? '').toString()));
    if (mounted) setState(() { _entries = raw; _loaded = true; });
  }

  Future<void> _persist() => writeList(_kStore, _entries);

  List<FieldDef> _fields() => [
        const FieldDef('date', FieldKind.date, labelKey: 'glucose.date_time'),
        FieldDef('exercise', FieldKind.choice, labelKey: 'hand.select_exercise', options: [for (final e in _exercises) FieldOption(e, 'hand.$e')]),
        const FieldDef('reps', FieldKind.integer, labelKey: 'hand.reps', hintKey: 'hand.reps_placeholder'),
        const FieldDef('painBefore', FieldKind.slider, labelKey: 'hand.pain_before', min: 0, max: 10, divisions: 10),
        const FieldDef('painAfter', FieldKind.slider, labelKey: 'hand.pain_after', min: 0, max: 10, divisions: 10),
        const FieldDef('notes', FieldKind.text, labelKey: 'common.notes'),
      ];

  Future<void> _openForm({Map<String, dynamic>? edit}) async {
    final res = await showParityForm(
      context,
      titleKey: edit != null ? 'common.edit' : 'hand.log_exercise',
      fields: _fields(),
      initial: {'date': todayYmd(), 'exercise': 'wrist_circles', 'reps': null, 'painBefore': 5, 'painAfter': 5, if (edit != null) ...edit},
      saveKey: 'common.save',
    );
    if (res == null) return;
    final entry = <String, dynamic>{
      'id': edit?['id'] ?? newId(),
      'date': res['date'] ?? todayYmd(),
      'exercise': res['exercise'] ?? 'wrist_circles',
      'reps': res['reps'] ?? 0,
      'painBefore': res['painBefore'] ?? 5,
      'painAfter': res['painAfter'] ?? 5,
      if ((res['notes'] ?? '').toString().isNotEmpty) 'notes': res['notes'],
    };
    setState(() {
      _entries.removeWhere((e) => e['id'] == entry['id'] || e['date'] == entry['date']);
      _entries.insert(0, entry);
      _entries.sort((a, b) => (b['date'] ?? '').toString().compareTo((a['date'] ?? '').toString()));
    });
    await _persist();
  }

  Future<void> _delete(Map<String, dynamic> e) async {
    if (!await confirmDelete(context, 'common.delete')) return;
    setState(() => _entries.removeWhere((x) => x['id'] == e['id']));
    await _persist();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    if (!_loaded) return const Padding(padding: EdgeInsets.symmetric(vertical: 60), child: Center(child: CircularProgressIndicator()));
    final avgReduction = _entries.isEmpty ? 0.0 : _entries.fold<double>(0, (a, e) => a + ((((e['painBefore'] as num?)?.toDouble() ?? 0) - ((e['painAfter'] as num?)?.toDouble() ?? 0)))) / _entries.length;
    final last = _entries.isEmpty ? null : _entries.first;
    final today = _entries.where((e) => e['date'] == todayYmd()).cast<Map<String, dynamic>?>().firstWhere((e) => true, orElse: () => null);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        parityHeader(context, titleKey: 'hand.title', icon: Icons.pan_tool_alt_outlined),
        const SizedBox(height: 14),
        OmniGrid(children: [
          parityStat(context, label: context.t('hand.total_sessions'), value: '${_entries.length}'),
          parityStat(context, label: context.t('hand.avg_pain_reduction'), value: '${avgReduction.toStringAsFixed(1)} ${context.t('hand.points')}'),
          parityStat(context, label: context.t('hand.points'), value: avgReduction.toStringAsFixed(1)),
          parityStat(context, label: context.t('hand.last_session'), value: last == null ? '—' : fmtDateShort(context, (last['date'] ?? '').toString())),
        ]),
        const SizedBox(height: 12),
        SizedBox(width: double.infinity, child: ElevatedButton.icon(onPressed: () => _openForm(), icon: const Icon(Icons.add, size: 18), label: Text(context.t('hand.log_exercise')))),
        if (today != null)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Text('${context.t('common.today')}: ${context.t('hand.${today['exercise'] ?? 'wrist_circles'}')} · ${context.t('hand.reps')}: ${today['reps'] ?? 0} · ${context.t('hand.pain_before')}: ${today['painBefore']}/10 · ${context.t('hand.pain_after')}: ${today['painAfter']}/10', style: TextStyle(fontSize: 12.5, color: c.textSecondary)),
          ),
        const SizedBox(height: 14),
        Text(context.t('hand.exercise_guide'), style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: c.textPrimary)),
        const SizedBox(height: 8),
        OmniCard(
          padding: const EdgeInsets.all(12),
          child: Column(
            children: [
              for (final e in _exercises)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(Icons.self_improvement, size: 16, color: c.brand),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(context.t('hand.$e'), style: TextStyle(fontWeight: FontWeight.w600, fontSize: 12.5, color: c.textPrimary)),
                            Text(context.t('hand.${e}_desc'), style: TextStyle(fontSize: 11.5, color: c.textSecondary)),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Text('${context.t('hand.history')} (${_entries.length})', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: c.textPrimary)),
        const SizedBox(height: 8),
        if (_entries.isEmpty)
          Padding(padding: const EdgeInsets.symmetric(vertical: 24), child: Center(child: Text(context.t('hand.no_exercises'), style: TextStyle(color: c.textMuted))))
        else
          for (final e in _entries)
            Builder(builder: (ctx) {
              final before = (e['painBefore'] as num?)?.round() ?? 0;
              final after = (e['painAfter'] as num?)?.round() ?? 0;
              return parityLogRow(
                ctx,
                title: '${fmtDateShort(ctx, (e['date'] ?? '').toString())} · ${ctx.t('hand.${e['exercise'] ?? 'wrist_circles'}')} · ${e['reps'] ?? 0} ${ctx.t('hand.reps')}',
                subtitle: '${ctx.t('hand.pain')}: $before → $after · ${ctx.t('hand.change')}: ${after - before > 0 ? '+' : ''}${after - before}${(e['notes'] ?? '').toString().isNotEmpty ? '\n${e['notes']}' : ''}',
                onEdit: () => _openForm(edit: e),
                onDelete: () => _delete(e),
              );
            }),
        parityTip(context, 'hand'),
      ],
    );
  }
}
