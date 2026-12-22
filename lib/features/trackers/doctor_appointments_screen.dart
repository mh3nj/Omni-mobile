import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import '../../core/i18n/app_localizations.dart';
import '../../core/services/intelligence_engine.dart';
import '../../core/storage/local_store.dart';
import '../../theme/app_colors.dart';
import '../../widgets/omni_card.dart';

const _kStoreKey = 'omni_doctor_appointments';

class _Appointment {
  final String id;
  final String doctorName;
  final String specialty;
  final String location;
  final DateTime date;
  final String notes;

  _Appointment({
    required this.id,
    required this.doctorName,
    required this.specialty,
    this.location = '',
    required this.date,
    this.notes = '',
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'doctorName': doctorName,
        'specialty': specialty,
        'location': location,
        'date': date.toIso8601String(),
        'notes': notes,
      };

  factory _Appointment.fromJson(Map<String, dynamic> j) => _Appointment(
        id: j['id'] as String,
        doctorName: j['doctorName'] as String,
        specialty: j['specialty'] as String,
        location: (j['location'] as String?) ?? '',
        date: DateTime.parse(j['date'] as String),
        notes: (j['notes'] as String?) ?? '',
      );
}

class DoctorAppointmentsScreen extends StatefulWidget {
  const DoctorAppointmentsScreen({super.key});

  @override
  State<DoctorAppointmentsScreen> createState() => _DoctorAppointmentsScreenState();
}

class _DoctorAppointmentsScreenState extends State<DoctorAppointmentsScreen> {
  List<_Appointment> _appointments = [];
  bool _loaded = false;
  bool _copiedBrief = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    await LocalStore.instance.init();
    final raw = LocalStore.instance.getList(_kStoreKey);
    setState(() {
      _appointments = raw.map(_Appointment.fromJson).toList()..sort((a, b) => a.date.compareTo(b.date));
      _loaded = true;
    });
  }

  Future<void> _persist() => LocalStore.instance.setList(_kStoreKey, _appointments.map((a) => a.toJson()).toList());

  Future<void> _add(String name, String specialty, String location, DateTime date, String notes) async {
    setState(() {
      _appointments.add(_Appointment(id: DateTime.now().microsecondsSinceEpoch.toString(), doctorName: name, specialty: specialty, location: location, date: date, notes: notes));
      _appointments.sort((a, b) => a.date.compareTo(b.date));
    });
    await _persist();
  }

  Future<void> _delete(String id) async {
    setState(() => _appointments.removeWhere((a) => a.id == id));
    await _persist();
  }

  void _openAddSheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _AddAppointmentSheet(onSubmit: _add),
    );
  }

  Future<void> _copyBriefMarkdown(DoctorVisitBrief brief) async {
    final md = IntelligenceEngine.formatVisitBriefMarkdown(brief);
    await Clipboard.setData(ClipboardData(text: md));
    setState(() => _copiedBrief = true);
    Future.delayed(const Duration(seconds: 2), () {
      if (mounted) setState(() => _copiedBrief = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    if (!_loaded) {
      return Scaffold(
        backgroundColor: c.bgPrimary,
        appBar: AppBar(title: Text(context.t('doctor.title'))),
        body: const Center(child: CircularProgressIndicator()),
      );
    }
    final now = DateTime.now();
    final upcoming = _appointments.where((a) => a.date.isAfter(now)).toList();
    final past = _appointments.where((a) => !a.date.isAfter(now)).toList().reversed.toList();
    final todayYmd = DateFormat('yyyy-MM-dd').format(now);
    final visitBrief = IntelligenceEngine.buildDoctorVisitBrief(todayYmd);

    return Scaffold(
      backgroundColor: c.bgPrimary,
      appBar: AppBar(title: Text(context.t('doctor.title'))),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Doctor Visit Brief Generator Card
            OmniCard(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.description_outlined, size: 20, color: c.brand),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Doctor Visit Brief',
                          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: c.textPrimary),
                        ),
                      ),
                      OutlinedButton.icon(
                        onPressed: () => _copyBriefMarkdown(visitBrief),
                        icon: Icon(_copiedBrief ? Icons.check : Icons.copy, size: 14),
                        label: Text(_copiedBrief ? context.t('common.copied') : context.t('doctor.copy_brief_md'), style: const TextStyle(fontSize: 11)),
                        style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6)),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'Auto-generated one-page local report aggregating active meds, recent vitals, lab drift alerts, and questions for your clinician.',
                    style: TextStyle(fontSize: 12, color: c.textSecondary, height: 1.35),
                  ),
                  const SizedBox(height: 12),

                  if (visitBrief.vitals.isNotEmpty) ...[
                    Text(context.t('doctor.vitals_summary'), style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: c.brand)),
                    const SizedBox(height: 4),
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      children: [
                        for (final v in visitBrief.vitals)
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(color: c.bgSecondary, borderRadius: BorderRadius.circular(6)),
                            child: Text('${v['label']}: ${v['value']}', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: c.textPrimary)),
                          ),
                      ],
                    ),
                    const SizedBox(height: 10),
                  ],

                  if (visitBrief.suggestedQuestions.isNotEmpty) ...[
                    Text(context.t('doctor.suggested_questions'), style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: c.textMuted)),
                    const SizedBox(height: 4),
                    for (var i = 0; i < visitBrief.suggestedQuestions.length; i++)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 4),
                        child: Text('${i + 1}. ${visitBrief.suggestedQuestions[i]}', style: TextStyle(fontSize: 11.5, color: c.textSecondary, height: 1.3)),
                      ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 18),

            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(onPressed: _openAddSheet, icon: const Icon(Icons.add, size: 18), label: Text(context.t('doctor.add'))),
            ),
            const SizedBox(height: 22),

            Text(context.t('doctor.upcoming'), style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: c.textPrimary)),
            const SizedBox(height: 10),
            if (upcoming.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 16),
                child: Text(context.t('doctor.no_upcoming'), style: TextStyle(color: c.textMuted)),
              )
            else
              for (final a in upcoming) _AppointmentCard(a: a, onDelete: () => _delete(a.id)),
            if (past.isNotEmpty) ...[
              const SizedBox(height: 22),
              Text(context.t('doctor.past'), style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: c.textPrimary)),
              const SizedBox(height: 10),
              for (final a in past) _AppointmentCard(a: a, onDelete: () => _delete(a.id), faded: true),
            ],
          ],
        ),
      ),
    );
  }
}

class _AppointmentCard extends StatelessWidget {
  final _Appointment a;
  final VoidCallback onDelete;
  final bool faded;
  const _AppointmentCard({required this.a, required this.onDelete, this.faded = false});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Opacity(
        opacity: faded ? 0.6 : 1,
        child: OmniCard(
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(color: c.bgTertiary, borderRadius: BorderRadius.circular(12)),
                child: Icon(Icons.medical_services_outlined, size: 18, color: c.brand),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(a.doctorName, style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: c.textPrimary)),
                    Text(a.specialty, style: TextStyle(fontSize: 12, color: c.textTertiary)),
                    Text(
                      DateFormat('MMM d, y · HH:mm').format(a.date) + (a.location.isNotEmpty ? ' · ${a.location}' : ''),
                      style: TextStyle(fontSize: 11.5, color: c.textTertiary),
                    ),
                  ],
                ),
              ),
              IconButton(icon: Icon(Icons.close, size: 16, color: c.textMuted), onPressed: onDelete),
            ],
          ),
        ),
      ),
    );
  }
}

class _AddAppointmentSheet extends StatefulWidget {
  final Future<void> Function(String name, String specialty, String location, DateTime date, String notes) onSubmit;
  const _AddAppointmentSheet({required this.onSubmit});

  @override
  State<_AddAppointmentSheet> createState() => _AddAppointmentSheetState();
}

class _AddAppointmentSheetState extends State<_AddAppointmentSheet> {
  final _nameController = TextEditingController();
  final _specialtyController = TextEditingController();
  final _locationController = TextEditingController();
  final _notesController = TextEditingController();
  DateTime _date = DateTime.now().add(const Duration(days: 1));
  TimeOfDay _time = const TimeOfDay(hour: 10, minute: 0);

  @override
  void dispose() {
    _nameController.dispose();
    _specialtyController.dispose();
    _locationController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: Container(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
        decoration: BoxDecoration(color: c.surface, borderRadius: const BorderRadius.vertical(top: Radius.circular(24))),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(child: Container(width: 36, height: 4, decoration: BoxDecoration(color: c.border, borderRadius: BorderRadius.circular(4)))),
              const SizedBox(height: 18),
              Text(context.t('doctor.add'), style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: c.textPrimary)),
              const SizedBox(height: 16),
              TextField(controller: _nameController, autofocus: true, decoration: InputDecoration(labelText: context.t('doctor.doctor_name'))),
              const SizedBox(height: 14),
              TextField(controller: _specialtyController, decoration: InputDecoration(labelText: context.t('doctor.specialty'))),
              const SizedBox(height: 14),
              TextField(controller: _locationController, decoration: InputDecoration(labelText: context.t('doctor.location'))),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: InkWell(
                      onTap: () async {
                        final picked = await showDatePicker(context: context, initialDate: _date, firstDate: DateTime(2020), lastDate: DateTime(2100));
                        if (picked != null) setState(() => _date = picked);
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                        decoration: BoxDecoration(border: Border.all(color: c.borderMedium), borderRadius: BorderRadius.circular(12)),
                        child: Text(DateFormat('MMM d, y').format(_date), style: TextStyle(fontSize: 14, color: c.textPrimary)),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: InkWell(
                      onTap: () async {
                        final picked = await showTimePicker(context: context, initialTime: _time);
                        if (picked != null) setState(() => _time = picked);
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                        decoration: BoxDecoration(border: Border.all(color: c.borderMedium), borderRadius: BorderRadius.circular(12)),
                        child: Text(_time.format(context), style: TextStyle(fontSize: 14, color: c.textPrimary)),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              TextField(controller: _notesController, maxLines: 2, decoration: InputDecoration(labelText: context.t('doctor.notes'))),
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () async {
                    final name = _nameController.text.trim();
                    if (name.isEmpty) return;
                    final full = DateTime(_date.year, _date.month, _date.day, _time.hour, _time.minute);
                    await widget.onSubmit(name, _specialtyController.text.trim(), _locationController.text.trim(), full, _notesController.text.trim());
                    if (context.mounted) Navigator.of(context).pop();
                  },
                  child: Text(context.t('common.save')),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
