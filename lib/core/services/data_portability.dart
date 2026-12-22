import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:share_plus/share_plus.dart';

import '../../features/trackers/parity_kit.dart';
import '../i18n/app_localizations.dart';
import '../storage/local_store.dart';

/// Bumped after a restore or import so the shell reloads every screen.
final ValueNotifier<int> omniDataRevision = ValueNotifier<int>(0);

const List<String> kAllStorageKeys = [
  'omni_glucose', 'omni_glucose_unit', 'omni_bp', 'omni_water', 'omni_meals', 'omni_custom_foods',
  'omni_sleep', 'omni_activity', 'omni_habits', 'omni_custom_habits', 'omni_dental', 'omni_weight',
  'omni_user_height', 'omni_vision_prescriptions', 'omni_vision_exams', 'omni_hearing_tests',
  'omni_tinnitus', 'omni_noise_exposure', 'omni_skin_wounds', 'omni_skin_daily', 'omni_cycles',
  'omni_sexual', 'omni_urination', 'omni_uti', 'omni_nails', 'omni_fungal', 'omni_liver',
  'omni_intestines', 'omni_lungs', 'omni_spleen', 'omni_gallbladder', 'omni_small_intestine',
  'omni_large_intestine', 'omni_appointments', 'omni_insulin_sites', 'omni_foot_diary',
  'omni_lab_results', 'omni_pills', 'omni_pill_logs', 'omni_voice_commands', 'omni_voice_recordings',
  'omni_meditation_sessions', 'omni_barbershop', 'omni_bone_cracking', 'omni_caffeine',
  'omni_forgetfulness', 'omni_readings', 'omni_writings', 'omni_fun_activities',
  'omni_social_interactions', 'omni_hair', 'omni_hand_gesture', 'omni_hygiene', 'omni_salt_sugar',
  'omni_user_name', 'omni_settings', 'omni_cloud_config', 'omni_google_client_id',
  'omni_google_drive_folder_id', 'omni_auto_backup', 'omni_backup_index', 'omni_backup_interval',
  'omni_backup_last_auto', 'omni_ai_chats', 'omni_ai_settings', 'omni_language', 'theme',
  // legacy mobile keys (kept so old data still gets backed up)
  'omni_height_cm', 'omni_liver_logs', 'omni_liver_alcohol_free_days', 'omni_food', 'omni_skin',
  'omni_vision', 'omni_hearing', 'omni_reproductive_cycles', 'omni_bladder', 'omni_stress_sessions',
  'omni_hand_therapy', 'omni_hair_checks', 'omni_insulin', 'omni_doctor_appointments',
  'omni_barber', 'omni_voice_log', 'omni_notifications_read',
];

const Map<String, String> kFieldKeys = {
  'glucose': 'omni_glucose',
  'bloodPressure': 'omni_bp',
  'water': 'omni_water',
  'food': 'omni_meals',
  'customFoods': 'omni_custom_foods',
  'sleep': 'omni_sleep',
  'activity': 'omni_activity',
  'habits': 'omni_habits',
  'customHabits': 'omni_custom_habits',
  'dental': 'omni_dental',
  'weight': 'omni_weight',
  'vision': 'omni_vision_prescriptions',
  'visionExams': 'omni_vision_exams',
  'hearingTests': 'omni_hearing_tests',
  'hearingTinnitus': 'omni_tinnitus',
  'hearingNoise': 'omni_noise_exposure',
  'skinWounds': 'omni_skin_wounds',
  'skinDaily': 'omni_skin_daily',
  'reproductiveCycles': 'omni_cycles',
  'reproductiveSexual': 'omni_sexual',
  'bladderUrination': 'omni_urination',
  'bladderUTI': 'omni_uti',
  'nails': 'omni_nails',
  'nailsFungal': 'omni_fungal',
  'liver': 'omni_liver',
  'intestines': 'omni_intestines',
  'lungs': 'omni_lungs',
  'spleen': 'omni_spleen',
  'gallbladder': 'omni_gallbladder',
  'smallIntestine': 'omni_small_intestine',
  'largeIntestine': 'omni_large_intestine',
  'appointments': 'omni_appointments',
  'insulinSites': 'omni_insulin_sites',
  'footDiary': 'omni_foot_diary',
  'labResults': 'omni_lab_results',
  'pills': 'omni_pills',
  'pillLogs': 'omni_pill_logs',
  'voiceCommands': 'omni_voice_commands',
  'voiceRecordings': 'omni_voice_recordings',
  'meditationSessions': 'omni_meditation_sessions',
  'barbershop': 'omni_barbershop',
  'boneCracking': 'omni_bone_cracking',
  'caffeine': 'omni_caffeine',
  'forgetfulness': 'omni_forgetfulness',
  'growthReadings': 'omni_readings',
  'growthWritings': 'omni_writings',
  'growthFun': 'omni_fun_activities',
  'growthSocial': 'omni_social_interactions',
  'hair': 'omni_hair',
  'handGesture': 'omni_hand_gesture',
  'hygiene': 'omni_hygiene',
  'saltSugar': 'omni_salt_sugar',
};

class ExportGroup {
  final String id;
  final String labelKey;
  final List<String> fields;
  const ExportGroup(this.id, this.labelKey, this.fields);
}

const List<ExportGroup> kExportGroups = [
  ExportGroup('glucose', 'glucose.title', ['glucose']),
  ExportGroup('bp', 'blood_pressure.title', ['bloodPressure']),
  ExportGroup('water', 'water.title', ['water']),
  ExportGroup('food', 'food.title', ['food', 'customFoods']),
  ExportGroup('sleep', 'sleep.title', ['sleep']),
  ExportGroup('activity', 'activity.title', ['activity']),
  ExportGroup('weight', 'weight.title', ['weight']),
  ExportGroup('habits', 'habits.title', ['habits', 'customHabits']),
  ExportGroup('dental', 'dental.title', ['dental']),
  ExportGroup('vision', 'vision.title', ['vision', 'visionExams']),
  ExportGroup('hearing', 'hearing.title', ['hearingTests', 'hearingTinnitus', 'hearingNoise']),
  ExportGroup('skin', 'skin.title', ['skinWounds', 'skinDaily']),
  ExportGroup('reproductive', 'reproductive.title', ['reproductiveCycles', 'reproductiveSexual']),
  ExportGroup('bladder', 'organs.bladder', ['bladderUrination', 'bladderUTI']),
  ExportGroup('nails', 'nails.title', ['nails', 'nailsFungal']),
  ExportGroup('liver', 'liver.title', ['liver']),
  ExportGroup('intestines', 'intestines.title', ['intestines']),
  ExportGroup('lungs', 'organs.lungs', ['lungs']),
  ExportGroup('spleen', 'organs.spleen', ['spleen']),
  ExportGroup('gallbladder', 'organs.gallbladder', ['gallbladder']),
  ExportGroup('small_intestine', 'small_intestine.title', ['smallIntestine']),
  ExportGroup('large_intestine', 'large_intestine.title', ['largeIntestine']),
  ExportGroup('pills', 'pill.title', ['pills', 'pillLogs']),
  ExportGroup('lab', 'lab.title', ['labResults']),
  ExportGroup('insulin', 'insulin.title', ['insulinSites']),
  ExportGroup('foot', 'foot.title', ['footDiary']),
  ExportGroup('appointments', 'doctor.title', ['appointments']),
  ExportGroup('hair', 'hair.title', ['hair']),
  ExportGroup('hand', 'hand.title', ['handGesture']),
  ExportGroup('stress', 'stress.title', ['meditationSessions']),
  ExportGroup('barbershop', 'barber.title', ['barbershop']),
  ExportGroup('caffeine', 'caffeine.title', ['caffeine']),
  ExportGroup('salt_sugar', 'salt_sugar.title', ['saltSugar']),
  ExportGroup('hygiene', 'hygiene.title', ['hygiene']),
  ExportGroup('forgetfulness', 'forgetfulness.title', ['forgetfulness']),
  ExportGroup('growth', 'growth.title', ['growthReadings', 'growthWritings', 'growthFun', 'growthSocial']),
  ExportGroup('bone', 'smart_tools.bone_cracking', ['boneCracking']),
  ExportGroup('voice', 'voice.title', ['voiceRecordings', 'voiceCommands']),
];

dynamic _decodeValue(String raw) {
  try {
    return jsonDecode(raw);
  } catch (_) {
    return raw;
  }
}

Map<String, dynamic> buildSnapshot() {
  final out = <String, dynamic>{};
  for (final key in kAllStorageKeys) {
    final raw = LocalStore.instance.getString(key);
    if (raw == null || raw.isEmpty) continue;
    out[key] = _decodeValue(raw);
  }
  return out;
}

Future<void> applySnapshot(Map<String, dynamic> snapshot) async {
  for (final entry in snapshot.entries) {
    final value = entry.value;
    if (value == null) continue;
    if (value is String) {
      await LocalStore.instance.setString(entry.key, value);
    } else {
      await LocalStore.instance.setString(entry.key, jsonEncode(value));
    }
  }
  omniDataRevision.value++;
}

String _itemDate(dynamic item) {
  if (item is! Map) return '';
  for (final k in ['date', 'timestamp', 'startDate', 'createdAt']) {
    final raw = item[k];
    if (raw != null) {
      final s = raw.toString();
      if (s.length >= 10) return s.substring(0, 10);
    }
  }
  return '';
}

List<dynamic> _filterList(List<dynamic> items, String? from, String? to) {
  if (from == null && to == null) return items;
  return items.where((item) {
    final d = _itemDate(item);
    if (d.isEmpty) return false;
    if (from != null && d.compareTo(from) < 0) return false;
    if (to != null && d.compareTo(to) > 0) return false;
    return true;
  }).toList();
}

Map<String, dynamic> exportOmniData({Set<String>? groupIds, String? from, String? to}) {
  final allowedFields = <String>{};
  if (groupIds == null) {
    allowedFields.addAll(kFieldKeys.keys);
  } else {
    for (final g in kExportGroups.where((g) => groupIds.contains(g.id))) {
      allowedFields.addAll(g.fields);
    }
  }
  final out = <String, dynamic>{};
  for (final entry in kFieldKeys.entries) {
    if (!allowedFields.contains(entry.key)) continue;
    final raw = LocalStore.instance.getString(entry.value);
    if (raw == null || raw.isEmpty) continue;
    final decoded = _decodeValue(raw);
    if (decoded is List) {
      out[entry.key] = _filterList(decoded, from, to);
    } else {
      out[entry.key] = decoded;
    }
  }
  return out;
}

Future<void> importFromJsonMap(Map<String, dynamic> data) async {
  final legacyKeys = data.keys.where((k) => k.startsWith('omni_') || k == 'theme').toList();
  if (legacyKeys.isNotEmpty) {
    await applySnapshot({for (final k in legacyKeys) k: data[k]});
  }
  final reverse = {for (final e in kFieldKeys.entries) e.value: e.key};
  var count = 0;
  for (final entry in reverse.entries) {
    final value = data[entry.value];
    if (value == null) continue;
    await LocalStore.instance.setString(entry.key, jsonEncode(value));
    count++;
  }
  omniDataRevision.value++;
}

String _cell(dynamic v) {
  if (v == null) return '';
  if (v is List) return v.join('; ');
  if (v is Map) return v.entries.map((e) => '${e.key}: ${e.value}').join('; ');
  return v.toString();
}

String _csvCell(dynamic v) {
  final s = _cell(v).replaceAll(RegExp(r'\r?\n'), ' ');
  final safe = RegExp(r'^[=+\-@\t\r]').hasMatch(s) ? "'$s" : s;
  return '"${safe.replaceAll('"', '""')}"';
}

String _xml(dynamic v) => _cell(v)
    .replaceAll('&', '&amp;')
    .replaceAll('<', '&lt;')
    .replaceAll('>', '&gt;')
    .replaceAll('"', '&quot;')
    .replaceAll("'", '&#39;');

String _rangeLabel(BuildContext context, String? from, String? to) {
  if ((from == null || from.isEmpty) && (to == null || to.isEmpty)) return context.t('export_doc.all_time');
  return '${from?.isNotEmpty == true ? from : '—'} → ${to?.isNotEmpty == true ? to : '—'}';
}

List<MapEntry<String, dynamic>> _sections(BuildContext context, Map<String, dynamic> data, Set<String>? groupIds) {
  final entries = <MapEntry<String, dynamic>>[];
  final groups = kExportGroups.where((g) => groupIds == null || groupIds.contains(g.id));
  for (final g in groups) {
    for (final field in g.fields) {
      if (!data.containsKey(field)) continue;
      final value = data[field];
      if (value is List && value.isNotEmpty) {
        entries.add(MapEntry(context.t(g.labelKey), {field: value}));
      }
    }
  }
  return entries;
}

String buildMarkdown(BuildContext context, Map<String, dynamic> data, {Set<String>? groupIds, String? from, String? to, String userName = ''}) {
  final user = userName.isNotEmpty ? userName : context.t('common.user');
  final b = StringBuffer()
    ..writeln('# ${context.t('export_doc.title')}')
    ..writeln()
    ..writeln('**${context.t('export_doc.patient')}:** $user  ')
    ..writeln('**${context.t('export_doc.generated')}:** ${DateFormat('yyyy-MM-dd HH:mm').format(DateTime.now())}  ')
    ..writeln('**${context.t('export_doc.period')}:** ${_rangeLabel(context, from, to)}  ')
    ..writeln('**${context.t('export_doc.security')}:** Omni v3.1  ')
    ..writeln('\n---\n');
  for (final sec in _sections(context, data, groupIds)) {
    b.writeln('## ${sec.key}\n');
    for (final entry in sec.value.entries) {
      final list = entry.value as List;
      b.writeln('### ${entry.key} (${list.length})\n');
      for (final item in list) {
        if (item is Map) {
          final parts = <String>[];
          item.forEach((k, v) {
            if (v != null && v.toString().isNotEmpty) parts.add('$k: ${_cell(v)}');
          });
          b.writeln('- ${parts.join(' · ')}');
        } else {
          b.writeln('- $item');
        }
      }
      b.writeln();
    }
  }
  b.writeln('---\n');
  b.writeln('_${context.t('glucose.tip_consult')}_');
  return b.toString();
}

String buildPlainText(BuildContext context, Map<String, dynamic> data, {Set<String>? groupIds, String? from, String? to, String userName = ''}) {
  final user = userName.isNotEmpty ? userName : context.t('common.user');
  final b = StringBuffer()
    ..writeln('OMNI - ${context.t('export_doc.title')}')
    ..writeln('${context.t('export_doc.patient')}: $user')
    ..writeln('${context.t('export_doc.generated')}: ${DateFormat('yyyy-MM-dd HH:mm').format(DateTime.now())}')
    ..writeln('${context.t('export_doc.period')}: ${_rangeLabel(context, from, to)}')
    ..writeln();
  for (final sec in _sections(context, data, groupIds)) {
    b.writeln('=== ${sec.key} ===');
    for (final entry in sec.value.entries) {
      final list = entry.value as List;
      for (final item in list) {
        b.writeln('${_itemDate(item)}  ${item is Map ? item.entries.where((e) => e.value != null).map((e) => '${e.key}=${_cell(e.value)}').join(' | ') : item}');
      }
    }
    b.writeln();
  }
  return b.toString();
}

String buildCsv(BuildContext context, Map<String, dynamic> data, {Set<String>? groupIds, String? from, String? to, String userName = ''}) {
  final b = StringBuffer();
  for (final sec in _sections(context, data, groupIds)) {
    for (final entry in sec.value.entries) {
      final list = (entry.value as List).whereType<Map>().toList();
      if (list.isEmpty) continue;
      final cols = <String>{'date'};
      for (final m in list) {
        cols.addAll(m.keys.map((k) => k.toString()));
      }
      final ordered = cols.toList();
      b.writeln(_csvCell('${sec.key} - ${entry.key}'));
      b.writeln(ordered.map(_csvCell).join(','));
      for (final m in list) {
        b.writeln(ordered.map((c) => _csvCell(c == 'date' ? _itemDate(m) : m[c])).join(','));
      }
      b.writeln();
    }
  }
  return b.toString();
}

String buildWordHtml(BuildContext context, Map<String, dynamic> data, {Set<String>? groupIds, String? from, String? to, String userName = ''}) {
  final md = buildMarkdown(context, data, groupIds: groupIds, from: from, to: to, userName: userName);
  final lines = md.split('\n').map((l) {
    if (l.startsWith('# ')) return '<h1>${_xml(l.substring(2))}</h1>';
    if (l.startsWith('## ')) return '<h2>${_xml(l.substring(3))}</h2>';
    if (l.startsWith('### ')) return '<h3>${_xml(l.substring(4))}</h3>';
    if (l.startsWith('- ')) return '<p>• ${_xml(l.substring(2))}</p>';
    if (l.trim().isEmpty) return '';
    return '<p>${_xml(l.replaceAll('**', ''))}</p>';
  }).join('\n');
  return '<html><head><meta charset="utf-8"><style>body{font-family:Arial,sans-serif;font-size:12px;color:#222}h1{font-size:20px}h2{font-size:16px;border-bottom:1px solid #ccc}h3{font-size:13px;margin-bottom:4px}</style></head><body>$lines</body></html>';
}

Future<Uint8List> buildPdf(BuildContext context, Map<String, dynamic> data, {Set<String>? groupIds, String? from, String? to, String userName = ''}) async {
  final doc = pw.Document();
  final sections = _sections(context, data, groupIds);
  final user = userName.isNotEmpty ? userName : context.t('common.user');
  doc.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(28),
      build: (ctx) => [
        pw.Header(level: 0, text: context.t('export_doc.title')),
        pw.Paragraph(text: '${context.t('export_doc.patient')}: $user'),
        pw.Paragraph(text: '${context.t('export_doc.generated')}: ${DateFormat('yyyy-MM-dd HH:mm').format(DateTime.now())}'),
        pw.Paragraph(text: '${context.t('export_doc.period')}: ${_rangeLabel(context, from, to)}'),
        pw.SizedBox(height: 12),
        for (final sec in sections) ...[
          pw.Header(level: 1, text: sec.key),
          for (final entry in sec.value.entries) ...[
            pw.Header(level: 2, text: '${entry.key} (${(entry.value as List).length})'),
            for (final item in (entry.value as List))
              pw.Bullet(
                text: item is Map
                    ? item.entries.where((e) => e.value != null && e.value.toString().isNotEmpty).map((e) => '${e.key}: ${_cell(e.value)}').join(' · ')
                    : item.toString(),
              ),
          ],
        ],
        pw.SizedBox(height: 12),
        pw.Paragraph(text: context.t('glucose.tip_consult')),
      ],
    ),
  );
  return doc.save();
}

Future<void> shareBytes(String filename, Uint8List bytes, String mime) async {
  final dir = await getTemporaryDirectory();
  final file = File('${dir.path}/$filename');
  await file.writeAsBytes(bytes, flush: true);
  await Share.shareXFiles([XFile(file.path, mimeType: mime)], subject: filename);
}

Future<void> exportToFile(
  BuildContext context, {
  required String format,
  Set<String>? groupIds,
  String? from,
  String? to,
  String userName = '',
}) async {
  await LocalStore.instance.init();
  final stamp = DateFormat('yyyy-MM-dd').format(DateTime.now());
  final data = exportOmniData(groupIds: groupIds, from: from, to: to);
  switch (format) {
    case 'json':
      final bytes = Uint8List.fromList(utf8.encode(const JsonEncoder.withIndent('  ').convert(data)));
      await shareBytes('omni_data_$stamp.json', bytes, 'application/json');
      break;
    case 'md':
      final md = buildMarkdown(context, data, groupIds: groupIds, from: from, to: to, userName: userName);
      await shareBytes('omni_dossier_$stamp.md', Uint8List.fromList(utf8.encode(md)), 'text/markdown');
      break;
    case 'csv':
      final csv = buildCsv(context, data, groupIds: groupIds, from: from, to: to, userName: userName);
      await shareBytes('omni_data_$stamp.csv', Uint8List.fromList(utf8.encode(csv)), 'text/csv');
      break;
    case 'word':
      final html = buildWordHtml(context, data, groupIds: groupIds, from: from, to: to, userName: userName);
      await shareBytes('omni_dossier_$stamp.doc', Uint8List.fromList(utf8.encode(html)), 'application/msword');
      break;
    case 'txt':
      final txt = buildPlainText(context, data, groupIds: groupIds, from: from, to: to, userName: userName);
      await shareBytes('omni_data_$stamp.txt', Uint8List.fromList(utf8.encode(txt)), 'text/plain');
      break;
    case 'pdf':
    case 'clinical_pdf':
      final bytes = await buildPdf(context, data, groupIds: groupIds, from: from, to: to, userName: userName);
      await shareBytes('omni_dossier_$stamp.pdf', bytes, 'application/pdf');
      break;
  }
}

Future<Map<String, dynamic>?> pickJsonFile() async {
  final picked = await FilePickerPlatform.instance.pickFile(type: FileType.custom, allowedExtensions: ['json']);
  if (picked == null) return null;
  try {
    final bytes = await picked.readAsBytes();
    final decoded = jsonDecode(utf8.decode(bytes));
    if (decoded is Map) return Map<String, dynamic>.from(decoded);
  } catch (_) {}
  return null;
}

// ── automatic local backup ──
const kAutoIntervalKey = 'omni_backup_interval';
const kAutoLastKey = 'omni_backup_last_auto';

int autoBackupIntervalMinutes() => int.tryParse(LocalStore.instance.getString(kAutoIntervalKey) ?? '0') ?? 0;

Future<void> setAutoBackupInterval(int minutes) => LocalStore.instance.setString(kAutoIntervalKey, '$minutes');

Future<void> runAutoBackupIfDue() async {
  await LocalStore.instance.init();
  final interval = autoBackupIntervalMinutes();
  if (interval <= 0) return;
  final last = int.tryParse(LocalStore.instance.getString(kAutoLastKey) ?? '0') ?? 0;
  final now = DateTime.now().millisecondsSinceEpoch;
  if (last > 0 && now - last < interval * 60 * 1000) return;
  final data = exportOmniData();
  await LocalStore.instance.setString('omni_auto_backup', jsonEncode({'createdAt': DateTime.now().toIso8601String(), 'data': data}));
  await LocalStore.instance.setString(kAutoLastKey, '$now');
}

Future<void> printDossierPdf(BuildContext context, {required String title, required List<Map<String, String>> rows}) async {
  final doc = pw.Document();
  doc.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(28),
      build: (ctx) => [
        pw.Header(level: 0, text: title),
        pw.Paragraph(text: '${context.t('export_doc.generated')}: ${DateFormat('yyyy-MM-dd HH:mm').format(DateTime.now())}'),
        pw.SizedBox(height: 10),
        for (final row in rows) pw.Paragraph(text: '${row['label']}: ${row['value'] ?? ''}'),
      ],
    ),
  );
  await Printing.layoutPdf(onLayout: (format) => doc.save());
}
