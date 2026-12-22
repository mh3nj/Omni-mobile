import 'package:flutter/material.dart';

import '../../core/i18n/app_localizations.dart';
import '../../core/storage/local_store.dart';
import '../../theme/app_colors.dart';
import 'parity_kit.dart';
import 'liver_tracker_screen.dart' show OmniGrid;

const _kStore = 'omni_barbershop';

class BarbershopTrackerScreen extends StatefulWidget {
  const BarbershopTrackerScreen({super.key});

  @override
  State<BarbershopTrackerScreen> createState() => _BarbershopTrackerScreenState();
}

class _BarbershopTrackerScreenState extends State<BarbershopTrackerScreen> {
  List<Map<String, dynamic>> _visits = [];
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    await LocalStore.instance.init();
    final raw = readList(_kStore);
    raw.sort((a, b) => (b['date'] ?? '').toString().compareTo((a['date'] ?? '').toString()));
    if (mounted) setState(() { _visits = raw; _loaded = true; });
  }

  Future<void> _persist() => writeList(_kStore, _visits);

  List<FieldDef> _fields() => const [
        FieldDef('date', FieldKind.date, labelKey: 'common.date'),
        FieldDef('service', FieldKind.text, labelKey: 'barber.service', hintKey: 'barber.service_placeholder'),
        FieldDef('cost', FieldKind.decimal, labelKey: 'barber.cost'),
        FieldDef('barber', FieldKind.text, labelKey: 'barber.barber_name', hintKey: 'barber.barber_placeholder'),
        FieldDef('notes', FieldKind.text, labelKey: 'common.notes'),
        FieldDef('nextAppointment', FieldKind.date, labelKey: 'barber.next_appointment'),
      ];

  Future<void> _openForm({Map<String, dynamic>? edit}) async {
    final res = await showParityForm(
      context,
      titleKey: edit != null ? 'common.edit' : 'barber.log_visit',
      fields: _fields(),
      initial: {'date': todayYmd(), 'nextAppointment': '', if (edit != null) ...edit},
      saveKey: 'common.save',
    );
    if (res == null) return;
    final entry = <String, dynamic>{
      'id': edit?['id'] ?? newId(),
      'date': res['date'] ?? todayYmd(),
      'service': (res['service'] ?? '').toString(),
      'cost': res['cost'] ?? 0,
      'barber': (res['barber'] ?? '').toString(),
      if ((res['notes'] ?? '').toString().isNotEmpty) 'notes': res['notes'],
      if ((res['nextAppointment'] ?? '').toString().isNotEmpty) 'nextAppointment': res['nextAppointment'],
    };
    setState(() {
      if (edit != null) {
        final i = _visits.indexWhere((v) => v['id'] == edit['id']);
        if (i >= 0) _visits[i] = entry; else _visits.insert(0, entry);
      } else {
        _visits.insert(0, entry);
      }
      _visits.sort((a, b) => (b['date'] ?? '').toString().compareTo((a['date'] ?? '').toString()));
    });
    await _persist();
  }

  Future<void> _delete(Map<String, dynamic> v) async {
    if (!await confirmDelete(context, 'common.delete')) return;
    setState(() => _visits.removeWhere((x) => x['id'] == v['id']));
    await _persist();
  }

  int? _daysAgo(String date) {
    final d = DateTime.tryParse(date);
    if (d == null) return null;
    return DateTime.now().difference(d).inDays;
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    if (!_loaded) return const Padding(padding: EdgeInsets.symmetric(vertical: 60), child: Center(child: CircularProgressIndicator()));
    final last = _visits.isEmpty ? null : _visits.first;
    final totalSpent = _visits.fold<double>(0, (a, v) => a + ((v['cost'] as num?)?.toDouble() ?? 0));
    final nextVisits = _visits.where((v) => (v['nextAppointment'] ?? '').toString().isNotEmpty).toList()..sort((a, b) => (a['nextAppointment'] ?? '').toString().compareTo((b['nextAppointment'] ?? '').toString()));
    final today = todayYmd();
    final upcoming = nextVisits.where((v) => (v['nextAppointment'] ?? '').toString().compareTo(today) >= 0).toList();
    final next = upcoming.isNotEmpty ? upcoming.first : (nextVisits.isNotEmpty ? nextVisits.last : null);
    final days = last == null ? null : _daysAgo((last['date'] ?? '').toString());
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        parityHeader(context, titleKey: 'barber.title', icon: Icons.content_cut_outlined),
        const SizedBox(height: 14),
        SizedBox(width: double.infinity, child: ElevatedButton.icon(onPressed: () => _openForm(), icon: const Icon(Icons.add, size: 18), label: Text(context.t('barber.log_visit')))),
        const SizedBox(height: 14),
        OmniGrid(children: [
          parityStat(context, label: context.t('barber.last_visit'), value: last == null ? context.t('common.not_available') : '${fmtDateShort(context, (last['date'] ?? '').toString())}${days != null ? ' · $days ${context.t('barber.days_ago')}' : ''}'),
          parityStat(context, label: context.t('barber.total_visits'), value: '${_visits.length}'),
          parityStat(context, label: context.t('barber.total_spent'), value: totalSpent.toStringAsFixed(totalSpent == totalSpent.roundToDouble() ? 0 : 2)),
          parityStat(context, label: context.t('barber.next_appointment'), value: next == null ? context.t('common.not_available') : fmtDateShort(context, (next['nextAppointment'] ?? '').toString())),
        ]),
        if (next != null)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Text('${context.t('barber.next')}: ${fmtDateShort(context, (next['nextAppointment'] ?? '').toString())}${(next['barber'] ?? '').toString().isNotEmpty ? ' · ${context.t('barber.with')} ${next['barber']}' : ''}', style: TextStyle(fontSize: 12.5, color: c.textSecondary)),
          ),
        const SizedBox(height: 14),
        Text('${context.t('barber.visit_history')} (${_visits.length})', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: c.textPrimary)),
        const SizedBox(height: 8),
        if (_visits.isEmpty)
          Padding(padding: const EdgeInsets.symmetric(vertical: 24), child: Center(child: Text(context.t('barber.no_visits'), style: TextStyle(color: c.textMuted))))
        else
          for (final v in _visits)
            parityLogRow(
              context,
              title: '${fmtDateShort(context, (v['date'] ?? '').toString())}${(v['service'] ?? '').toString().isNotEmpty ? ' · ${v['service']}' : ''}${v['cost'] != null ? ' · ${v['cost']}' : ''}',
              subtitle: '${(v['barber'] ?? '').toString().isNotEmpty ? '${context.t('barber.barber_name')}: ${v['barber']}' : ''}${(v['nextAppointment'] ?? '').toString().isNotEmpty ? ' · ${context.t('barber.next_appointment')}: ${fmtDateShort(context, v['nextAppointment'].toString())}' : ''}${(v['notes'] ?? '').toString().isNotEmpty ? '\n${v['notes']}' : ''}',
              onEdit: () => _openForm(edit: v),
              onDelete: () => _delete(v),
            ),
        parityTip(context, 'barber'),
      ],
    );
  }
}
