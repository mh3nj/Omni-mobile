import 'package:flutter/material.dart';

import '../../core/i18n/app_localizations.dart';
import '../../core/storage/local_store.dart';
import '../../theme/app_colors.dart';
import 'parity_kit.dart';
import 'liver_tracker_screen.dart' show OmniGrid;

const _kWounds = 'omni_skin_wounds';
const _kDaily = 'omni_skin_daily';

class SkinTrackerScreen extends StatefulWidget {
  const SkinTrackerScreen({super.key});

  @override
  State<SkinTrackerScreen> createState() => _SkinTrackerScreenState();
}

class _SkinTrackerScreenState extends State<SkinTrackerScreen> {
  List<Map<String, dynamic>> _wounds = [];
  List<Map<String, dynamic>> _daily = [];
  bool _loaded = false;
  String _tab = 'wounds';
  String _date = todayYmd();

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      await LocalStore.instance.init();
      final w = readList(_kWounds);
      final d = readList(_kDaily);
      w.sort((a, b) => (b['date'] ?? '').toString().compareTo((a['date'] ?? '').toString()));
      d.sort((a, b) => (b['date'] ?? '').toString().compareTo((a['date'] ?? '').toString()));
      if (mounted) setState(() { _wounds = w; _daily = d; _loaded = true; });
    } catch (_) {
      if (mounted) setState(() { _wounds = []; _daily = []; _loaded = true; });
    }
  }

  Future<void> _persistWounds() => writeList(_kWounds, _wounds);
  Future<void> _persistDaily() => writeList(_kDaily, _daily);

  int _n(dynamic v) => (v as num?)?.round() ?? 0;

  List<Object> _woundStatus(BuildContext context, int healing) {
    if (healing >= 80) return [context.t('skin.healing_summary', {'percent': '$healing'}), context.colors.statusGood];
    if (healing >= 40) return [context.t('skin.healing_summary', {'percent': '$healing'}), context.colors.statusWarn];
    return [context.t('skin.healing_summary', {'percent': '$healing'}), context.colors.statusBad];
  }

  List<FieldDef> _woundFields() => [
        const FieldDef('date', FieldKind.date, labelKey: 'glucose.date_time'),
        const FieldDef('location', FieldKind.choice, labelKey: 'skin.select_location', options: [
          FieldOption('foot_left', 'skin.locations.foot_left'),
          FieldOption('foot_right', 'skin.locations.foot_right'),
          FieldOption('leg_left', 'skin.locations.leg_left'),
          FieldOption('leg_right', 'skin.locations.leg_right'),
          FieldOption('hand_left', 'skin.locations.hand_left'),
          FieldOption('hand_right', 'skin.locations.hand_right'),
          FieldOption('arm_left', 'skin.locations.arm_left'),
          FieldOption('arm_right', 'skin.locations.arm_right'),
          FieldOption('torso', 'skin.locations.torso'),
          FieldOption('back', 'skin.locations.back'),
          FieldOption('face', 'skin.locations.face'),
          FieldOption('neck', 'skin.locations.neck'),
          FieldOption('scalp', 'skin.locations.scalp'),
        ]),
        FieldDef('type', FieldKind.choice, labelKey: 'skin.type', options: prefixOptions('skin.wound_types', ['cut', 'blister', 'ulcer', 'burn', 'rash', 'other'])),
        const FieldDef('size', FieldKind.decimal, labelKey: 'skin.size'),
        const FieldDef('painLevel', FieldKind.slider, labelKey: 'skin.pain', min: 1, max: 5, divisions: 4),
        const FieldDef('healingProgress', FieldKind.slider, labelKey: 'skin.healing', min: 0, max: 100, divisions: 20),
        const FieldDef('treated', FieldKind.toggle, labelKey: 'skin.treated'),
        const FieldDef('notes', FieldKind.text, labelKey: 'skin.notes'),
      ];

  Future<void> _openWound({Map<String, dynamic>? edit}) async {
    final initial = {
      'date': _date,
      'location': 'foot_left',
      'type': 'cut',
      'size': 1.0,
      'painLevel': 1,
      'healingProgress': 0,
      'treated': false,
      if (edit != null) ...edit,
    };
    final res = await showParityForm(context, titleKey: edit != null ? 'common.edit' : 'skin.add_wound', fields: _woundFields(), initial: initial);
    if (res == null) return;
    final entry = <String, dynamic>{
      'id': edit?['id'] ?? newId(),
      'date': res['date'] ?? _date,
      'location': res['location'] ?? 'foot_left',
      'type': res['type'] ?? 'cut',
      'size': res['size'] ?? 0,
      'painLevel': res['painLevel'] ?? 1,
      'treated': res['treated'] == true,
      'healingProgress': res['healingProgress'] ?? 0,
      if ((res['notes'] ?? '').toString().isNotEmpty) 'notes': res['notes'],
      if (edit?['photoPath'] != null) 'photoPath': edit!['photoPath'],
    };
    setState(() {
      if (edit != null) {
        final i = _wounds.indexWhere((w) => w['id'] == edit['id']);
        if (i >= 0) _wounds[i] = entry;
      } else {
        _wounds.insert(0, entry);
      }
      _wounds.sort((a, b) => (b['date'] ?? '').toString().compareTo((a['date'] ?? '').toString()));
    });
    await _persistWounds();
  }

  Future<void> _deleteWound(Map<String, dynamic> w) async {
    if (!await confirmDelete(context, 'common.delete')) return;
    setState(() => _wounds.removeWhere((x) => x['id'] == w['id']));
    await _persistWounds();
  }

  List<FieldDef> _dailyFields() => const [
        FieldDef('date', FieldKind.date, labelKey: 'glucose.date_time'),
        FieldDef('feetChecked', FieldKind.toggle, labelKey: 'skin.feet_checked'),
        FieldDef('moisturizerApplied', FieldKind.toggle, labelKey: 'skin.moisturizer'),
        FieldDef('sunscreenApplied', FieldKind.toggle, labelKey: 'skin.sunscreen'),
        FieldDef('suspiciousMole', FieldKind.toggle, labelKey: 'skin.suspicious_mole'),
        FieldDef('drySkin', FieldKind.toggle, labelKey: 'skin.dry_skin'),
        FieldDef('itching', FieldKind.toggle, labelKey: 'skin.itching'),
        FieldDef('notes', FieldKind.text, labelKey: 'skin.notes'),
      ];

  Future<void> _openDaily({Map<String, dynamic>? edit}) async {
    Map<String, dynamic>? existing = edit;
    if (existing == null) {
      for (final e in _daily) {
        if (e['date'] == _date) { existing = e; break; }
      }
    }
    final res = await showParityForm(
      context,
      titleKey: existing != null ? 'common.edit' : 'skin.log_today',
      fields: _dailyFields(),
      initial: {
        'date': _date,
        'feetChecked': false,
        'moisturizerApplied': false,
        'sunscreenApplied': false,
        'suspiciousMole': false,
        'drySkin': false,
        'itching': false,
        if (existing != null) ...existing,
      },
    );
    if (res == null) return;
    final entry = <String, dynamic>{
      'id': existing?['id'] ?? newId(),
      'date': res['date'] ?? _date,
      'feetChecked': res['feetChecked'] == true,
      'moisturizerApplied': res['moisturizerApplied'] == true,
      'sunscreenApplied': res['sunscreenApplied'] == true,
      if (res['suspiciousMole'] == true) 'suspiciousMole': true,
      if (res['drySkin'] == true) 'drySkin': true,
      if (res['itching'] == true) 'itching': true,
      if ((res['notes'] ?? '').toString().isNotEmpty) 'notes': res['notes'],
      if (existing?['feetPhotoPath'] != null) 'feetPhotoPath': existing!['feetPhotoPath'],
    };
    setState(() {
      _daily.removeWhere((e) => e['id'] == entry['id'] || e['date'] == entry['date']);
      _daily.insert(0, entry);
      _daily.sort((a, b) => (b['date'] ?? '').toString().compareTo((a['date'] ?? '').toString()));
      _date = entry['date'].toString();
    });
    await _persistDaily();
  }

  Future<void> _deleteDaily(Map<String, dynamic> e) async {
    if (!await confirmDelete(context, 'common.delete')) return;
    setState(() => _daily.removeWhere((x) => x['id'] == e['id']));
    await _persistDaily();
  }

  int get _footStreak {
    var s = 0;
    var day = DateTime.now();
    while (true) {
      final key = ymd(day);
      final ok = _daily.any((e) => e['date'] == key && e['feetChecked'] == true);
      if (!ok) break;
      s++;
      day = day.subtract(const Duration(days: 1));
    }
    return s;
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    if (!_loaded) return const Padding(padding: EdgeInsets.symmetric(vertical: 60), child: Center(child: CircularProgressIndicator()));
    final activeWounds = _wounds.where((w) => _n(w['healingProgress']) < 100).length;
    final issues = _daily.where((d) => d['suspiciousMole'] == true || d['drySkin'] == true || d['itching'] == true).length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        parityHeader(context, titleKey: 'skin.title', icon: Icons.spa_outlined),
        const SizedBox(height: 14),
        OmniGrid(children: [
          parityStat(context, label: context.t('skin.active_wounds'), value: '$activeWounds'),
          parityStat(context, label: context.t('skin.foot_check_streak'), value: '$_footStreak ${context.t('common.days')}'),
          parityStat(context, label: context.t('skin.total_wounds'), value: '${_wounds.length}'),
          parityStat(context, label: context.t('skin.skin_checks'), value: '${_daily.length}'),
        ]),
        const SizedBox(height: 14),
        Row(
          children: [
            ChoiceChip(label: Text(context.t('skin.wounds')), selected: _tab == 'wounds', onSelected: (_) => setState(() => _tab = 'wounds')),
            const SizedBox(width: 8),
            ChoiceChip(label: Text(context.t('skin.daily_care')), selected: _tab == 'daily', onSelected: (_) => setState(() => _tab = 'daily')),
          ],
        ),
        const SizedBox(height: 12),
        if (_tab == 'wounds') ...[
          SizedBox(width: double.infinity, child: ElevatedButton.icon(onPressed: () => _openWound(), icon: const Icon(Icons.add, size: 18), label: Text(context.t('skin.add_wound')))),
          const SizedBox(height: 12),
          if (_wounds.isEmpty)
            Padding(padding: const EdgeInsets.symmetric(vertical: 24), child: Center(child: Text(context.t('skin.no_wounds'), style: TextStyle(color: c.textMuted))))
          else
            for (final w in _wounds)
              Builder(builder: (ctx) {
                final st = _woundStatus(ctx, _n(w['healingProgress']));
                return parityLogRow(
                  ctx,
                  title: '${ctx.t('skin.locations.${w['location'] ?? 'other'}')} · ${ctx.t('skin.wound_types.${w['type'] ?? 'other'}')} · ${w['size'] ?? 0}${ctx.t('common.cm')}',
                  subtitle: '${st[0]} · ${ctx.t('skin.pain')}: ${w['painLevel'] ?? 1}/5 · ${w['treated'] == true ? ctx.t('skin.treated') : ctx.t('common.no')} · ${fmtDateShort(ctx, (w['date'] ?? '').toString())}${(w['notes'] ?? '').toString().isNotEmpty ? '\n${w['notes']}' : ''}',
                  onEdit: () => _openWound(edit: w),
                  onDelete: () => _deleteWound(w),
                );
              }),
        ] else ...[
          Row(
            children: [
              Expanded(child: OutlinedButton.icon(onPressed: () async {
                final p = await showDatePicker(context: context, initialDate: DateTime.tryParse(_date) ?? DateTime.now(), firstDate: DateTime(2000), lastDate: DateTime(2100));
                if (p != null) setState(() => _date = ymd(p));
              }, icon: const Icon(Icons.calendar_today_outlined, size: 15), label: Text(fmtDateShort(context, _date)))),
              const SizedBox(width: 8),
              Expanded(child: ElevatedButton.icon(onPressed: () => _openDaily(), icon: const Icon(Icons.add, size: 17), label: Text(context.t('skin.log_today'), overflow: TextOverflow.ellipsis))),
            ],
          ),
          const SizedBox(height: 8),
          Text('${context.t('skin.issues_detected')}: $issues', style: TextStyle(fontSize: 12.5, color: c.textSecondary)),
          const SizedBox(height: 10),
          if (_daily.isEmpty)
            Padding(padding: const EdgeInsets.symmetric(vertical: 24), child: Center(child: Text(context.t('skin.no_daily'), style: TextStyle(color: c.textMuted))))
          else
            for (final d in _daily)
              parityLogRow(
                context,
                title: fmtDateShort(context, (d['date'] ?? '').toString()),
                subtitle: '${d['feetChecked'] == true ? '✓ ${context.t('skin.feet_checked')} · ' : ''}${d['moisturizerApplied'] == true ? '✓ ${context.t('skin.moisturizer')} · ' : ''}${d['sunscreenApplied'] == true ? '✓ ${context.t('skin.sunscreen')} · ' : ''}${d['suspiciousMole'] == true ? '${context.t('skin.suspicious_mole')} · ' : ''}${d['drySkin'] == true ? '${context.t('skin.dry_skin')} · ' : ''}${d['itching'] == true ? '${context.t('skin.itching')} ' : ''}${(d['notes'] ?? '').toString().isNotEmpty ? '\n${d['notes']}' : ''}',
                onEdit: () => _openDaily(edit: d),
                onDelete: () => _deleteDaily(d),
              ),
        ],
        parityTip(context, 'skin'),
      ],
    );
  }
}
