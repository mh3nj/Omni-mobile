import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:bidi/bidi.dart' as bidi;
import 'package:flutter/services.dart' show rootBundle;
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../storage/omni_data.dart';
import 'data_portability.dart';

/// English fallbacks for headless report generation (CLI / MCP / tests).
const Map<String, String> kReportFallbackLabels = {
  'export_doc.title': 'OMNI CLINICAL HEALTH DOSSIER',
  'export_doc.patient': 'Patient / User',
  'export_doc.generated': 'Generated',
  'export_doc.period': 'Reporting Period',
  'export_doc.all_time': 'All Time',
  'export_doc.security': 'Privacy',
  'export_doc.summary': 'Executive Vitals Summary',
  'export_doc.system': 'System',
  'export_doc.biomarker': 'Biomarker',
  'export_doc.reading': 'Latest Reading',
  'export_doc.benchmark': 'Reference',
  'export_doc.logs': 'Recorded Entries',
  'export_doc.date': 'Date',
  'export_doc.details': 'Details',
  'export_doc.no_entries': 'No records in this report.',
  'export_doc.confidential': 'Private health record. For informational purposes only. Always consult a healthcare professional.',
  'export_doc.time': 'Time',
  'export_doc.entries': 'entries',
};

class ClinicalReportInput {
  final Map<String, dynamic> data;
  final String userName;
  final String? from;
  final String? to;
  final String Function(String key) t;
  final DateTime generatedAt;
  final bool rtl;

  ClinicalReportInput({
    required this.data,
    required this.userName,
    required this.t,
    this.from,
    this.to,
    this.rtl = false,
    DateTime? generatedAt,
  }) : generatedAt = generatedAt ?? DateTime.now();
}

String reportLabel(String Function(String key) t, String key, String fallback) {
  final translated = t(key);
  if (translated.isEmpty || translated == key) {
    return kReportFallbackLabels[key] ?? fallback;
  }
  return translated;
}

String _humanize(String key) {
  final spaced = key
      .replaceAllMapped(RegExp(r'([a-z0-9])([A-Z])'), (m) => '${m[1]} ${m[2]}')
      .replaceAll('_', ' ')
      .trim();
  if (spaced.isEmpty) return key;
  return '${spaced[0].toUpperCase()}${spaced.substring(1)}';
}

const Map<String, String> _fieldLabelKeys = {
  'glucose': 'glucose.title',
  'bloodPressure': 'blood_pressure.title',
  'water': 'water.title',
  'food': 'food.title',
  'sleep': 'sleep.title',
  'activity': 'activity.title',
  'weight': 'weight.title',
  'habits': 'habits.title',
  'dental': 'dental.title',
  'vision': 'vision.title',
  'hearing': 'hearing.title',
  'skin': 'skin.title',
  'reproductive': 'reproductive.title',
  'bladderUrination': 'organs.bladder',
  'bladderUTI': 'organs.bladder',
  'nails': 'nails.title',
  'liver': 'liver.title',
  'intestines': 'intestines.title',
  'lungs': 'organs.lungs',
  'spleen': 'organs.spleen',
  'gallbladder': 'organs.gallbladder',
  'smallIntestine': 'small_intestine.title',
  'largeIntestine': 'large_intestine.title',
  'pills': 'pill.title',
  'pillLogs': 'pill.title',
  'labResults': 'lab.title',
  'appointments': 'doctor.title',
  'insulinSites': 'insulin.title',
  'footDiary': 'foot.title',
  'hair': 'hair.title',
  'handGesture': 'hand.title',
  'meditationSessions': 'stress.title',
  'barbershop': 'barber.title',
  'caffeine': 'caffeine.title',
  'saltSugar': 'salt_sugar.title',
  'hygiene': 'hygiene.title',
  'forgetfulness': 'forgetfulness.title',
  'growthReadings': 'growth.title',
  'growthWritings': 'growth.title',
  'growthFun': 'growth.title',
  'growthSocial': 'growth.title',
  'boneCracking': 'smart_tools.bone_cracking',
  'voiceRecordings': 'voice.title',
  'voiceCommands': 'voice.title',
  'reminders': 'reminders.title',
};

String fieldLabel(String Function(String key) t, String field) {
  final key = _fieldLabelKeys[field];
  if (key != null) {
    final translated = t(key);
    if (translated.isNotEmpty && translated != key) return translated;
  }
  return _humanize(field);
}

class ReportField {
  final String field;
  final String label;
  final List<Map<String, dynamic>> entries;
  const ReportField(this.field, this.label, this.entries);
}

class ReportSection {
  final String id;
  final String label;
  final List<ReportField> fields;
  const ReportSection(this.id, this.label, this.fields);
}

List<ReportSection> buildReportSections(
  String Function(String key) t,
  Map<String, dynamic> data, {
  Set<String>? groupIds,
}) {
  final sections = <ReportSection>[];
  for (final group in kExportGroups) {
    if (groupIds != null && !groupIds.contains(group.id)) continue;
    final fields = <ReportField>[];
    for (final field in group.fields) {
      final raw = data[field];
      if (raw is! List) continue;
      final entries = raw.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
      if (entries.isEmpty) continue;
      fields.add(ReportField(field, fieldLabel(t, field), entries));
    }
    if (fields.isEmpty) continue;
    final groupLabel = reportLabel(t, group.labelKey, _humanize(group.id));
    sections.add(ReportSection(group.id, groupLabel, fields));
  }
  return sections;
}

String _fmt(dynamic v) {
  if (v == null) return '';
  if (v is double) {
    if (v == v.roundToDouble()) return v.toStringAsFixed(0);
    return v.toStringAsFixed(1).replaceFirst(RegExp(r'\.?0+$'), '');
  }
  if (v is num) return v.toString();
  if (v is List) return v.join(', ');
  if (v is Map) return v.entries.map((e) => '${_humanize('${e.key}')}: ${_fmt(e.value)}').join(', ');
  return v.toString().replaceAll(RegExp(r'\s+'), ' ').trim();
}

double _num(dynamic v) {
  if (v is num) return v.toDouble();
  return double.tryParse('${v ?? ''}') ?? 0;
}

String _entryTime(Map<String, dynamic> e) {
  final raw = e['time']?.toString() ?? '';
  if (RegExp(r'^\d{1,2}:\d{2}').hasMatch(raw)) {
    final parts = raw.split(':');
    final h = int.tryParse(parts[0]) ?? 0;
    final m = int.tryParse(parts.length > 1 ? parts[1].split(' ').first : '0') ?? 0;
    return '${h.toString().padLeft(2, '0')}:${m.toString().padLeft(2, '0')}';
  }
  final time = OmniData.entryTime(e);
  if (time == null) return '';
  return DateFormat('HH:mm').format(time);
}

const Map<String, String> _detailLabelKeys = {
  'amount': 'water.amount',
  'value': 'lab.value',
  'unit': 'lab.unit',
  'notes': 'common.notes',
  'systolic': 'blood_pressure.systolic',
  'diastolic': 'blood_pressure.diastolic',
  'pulse': 'blood_pressure.pulse',
  'duration': 'activity.duration',
  'quality': 'sleep.quality',
  'steps': 'activity.steps',
  'distance': 'activity.distance',
  'calories': 'activity.calories',
  'type': 'intestines.type',
  'severity': 'dental.severity',
  'mood': 'dashboard.mood',
  'name': 'about.name',
  'medication': 'smart_tools.medication',
  'protein': 'food.protein',
  'carbs': 'food.carbs',
  'fat': 'food.fat',
  'weight': 'weight.weight',
  'bmi': 'weight.bmi',
  'reading': 'growth.reading',
  'intensity': 'activity.intensity',
  'glucose': 'trackers.glucose',
  'food': 'dashboard.food',
};

String _detailLabel(String Function(String key)? t, String key) {
  if (t != null) {
    final labelKey = _detailLabelKeys[key];
    if (labelKey != null) {
      final translated = t(labelKey);
      if (translated.isNotEmpty && translated != labelKey) return translated;
    }
  }
  return _humanize(key);
}

String entryDetails(Map<String, dynamic> item, {String Function(String key)? t}) {
  const skip = {'id', 'updatedAt', 'timestamp', 'createdAt', 'deletedAt', 'date', 'time'};
  final parts = <String>[];
  item.forEach((key, value) {
    if (skip.contains(key)) return;
    if (value == null || (value is String && value.trim().isEmpty)) return;
    parts.add('${_detailLabel(t, key)}: ${_fmt(value)}');
  });
  return parts.isEmpty ? '-' : parts.join(' | ');
}

String entryShortDetails(Map<String, dynamic> item, {String Function(String key)? t}) {
  const skip = {'id', 'updatedAt', 'timestamp', 'createdAt', 'deletedAt', 'date', 'time', 'notes'};
  final parts = <String>[];
  item.forEach((key, value) {
    if (skip.contains(key)) return;
    if (value == null || (value is String && value.trim().isEmpty)) return;
    parts.add('${_detailLabel(t, key)}: ${_fmt(value)}');
  });
  if (item['notes']?.toString().trim().isNotEmpty == true) {
    parts.add(item['notes'].toString().replaceAll(RegExp(r'\s+'), ' ').trim());
  }
  return parts.isEmpty ? '-' : parts.join(' | ');
}

List<Map<String, dynamic>> _sorted(Map<String, dynamic> data, String field) {
  final raw = data[field];
  if (raw is! List) return [];
  final list = raw.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
  list.sort((a, b) {
    final ta = OmniData.entryTime(a)?.millisecondsSinceEpoch ?? 0;
    final tb = OmniData.entryTime(b)?.millisecondsSinceEpoch ?? 0;
    return tb.compareTo(ta);
  });
  return list;
}

List<List<String>> reportSummaryRows(
  String Function(String key) t,
  Map<String, dynamic> data, {
  DateTime? now,
}) {
  final rows = <List<String>>[];
  final day = OmniData.todayYmd(now ?? DateTime.now());
  final bp = _sorted(data, 'bloodPressure');
  if (bp.isNotEmpty) {
    final last = bp.first;
    final sys = _num(last['systolic'] ?? last['sys']).round();
    final dia = _num(last['diastolic'] ?? last['dia']).round();
    final map = dia > 0 ? ((2 * dia + sys) / 3).round() : 0;
    rows.add([
      reportLabel(t, 'organs.heart', 'Heart'),
      fieldLabel(t, 'bloodPressure'),
      '$sys/$dia mmHg (MAP $map)',
      '< 120/80 mmHg',
    ]);
  }
  final glu = _sorted(data, 'glucose');
  if (glu.isNotEmpty) {
    final last = glu.first;
    final unit = last['unit']?.toString().isNotEmpty == true ? last['unit'].toString() : 'mg/dL';
    rows.add([
      reportLabel(t, 'organs.pancreas', 'Pancreas'),
      fieldLabel(t, 'glucose'),
      '${_fmt(last['value'])} $unit',
      unit.toLowerCase().contains('mmol') ? '3.9-5.5 mmol/L' : '70-99 mg/dL',
    ]);
  }
  final water = data['water'] is List ? (data['water'] as List).whereType<Map>() : const Iterable<Map>.empty();
  if (water.isNotEmpty) {
    final today = water.where((e) => OmniData.entryDate(Map<String, dynamic>.from(e)) == day);
    final total = (today.isEmpty ? water : today).fold<double>(0, (sum, e) => sum + OmniData.waterMl(Map<String, dynamic>.from(e)));
    rows.add([
      reportLabel(t, 'organs.kidneys', 'Kidneys'),
      fieldLabel(t, 'water'),
      '${total.round()} ml',
      '2500 ml',
    ]);
  }
  final sleep = _sorted(data, 'sleep');
  if (sleep.isNotEmpty) {
    final last = sleep.first;
    final hours = OmniData.sleepHours(last) ?? _num(last['duration']);
    final quality = OmniData.sleepQualityPct(last);
    rows.add([
      reportLabel(t, 'organs.brain', 'Brain'),
      fieldLabel(t, 'sleep'),
      '${_fmt(hours)} h${quality == null ? '' : ' ($quality%)'}',
      '7-9 h',
    ]);
  }
  final weight = _sorted(data, 'weight');
  if (weight.isNotEmpty) {
    final last = weight.first;
    final kg = OmniData.weightKg(last);
    final bmi = last['bmi'];
    rows.add([
      reportLabel(t, 'organs.bones', 'Bones'),
      fieldLabel(t, 'weight'),
      '${_fmt(kg)} kg${bmi == null ? '' : ' (BMI ${_fmt(bmi)})'}',
      bmi == null ? 'Healthy range' : 'BMI ${_fmt(bmi)}',
    ]);
  }
  final activity = _sorted(data, 'activity');
  if (activity.isNotEmpty) {
    final last = activity.first;
    final minutes = OmniData.activityMin(last);
    final steps = last['steps'];
    rows.add([
      reportLabel(t, 'organs.muscles', 'Muscles'),
      fieldLabel(t, 'activity'),
      '${_fmt(minutes)} min${steps == null ? '' : ' (${_fmt(steps)} steps)'}',
      '30 min/day',
    ]);
  }
  final caffeine = _sorted(data, 'caffeine');
  if (caffeine.isNotEmpty) {
    final today = caffeine.where((e) => OmniData.entryDate(e) == day);
    final total = (today.isEmpty ? caffeine : today).fold<double>(0, (sum, e) => sum + OmniData.caffeineMg(e));
    rows.add([
      reportLabel(t, 'organs.brain', 'Brain'),
      fieldLabel(t, 'caffeine'),
      '${total.round()} mg',
      '< 400 mg/day',
    ]);
  }
  return rows;
}

Map<String, String> _meta(String Function(String key) t, ClinicalReportInput input) {
  final user = input.userName.trim().isNotEmpty ? input.userName.trim() : reportLabel(t, 'common.user', 'Omni User');
  final from = input.from?.trim() ?? '';
  final to = input.to?.trim() ?? '';
  final period = (from.isEmpty && to.isEmpty)
      ? reportLabel(t, 'export_doc.all_time', 'All Time')
      : '${from.isEmpty ? '...' : from} to ${to.isEmpty ? '...' : to}';
  return {
    'title': reportLabel(t, 'export_doc.title', 'OMNI CLINICAL HEALTH DOSSIER'),
    'patient': reportLabel(t, 'export_doc.patient', 'Patient / User'),
    'user': user,
    'generated': reportLabel(t, 'export_doc.generated', 'Generated'),
    'generatedAt': DateFormat('yyyy-MM-dd HH:mm').format(input.generatedAt),
    'periodLabel': reportLabel(t, 'export_doc.period', 'Reporting Period'),
    'period': period,
    'summary': reportLabel(t, 'export_doc.summary', 'Executive Vitals Summary'),
    'system': reportLabel(t, 'export_doc.system', 'System'),
    'biomarker': reportLabel(t, 'export_doc.biomarker', 'Biomarker'),
    'reading': reportLabel(t, 'export_doc.reading', 'Latest Reading'),
    'benchmark': reportLabel(t, 'export_doc.benchmark', 'Reference'),
    'date': reportLabel(t, 'export_doc.date', 'Date'),
    'time': reportLabel(t, 'export_doc.time', 'Time'),
    'details': reportLabel(t, 'export_doc.details', 'Details'),
    'entries': reportLabel(t, 'export_doc.entries', 'entries'),
    'noEntries': reportLabel(t, 'export_doc.no_entries', 'No records in this report.'),
    'confidential': reportLabel(t, 'export_doc.confidential', kReportFallbackLabels['export_doc.confidential']!),
    'disclaimer': reportLabel(t, 'ai.pdf.footer', kReportFallbackLabels['export_doc.confidential']!),
  };
}

String _mdCell(String? s) => (s ?? '').replaceAll('|', '\\|').replaceAll('\n', ' ');

String buildClinicalMarkdown(ClinicalReportInput input, {Set<String>? groupIds}) {
  final t = input.t;
  final meta = _meta(t, input);
  final sections = buildReportSections(t, input.data, groupIds: groupIds);
  final summary = reportSummaryRows(t, input.data);
  final b = StringBuffer()
    ..writeln('# ${meta['title']}')
    ..writeln()
    ..writeln('| | |')
    ..writeln('| :--- | :--- |')
    ..writeln('| **${meta['patient']}** | ${_mdCell(meta['user'])} |')
    ..writeln('| **${meta['generated']}** | ${meta['generatedAt']} |')
    ..writeln('| **${meta['periodLabel']}** | ${_mdCell(meta['period'])} |')
    ..writeln()
    ..writeln('## ${meta['summary']}')
    ..writeln();
  if (summary.isEmpty) {
    b.writeln(meta['noEntries']);
  } else {
    b
      ..writeln('| ${meta['system']} | ${meta['biomarker']} | ${meta['reading']} | ${meta['benchmark']} |')
      ..writeln('| :--- | :--- | :--- | :--- |');
    for (final row in summary) {
      b.writeln('| ${row.map(_mdCell).join(' | ')} |');
    }
  }
  b.writeln();
  if (sections.isEmpty) {
    b.writeln(meta['noEntries']);
  }
  for (final section in sections) {
    b
      ..writeln('## ${section.label}')
      ..writeln();
    for (final field in section.fields) {
      b
        ..writeln('### ${field.label} (${field.entries.length})')
        ..writeln()
        ..writeln('| ${meta['date']} | ${meta['time']} | ${meta['details']} |')
        ..writeln('| :--- | :--- | :--- |');
      for (final item in field.entries) {
        b.writeln('| ${_mdCell(OmniData.entryDate(item))} | ${_mdCell(_entryTime(item))} | ${_mdCell(entryDetails(item, t: t))} |');
      }
      b.writeln();
    }
  }
  b
    ..writeln('---')
    ..writeln()
    ..writeln('_${meta['disclaimer']}_');
  return b.toString();
}

String buildClinicalText(ClinicalReportInput input, {Set<String>? groupIds}) {
  final t = input.t;
  final meta = _meta(t, input);
  final sections = buildReportSections(t, input.data, groupIds: groupIds);
  final summary = reportSummaryRows(t, input.data);
  final b = StringBuffer()
    ..writeln(meta['title'])
    ..writeln('=' * 64)
    ..writeln('${meta['patient']}: ${meta['user']}')
    ..writeln('${meta['generated']}: ${meta['generatedAt']}')
    ..writeln('${meta['periodLabel']}: ${meta['period']}')
    ..writeln()
    ..writeln(meta['summary']!.toUpperCase())
    ..writeln('-' * 64);
  if (summary.isEmpty) {
    b.writeln(meta['noEntries']);
  } else {
    for (final row in summary) {
      b.writeln('${row[0]} / ${row[1]}: ${row[2]}  (${row[3]})');
    }
  }
  b.writeln();
  if (sections.isEmpty) b.writeln(meta['noEntries']);
  for (final section in sections) {
    b
      ..writeln(section.label.toUpperCase())
      ..writeln('-' * 64);
    for (final field in section.fields) {
      b.writeln('  ${field.label} (${field.entries.length})');
      for (final item in field.entries) {
        final date = OmniData.entryDate(item);
        final time = _entryTime(item);
        final stamp = [date, time].where((s) => s.isNotEmpty).join(' ');
        b.writeln('    ${stamp.padRight(18)} ${entryDetails(item, t: t)}');
      }
      b.writeln();
    }
  }
  b.writeln('-' * 64);
  b.writeln(meta['confidential']);
  return b.toString();
}

String buildClinicalCsv(ClinicalReportInput input, {Set<String>? groupIds}) {
  final t = input.t;
  final sections = buildReportSections(t, input.data, groupIds: groupIds);
  String cell(dynamic v) {
    final s = _fmt(v).replaceAll(RegExp(r'\r?\n'), ' ');
    final safe = RegExp(r'^[=+\-@\t\r]').hasMatch(s) ? "'$s" : s;
    return '"${safe.replaceAll('"', '""')}"';
  }

  final b = StringBuffer();
  for (final section in sections) {
    for (final field in section.fields) {
      final keys = <String>[];
      for (final item in field.entries) {
        for (final k in item.keys) {
          if (const {'id', 'updatedAt', 'timestamp', 'createdAt', 'deletedAt'}.contains(k)) continue;
          if (!keys.contains(k)) keys.add(k);
        }
      }
      final cols = ['date', 'time', ...keys];
      b.writeln(cell('${section.label} - ${field.label}'));
      b.writeln(cols.map(cell).join(','));
      for (final item in field.entries) {
        b.writeln(cols.map((c) {
          if (c == 'date') return cell(OmniData.entryDate(item));
          if (c == 'time') return cell(_entryTime(item));
          return cell(item[c]);
        }).join(','));
      }
      b.writeln();
    }
  }
  return b.toString();
}

String buildClinicalHtml(ClinicalReportInput input, {Set<String>? groupIds}) {
  final t = input.t;
  final meta = _meta(t, input);
  final sections = buildReportSections(t, input.data, groupIds: groupIds);
  final summary = reportSummaryRows(t, input.data);
  String esc(dynamic v) => _fmt(v)
      .replaceAll('&', '&amp;')
      .replaceAll('<', '&lt;')
      .replaceAll('>', '&gt;')
      .replaceAll('"', '&quot;')
      .replaceAll("'", '&#39;');
  final b = StringBuffer()
    ..writeln('<!DOCTYPE html><html><head><meta charset="utf-8"><title>${esc(meta['title'])}</title>')
    ..writeln('<style>')
    ..writeln('body{font-family:Arial,Helvetica,sans-serif;color:#20262E;font-size:12px;line-height:1.5;margin:28px}')
    ..writeln('h1{color:#1F9D78;font-size:22px;margin:0 0 4px;letter-spacing:.3px}')
    ..writeln('.sub{color:#667085;font-size:11px;margin-bottom:18px}')
    ..writeln('.meta{width:100%;border-collapse:collapse;margin-bottom:22px}')
    ..writeln('.meta td{padding:7px 10px;border:1px solid #DCE3E8}')
    ..writeln('.meta td:first-child{background:#F2F6F8;font-weight:bold;width:28%}')
    ..writeln('h2{color:#1F9D78;font-size:16px;border-bottom:2px solid #1F9D78;padding-bottom:4px;margin-top:24px}')
    ..writeln('h3{font-size:13px;margin:16px 0 6px;color:#20262E}')
    ..writeln('table.data{width:100%;border-collapse:collapse;margin-bottom:12px}')
    ..writeln('table.data th{background:#1F9D78;color:#fff;text-align:left;padding:7px 9px;border:1px solid #1F9D78;font-size:11px}')
    ..writeln('table.data td{padding:6px 9px;border:1px solid #DCE3E8;vertical-align:top;font-size:11px}')
    ..writeln('table.data tr:nth-child(even) td{background:#F7FAFC}')
    ..writeln('.note{margin-top:22px;padding:10px 12px;background:#F2F6F8;border-left:3px solid #1F9D78;color:#667085;font-size:10.5px}')
    ..writeln('</style></head><body>')
    ..writeln('<h1>${esc(meta['title'])}</h1><div class="sub">Omni Life Balance</div>')
    ..writeln('<table class="meta">')
    ..writeln('<tr><td>${esc(meta['patient'])}</td><td>${esc(meta['user'])}</td></tr>')
    ..writeln('<tr><td>${esc(meta['generated'])}</td><td>${esc(meta['generatedAt'])}</td></tr>')
    ..writeln('<tr><td>${esc(meta['periodLabel'])}</td><td>${esc(meta['period'])}</td></tr>')
    ..writeln('</table>')
    ..writeln('<h2>${esc(meta['summary'])}</h2>');
  if (summary.isEmpty) {
    b.writeln('<p>${esc(meta['noEntries'])}</p>');
  } else {
    b
      ..writeln('<table class="data"><tr><th>${esc(meta['system'])}</th><th>${esc(meta['biomarker'])}</th><th>${esc(meta['reading'])}</th><th>${esc(meta['benchmark'])}</th></tr>');
    for (final row in summary) {
      b.writeln('<tr>${row.map((c) => '<td>${esc(c)}</td>').join()}</tr>');
    }
    b.writeln('</table>');
  }
  if (sections.isEmpty) b.writeln('<p>${esc(meta['noEntries'])}</p>');
  for (final section in sections) {
    b.writeln('<h2>${esc(section.label)}</h2>');
    for (final field in section.fields) {
      b
        ..writeln('<h3>${esc(field.label)} (${field.entries.length})</h3>')
        ..writeln('<table class="data"><tr><th>${esc(meta['date'])}</th><th>${esc(meta['time'])}</th><th>${esc(meta['details'])}</th></tr>');
      for (final item in field.entries) {
        b.writeln('<tr><td>${esc(OmniData.entryDate(item))}</td><td>${esc(_entryTime(item))}</td><td>${esc(entryDetails(item, t: t))}</td></tr>');
      }
      b.writeln('</table>');
    }
  }
  b
    ..writeln('<div class="note">${esc(meta['confidential'])}</div>')
    ..writeln('</body></html>');
  return b.toString();
}

Future<pw.Font?> _assetFont(String path) async {
  try {
    final data = await rootBundle.load(path);
    return pw.Font.ttf(data);
  } catch (_) {
    return null;
  }
}

Future<pw.ThemeData?> buildReportPdfTheme(String corpus) async {
  final latin = await _assetFont('assets/fonts/NotoSans-Regular.ttf');
  final latinBold = await _assetFont('assets/fonts/NotoSans-Bold.ttf');
  final needsArabic = RegExp(r'[\u0600-\u06FF\u0750-\u077F\uFB50-\uFDFF\uFE70-\uFEFF]').hasMatch(corpus);
  final needsHangul = RegExp(r'[\uAC00-\uD7AF\u1100-\u11FF\u3130-\u318F]').hasMatch(corpus);
  final needsKana = RegExp(r'[\u3040-\u30FF]').hasMatch(corpus);
  final needsHan = RegExp(r'[\u3400-\u4DBF\u4E00-\u9FFF]').hasMatch(corpus);
  pw.Font? arabic;
  pw.Font? arabicBold;
  if (needsArabic) {
    arabic = await _assetFont('assets/fonts/NotoSansArabic-Regular.ttf');
    arabicBold = await _assetFont('assets/fonts/NotoSansArabic-Bold.ttf');
  }
  // Bundled CJK fonts: Droid Sans Fallback covers Chinese Han and Japanese
  // kana; NanumGothic covers Korean Hangul. No network download is needed.
  pw.Font? cjk;
  pw.Font? korean;
  pw.Font? koreanBold;
  if (needsKana || needsHan || needsHangul) {
    cjk = await _assetFont('assets/fonts/DroidSansFallbackFull.ttf');
  }
  if (needsHangul) {
    korean = await _assetFont('assets/fonts/NanumGothic-Regular.ttf');
    koreanBold = await _assetFont('assets/fonts/NanumGothic-Bold.ttf');
  }
  final fallback = <pw.Font>[
    if (latin != null) latin,
    if (latinBold != null) latinBold,
    if (arabic != null) arabic,
    if (arabicBold != null) arabicBold,
    if (cjk != null) cjk,
    if (korean != null) korean,
    if (koreanBold != null) koreanBold,
  ];
  if (needsHangul && korean != null) {
    return pw.ThemeData.withFont(
      base: korean,
      bold: koreanBold ?? korean,
      italic: korean,
      boldItalic: koreanBold ?? korean,
      fontFallback: fallback,
    );
  }
  if ((needsKana || needsHan) && cjk != null) {
    return pw.ThemeData.withFont(
      base: cjk,
      bold: cjk,
      italic: cjk,
      boldItalic: cjk,
      fontFallback: fallback,
    );
  }
  if (needsArabic && arabic != null) {
    return pw.ThemeData.withFont(
      base: arabic,
      bold: arabicBold ?? arabic,
      italic: arabic,
      boldItalic: arabicBold ?? arabic,
      fontFallback: fallback,
    );
  }
  if (latin != null) {
    return pw.ThemeData.withFont(
      base: latin,
      bold: latinBold ?? latin,
      italic: latin,
      boldItalic: latinBold ?? latin,
      fontFallback: fallback,
    );
  }
  return null;
}

/// Converts logical text to a shaped, visual-order string for PDF drawing.
/// The bidi package also maps Arabic/Persian letters to their presentation
/// forms, so connected letters print correctly without font GSUB support.
String pdfBidiText(String input) {
  if (input.isEmpty) return input;
  try {
    final normalized = input.replaceAll('\r\n', '\n').replaceAll('\r', '\n');
    final buffer = StringBuffer();
    for (final p in bidi.BidiString.fromLogical(normalized).paragraphs) {
      final hasNewline = p.separator == 10;
      final end = hasNewline ? p.bidiText.length - 1 : p.bidiText.length;
      buffer.write(String.fromCharCodes(p.bidiText, 0, end < 0 ? 0 : end));
      if (hasNewline) buffer.write('\n');
    }
    return buffer.toString();
  } catch (_) {
    return input;
  }
}

Future<Uint8List> buildClinicalPdf(ClinicalReportInput input, {Set<String>? groupIds}) async {
  final t = input.t;
  final rtl = input.rtl;
  final meta = _meta(t, input);
  final sections = buildReportSections(t, input.data, groupIds: groupIds);
  final summary = reportSummaryRows(t, input.data);
  final brand = PdfColor.fromHex('#1F9D78');
  final ink = PdfColor.fromHex('#20262E');
  final muted = PdfColor.fromHex('#667085');
  final line = PdfColor.fromHex('#DCE3E8');
  final soft = PdfColor.fromHex('#F2F6F8');
  final white = PdfColors.white;
  final corpus = StringBuffer()
    ..writeln(meta.values.join(' '))
    ..writeln(summary.expand((row) => row).join(' '));
  for (final section in sections) {
    corpus.writeln(section.label);
    for (final field in section.fields) {
      corpus.write('${field.label} ');
      for (final item in field.entries) {
        corpus.writeln('${OmniData.entryDate(item)} ${entryDetails(item, t: t)}');
      }
    }
  }
  final baseTheme = await buildReportPdfTheme(corpus.toString()) ?? pw.ThemeData.base();
  final theme = rtl ? baseTheme.copyWith(textAlign: pw.TextAlign.right) : baseTheme;
  String tx(String? value) => pdfBidiText(value ?? '');

  final doc = pw.Document(
    title: tx(meta['title']),
    author: 'Omni Life Balance',
    creator: 'Omni',
    theme: theme,
  );
  final base = pw.TextStyle(fontSize: 9, color: ink, lineSpacing: 1.2);
  final small = pw.TextStyle(fontSize: 8, color: muted);

  pw.Widget band(String title, String subtitle) => pw.Container(
        width: double.infinity,
        padding: const pw.EdgeInsets.fromLTRB(16, 14, 16, 14),
        decoration: pw.BoxDecoration(color: brand, borderRadius: pw.BorderRadius.circular(8)),
        child: pw.Column(crossAxisAlignment: rtl ? pw.CrossAxisAlignment.end : pw.CrossAxisAlignment.start, children: [
          pw.Text(tx(title), style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold, color: white, letterSpacing: 0.4)),
          pw.SizedBox(height: 3),
          pw.Text(tx(subtitle), style: pw.TextStyle(fontSize: 9, color: white)),
        ]),
      );

  pw.Widget infoRow(String label, String value) {
    final labelWidget = pw.Expanded(
      flex: 2,
      child: pw.Text(tx(label), style: pw.TextStyle(fontSize: 8.5, fontWeight: pw.FontWeight.bold, color: muted)),
    );
    final valueWidget = pw.Expanded(flex: 5, child: pw.Text(tx(value), style: base));
    return pw.Container(
      padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: pw.BoxDecoration(color: soft, borderRadius: pw.BorderRadius.circular(4)),
      child: pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: rtl ? [valueWidget, labelWidget] : [labelWidget, valueWidget],
      ),
    );
  }

  pw.Widget sectionTitle(String title) => pw.Container(
        margin: const pw.EdgeInsets.only(top: 14, bottom: 6),
        padding: const pw.EdgeInsets.only(bottom: 3),
        decoration: pw.BoxDecoration(border: pw.Border(bottom: pw.BorderSide(color: brand, width: 1.5))),
        child: pw.Text(tx(title), style: pw.TextStyle(fontSize: 12.5, fontWeight: pw.FontWeight.bold, color: brand)),
      );

  pw.Table table(List<String> headers, List<List<dynamic>> rows, {List<String>? widths}) {
    final useHeaders = (rtl ? headers.reversed : headers).map((h) => tx(h)).toList();
    final useRows = rows.map((row) {
      final cells = rtl ? row.reversed : row;
      return cells.map((c) => tx('$c')).toList();
    }).toList();
    final useWidths = rtl && widths != null ? widths.reversed.toList() : widths;
    return pw.TableHelper.fromTextArray(
      headers: useHeaders,
      data: useRows,
      headerStyle: pw.TextStyle(fontSize: 8.5, fontWeight: pw.FontWeight.bold, color: white),
      headerDecoration: pw.BoxDecoration(color: brand),
      headerPadding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 5),
      cellStyle: base,
      cellAlignment: rtl ? pw.Alignment.topRight : pw.Alignment.topLeft,
      headerAlignment: rtl ? pw.Alignment.centerRight : pw.Alignment.center,
      oddRowDecoration: pw.BoxDecoration(color: soft),
      cellPadding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 4),
      border: pw.TableBorder.all(color: line, width: 0.5),
      columnWidths: useWidths == null
          ? null
          : {
              for (var i = 0; i < useWidths.length; i++)
                i: pw.FlexColumnWidth(double.parse(useWidths[i])),
            },
    );
  }

  doc.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.fromLTRB(28, 28, 28, 34),
      header: (ctx) {
        if (ctx.pageNumber == 1) return pw.SizedBox();
        return pw.Container(
          margin: const pw.EdgeInsets.only(bottom: 8),
          padding: const pw.EdgeInsets.only(bottom: 4),
          decoration: pw.BoxDecoration(border: pw.Border(bottom: pw.BorderSide(color: line, width: 0.5))),
          child: pw.Row(mainAxisAlignment: pw.MainAxisAlignment.spaceBetween, children: [
            pw.Text(tx(meta['title']), style: pw.TextStyle(fontSize: 8, color: brand, fontWeight: pw.FontWeight.bold)),
            pw.Text(tx(meta['user']), style: small),
          ]),
        );
      },
      footer: (ctx) => pw.Container(
        margin: const pw.EdgeInsets.only(top: 8),
        padding: const pw.EdgeInsets.only(top: 4),
        decoration: pw.BoxDecoration(border: pw.Border(top: pw.BorderSide(color: line, width: 0.5))),
        child: pw.Row(mainAxisAlignment: pw.MainAxisAlignment.spaceBetween, children: [
          pw.Text('Omni Life Balance', style: small),
          pw.Text('${ctx.pageNumber} / ${ctx.pagesCount}', style: small),
        ]),
      ),
      build: (ctx) => [
        band(meta['title']!, 'Omni Life Balance - Clinical Summary'),
        pw.SizedBox(height: 12),
        infoRow(meta['patient']!, meta['user']!),
        pw.SizedBox(height: 4),
        infoRow(meta['generated']!, meta['generatedAt']!),
        pw.SizedBox(height: 4),
        infoRow(meta['periodLabel']!, meta['period']!),
        sectionTitle(meta['summary']!),
        if (summary.isEmpty)
          pw.Text(tx(meta['noEntries']), style: small)
        else
          table([meta['system']!, meta['biomarker']!, meta['reading']!, meta['benchmark']!], summary, widths: ['1.1', '1.1', '1.6', '1.2']),
        if (sections.isEmpty) ...[
          pw.SizedBox(height: 12),
          pw.Text(tx(meta['noEntries']), style: small),
        ],
        for (final section in sections) ...[
          sectionTitle(section.label),
          for (final field in section.fields) ...[
            pw.Padding(
              padding: const pw.EdgeInsets.only(top: 8, bottom: 4),
              child: pw.Text(tx('${field.label} (${field.entries.length})'), style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold, color: ink)),
            ),
            table(
              [meta['date']!, meta['time']!, meta['details']!],
              [
                for (final item in field.entries)
                  [OmniData.entryDate(item), _entryTime(item), entryDetails(item, t: t)],
              ],
              widths: ['1.0', '0.7', '4.6'],
            ),
          ],
        ],
        pw.SizedBox(height: 16),
        pw.Container(
          width: double.infinity,
          padding: const pw.EdgeInsets.all(9),
          decoration: pw.BoxDecoration(color: soft, border: pw.Border(left: pw.BorderSide(color: brand, width: 2.5))),
          child: pw.Text(tx(meta['confidential']), style: small),
        ),
      ],
    ),
  );
  return doc.save();
}

// ── OOXML helpers (.docx and .xlsx open directly in Google Docs / Google Sheets) ──

String _xmlEsc(dynamic value) {
  final raw = _fmt(value).replaceAll(RegExp(r'[\x00-\x08\x0B\x0C\x0E-\x1F]'), '');
  return raw
      .replaceAll('&', '&amp;')
      .replaceAll('<', '&lt;')
      .replaceAll('>', '&gt;')
      .replaceAll('"', '&quot;')
      .replaceAll("'", '&apos;');
}

Uint8List _zipFiles(Map<String, String> files) {
  final archive = Archive();
  files.forEach((name, content) {
    archive.add(ArchiveFile.bytes(name, utf8.encode(content)));
  });
  return ZipEncoder().encodeBytes(archive);
}

String _docxRun(String text, {bool bold = false, String color = '20262E', int size = 20}) =>
    '<w:r><w:rPr>${bold ? '<w:b/>' : ''}<w:color w:val="$color"/><w:sz w:val="$size"/><w:szCs w:val="$size"/></w:rPr>'
    '<w:t xml:space="preserve">${_xmlEsc(text)}</w:t></w:r>';

String _docxPara(
  String text, {
  bool bold = false,
  String color = '20262E',
  int size = 20,
  int after = 80,
  int before = 0,
}) =>
    '<w:p><w:pPr><w:spacing w:before="$before" w:after="$after"/></w:pPr>'
    '${_docxRun(text, bold: bold, color: color, size: size)}</w:p>';

String _docxTable(List<String> headers, List<List<String>> rows, List<int> gridCols) {
  final total = gridCols.fold<int>(0, (a, b) => a + b);
  final b = StringBuffer()
    ..write('<w:tbl><w:tblPr><w:tblW w:w="5000" w:type="pct"/>')
    ..write('<w:tblBorders>'
        '<w:top w:val="single" w:sz="4" w:space="0" w:color="DCE3E8"/>'
        '<w:left w:val="single" w:sz="4" w:space="0" w:color="DCE3E8"/>'
        '<w:bottom w:val="single" w:sz="4" w:space="0" w:color="DCE3E8"/>'
        '<w:right w:val="single" w:sz="4" w:space="0" w:color="DCE3E8"/>'
        '<w:insideH w:val="single" w:sz="4" w:space="0" w:color="DCE3E8"/>'
        '<w:insideV w:val="single" w:sz="4" w:space="0" w:color="DCE3E8"/>'
        '</w:tblBorders></w:tblPr><w:tblGrid>');
  for (final w in gridCols) {
    b.write('<w:gridCol w:w="$w"/>');
  }
  b.write('</w:tblGrid>');
  void row(List<String> cells, {bool header = false, String? fill}) {
    b.write('<w:tr>');
    for (var i = 0; i < cells.length; i++) {
      final width = i < gridCols.length ? (gridCols[i] * 9638 / total).round() : 2000;
      final shade = header ? '1F9D78' : fill;
      b.write('<w:tc><w:tcPr><w:tcW w:w="$width" w:type="dxa"/>');
      if (shade != null) b.write('<w:shd w:val="clear" w:color="auto" w:fill="$shade"/>');
      b.write('<w:vAlign w:val="top"/></w:tcPr>');
      b.write('<w:p><w:pPr><w:spacing w:before="30" w:after="30"/></w:pPr>'
          '${_docxRun(cells[i], bold: header, color: header ? 'FFFFFF' : '20262E', size: header ? 17 : 18)}</w:p></w:tc>');
    }
    b.write('</w:tr>');
  }

  row(headers, header: true);
  for (var r = 0; r < rows.length; r++) {
    row(rows[r], fill: r.isOdd ? 'F2F6F8' : null);
  }
  b.write('</w:tbl>');
  return b.toString();
}

Uint8List buildClinicalDocx(ClinicalReportInput input, {Set<String>? groupIds}) {
  final t = input.t;
  final meta = _meta(t, input);
  final sections = buildReportSections(t, input.data, groupIds: groupIds);
  final summary = reportSummaryRows(t, input.data);
  final body = StringBuffer()
    ..write(_docxPara(meta['title']!, bold: true, color: '1F9D78', size: 36, after: 40))
    ..write(_docxPara('Omni Life Balance - Clinical Summary', color: '667085', size: 17, after: 180))
    ..write(_docxTable(
      [meta['patient']!, meta['generated']!, meta['periodLabel']!],
      [
        [meta['user']!, meta['generatedAt']!, meta['period']!],
      ],
      [2600, 3500, 3538],
    ))
    ..write(_docxPara(meta['summary']!, bold: true, color: '1F9D78', size: 26, before: 220, after: 80));
  if (summary.isEmpty) {
    body.write(_docxPara(meta['noEntries']!, color: '667085', size: 18));
  } else {
    body.write(_docxTable(
      [meta['system']!, meta['biomarker']!, meta['reading']!, meta['benchmark']!],
      summary,
      [1900, 2100, 3100, 2538],
    ));
  }
  if (sections.isEmpty) {
    body.write(_docxPara(meta['noEntries']!, color: '667085', size: 18, before: 180));
  }
  for (final section in sections) {
    body.write(_docxPara(section.label, bold: true, color: '1F9D78', size: 26, before: 260, after: 80));
    for (final field in section.fields) {
      body
        ..write(_docxPara('${field.label} (${field.entries.length})', bold: true, size: 20, before: 120, after: 50))
        ..write(_docxTable(
          [meta['date']!, meta['time']!, meta['details']!],
          [
            for (final item in field.entries)
                            [OmniData.entryDate(item), _entryTime(item), entryDetails(item, t: t)],
            ],
            [1500, 1200, 6938],
        ));
    }
  }
  body
    ..write(_docxPara(meta['confidential']!, color: '667085', size: 16, before: 260, after: 0));

  final document = '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
      '<w:document xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main">'
      '<w:body>$body'
      '<w:sectPr><w:pgSz w:w="11906" w:h="16838"/>'
      '<w:pgMar w:top="1134" w:right="1134" w:bottom="1134" w:left="1134" w:header="720" w:footer="720" w:gutter="0"/>'
      '</w:sectPr></w:body></w:document>';

  const contentTypes = '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
      '<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">'
      '<Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>'
      '<Default Extension="xml" ContentType="application/xml"/>'
      '<Override PartName="/word/document.xml" ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.document.main+xml"/>'
      '<Override PartName="/word/styles.xml" ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.styles+xml"/>'
      '</Types>';
  const rels = '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
      '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
      '<Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="word/document.xml"/>'
      '</Relationships>';
  const docRels = '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
      '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
      '<Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/styles" Target="styles.xml"/>'
      '</Relationships>';
  const styles = '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
      '<w:styles xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main">'
      '<w:docDefaults><w:rPrDefault><w:rPr><w:rFonts w:ascii="Calibri" w:hAnsi="Calibri" w:cs="Calibri"/>'
      '<w:sz w:val="20"/><w:szCs w:val="20"/></w:rPr></w:rPrDefault>'
      '<w:pPrDefault><w:pPr><w:spacing w:after="80" w:line="259" w:lineRule="auto"/></w:pPr></w:pPrDefault></w:docDefaults>'
      '</w:styles>';

  return _zipFiles({
    '[Content_Types].xml': contentTypes,
    '_rels/.rels': rels,
    'word/document.xml': document,
    'word/_rels/document.xml.rels': docRels,
    'word/styles.xml': styles,
  });
}

String _xlsxCol(int index) {
  var i = index + 1;
  var out = '';
  while (i > 0) {
    final rem = (i - 1) % 26;
    out = String.fromCharCode(65 + rem) + out;
    i = (i - 1) ~/ 26;
  }
  return out;
}

String _xlsxCell(int col, int row, dynamic value, {int style = 0}) {
  final ref = '${_xlsxCol(col)}$row';
  if (value is num && style == 0) {
    return '<c r="$ref" s="$style"><v>$value</v></c>';
  }
  if (value is bool && style == 0) {
    return '<c r="$ref" t="b" s="$style"><v>${value ? 1 : 0}</v></c>';
  }
  return '<c r="$ref" t="inlineStr" s="$style"><is><t xml:space="preserve">${_xmlEsc(value ?? '')}</t></is></c>';
}

String _xlsxSheet(List<List<dynamic>> rows, {List<int>? styles, bool freezeHeaderRow = false}) {
  final b = StringBuffer()
    ..write('<?xml version="1.0" encoding="UTF-8" standalone="yes"?>')
    ..write('<worksheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">');
  if (freezeHeaderRow) {
    b.write('<sheetViews><sheetView workbookViewId="0"><pane ySplit="1" topLeftCell="A2" activePane="bottomLeft" state="frozen"/></sheetView></sheetViews>');
  } else {
    b.write('<sheetViews><sheetView workbookViewId="0"/></sheetViews>');
  }
  b.write('<sheetFormatPr defaultRowHeight="16"/><cols><col min="1" max="1" width="16" customWidth="1"/>'
      '<col min="2" max="2" width="12" customWidth="1"/><col min="3" max="8" width="24" customWidth="1"/></cols><sheetData>');
  for (var r = 0; r < rows.length; r++) {
    b.write('<row r="${r + 1}">');
    for (var c = 0; c < rows[r].length; c++) {
      final style = styles != null && r < styles.length ? styles[r] : 0;
      b.write(_xlsxCell(c, r + 1, rows[r][c], style: style));
    }
    b.write('</row>');
  }
  b.write('</sheetData></worksheet>');
  return b.toString();
}

String _safeSheetName(String raw, Set<String> used) {
  var name = raw.replaceAll(RegExp(r'[\[\]:*?/\\]'), ' ').trim();
  if (name.isEmpty) name = 'Sheet';
  if (name.length > 31) name = name.substring(0, 31);
  var candidate = name;
  var i = 2;
  while (used.contains(candidate.toLowerCase())) {
    final suffix = ' $i';
    candidate = '${name.substring(0, (31 - suffix.length).clamp(1, 31).toInt()).trim()}$suffix';
    i++;
  }
  used.add(candidate.toLowerCase());
  return candidate;
}

Uint8List buildClinicalXlsx(ClinicalReportInput input, {Set<String>? groupIds}) {
  final t = input.t;
  final meta = _meta(t, input);
  final sections = buildReportSections(t, input.data, groupIds: groupIds);
  final summary = reportSummaryRows(t, input.data);
  final usedNames = <String>{};
  final sheets = <String>[];
  final sheetXml = <String>[];

  final summaryRows = <List<dynamic>>[
    [meta['title'], '', '', ''],
    [meta['patient'], meta['user'], '', ''],
    [meta['generated'], meta['generatedAt'], '', ''],
    [meta['periodLabel'], meta['period'], '', ''],
    [],
    [meta['summary'], '', '', ''],
    [meta['system'], meta['biomarker'], meta['reading'], meta['benchmark']],
  ];
  if (summary.isEmpty) {
    summaryRows.add([meta['noEntries']]);
  } else {
    summaryRows.addAll(summary);
  }
  summaryRows.add([]);
  summaryRows.add([meta['confidential']]);
  final summaryStyles = List<int>.filled(summaryRows.length, 0);
  summaryStyles[0] = 2;
  summaryStyles[5] = 3;
  summaryStyles[6] = 1;
  final summaryName = _safeSheetName('Summary', usedNames);
  sheets.add(summaryName);
  sheetXml.add(_xlsxSheet(summaryRows, styles: summaryStyles));

  for (final section in sections) {
    for (final field in section.fields) {
      final keys = <String>[];
      for (final item in field.entries) {
        for (final k in item.keys) {
          if (const {'id', 'updatedAt', 'timestamp', 'createdAt', 'deletedAt', 'date', 'time'}.contains(k)) continue;
          if (!keys.contains(k)) keys.add(k);
        }
      }
      final rows = <List<dynamic>>[
        [meta['date'], meta['time'], ...keys],
      ];
      for (final item in field.entries) {
        rows.add([OmniData.entryDate(item), _entryTime(item), ...keys.map((k) => item[k])]);
      }
      final styles = List<int>.filled(rows.length, 0);
      styles[0] = 1;
      final name = _safeSheetName('${section.label} - ${field.label}', usedNames);
      sheets.add(name);
      sheetXml.add(_xlsxSheet(rows, styles: styles, freezeHeaderRow: true));
    }
  }

  final contentTypes = StringBuffer()
    ..write('<?xml version="1.0" encoding="UTF-8" standalone="yes"?>')
    ..write('<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">')
    ..write('<Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>')
    ..write('<Default Extension="xml" ContentType="application/xml"/>')
    ..write('<Override PartName="/xl/workbook.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.sheet.main+xml"/>')
    ..write('<Override PartName="/xl/styles.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.styles+xml"/>');
  for (var i = 0; i < sheets.length; i++) {
    contentTypes.write('<Override PartName="/xl/worksheets/sheet${i + 1}.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml"/>');
  }
  contentTypes.write('</Types>');

  final workbook = StringBuffer()
    ..write('<?xml version="1.0" encoding="UTF-8" standalone="yes"?>')
    ..write('<workbook xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main" xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships">')
    ..write('<sheets>');
  for (var i = 0; i < sheets.length; i++) {
    workbook.write('<sheet name="${_xmlEsc(sheets[i])}" sheetId="${i + 1}" r:id="rId${i + 1}"/>');
  }
  workbook.write('</sheets></workbook>');

  final wbRels = StringBuffer()
    ..write('<?xml version="1.0" encoding="UTF-8" standalone="yes"?>')
    ..write('<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">');
  for (var i = 0; i < sheets.length; i++) {
    wbRels.write('<Relationship Id="rId${i + 1}" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/worksheet" Target="worksheets/sheet${i + 1}.xml"/>');
  }
  wbRels.write('<Relationship Id="rId${sheets.length + 1}" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/styles" Target="styles.xml"/>');
  wbRels.write('</Relationships>');

  const rootRels = '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
      '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
      '<Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="xl/workbook.xml"/>'
      '</Relationships>';

  const styles = '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
      '<styleSheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">'
      '<fonts count="5">'
      '<font><sz val="11"/><color rgb="FF20262E"/><name val="Calibri"/></font>'
      '<font><b/><sz val="11"/><color rgb="FFFFFFFF"/><name val="Calibri"/></font>'
      '<font><b/><sz val="16"/><color rgb="FF1F9D78"/><name val="Calibri"/></font>'
      '<font><b/><sz val="12"/><color rgb="FF1F9D78"/><name val="Calibri"/></font>'
      '<font><b/><sz val="11"/><color rgb="FF20262E"/><name val="Calibri"/></font>'
      '</fonts>'
      '<fills count="4">'
      '<fill><patternFill patternType="none"/></fill>'
      '<fill><patternFill patternType="gray125"/></fill>'
      '<fill><patternFill patternType="solid"><fgColor rgb="FF1F9D78"/><bgColor indexed="64"/></patternFill></fill>'
      '<fill><patternFill patternType="solid"><fgColor rgb="FFF2F6F8"/><bgColor indexed="64"/></patternFill></fill>'
      '</fills>'
      '<borders count="2">'
      '<border><left/><right/><top/><bottom/><diagonal/></border>'
      '<border><left style="thin"><color rgb="FFDCE3E8"/></left><right style="thin"><color rgb="FFDCE3E8"/></right>'
      '<top style="thin"><color rgb="FFDCE3E8"/></top><bottom style="thin"><color rgb="FFDCE3E8"/></bottom><diagonal/></border>'
      '</borders>'
      '<cellStyleXfs count="1"><xf numFmtId="0" fontId="0" fillId="0" borderId="0"/></cellStyleXfs>'
      '<cellXfs count="6">'
      '<xf numFmtId="0" fontId="0" fillId="0" borderId="1" xfId="0" applyAlignment="1"><alignment vertical="top" wrapText="1"/></xf>'
      '<xf numFmtId="0" fontId="1" fillId="2" borderId="1" xfId="0" applyFont="1" applyFill="1" applyAlignment="1"><alignment vertical="center" wrapText="1"/></xf>'
      '<xf numFmtId="0" fontId="2" fillId="0" borderId="0" xfId="0" applyFont="1"/>'
      '<xf numFmtId="0" fontId="3" fillId="0" borderId="0" xfId="0" applyFont="1"/>'
      '<xf numFmtId="0" fontId="4" fillId="3" borderId="1" xfId="0" applyFont="1" applyFill="1" applyAlignment="1"><alignment vertical="top" wrapText="1"/></xf>'
      '<xf numFmtId="0" fontId="0" fillId="3" borderId="1" xfId="0" applyFill="1" applyAlignment="1"><alignment vertical="top" wrapText="1"/></xf>'
      '</cellXfs>'
      '<cellStyles count="1"><cellStyle name="Normal" xfId="0" builtinId="0"/></cellStyles>'
      '</styleSheet>';

  final files = <String, String>{
    '[Content_Types].xml': contentTypes.toString(),
    '_rels/.rels': rootRels,
    'xl/workbook.xml': workbook.toString(),
    'xl/_rels/workbook.xml.rels': wbRels.toString(),
    'xl/styles.xml': styles,
  };
  for (var i = 0; i < sheetXml.length; i++) {
    files['xl/worksheets/sheet${i + 1}.xml'] = sheetXml[i];
  }
  return _zipFiles(files);
}
