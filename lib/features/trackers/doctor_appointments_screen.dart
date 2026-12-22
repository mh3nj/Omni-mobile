import 'package:flutter/material.dart';

import '../../core/i18n/app_localizations.dart';
import '../../core/storage/local_store.dart';
import '../../theme/app_colors.dart';
import '../../widgets/omni_card.dart';
import 'parity_kit.dart';

const _kStore = 'omni_appointments';

class DoctorAppointmentsScreen extends StatefulWidget {
  const DoctorAppointmentsScreen({super.key});

  @override
  State<DoctorAppointmentsScreen> createState() => _DoctorAppointmentsScreenState();
}

class _DoctorAppointmentsScreenState extends State<DoctorAppointmentsScreen> {
  List<Map<String, dynamic>> _appointments = [];
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    await LocalStore.instance.init();
    if (mounted) setState(() { _appointments = readList(_kStore); _loaded = true; });
  }

  Future<void> _persist() => writeList(_kStore, _appointments);

  List<FieldDef> _fields() => const [
        FieldDef('doctorName', FieldKind.text, labelKey: 'doctor.doctor_name', requiredField: true),
        FieldDef('specialty', FieldKind.text, labelKey: 'doctor.specialty'),
        FieldDef('date', FieldKind.date, labelKey: 'common.date', requiredField: true),
        FieldDef('time', FieldKind.time, labelKey: 'doctor.time'),
        FieldDef('location', FieldKind.text, labelKey: 'doctor.location'),
        FieldDef('notes', FieldKind.text, labelKey: 'doctor.notes'),
        FieldDef('reminderSent', FieldKind.toggle, labelKey: 'doctor.reminder'),
      ];

  Future<void> _openForm({Map<String, dynamic>? edit}) async {
    final res = await showParityForm(
      context,
      titleKey: edit != null ? 'doctor.edit' : 'doctor.add',
      fields: _fields(),
      initial: {'time': '09:00', 'reminderSent': false, if (edit != null) ...edit},
      saveKey: 'common.save',
    );
    if (res == null) return;
    final entry = <String, dynamic>{
      'id': edit?['id'] ?? newId(),
      'doctorName': res['doctorName'],
      'specialty': res['specialty'] ?? '',
      'date': res['date'] ?? todayYmd(),
      'time': res['time'] ?? '09:00',
      'location': res['location'] ?? '',
      'notes': res['notes'] ?? '',
      'reminderSent': res['reminderSent'] == true,
    };
    setState(() {
      if (edit != null) {
        final i = _appointments.indexWhere((a) => a['id'] == edit['id']);
        if (i >= 0) _appointments[i] = entry; else _appointments.insert(0, entry);
      } else {
        _appointments.insert(0, entry);
      }
    });
    await _persist();
  }

  Future<void> _delete(Map<String, dynamic> a) async {
    if (!await confirmDelete(context, 'doctor.delete_confirm')) return;
    setState(() => _appointments.removeWhere((x) => x['id'] == a['id']));
    await _persist();
  }

  DateTime _dt(Map<String, dynamic> a) {
    final d = DateTime.tryParse((a['date'] ?? '').toString()) ?? DateTime.now();
    final parts = (a['time'] ?? '00:00').toString().split(':');
    return DateTime(d.year, d.month, d.day, int.tryParse(parts.isNotEmpty ? parts[0] : '0') ?? 0, int.tryParse(parts.length > 1 ? parts[1] : '0') ?? 0);
  }

  Widget _card(BuildContext context, Map<String, dynamic> a, {required bool upcoming}) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: OmniCard(
        padding: const EdgeInsets.all(12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(color: (upcoming ? c.brand : c.textMuted).withValues(alpha: 0.12), borderRadius: BorderRadius.circular(12)),
              child: Icon(Icons.event_outlined, size: 18, color: upcoming ? c.brand : c.textMuted),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('${a['doctorName'] ?? ''}${(a['specialty'] ?? '').toString().isNotEmpty ? ' · ${a['specialty']}' : ''}', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5, color: c.textPrimary)),
                  Text('${fmtDateShort(context, (a['date'] ?? '').toString())} · ${a['time'] ?? ''}', style: TextStyle(fontSize: 12, color: c.brand)),
                  if ((a['location'] ?? '').toString().isNotEmpty) Text('${context.t('doctor.location')}: ${a['location']}', style: TextStyle(fontSize: 11.5, color: c.textSecondary)),
                  if ((a['notes'] ?? '').toString().isNotEmpty) Text(a['notes'].toString(), style: TextStyle(fontSize: 11.5, color: c.textTertiary)),
                  if (a['reminderSent'] == true) Text('✓ ${context.t('doctor.reminder')}', style: TextStyle(fontSize: 11, color: c.statusGood)),
                ],
              ),
            ),
            IconButton(icon: Icon(Icons.edit_outlined, size: 16, color: c.textMuted), onPressed: () => _openForm(edit: a)),
            IconButton(icon: Icon(Icons.close, size: 16, color: c.textMuted), onPressed: () => _delete(a)),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    if (!_loaded) return const Padding(padding: EdgeInsets.symmetric(vertical: 60), child: Center(child: CircularProgressIndicator()));
    final now = DateTime.now();
    final upcoming = _appointments.where((a) => _dt(a).isAfter(now)).toList()..sort((a, b) => _dt(a).compareTo(_dt(b)));
    final past = _appointments.where((a) => !_dt(a).isAfter(now)).toList()..sort((a, b) => _dt(b).compareTo(_dt(a)));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        parityHeader(context, titleKey: 'doctor.title', icon: Icons.event_available_outlined),
        const SizedBox(height: 14),
        SizedBox(width: double.infinity, child: ElevatedButton.icon(onPressed: () => _openForm(), icon: const Icon(Icons.add, size: 18), label: Text(context.t('doctor.add')))),
        const SizedBox(height: 14),
        Text('${context.t('doctor.upcoming')} (${upcoming.length})', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: c.textPrimary)),
        const SizedBox(height: 8),
        if (upcoming.isEmpty)
          Padding(padding: const EdgeInsets.symmetric(vertical: 14), child: Text(context.t('doctor.no_upcoming'), style: TextStyle(color: c.textMuted, fontSize: 12.5)))
        else
          for (final a in upcoming) _card(context, a, upcoming: true),
        const SizedBox(height: 10),
        Text('${context.t('doctor.past')} (${past.length})', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: c.textPrimary)),
        const SizedBox(height: 8),
        if (past.isEmpty)
          Padding(padding: const EdgeInsets.symmetric(vertical: 14), child: Text(context.t('common.no_entries'), style: TextStyle(color: c.textMuted, fontSize: 12.5)))
        else
          for (final a in past) _card(context, a, upcoming: false),
      ],
    );
  }
}
