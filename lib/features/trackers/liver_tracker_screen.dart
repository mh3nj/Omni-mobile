import 'package:flutter/material.dart';

import '../../core/i18n/app_localizations.dart';
import '../../core/storage/local_store.dart';
import '../../theme/app_colors.dart';
import 'parity_kit.dart';

const _kStore = 'omni_liver';

class LiverTrackerScreen extends StatefulWidget {
  const LiverTrackerScreen({super.key});

  @override
  State<LiverTrackerScreen> createState() => _LiverTrackerScreenState();
}

class _LiverTrackerScreenState extends State<LiverTrackerScreen> {
  List<Map<String, dynamic>> _logs = [];
  bool _loaded = false;
  String _date = todayYmd();

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    await LocalStore.instance.init();
    final raw = readList(_kStore);
    raw.sort((a, b) => (b['date'] ?? '').toString().compareTo((a['date'] ?? '').toString()));
    if (mounted) setState(() { _logs = raw; _loaded = true; });
  }

  Future<void> _persist() => writeList(_kStore, _logs);

  List<FieldDef> _fields() {
    final sym = ['fatigue', 'jaundice', 'dark_urine', 'abdominal_pain', 'nausea', 'appetite_loss', 'swollen_abdomen', 'itchy_skin', 'confusion', 'pale_stool', 'yellow_eyes'];
    return [
      const FieldDef('date', FieldKind.date, labelKey: 'glucose.date_time'),
      const FieldDef('alcoholConsumed', FieldKind.toggle, labelKey: 'liver.alcohol_consumed_today'),
      const FieldDef('alcoholUnits', FieldKind.decimal, labelKey: 'liver.units', hintKey: 'liver.units_placeholder', visibleWhen: _hasAlcohol),
      const FieldDef('fattyLiverRisk', FieldKind.choice, labelKey: 'liver.fatty_liver_risk', options: [
        FieldOption('low', 'liver.low'),
        FieldOption('moderate', 'liver.moderate'),
        FieldOption('high', 'liver.high'),
      ]),
      const FieldDef('altLevel', FieldKind.integer, labelKey: 'liver.alt'),
      const FieldDef('astLevel', FieldKind.integer, labelKey: 'liver.ast'),
      const FieldDef('ggtLevel', FieldKind.integer, labelKey: 'liver.ggt'),
      FieldDef('symptoms', FieldKind.multiChoice, labelKey: 'gallbladder.symptoms_title', storeLabel: true, options: prefixOptions('liver.symptoms', sym)),
      const FieldDef('notes', FieldKind.text, labelKey: 'common.notes'),
    ];
  }

  static bool _hasAlcohol(Map<String, dynamic> v) => v['alcoholConsumed'] == true;

  Map<String, dynamic> _defaults() => {
        'date': _date,
        'alcoholConsumed': false,
        'alcoholUnits': null,
        'fattyLiverRisk': 'low',
        'altLevel': null,
        'astLevel': null,
        'ggtLevel': null,
        'symptoms': <String>[],
        'notes': '',
      };

  Future<void> _openForm({Map<String, dynamic>? edit}) async {
    final existing = edit ?? _logs.where((e) => e['date'] == _date).cast<Map<String, dynamic>?>().firstWhere((e) => true, orElse: () => null);
    final initial = {..._defaults(), if (existing != null) ...existing};
    final res = await showParityForm(context, titleKey: existing != null ? 'liver.edit_log' : 'liver.add_log', fields: _fields(), initial: initial);
    if (res == null) return;
    final entry = {...res, 'id': existing?['id'] ?? newId()};
    if (entry['fattyLiverRisk'] == null || entry['fattyLiverRisk'] == '') entry['fattyLiverRisk'] = 'low';
    if (entry['symptoms'] == null) entry['symptoms'] = <String>[];
    setState(() {
      _logs.removeWhere((e) => e['id'] == entry['id'] || e['date'] == entry['date']);
      _logs.insert(0, entry);
      _logs.sort((a, b) => (b['date'] ?? '').toString().compareTo((a['date'] ?? '').toString()));
      _date = entry['date']?.toString() ?? _date;
    });
    await _persist();
  }

  Future<void> _delete(Map<String, dynamic> e) async {
    if (!await confirmDelete(context, 'common.delete')) return;
    setState(() => _logs.removeWhere((x) => x['id'] == e['id']));
    await _persist();
  }

  int get _streak {
    var s = 0;
    for (final l in _logs) {
      if (l['alcoholConsumed'] != true) {
        s++;
      } else {
        break;
      }
    }
    return s;
  }

  int get _avgAlt {
    final vals = _logs.map((e) => e['altLevel']).whereType<num>().toList();
    if (vals.isEmpty) return 0;
    return (vals.reduce((a, b) => a + b) / vals.length).round();
  }

  Map<String, dynamic> get _last => _logs.isNotEmpty ? _logs.first : {};

  List<Object> _status(BuildContext context) {
    if (_logs.isEmpty) return [context.t('liver.no_data'), context.colors.textMuted];
    final l = _last;
    if (l['fattyLiverRisk'] == 'high') return [context.t('liver.high_risk'), context.colors.statusBad];
    if (l['fattyLiverRisk'] == 'moderate') return [context.t('liver.moderate_risk'), context.colors.statusWarn];
    if ((l['altLevel'] as num?) != null && (l['altLevel'] as num) > 40) return [context.t('liver.elevated_alt'), context.colors.statusWarn];
    return [context.t('liver.good'), context.colors.statusGood];
  }

  String _val(dynamic v, [String suffix = '']) => v == null ? '-' : '$v$suffix';

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    if (!_loaded) return const Padding(padding: EdgeInsets.symmetric(vertical: 60), child: Center(child: CircularProgressIndicator()));
    final status = _status(context);
    final today = _logs.where((e) => e['date'] == _date).cast<Map<String, dynamic>?>().firstWhere((e) => true, orElse: () => null);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        parityHeader(context, titleKey: 'liver.title', icon: Icons.filter_alt_outlined),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(child: OutlinedButton.icon(onPressed: () async {
              final d = DateTime.tryParse(_date) ?? DateTime.now();
              final p = await showDatePicker(context: context, initialDate: d, firstDate: DateTime(2000), lastDate: DateTime(2100));
              if (p != null) setState(() => _date = ymd(p));
            }, icon: const Icon(Icons.calendar_today_outlined, size: 15), label: Text(fmtDateShort(context, _date)))),
            const SizedBox(width: 8),
            Expanded(child: ElevatedButton.icon(onPressed: () => _openForm(), icon: const Icon(Icons.add, size: 17), label: Text(context.t('liver.add_log'), overflow: TextOverflow.ellipsis))),
          ],
        ),
        const SizedBox(height: 14),
        OmniGrid(children: [
          parityStat(context, label: context.t('liver.liver_health'), value: status[0] as String, valueColor: status[1] as Color),
          parityStat(context, label: context.t('liver.alcohol_free_streak'), value: '$_streak ${context.t('common.days')}'),
          parityStat(context, label: context.t('liver.avg_alt'), value: '$_avgAlt ${context.t('common.ul')}'),
          parityStat(context, label: context.t('liver.total_logs'), value: '${_logs.length}'),
        ]),
        const SizedBox(height: 10),
        Text('${context.t('liver.alcohol_today')}: ${today?['alcoholConsumed'] == true ? context.t('gallbladder.yes') : context.t('liver.none')}', style: TextStyle(fontSize: 12.5, color: c.textSecondary)),
        const SizedBox(height: 16),
        Text('${context.t('liver.history')} (${_logs.length} ${context.t('liver.entries')})', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: c.textPrimary)),
        const SizedBox(height: 8),
        if (_logs.isEmpty)
          Padding(padding: const EdgeInsets.symmetric(vertical: 24), child: Center(child: Text(context.t('liver.no_entries'), style: TextStyle(color: c.textMuted))))
        else
          for (final l in _logs)
            parityLogRow(
              context,
              title: fmtDateShort(context, (l['date'] ?? '').toString()),
              subtitle: '${l['alcoholConsumed'] == true ? '${context.t('liver.alcohol')}: ${_val(l['alcoholUnits'], ' ${context.t('liver.units')}')}' : context.t('liver.alcohol_free_streak')} · ${context.t('liver.risk')}: ${context.t('liver.${l['fattyLiverRisk'] ?? 'low'}')} · ALT ${_val(l['altLevel'])} · AST ${_val(l['astLevel'])} · GGT ${_val(l['ggtLevel'])}${((l['symptoms'] as List?) ?? const []).isNotEmpty ? '\n${(l['symptoms'] as List).join(', ')}' : ''}${(l['notes'] ?? '').toString().isNotEmpty ? '\n${l['notes']}' : ''}',
              onEdit: () => _openForm(edit: l),
              onDelete: () => _delete(l),
            ),
        parityTip(context, 'liver'),
      ],
    );
  }
}

/// Two-column responsive grid used by parity screens.
class OmniGrid extends StatelessWidget {
  final List<Widget> children;
  const OmniGrid({super.key, required this.children});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, constraints) {
      final cols = constraints.maxWidth > 620 ? 4 : 2;
      final w = (constraints.maxWidth - (cols - 1) * 10) / cols;
      return Wrap(
        spacing: 10,
        runSpacing: 10,
        children: [for (final ch in children) SizedBox(width: w, child: ch)],
      );
    });
  }
}
