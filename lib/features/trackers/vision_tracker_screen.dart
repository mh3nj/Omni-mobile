import 'package:flutter/material.dart';

import '../../core/i18n/app_localizations.dart';
import '../../core/storage/local_store.dart';
import '../../theme/app_colors.dart';
import 'parity_kit.dart';
import 'liver_tracker_screen.dart' show OmniGrid;

const _kRx = 'omni_vision_prescriptions';
const _kExams = 'omni_vision_exams';

class VisionTrackerScreen extends StatefulWidget {
  const VisionTrackerScreen({super.key});

  @override
  State<VisionTrackerScreen> createState() => _VisionTrackerScreenState();
}

class _VisionTrackerScreenState extends State<VisionTrackerScreen> {
  List<Map<String, dynamic>> _rx = [];
  List<Map<String, dynamic>> _exams = [];
  bool _loaded = false;
  String _tab = 'rx';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    await LocalStore.instance.init();
    final rx = readList(_kRx)..sort((a, b) => (b['date'] ?? '').toString().compareTo((a['date'] ?? '').toString()));
    final ex = readList(_kExams)..sort((a, b) => (b['date'] ?? '').toString().compareTo((a['date'] ?? '').toString()));
    if (mounted) setState(() { _rx = rx; _exams = ex; _loaded = true; });
  }

  Future<void> _persist() async {
    await writeList(_kRx, _rx);
    await writeList(_kExams, _exams);
  }

  Future<void> _openRx({Map<String, dynamic>? edit}) async {
    final res = await showParityForm(
      context,
      titleKey: edit != null ? 'vision.edit' : 'vision.add_prescription',
      fields: [
        const FieldDef('date', FieldKind.date, labelKey: 'glucose.date_time'),
        const FieldDef('leftSphere', FieldKind.decimal, labelKey: 'vision.left_eye'),
        const FieldDef('leftCylinder', FieldKind.decimal, labelKey: 'vision.cylinder'),
        const FieldDef('leftAxis', FieldKind.integer, labelKey: 'vision.axis'),
        const FieldDef('rightSphere', FieldKind.decimal, labelKey: 'vision.right_eye'),
        const FieldDef('rightCylinder', FieldKind.decimal, labelKey: 'vision.cylinder'),
        const FieldDef('rightAxis', FieldKind.integer, labelKey: 'vision.axis'),
        const FieldDef('visualAcuityLeft', FieldKind.text, labelKey: 'vision.visual_acuity'),
        const FieldDef('visualAcuityRight', FieldKind.text, labelKey: 'vision.visual_acuity'),
        const FieldDef('intraocularPressureLeft', FieldKind.decimal, labelKey: 'vision.eye_pressure'),
        const FieldDef('intraocularPressureRight', FieldKind.decimal, labelKey: 'vision.eye_pressure'),
        FieldDef('symptoms', FieldKind.multiChoice, labelKey: 'skin.issues', storeLabel: true, options: [
          for (final s in ['blurred_vision', 'floaters', 'double_vision', 'eye_pain', 'redness', 'light_sensitivity', 'night_blindness', 'vision_loss']) FieldOption(s, 'vision.$s'),
        ]),
        const FieldDef('notes', FieldKind.text, labelKey: 'common.notes'),
      ],
      initial: {
        'date': todayYmd(),
        'leftSphere': null,
        'leftCylinder': null,
        'leftAxis': null,
        'rightSphere': null,
        'rightCylinder': null,
        'rightAxis': null,
        'symptoms': <String>[],
        if (edit != null) ...edit,
      },
    );
    if (res == null) return;
    final entry = <String, dynamic>{
      'id': edit?['id'] ?? newId(),
      'date': res['date'] ?? todayYmd(),
      'leftSphere': res['leftSphere'] ?? 0,
      'leftCylinder': res['leftCylinder'] ?? 0,
      'leftAxis': res['leftAxis'] ?? 0,
      'rightSphere': res['rightSphere'] ?? 0,
      'rightCylinder': res['rightCylinder'] ?? 0,
      'rightAxis': res['rightAxis'] ?? 0,
      if ((res['visualAcuityLeft'] ?? '').toString().isNotEmpty) 'visualAcuityLeft': res['visualAcuityLeft'],
      if ((res['visualAcuityRight'] ?? '').toString().isNotEmpty) 'visualAcuityRight': res['visualAcuityRight'],
      if (res['intraocularPressureLeft'] != null) 'intraocularPressureLeft': res['intraocularPressureLeft'],
      if (res['intraocularPressureRight'] != null) 'intraocularPressureRight': res['intraocularPressureRight'],
      if (((res['symptoms'] as List?) ?? const []).isNotEmpty) 'symptoms': res['symptoms'],
      if ((res['notes'] ?? '').toString().isNotEmpty) 'notes': res['notes'],
    };
    setState(() {
      if (edit != null) {
        final i = _rx.indexWhere((e) => e['id'] == edit['id']);
        if (i >= 0) _rx[i] = entry;
      } else {
        _rx.insert(0, entry);
      }
      _rx.sort((a, b) => (b['date'] ?? '').toString().compareTo((a['date'] ?? '').toString()));
    });
    await _persist();
  }

  Future<void> _openExam({Map<String, dynamic>? edit}) async {
    final res = await showParityForm(
      context,
      titleKey: edit != null ? 'vision.edit' : 'vision.add_exam',
      fields: const [
        FieldDef('date', FieldKind.date, labelKey: 'glucose.date_time'),
        FieldDef('doctorName', FieldKind.text, labelKey: 'vision.doctor'),
        FieldDef('clinic', FieldKind.text, labelKey: 'vision.clinic'),
        FieldDef('dilatedExam', FieldKind.toggle, labelKey: 'vision.dilated_exam'),
        FieldDef('retinopathyDetected', FieldKind.toggle, labelKey: 'vision.retinopathy'),
        FieldDef('retinopathyStage', FieldKind.choice, labelKey: 'vision.retinopathy_stage', options: [
          FieldOption('none', 'vision.no_retinopathy'),
          FieldOption('mild', 'vision.mild_npdr'),
          FieldOption('moderate', 'vision.moderate_npdr'),
          FieldOption('severe', 'vision.severe_npdr'),
          FieldOption('proliferative', 'vision.proliferative'),
        ], visibleWhen: _hasRet),
        FieldDef('macularEdema', FieldKind.toggle, labelKey: 'vision.macular_edema'),
        FieldDef('treatmentGiven', FieldKind.text, labelKey: 'vision.treatment'),
        FieldDef('nextExamDate', FieldKind.date, labelKey: 'vision.next_exam'),
        FieldDef('notes', FieldKind.text, labelKey: 'common.notes'),
      ],
      initial: {
        'date': todayYmd(),
        'dilatedExam': false,
        'retinopathyDetected': false,
        'retinopathyStage': 'none',
        'macularEdema': false,
        'nextExamDate': todayYmd(),
        if (edit != null) ...edit,
      },
    );
    if (res == null) return;
    final detected = res['retinopathyDetected'] == true;
    final entry = <String, dynamic>{
      'id': edit?['id'] ?? newId(),
      'date': res['date'] ?? todayYmd(),
      'doctorName': res['doctorName'] ?? '',
      'clinic': res['clinic'] ?? '',
      'dilatedExam': res['dilatedExam'] == true,
      'retinopathyDetected': detected,
      if (detected) 'retinopathyStage': res['retinopathyStage'] ?? 'none',
      'macularEdema': res['macularEdema'] == true,
      if ((res['treatmentGiven'] ?? '').toString().isNotEmpty) 'treatmentGiven': res['treatmentGiven'],
      'nextExamDate': res['nextExamDate'] ?? todayYmd(),
      if ((res['notes'] ?? '').toString().isNotEmpty) 'notes': res['notes'],
    };
    setState(() {
      if (edit != null) {
        final i = _exams.indexWhere((e) => e['id'] == edit['id']);
        if (i >= 0) _exams[i] = entry;
      } else {
        _exams.insert(0, entry);
      }
      _exams.sort((a, b) => (b['date'] ?? '').toString().compareTo((a['date'] ?? '').toString()));
    });
    await _persist();
  }

  static bool _hasRet(Map<String, dynamic> v) => v['retinopathyDetected'] == true;

  Future<void> _delete(List<Map<String, dynamic>> list, Map<String, dynamic> e) async {
    if (!await confirmDelete(context, 'common.delete')) return;
    setState(() => list.removeWhere((x) => x['id'] == e['id']));
    await _persist();
  }

  String _retLabel(BuildContext context, dynamic stage) {
    const map = {'none': 'vision.no_retinopathy', 'mild': 'vision.mild_npdr', 'moderate': 'vision.moderate_npdr', 'severe': 'vision.severe_npdr', 'proliferative': 'vision.proliferative'};
    return context.t(map[stage] ?? 'vision.no_retinopathy');
  }

  String _rxShort(dynamic v) => v == null ? '-' : v.toString();

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    if (!_loaded) return const Padding(padding: EdgeInsets.symmetric(vertical: 60), child: Center(child: CircularProgressIndicator()));
    final latestRx = _rx.isEmpty ? null : _rx.first;
    final lastExam = _exams.isEmpty ? null : _exams.first;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        parityHeader(context, titleKey: 'vision.title', icon: Icons.visibility_outlined),
        const SizedBox(height: 14),
        OmniGrid(children: [
          parityStat(context, label: context.t('vision.latest_rx'), value: latestRx == null ? '—' : '${fmtDateShort(context, latestRx['date'].toString())}\nL ${_rxShort(latestRx['leftSphere'])} · R ${_rxShort(latestRx['rightSphere'])}'),
          parityStat(context, label: context.t('vision.last_exam'), value: lastExam == null ? '—' : fmtDateShort(context, lastExam['date'].toString())),
          parityStat(context, label: context.t('vision.retinopathy'), value: lastExam == null ? context.t('vision.no_exams') : (lastExam['retinopathyDetected'] == true ? _retLabel(context, lastExam['retinopathyStage'] ?? 'none') : context.t('vision.no_retinopathy')), valueColor: lastExam?['retinopathyDetected'] == true ? c.statusWarn : c.textPrimary),
          parityStat(context, label: context.t('vision.next_exam'), value: lastExam == null ? '—' : fmtDateShort(context, (lastExam['nextExamDate'] ?? '').toString())),
        ]),
        const SizedBox(height: 14),
        Row(
          children: [
            ChoiceChip(label: Text(context.t('vision.prescription_history')), selected: _tab == 'rx', onSelected: (_) => setState(() => _tab = 'rx')),
            const SizedBox(width: 8),
            ChoiceChip(label: Text(context.t('vision.exam_records')), selected: _tab == 'exam', onSelected: (_) => setState(() => _tab = 'exam')),
          ],
        ),
        const SizedBox(height: 12),
        if (_tab == 'rx') ...[
          SizedBox(width: double.infinity, child: ElevatedButton.icon(onPressed: () => _openRx(), icon: const Icon(Icons.add, size: 18), label: Text(context.t('vision.add_prescription')))),
          const SizedBox(height: 12),
          if (_rx.isEmpty)
            Padding(padding: const EdgeInsets.symmetric(vertical: 24), child: Center(child: Text(context.t('vision.no_prescriptions'), style: TextStyle(color: c.textMuted))))
          else
            for (final e in _rx)
              parityLogRow(
                context,
                title: fmtDateShort(context, (e['date'] ?? '').toString()),
                subtitle: '${context.t('vision.right_eye')}: SPH ${_rxShort(e['rightSphere'])} CYL ${_rxShort(e['rightCylinder'])} AXIS ${_rxShort(e['rightAxis'])} · VA ${e['visualAcuityRight'] ?? '-'} · IOP ${e['intraocularPressureRight'] ?? '-'}\n${context.t('vision.left_eye')}: SPH ${_rxShort(e['leftSphere'])} CYL ${_rxShort(e['leftCylinder'])} AXIS ${_rxShort(e['leftAxis'])} · VA ${e['visualAcuityLeft'] ?? '-'} · IOP ${e['intraocularPressureLeft'] ?? '-'}${((e['symptoms'] as List?) ?? const []).isNotEmpty ? '\n${(e['symptoms'] as List).join(', ')}' : ''}${(e['notes'] ?? '').toString().isNotEmpty ? '\n${e['notes']}' : ''}',
                onEdit: () => _openRx(edit: e),
                onDelete: () => _delete(_rx, e),
              ),
        ] else ...[
          SizedBox(width: double.infinity, child: ElevatedButton.icon(onPressed: () => _openExam(), icon: const Icon(Icons.add, size: 18), label: Text(context.t('vision.add_exam')))),
          const SizedBox(height: 12),
          if (_exams.isEmpty)
            Padding(padding: const EdgeInsets.symmetric(vertical: 24), child: Center(child: Text(context.t('vision.no_exams'), style: TextStyle(color: c.textMuted))))
          else
            for (final e in _exams)
              parityLogRow(
                context,
                title: '${fmtDateShort(context, (e['date'] ?? '').toString())}${(e['doctorName'] ?? '').toString().isNotEmpty ? ' · ${e['doctorName']}' : ''}',
                subtitle: '${(e['clinic'] ?? '').toString().isNotEmpty ? '${e['clinic']} · ' : ''}${context.t('vision.dilated_exam')}: ${e['dilatedExam'] == true ? context.t('gallbladder.yes') : context.t('gallbladder.no')} · ${context.t('vision.retinopathy')}: ${e['retinopathyDetected'] == true ? _retLabel(context, e['retinopathyStage']) : context.t('vision.no_retinopathy')} · ${context.t('vision.macular_edema')}: ${e['macularEdema'] == true ? context.t('gallbladder.yes') : context.t('gallbladder.no')}${(e['treatmentGiven'] ?? '').toString().isNotEmpty ? '\n${context.t('vision.treatment')}: ${e['treatmentGiven']}' : ''} · ${context.t('vision.next_exam')}: ${fmtDateShort(context, (e['nextExamDate'] ?? '').toString())}${(e['notes'] ?? '').toString().isNotEmpty ? '\n${e['notes']}' : ''}',
                onEdit: () => _openExam(edit: e),
                onDelete: () => _delete(_exams, e),
              ),
        ],
        parityTip(context, 'vision'),
      ],
    );
  }
}
