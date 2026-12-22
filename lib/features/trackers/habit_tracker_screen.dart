import 'package:flutter/material.dart';

import '../../core/i18n/app_localizations.dart';
import '../../core/storage/local_store.dart';
import '../../theme/app_colors.dart';
import '../../widgets/omni_card.dart';
import 'parity_kit.dart';
import 'liver_tracker_screen.dart' show OmniGrid;

const _kStore = 'omni_habits';
const _kCustom = 'omni_custom_habits';

class HabitTrackerScreen extends StatefulWidget {
  const HabitTrackerScreen({super.key});

  @override
  State<HabitTrackerScreen> createState() => _HabitTrackerScreenState();
}

class _HabitTrackerScreenState extends State<HabitTrackerScreen> {
  List<Map<String, dynamic>> _entries = [];
  List<Map<String, dynamic>> _customDefs = [];
  bool _loaded = false;
  String _date = todayYmd();
  String _view = 'daily';

  static const _habits = [
    ['noSmoking', 'habits.no_smoking'],
    ['noAlcohol', 'habits.no_alcohol'],
    ['noGambling', 'habits.no_gambling'],
    ['noFastFood', 'habits.no_fast_food'],
    ['didSports', 'habits.did_sports'],
    ['meditation', 'habits.meditation'],
    ['reading', 'habits.reading'],
  ];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    await LocalStore.instance.init();
    final raw = readList(_kStore);
    raw.sort((a, b) => (b['date'] ?? '').toString().compareTo((a['date'] ?? '').toString()));
    final defs = readList(_kCustom);
    if (mounted) setState(() { _entries = raw; _customDefs = defs; _loaded = true; });
  }

  Future<void> _persist() async {
    await writeList(_kStore, _entries);
    await writeList(_kCustom, _customDefs);
  }

  Map<String, dynamic>? _entryFor(String d) {
    for (final e in _entries) {
      if (e['date'] == d) return e;
    }
    return null;
  }

  Future<void> _saveEntry(String date, Map<String, bool> values, Set<String> customDone, String notes) async {
    final existing = _entryFor(date);
    final entry = <String, dynamic>{
      'id': existing?['id'] ?? newId(),
      'date': date,
      for (final h in _habits) h[0]: values[h[0]] == true,
      'customHabits': [for (final d in _customDefs) if (customDone.contains(d['name'])) {'name': d['name'], 'completed': true}],
      if (notes.trim().isNotEmpty) 'notes': notes.trim(),
    };
    setState(() {
      _entries.removeWhere((e) => e['date'] == date);
      _entries.insert(0, entry);
      _entries.sort((a, b) => (b['date'] ?? '').toString().compareTo((a['date'] ?? '').toString()));
    });
    await _persist();
  }

  Future<void> _addCustomHabit() async {
    final ctrl = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(ctx.t('habits.custom_habit_title')),
        content: TextField(controller: ctrl, autofocus: true, decoration: InputDecoration(labelText: ctx.t('habits.custom_name'), hintText: ctx.t('habits.custom_habit_placeholder'))),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(), child: Text(ctx.t('common.cancel'))),
          ElevatedButton(onPressed: () => Navigator.of(ctx).pop(ctrl.text.trim()), child: Text(ctx.t('common.add'))),
        ],
      ),
    );
    ctrl.dispose();
    if (name == null || name.isEmpty) return;
    if (_customDefs.any((d) => d['name'] == name)) return;
    setState(() => _customDefs.add({'name': name, 'completed': false}));
    await _persist();
  }

  Future<void> _deleteEntry(Map<String, dynamic> e) async {
    if (!await confirmDelete(context, 'habits.delete_confirm')) return;
    setState(() => _entries.removeWhere((x) => x['id'] == e['id']));
    await _persist();
  }

  bool _isPerfect(Map<String, dynamic> e) {
    for (final h in _habits) {
      if (e[h[0]] != true) return false;
    }
    return true;
  }

  int _streakFor(String habitKey) {
    var s = 0;
    var day = DateTime.now();
    while (true) {
      final e = _entryFor(ymd(day));
      if (e == null || e[habitKey] != true) break;
      s++;
      day = day.subtract(const Duration(days: 1));
    }
    return s;
  }

  int get _streak {
    var s = 0;
    var day = DateTime.now();
    while (true) {
      final e = _entryFor(ymd(day));
      if (e == null) break;
      s++;
      day = day.subtract(const Duration(days: 1));
    }
    return s;
  }

  Map<String, int> get _habitStreaks {
    return {for (final h in _habits) h[0]: _streakFor(h[0])};
  }

  Widget _streakChip(BuildContext context, String habitKey, String labelKey) {
    final c = context.colors;
    final streak = _habitStreaks[habitKey] ?? 0;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: streak > 0 ? c.statusGood.withValues(alpha: 0.15) : c.bgTertiary,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: streak > 0 ? c.statusGood : c.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('$streak', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: streak > 0 ? c.statusGood : c.textMuted)),
          Text(context.t(labelKey), style: TextStyle(fontSize: 9.5, color: c.textSecondary), maxLines: 1, overflow: TextOverflow.ellipsis),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    if (!_loaded) return const Padding(padding: EdgeInsets.symmetric(vertical: 60), child: Center(child: CircularProgressIndicator()));
    final perfectDays = _entries.where(_isPerfect).length;
    final entry = _entryFor(_date);
    final daysBack = _view == 'weekly' ? 7 : (_view == 'monthly' ? 30 : 1);
    final cutoff = ymd(DateTime.now().subtract(Duration(days: daysBack - 1)));
    final visibleEntries = _view == 'daily' ? _entries : _entries.where((e) => (e['date'] ?? '').toString().compareTo(cutoff) >= 0).toList();
    final values = <String, bool>{for (final h in _habits) h[0]: entry?[h[0]] == true};
    final entryCustom = <String>{for (final x in ((entry?['customHabits'] as List?) ?? const [])) ((x as Map)['name'] ?? '').toString()};
    final notesCtrl = TextEditingController(text: (entry?['notes'] ?? '').toString());
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        parityHeader(
          context,
          titleKey: 'habits.title',
          icon: Icons.checklist_outlined,
          trailing: TextButton.icon(onPressed: _addCustomHabit, icon: const Icon(Icons.add, size: 15), label: Text(context.t('habits.add_custom'))),
        ),
        const SizedBox(height: 14),
        OmniGrid(children: [
          parityStat(context, label: context.t('habits.days_tracked'), value: '${_entries.length}'),
          parityStat(context, label: context.t('habits.perfect_days'), value: '$perfectDays'),
          parityStat(context, label: context.t('habits.streak'), value: '$_streak ${context.t('common.days')}'),
          parityStat(context, label: context.t('habits.custom'), value: '${_customDefs.length}'),
        ]),
        const SizedBox(height: 10),
        Text(context.t('habits.per_habit_streaks'), style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12, color: c.textPrimary)),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          alignment: WrapAlignment.start,
          children: [
            for (final h in _habits)
              _streakChip(context, h[0], h[1]),
          ],
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            for (final v in ['daily', 'weekly', 'monthly'])
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(label: Text(context.t('habits.$v')), selected: _view == v, onSelected: (_) => setState(() => _view = v)),
              ),
          ],
        ),
        const SizedBox(height: 12),
        if (_view == 'daily') ...[
          Row(
            children: [
              Expanded(child: OutlinedButton.icon(onPressed: () async {
                final p = await showDatePicker(context: context, initialDate: DateTime.tryParse(_date) ?? DateTime.now(), firstDate: DateTime(2000), lastDate: DateTime(2100));
                if (p != null) setState(() => _date = ymd(p));
              }, icon: const Icon(Icons.calendar_today_outlined, size: 15), label: Text(fmtDateShort(context, _date)))),
              const SizedBox(width: 8),
              ElevatedButton.icon(onPressed: () => _saveEntry(_date, values, entryCustom, notesCtrl.text), icon: const Icon(Icons.save_outlined, size: 16), label: Text(context.t('habits.save'))),
            ],
          ),
          const SizedBox(height: 12),
          OmniCard(
            padding: const EdgeInsets.all(12),
            child: StatefulBuilder(builder: (ctx, setLocal) {
              return Column(
                children: [
                  for (final h in _habits)
                    CheckboxListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      controlAffinity: ListTileControlAffinity.leading,
                      value: values[h[0]] == true,
                      title: Text(ctx.t(h[1]), style: const TextStyle(fontSize: 13.5)),
                      onChanged: (v) => setLocal(() => values[h[0]] = v == true),
                    ),
                  for (final d in _customDefs)
                    CheckboxListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      controlAffinity: ListTileControlAffinity.leading,
                      value: entryCustom.contains(d['name']),
                      title: Text((d['name'] ?? '').toString(), style: const TextStyle(fontSize: 13.5)),
                      onChanged: (v) => setLocal(() => v == true ? entryCustom.add(d['name'].toString()) : entryCustom.remove(d['name'])),
                    ),
                  TextField(controller: notesCtrl, decoration: InputDecoration(labelText: ctx.t('habits.notes'))),
                ],
              );
            }),
          ),
        ],
        const SizedBox(height: 14),
        Text('${context.t('habits.history')} (${visibleEntries.length})', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: c.textPrimary)),
        const SizedBox(height: 8),
        if (visibleEntries.isEmpty)
          Padding(padding: const EdgeInsets.symmetric(vertical: 24), child: Center(child: Text(context.t('habits.no_entries'), style: TextStyle(color: c.textMuted))))
        else
          for (final e in visibleEntries)
            parityLogRow(
              context,
              title: fmtDateShort(context, (e['date'] ?? '').toString()),
              subtitle: '${[for (final h in _habits) if (e[h[0]] == true) context.t(h[1]), for (final x in ((e['customHabits'] as List?) ?? const [])) (((x as Map)['name'] ?? '').toString())].join(' · ')}${(e['notes'] ?? '').toString().isNotEmpty ? '\n${e['notes']}' : ''}',
              onEdit: () {
                setState(() { _date = (e['date'] ?? todayYmd()).toString(); _view = 'daily'; });
              },
              onDelete: () => _deleteEntry(e),
            ),
        parityTip(context, 'habits'),
      ],
    );
  }
}
