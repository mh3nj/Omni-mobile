import 'package:flutter/material.dart';

import '../../core/i18n/app_localizations.dart';
import '../../core/storage/local_store.dart';
import '../../theme/app_colors.dart';
import 'parity_kit.dart';
import 'liver_tracker_screen.dart' show OmniGrid;

class GrowthTrackerScreen extends StatefulWidget {
  const GrowthTrackerScreen({super.key});

  @override
  State<GrowthTrackerScreen> createState() => _GrowthTrackerScreenState();
}

class _GrowthTrackerScreenState extends State<GrowthTrackerScreen> {
  final Map<String, List<Map<String, dynamic>>> _data = {
    'reading': [],
    'writing': [],
    'fun': [],
    'social': [],
  };
  bool _loaded = false;
  String _tab = 'reading';

  static const _keys = {
    'reading': 'omni_readings',
    'writing': 'omni_writings',
    'fun': 'omni_fun_activities',
    'social': 'omni_social_interactions',
  };

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    await LocalStore.instance.init();
    for (final k in _keys.entries) {
      final raw = readList(k.value);
      raw.sort((a, b) => (b['date'] ?? '').toString().compareTo((a['date'] ?? '').toString()));
      _data[k.key] = raw;
    }
    if (mounted) setState(() => _loaded = true);
  }

  Future<void> _persist(String tab) => writeList(_keys[tab]!, _data[tab]!);

  List<FieldDef> _fields(String tab) {
    switch (tab) {
      case 'reading':
        return const [
          FieldDef('date', FieldKind.date, labelKey: 'glucose.date_time'),
          FieldDef('bookTitle', FieldKind.text, labelKey: 'growth.book_title', requiredField: true),
          FieldDef('pagesRead', FieldKind.integer, labelKey: 'growth.pages_read'),
          FieldDef('notes', FieldKind.text, labelKey: 'growth.notes'),
        ];
      case 'writing':
        return const [
          FieldDef('date', FieldKind.date, labelKey: 'glucose.date_time'),
          FieldDef('wordsWritten', FieldKind.integer, labelKey: 'growth.words_written'),
          FieldDef('topic', FieldKind.text, labelKey: 'growth.topic', requiredField: true),
          FieldDef('notes', FieldKind.text, labelKey: 'growth.notes'),
        ];
      case 'fun':
        return const [
          FieldDef('date', FieldKind.date, labelKey: 'glucose.date_time'),
          FieldDef('activity', FieldKind.text, labelKey: 'growth.activity', requiredField: true),
          FieldDef('duration', FieldKind.integer, labelKey: 'growth.duration_minutes'),
          FieldDef('enjoyment', FieldKind.slider, labelKey: 'growth.enjoyment', min: 1, max: 5, divisions: 4),
        ];
      default:
        return const [
          FieldDef('date', FieldKind.date, labelKey: 'glucose.date_time'),
          FieldDef('person', FieldKind.text, labelKey: 'growth.person', requiredField: true),
          FieldDef('duration', FieldKind.integer, labelKey: 'growth.duration_minutes'),
          FieldDef('quality', FieldKind.slider, labelKey: 'growth.quality', min: 1, max: 5, divisions: 4),
          FieldDef('notes', FieldKind.text, labelKey: 'growth.notes'),
        ];
    }
  }

  Map<String, dynamic> _defaults(String tab) => {
        'date': todayYmd(),
        if (tab == 'enjoyment' || tab == 'fun') 'enjoyment': 3,
        if (tab == 'social') 'quality': 3,
      };

  Future<void> _openForm({Map<String, dynamic>? edit}) async {
    final res = await showParityForm(
      context,
      titleKey: edit != null ? 'common.edit' : 'growth.add_${_tab}',
      fields: _fields(_tab),
      initial: {..._defaults(_tab), ...?edit},
      saveKey: 'common.save',
    );
    if (res == null) return;
    final entry = <String, dynamic>{
      'id': edit?['id'] ?? newId(),
      'date': res['date'] ?? todayYmd(),
      if (_tab == 'reading') ...{
        'bookTitle': res['bookTitle'] ?? '',
        'pagesRead': res['pagesRead'] ?? 0,
      },
      if (_tab == 'writing') ...{
        'wordsWritten': res['wordsWritten'] ?? 0,
        'topic': res['topic'] ?? '',
      },
      if (_tab == 'fun') ...{
        'activity': res['activity'] ?? '',
        'duration': res['duration'] ?? 0,
        'enjoyment': res['enjoyment'] ?? 3,
      },
      if (_tab == 'social') ...{
        'person': res['person'] ?? '',
        'duration': res['duration'] ?? 0,
        'quality': res['quality'] ?? 3,
      },
      if ((res['notes'] ?? '').toString().isNotEmpty) 'notes': res['notes'],
    };
    setState(() {
      _data[_tab]!.removeWhere((e) => e['id'] == entry['id']);
      _data[_tab]!.insert(0, entry);
      _data[_tab]!.sort((a, b) => (b['date'] ?? '').toString().compareTo((a['date'] ?? '').toString()));
    });
    await _persist(_tab);
  }

  Future<void> _delete(Map<String, dynamic> e) async {
    if (!await confirmDelete(context, 'common.delete')) return;
    setState(() => _data[_tab]!.removeWhere((x) => x['id'] == e['id']));
    await _persist(_tab);
  }

  int _sum(String tab, String key) => _data[tab]!.fold<int>(0, (a, e) => a + ((e[key] as num?)?.toInt() ?? 0));

  String _tabLabel(BuildContext context, String t) => context.t('growth.$t');

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    if (!_loaded) return const Padding(padding: EdgeInsets.symmetric(vertical: 60), child: Center(child: CircularProgressIndicator()));
    final list = _data[_tab]!;
    final totalPages = _sum('reading', 'pagesRead');
    final totalWords = _sum('writing', 'wordsWritten');
    final funMins = _sum('fun', 'duration');
    final weekAgo = ymd(DateTime.now().subtract(const Duration(days: 6)));
    final thisWeek = [for (final t in _keys.keys) ..._data[t]!.where((e) => (e['date'] ?? '').toString().compareTo(weekAgo) >= 0)].length;
    const emptyKeys = {'reading': 'growth.no_reading', 'writing': 'growth.no_writing', 'fun': 'growth.no_fun', 'social': 'growth.no_social'};
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        parityHeader(context, titleKey: 'growth.title', icon: Icons.auto_graph_outlined),
        const SizedBox(height: 14),
        OmniGrid(children: [
          parityStat(context, label: context.t('growth.total_pages'), value: '$totalPages'),
          parityStat(context, label: context.t('growth.total_words'), value: '$totalWords'),
          parityStat(context, label: context.t('growth.fun_hours'), value: (funMins / 60).toStringAsFixed(1)),
          parityStat(context, label: context.t('growth.this_week'), value: '$thisWeek'),
        ]),
        const SizedBox(height: 14),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final t in _keys.keys)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(label: Text(_tabLabel(context, t)), selected: _tab == t, onSelected: (_) => setState(() => _tab = t)),
                ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        SizedBox(width: double.infinity, child: ElevatedButton.icon(onPressed: () => _openForm(), icon: const Icon(Icons.add, size: 18), label: Text(context.t('growth.add_${_tab}')))),
        const SizedBox(height: 12),
        if (list.isEmpty)
          Padding(padding: const EdgeInsets.symmetric(vertical: 24), child: Center(child: Text(context.t(emptyKeys[_tab]!), style: TextStyle(color: c.textMuted))))
        else
          for (final e in list)
            parityLogRow(
              context,
              title: _title(e),
              subtitle: _subtitle(e),
              onEdit: () => _openForm(edit: e),
              onDelete: () => _delete(e),
            ),
      ],
    );
  }

  String _title(Map<String, dynamic> e) {
    final date = fmtDateShort(context, (e['date'] ?? '').toString());
    switch (_tab) {
      case 'reading':
        return '$date · ${e['bookTitle'] ?? ''}';
      case 'writing':
        return '$date · ${e['topic'] ?? ''}';
      case 'fun':
        return '$date · ${e['activity'] ?? ''}';
      default:
        return '$date · ${e['person'] ?? ''}';
    }
  }

  String _subtitle(Map<String, dynamic> e) {
    switch (_tab) {
      case 'reading':
        return '${e['pagesRead'] ?? 0} ${context.t('growth.pages')}${(e['notes'] ?? '').toString().isNotEmpty ? '\n${e['notes']}' : ''}';
      case 'writing':
        return '${e['wordsWritten'] ?? 0} ${context.t('growth.words')}${(e['notes'] ?? '').toString().isNotEmpty ? '\n${e['notes']}' : ''}';
      case 'fun':
        return '${e['duration'] ?? 0} ${context.t('growth.minutes')} · ${context.t('growth.enjoyment')}: ${e['enjoyment'] ?? 3}/5';
      default:
        return '${e['duration'] ?? 0} ${context.t('growth.minutes')} · ${context.t('growth.quality')}: ${e['quality'] ?? 3}/5${(e['notes'] ?? '').toString().isNotEmpty ? '\n${e['notes']}' : ''}';
    }
  }
}
