import 'package:flutter/material.dart';

import '../../core/i18n/app_localizations.dart';
import '../../core/storage/local_store.dart';
import '../../theme/app_colors.dart';
import '../../widgets/omni_card.dart';
import 'parity_kit.dart';
import 'liver_tracker_screen.dart' show OmniGrid;

const _kStore = 'omni_dental';

class DentalTrackerScreen extends StatefulWidget {
  const DentalTrackerScreen({super.key});

  @override
  State<DentalTrackerScreen> createState() => _DentalTrackerScreenState();
}

class _DentalTrackerScreenState extends State<DentalTrackerScreen> {
  List<Map<String, dynamic>> _entries = [];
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
    if (mounted) setState(() { _entries = raw; _loaded = true; });
  }

  Future<void> _persist() => writeList(_kStore, _entries);

  Map<String, dynamic>? _findByDate(String d) {
    for (final e in _entries) {
      if (e['date'] == d) return e;
    }
    return null;
  }

  Future<void> _saveEntry(Map<String, dynamic> entry, {String? oldId}) async {
    setState(() {
      _entries.removeWhere((e) => e['id'] == (oldId ?? entry['id']) || e['date'] == entry['date']);
      _entries.insert(0, entry);
      _entries.sort((a, b) => (b['date'] ?? '').toString().compareTo((a['date'] ?? '').toString()));
      _date = entry['date'].toString();
    });
    await _persist();
  }

  Future<void> _openDaily({Map<String, dynamic>? edit}) async {
    Map<String, dynamic>? existing = edit ?? _findByDate(_date);
    final res = await showParityForm(
      context,
      titleKey: existing != null ? 'dental.edit' : 'dental.add',
      fields: const [
        FieldDef('date', FieldKind.date, labelKey: 'glucose.date_time'),
        FieldDef('brushedMorning', FieldKind.toggle, labelKey: 'dental.brushed_morning'),
        FieldDef('brushedEvening', FieldKind.toggle, labelKey: 'dental.brushed_evening'),
        FieldDef('flossed', FieldKind.toggle, labelKey: 'dental.flossed'),
        FieldDef('mouthwash', FieldKind.toggle, labelKey: 'dental.mouthwash'),
        FieldDef('notes', FieldKind.text, labelKey: 'dental.notes'),
      ],
      initial: {
        'date': _date,
        'brushedMorning': false,
        'brushedEvening': false,
        'flossed': false,
        'mouthwash': false,
        if (existing != null) ...existing,
      },
      saveKey: 'dental.save',
    );
    if (res == null) return;
    final entry = <String, dynamic>{
      'id': existing?['id'] ?? newId(),
      'date': res['date'] ?? _date,
      'brushedMorning': res['brushedMorning'] == true,
      'brushedEvening': res['brushedEvening'] == true,
      'flossed': res['flossed'] == true,
      'mouthwash': res['mouthwash'] == true,
      if ((res['notes'] ?? '').toString().isNotEmpty) 'notes': res['notes'],
      if (existing?['dentistVisit'] != null) 'dentistVisit': existing!['dentistVisit'],
      if (existing?['teethIssues'] != null) 'teethIssues': existing!['teethIssues'],
    };
    await _saveEntry(entry, oldId: existing?['id']?.toString());
  }

  Future<void> _openDentistVisit() async {
    final existing = _findByDate(_date);
    final visit = existing?['dentistVisit'] is Map ? Map<String, dynamic>.from(existing!['dentistVisit'] as Map) : null;
    final res = await showParityForm(
      context,
      titleKey: 'dental.log_dentist_visit',
      fields: const [
        FieldDef('date', FieldKind.date, labelKey: 'dental.visit_date', requiredField: true),
        FieldDef('reason', FieldKind.text, labelKey: 'dental.visit_reason'),
        FieldDef('findings', FieldKind.text, labelKey: 'dental.visit_findings'),
        FieldDef('nextVisit', FieldKind.date, labelKey: 'dental.next_visit'),
      ],
      initial: {'date': _date, 'reason': '', 'findings': '', 'nextVisit': '', if (visit != null) ...visit},
      saveKey: 'dental.save',
    );
    if (res == null) return;
    final entry = existing != null ? Map<String, dynamic>.from(existing) : <String, dynamic>{
      'id': newId(),
      'date': _date,
      'brushedMorning': false,
      'brushedEvening': false,
      'flossed': false,
      'mouthwash': false,
    };
    entry['dentistVisit'] = {
      'date': res['date'] ?? _date,
      'reason': res['reason'] ?? '',
      'findings': res['findings'] ?? '',
      'nextVisit': res['nextVisit'] ?? '',
    };
    await _saveEntry(entry, oldId: existing?['id']?.toString());
  }

  Future<void> _openToothIssue() async {
    final existing = _findByDate(_date);
    final res = await showParityForm(
      context,
      titleKey: 'dental.add_tooth_issue',
      fields: const [
        FieldDef('toothNumber', FieldKind.integer, labelKey: 'dental.tooth_number', requiredField: true),
        FieldDef('issue', FieldKind.text, labelKey: 'dental.issue', hintKey: 'dental.issue_placeholder', requiredField: true),
        FieldDef('severity', FieldKind.slider, labelKey: 'dental.severity', min: 1, max: 5, divisions: 4),
        FieldDef('treated', FieldKind.toggle, labelKey: 'dental.treated'),
      ],
      initial: const {'severity': 3, 'treated': false},
      saveKey: 'dental.save',
    );
    if (res == null) return;
    final n = res['toothNumber'] as int?;
    if (n == null || n < 1 || n > 32) return;
    final entry = existing != null ? Map<String, dynamic>.from(existing) : <String, dynamic>{
      'id': newId(),
      'date': _date,
      'brushedMorning': false,
      'brushedEvening': false,
      'flossed': false,
      'mouthwash': false,
    };
    final issues = List<Map<String, dynamic>>.from(((entry['teethIssues'] as List?) ?? const []).map((e) => Map<String, dynamic>.from(e as Map)));
    issues.add({'toothNumber': n, 'issue': res['issue'], 'severity': res['severity'] ?? 3, 'treated': res['treated'] == true});
    entry['teethIssues'] = issues;
    await _saveEntry(entry, oldId: existing?['id']?.toString());
  }

  Future<void> _toggleIssueTreated(Map<String, dynamic> entry, int index) async {
    final copy = Map<String, dynamic>.from(entry);
    final issues = List<Map<String, dynamic>>.from(((copy['teethIssues'] as List?) ?? const []).map((e) => Map<String, dynamic>.from(e as Map)));
    if (index < 0 || index >= issues.length) return;
    issues[index]['treated'] = issues[index]['treated'] != true;
    copy['teethIssues'] = issues;
    await _saveEntry(copy);
  }

  Future<void> _removeIssue(Map<String, dynamic> entry, int index) async {
    final copy = Map<String, dynamic>.from(entry);
    final issues = List<Map<String, dynamic>>.from(((copy['teethIssues'] as List?) ?? const []).map((e) => Map<String, dynamic>.from(e as Map)));
    if (index < 0 || index >= issues.length) return;
    issues.removeAt(index);
    if (issues.isEmpty) {
      copy.remove('teethIssues');
    } else {
      copy['teethIssues'] = issues;
    }
    await _saveEntry(copy);
  }

  Future<void> _delete(Map<String, dynamic> e) async {
    if (!await confirmDelete(context, 'dental.delete_confirm')) return;
    setState(() => _entries.removeWhere((x) => x['id'] == e['id']));
    await _persist();
  }

  int _streak(bool Function(Map<String, dynamic>) check) {
    var s = 0;
    var day = DateTime.now();
    while (true) {
      final key = ymd(day);
      final e = _findByDate(key);
      if (e == null || !check(e)) break;
      s++;
      day = day.subtract(const Duration(days: 1));
    }
    return s;
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    if (!_loaded) return const Padding(padding: EdgeInsets.symmetric(vertical: 60), child: Center(child: CircularProgressIndicator()));
    final brushStreak = _streak((e) => e['brushedMorning'] == true && e['brushedEvening'] == true);
    final flossStreak = _streak((e) => e['flossed'] == true);
    final now = DateTime.now();
    final monthKey = '${now.year}-${now.month.toString().padLeft(2, '0')}';
    final monthlyBrush = _entries.where((e) => (e['date'] ?? '').toString().startsWith(monthKey) && e['brushedMorning'] == true && e['brushedEvening'] == true).length;
    final totalIssues = _entries.fold<int>(0, (a, e) => a + (((e['teethIssues'] as List?) ?? const []).length));
    final today = _findByDate(_date);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        parityHeader(context, titleKey: 'dental.title', icon: Icons.mood_outlined),
        const SizedBox(height: 14),
        OmniGrid(children: [
          parityStat(context, label: context.t('dental.brushing_streak'), value: '$brushStreak ${context.t('common.days')}'),
          parityStat(context, label: context.t('dental.flossing_streak'), value: '$flossStreak ${context.t('common.days')}'),
          parityStat(context, label: context.t('dental.monthly_brushing'), value: '$monthlyBrush ${context.t('common.days')}'),
          parityStat(context, label: context.t('dental.issues'), value: '$totalIssues'),
        ]),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(child: OutlinedButton.icon(onPressed: () async {
              final p = await showDatePicker(context: context, initialDate: DateTime.tryParse(_date) ?? DateTime.now(), firstDate: DateTime(2000), lastDate: DateTime(2100));
              if (p != null) setState(() => _date = ymd(p));
            }, icon: const Icon(Icons.calendar_today_outlined, size: 15), label: Text(fmtDateShort(context, _date)))),
            const SizedBox(width: 8),
            Expanded(child: ElevatedButton.icon(onPressed: () => _openDaily(), icon: const Icon(Icons.add, size: 17), label: Text(context.t('dental.add'), overflow: TextOverflow.ellipsis))),
          ],
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            ActionChip(avatar: const Icon(Icons.local_hospital_outlined, size: 16), label: Text(context.t('dental.log_visit')), onPressed: _openDentistVisit),
            ActionChip(avatar: const Icon(Icons.add_alert_outlined, size: 16), label: Text(context.t('dental.add_issue')), onPressed: _openToothIssue),
          ],
        ),
        const SizedBox(height: 14),
        OmniCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('${context.t('dental.title')} · ${fmtDateShort(context, _date)}', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5, color: c.textPrimary)),
              const SizedBox(height: 8),
              if (today == null)
                Text(context.t('dental.no_entries'), style: TextStyle(fontSize: 12.5, color: c.textMuted))
              else ...[
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final pair in {
                      'dental.brushed_morning': today['brushedMorning'] == true,
                      'dental.brushed_evening': today['brushedEvening'] == true,
                      'dental.flossed': today['flossed'] == true,
                      'dental.mouthwash': today['mouthwash'] == true,
                    }.entries)
                      Chip(
                        avatar: Icon(pair.value ? Icons.check_circle : Icons.radio_button_unchecked, size: 15, color: pair.value ? c.statusGood : c.textMuted),
                        label: Text(context.t(pair.key)),
                        visualDensity: VisualDensity.compact,
                      ),
                  ],
                ),
                if ((today['notes'] ?? '').toString().isNotEmpty) Padding(padding: const EdgeInsets.only(top: 6), child: Text(today['notes'].toString(), style: TextStyle(fontSize: 12.5, color: c.textSecondary))),
                if (today['dentistVisit'] is Map) ...[
                  const Divider(height: 20),
                  Text(context.t('dental.dentist_visit'), style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5, color: c.textPrimary)),
                  const SizedBox(height: 4),
                  Builder(builder: (ctx) {
                    final v = Map<String, dynamic>.from(today['dentistVisit'] as Map);
                    return Text('${context.t('dental.visit_date')}: ${fmtDateShort(context, (v['date'] ?? '').toString())}\n${context.t('dental.visit_reason')}: ${v['reason'] ?? ''}\n${context.t('dental.visit_findings')}: ${v['findings'] ?? ''}${(v['nextVisit'] ?? '').toString().isNotEmpty ? '\n${context.t('dental.next_visit')}: ${fmtDateShort(context, v['nextVisit'].toString())}' : ''}', style: TextStyle(fontSize: 12, color: c.textSecondary, height: 1.4));
                  }),
                ],
                if (today['teethIssues'] is List && (today['teethIssues'] as List).isNotEmpty) ...[
                  const Divider(height: 20),
                  Text(context.t('dental.teeth_issues'), style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5, color: c.textPrimary)),
                  for (var i = 0; i < (today['teethIssues'] as List).length; i++)
                    Builder(builder: (ctx) {
                      final iss = Map<String, dynamic>.from((today['teethIssues'] as List)[i] as Map);
                      return Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Row(
                          children: [
                            Expanded(child: Text('#${iss['toothNumber']} · ${iss['issue']} · ${context.t('dental.severity')}: ${iss['severity'] ?? 3}/5', style: TextStyle(fontSize: 12, color: c.textSecondary))),
                            InkWell(onTap: () => _toggleIssueTreated(today, i), child: Text(iss['treated'] == true ? '✓ ${context.t('dental.treated')}' : context.t('dental.treated'), style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: iss['treated'] == true ? c.statusGood : c.textMuted))),
                            IconButton(icon: Icon(Icons.close, size: 14, color: c.textMuted), onPressed: () => _removeIssue(today, i)),
                          ],
                        ),
                      );
                    }),
                ],
                Row(
                  children: [
                    TextButton(onPressed: () => _openDaily(edit: today), child: Text(context.t('dental.edit'))),
                    TextButton(onPressed: () => _delete(today), child: Text(context.t('common.delete'), style: const TextStyle(color: Colors.red))),
                  ],
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 14),
        Text('${context.t('dental.history')} (${_entries.length} ${context.t('dental.entries')})', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: c.textPrimary)),
        const SizedBox(height: 8),
        if (_entries.isEmpty)
          Padding(padding: const EdgeInsets.symmetric(vertical: 24), child: Center(child: Text(context.t('dental.no_entries'), style: TextStyle(color: c.textMuted))))
        else
          for (final e in _entries)
            Builder(builder: (ctx) {
              final v = e['dentistVisit'] is Map ? Map<String, dynamic>.from(e['dentistVisit'] as Map) : null;
              final iss = (e['teethIssues'] as List?) ?? const [];
              return parityLogRow(
                ctx,
                title: fmtDateShort(ctx, (e['date'] ?? '').toString()),
                subtitle: '${[if (e['brushedMorning'] == true) ctx.t('dental.brushed_morning'), if (e['brushedEvening'] == true) ctx.t('dental.brushed_evening'), if (e['flossed'] == true) ctx.t('dental.flossed'), if (e['mouthwash'] == true) ctx.t('dental.mouthwash')].join(' · ')}${v != null ? '\n${ctx.t('dental.dentist_visit')}: ${v['reason'] ?? ''} · ${v['findings'] ?? ''}' : ''}${iss.isNotEmpty ? '\n${ctx.t('dental.issues')}: ${iss.length}' : ''}${(e['notes'] ?? '').toString().isNotEmpty ? '\n${e['notes']}' : ''}',
                onEdit: () => _openDaily(edit: e),
                onDelete: () => _delete(e),
              );
            }),
        parityTip(context, 'dental'),
      ],
    );
  }
}
