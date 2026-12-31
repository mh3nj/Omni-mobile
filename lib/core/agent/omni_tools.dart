import 'dart:convert';
import 'dart:typed_data';

import '../services/clinical_report.dart';
import '../services/data_portability.dart';
import '../storage/local_store.dart';
import '../storage/omni_data.dart';
import '../../features/quick_log/quick_log_commands.dart';
import 'file_saver.dart';

/// Thrown when a tool cannot complete its request.
class OmniToolException implements Exception {
  final String message;
  const OmniToolException(this.message);
  @override
  String toString() => message;
}

/// One callable Omni action. Used by AI tool calling, the CLI console, and MCP.
class OmniTool {
  final String name;
  final String description;
  final Map<String, dynamic> parameters;
  final Future<Map<String, dynamic>> Function(Map<String, dynamic> args) run;

  const OmniTool({
    required this.name,
    required this.description,
    required this.parameters,
    required this.run,
  });

  Map<String, dynamic> toOpenAi() => {
        'type': 'function',
        'function': {
          'name': name,
          'description': description,
          'parameters': parameters,
        },
      };

  Map<String, dynamic> toAnthropic() => {
        'name': name,
        'description': description,
        'input_schema': parameters,
      };

  Map<String, dynamic> toGemini() => {
        'name': name,
        'description': description,
        'parameters': parameters,
      };

  Map<String, dynamic> toMcp() => {
        'name': name,
        'description': description,
        'inputSchema': parameters,
      };
}

const Map<String, String> _defaultLabels = {
  'glucose.title': 'Glucose',
  'blood_pressure.title': 'Blood Pressure',
  'water.title': 'Water',
  'food.title': 'Food',
  'sleep.title': 'Sleep',
  'activity.title': 'Activity',
  'weight.title': 'Weight',
  'habits.title': 'Habits',
  'dental.title': 'Dental',
  'vision.title': 'Vision',
  'hearing.title': 'Hearing',
  'skin.title': 'Skin',
  'reproductive.title': 'Reproductive Health',
  'organs.bladder': 'Bladder',
  'nails.title': 'Nails',
  'liver.title': 'Liver',
  'intestines.title': 'Intestines',
  'organs.lungs': 'Lungs',
  'organs.spleen': 'Spleen',
  'organs.gallbladder': 'Gallbladder',
  'small_intestine.title': 'Small Intestine',
  'large_intestine.title': 'Large Intestine',
  'pill.title': 'Pills',
  'lab.title': 'Lab Results',
  'doctor.title': 'Doctor Appointments',
  'insulin.title': 'Insulin Sites',
  'foot.title': 'Foot Diary',
  'hair.title': 'Hair',
  'hand.title': 'Hand Therapy',
  'stress.title': 'Stress',
  'barber.title': 'Barbershop',
  'caffeine.title': 'Caffeine',
  'salt_sugar.title': 'Salt & Sugar',
  'hygiene.title': 'Hygiene',
  'forgetfulness.title': 'Forgetfulness',
  'growth.title': 'Growth',
  'smart_tools.bone_cracking': 'Bone Cracking',
  'voice.title': 'Voice',
  'common.user': 'Omni User',
  'export_doc.title': 'OMNI CLINICAL HEALTH DOSSIER',
};

String _t(String key) =>
    _defaultLabels[key] ?? kReportFallbackLabels[key] ?? key;

String _trackerField(String raw) {
  final trimmed = raw.trim();
  if (trimmed.isEmpty) throw const OmniToolException('tracker is required');
  if (kFieldKeys.containsKey(trimmed)) return trimmed;
  for (final entry in kFieldKeys.entries) {
    if (entry.value == trimmed || entry.value == 'omni_$trimmed')
      return entry.key;
  }
  throw OmniToolException(
      'Unknown tracker "$raw". Use list_trackers to see valid names.');
}

String _storeKey(String field) => kFieldKeys[field] ?? field;

Map<String, dynamic> _asMap(dynamic value, String name) {
  if (value is Map) return Map<String, dynamic>.from(value);
  throw OmniToolException('$name must be an object');
}

int _asInt(dynamic value, int fallback) {
  if (value is int) return value;
  if (value is num) return value.round();
  return int.tryParse('${value ?? ''}') ?? fallback;
}

double _num(dynamic value) {
  if (value is num) return value.toDouble();
  return double.tryParse('${value ?? ''}') ?? 0;
}

String _isoNow() => DateTime.now().toIso8601String();

String _today() => OmniData.todayYmd(DateTime.now());

List<Map<String, dynamic>> _sorted(List<dynamic> value) {
  final list =
      value.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
  list.sort((a, b) {
    final ta = OmniData.entryTime(a)?.millisecondsSinceEpoch ?? 0;
    final tb = OmniData.entryTime(b)?.millisecondsSinceEpoch ?? 0;
    return tb.compareTo(ta);
  });
  return list;
}

Map<String, dynamic> _loadCore() {
  final raw = LocalStore.instance.getString('omni_core_v1');
  if (raw != null && raw.isNotEmpty) {
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map) {
        final core = Map<String, dynamic>.from(decoded);
        if (core['tasks'] is! List) core['tasks'] = <dynamic>[];
        if (core['notes'] is! List) core['notes'] = <dynamic>[];
        return core;
      }
    } catch (_) {}
  }
  return <String, dynamic>{
    'tasks': <dynamic>[],
    'notes': <dynamic>[],
    'version': 1
  };
}

Future<void> _saveCore(Map<String, dynamic> core) async {
  await LocalStore.instance.setString('omni_core_v1', jsonEncode(core));
}

bool _isDeleted(Map item) {
  final d = item['deletedAt'];
  return d == true || (d is String && d.isNotEmpty);
}

bool _isDone(Map item) {
  final status = (item['status'] ?? '').toString().toLowerCase();
  return item['done'] == true ||
      item['completed'] == true ||
      status == 'done' ||
      status == 'completed';
}

const String kAiFullAccessKey = 'omni_ai_full_access';

bool aiFullAccessEnabled() =>
    LocalStore.instance.getBool(kAiFullAccessKey) != false;

bool _aiReadable(Map item) =>
    aiFullAccessEnabled() || item['aiReadable'] == true;

int pendingTaskCount() {
  final core = _loadCore();
  var count = 0;
  for (final raw in core['tasks'] as List) {
    if (raw is! Map) continue;
    if (!_isDeleted(raw) && !_isDone(raw) && _aiReadable(raw)) count++;
  }
  return count;
}

Future<void> _touch() async {
  omniDataRevision.value = omniDataRevision.value + 1;
}

Future<Map<String, dynamic>> _healthSummary(Map<String, dynamic> args) async {
  final today = _today();
  final counts = <String, int>{};
  for (final field in kFieldKeys.keys) {
    final raw = LocalStore.instance.getString(_storeKey(field));
    if (raw == null || raw.isEmpty) continue;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is List && decoded.isNotEmpty) counts[field] = decoded.length;
    } catch (_) {}
  }
  final rawWater = LocalStore.instance.getList('omni_water');
  final waterToday = rawWater
      .where((e) => OmniData.entryDate(e) == today)
      .fold<double>(0, (sum, e) => sum + OmniData.waterMl(e));
  final rawCaffeine = LocalStore.instance.getList('omni_caffeine');
  final caffeineToday = rawCaffeine
      .where((e) => OmniData.entryDate(e) == today)
      .fold<double>(0, (sum, e) => sum + OmniData.caffeineMg(e));
  final sleep =
      OmniData.sortedNewest(LocalStore.instance.getList('omni_sleep'));
  final glucose =
      OmniData.sortedNewest(LocalStore.instance.getList('omni_glucose'));
  final bp = OmniData.sortedNewest(LocalStore.instance.getList('omni_bp'));
  final weight =
      OmniData.sortedNewest(LocalStore.instance.getList('omni_weight'));
  final activity =
      OmniData.sortedNewest(LocalStore.instance.getList('omni_activity'));
  final result = <String, dynamic>{
    'ok': true,
    'date': today,
    'counts': counts,
    'pending_tasks': pendingTaskCount(),
    'water_today_ml': waterToday.round(),
    'caffeine_today_mg': caffeineToday.round(),
  };
  if (sleep.isNotEmpty) {
    result['last_sleep_hours'] = OmniData.sleepHours(sleep.first);
    result['last_sleep_quality_pct'] = OmniData.sleepQualityPct(sleep.first);
  }
  if (glucose.isNotEmpty) {
    result['last_glucose_value'] = glucose.first['value'];
    result['last_glucose_unit'] = glucose.first['unit'] ?? 'mg/dL';
    result['last_glucose_mg_dl'] = OmniData.glucoseMgDl(glucose.first);
  }
  if (bp.isNotEmpty) {
    final sys = _num(bp.first['systolic'] ?? bp.first['sys']).round();
    final dia = _num(bp.first['diastolic'] ?? bp.first['dia']).round();
    result['last_bp'] = {
      'systolic': sys,
      'diastolic': dia,
      'map': dia > 0 ? ((2 * dia + sys) / 3).round() : 0
    };
  }
  if (weight.isNotEmpty)
    result['last_weight_kg'] = OmniData.weightKg(weight.first);
  if (activity.isNotEmpty)
    result['last_activity_min'] = OmniData.activityMin(activity.first);
  return result;
}

Future<Map<String, dynamic>> _listTrackers(Map<String, dynamic> args) async {
  final groupByField = <String, String>{};
  for (final group in kExportGroups) {
    for (final f in group.fields) {
      groupByField.putIfAbsent(f, () => group.id);
    }
  }
  final list = <Map<String, dynamic>>[];
  for (final field in kFieldKeys.keys) {
    list.add({
      'name': field,
      'store_key': kFieldKeys[field],
      'group': groupByField[field] ?? field,
      'label': fieldLabel(_t, field),
    });
  }
  return {'ok': true, 'count': list.length, 'trackers': list};
}

Future<Map<String, dynamic>> _queryRecords(Map<String, dynamic> args) async {
  final field = _trackerField('${args['tracker'] ?? ''}');
  final from = args['from']?.toString().trim() ?? '';
  final to = args['to']?.toString().trim() ?? '';
  final limit = _asInt(args['limit'], 50).clamp(1, 500).toInt();
  final all = _sorted(LocalStore.instance.getList(_storeKey(field)));
  final filtered = all
      .where((e) {
        if (from.isEmpty && to.isEmpty) return true;
        final d = OmniData.entryDate(e);
        if (d.isEmpty) return false;
        if (from.isNotEmpty && d.compareTo(from) < 0) return false;
        if (to.isNotEmpty && d.compareTo(to) > 0) return false;
        return true;
      })
      .take(limit)
      .toList();
  return {
    'ok': true,
    'tracker': field,
    'store_key': _storeKey(field),
    'total': all.length,
    'returned': filtered.length,
    'records': filtered,
  };
}

Future<Map<String, dynamic>> _addRecord(Map<String, dynamic> args) async {
  final field = _trackerField('${args['tracker'] ?? ''}');
  final data = _asMap(args['data'], 'data');
  final now = DateTime.now();
  final iso = _isoNow();
  final entry = Map<String, dynamic>.from(data);
  entry.putIfAbsent('id', () => '${now.microsecondsSinceEpoch}');
  final date = args['date']?.toString().trim();
  final time = args['time']?.toString().trim();
  if (date != null && date.isNotEmpty) {
    entry['date'] = date;
  } else {
    entry.putIfAbsent('date', () => OmniData.ymd(now));
  }
  if (time != null && time.isNotEmpty) {
    entry['time'] = time;
  } else {
    entry.putIfAbsent(
        'time',
        () =>
            '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}');
  }
  entry.putIfAbsent('timestamp', () => iso);
  entry.putIfAbsent('updatedAt', () => iso);
  await OmniData.appendEntry(_storeKey(field), entry);
  await _touch();
  return {
    'ok': true,
    'tracker': field,
    'store_key': _storeKey(field),
    'record': entry
  };
}

Future<Map<String, dynamic>> _quickLog(Map<String, dynamic> args) async {
  final command = '${args['command'] ?? ''}'.trim();
  if (command.isEmpty) throw const OmniToolException('command is required');
  final outcome = await executeQuickLogCommand(command, t: _t);
  if (outcome.ok) await _touch();
  return {'ok': outcome.ok, 'command': command, 'message': outcome.message};
}

Future<Map<String, dynamic>> _tasksList(Map<String, dynamic> args) async {
  final includeDone = args['include_done'] == true;
  final core = _loadCore();
  final tasks = <Map<String, dynamic>>[];
  for (final raw in core['tasks'] as List) {
    if (raw is! Map) continue;
    if (_isDeleted(raw)) continue;
    if (!_aiReadable(raw)) continue;
    if (!includeDone && _isDone(raw)) continue;
    tasks.add(Map<String, dynamic>.from(raw));
  }
  return {
    'ok': true,
    'count': tasks.length,
    'pending': pendingTaskCount(),
    'tasks': tasks
  };
}

Future<Map<String, dynamic>> _tasksAdd(Map<String, dynamic> args) async {
  final title = '${args['title'] ?? ''}'.trim();
  if (title.isEmpty) throw const OmniToolException('title is required');
  final now = DateTime.now();
  final iso = _isoNow();
  final task = <String, dynamic>{
    'id': 'task_${now.microsecondsSinceEpoch}',
    'title': title,
    'status': 'open',
    'priority': _asInt(args['priority'], 0),
    'dueAt': args['due_at'],
    'bodyMd': '${args['body_md'] ?? ''}',
    'parentNoteId': args['parent_note_id'],
    'aiReadable': args['ai_readable'] != false,
    'createdAt': iso,
    'updatedAt': iso,
    'deletedAt': null,
  };
  final core = _loadCore();
  (core['tasks'] as List).insert(0, task);
  await _saveCore(core);
  await _touch();
  return {'ok': true, 'task': task};
}

Future<Map<String, dynamic>> _tasksComplete(Map<String, dynamic> args) async {
  final id = '${args['id'] ?? ''}'.trim();
  final title = '${args['title'] ?? ''}'.trim().toLowerCase();
  if (id.isEmpty && title.isEmpty)
    throw const OmniToolException('id or title is required');
  final core = _loadCore();
  final tasks = core['tasks'] as List;
  Map<String, dynamic>? found;
  for (final raw in tasks) {
    if (raw is! Map || _isDeleted(raw) || _isDone(raw) || !_aiReadable(raw))
      continue;
    final match = id.isNotEmpty
        ? '${raw['id']}' == id
        : '${raw['title'] ?? ''}'.trim().toLowerCase() == title ||
            '${raw['title'] ?? ''}'.trim().toLowerCase().contains(title);
    if (match) {
      found = Map<String, dynamic>.from(raw);
      found['status'] = 'done';
      found['updatedAt'] = _isoNow();
      tasks[tasks.indexOf(raw)] = found;
      break;
    }
  }
  if (found == null) throw const OmniToolException('Task not found');
  await _saveCore(core);
  await _touch();
  return {'ok': true, 'task': found};
}

Future<Map<String, dynamic>> _notesList(Map<String, dynamic> args) async {
  final core = _loadCore();
  final notes = <Map<String, dynamic>>[];
  for (final raw in core['notes'] as List) {
    if (raw is! Map || _isDeleted(raw) || !_aiReadable(raw)) continue;
    notes.add(Map<String, dynamic>.from(raw));
  }
  return {'ok': true, 'count': notes.length, 'notes': notes};
}

Future<Map<String, dynamic>> _notesAdd(Map<String, dynamic> args) async {
  final title = '${args['title'] ?? ''}'.trim();
  if (title.isEmpty) throw const OmniToolException('title is required');
  final now = DateTime.now();
  final iso = _isoNow();
  final rawTags = args['tags'];
  final note = <String, dynamic>{
    'id': 'note_${now.microsecondsSinceEpoch}',
    'title': title,
    'bodyMd': '${args['body_md'] ?? ''}',
    'tags': rawTags is List ? rawTags.map((e) => '$e').toList() : <String>[],
    'aiReadable': args['ai_readable'] != false,
    'createdAt': iso,
    'updatedAt': iso,
    'deletedAt': null,
  };
  final core = _loadCore();
  (core['notes'] as List).insert(0, note);
  await _saveCore(core);
  await _touch();
  return {'ok': true, 'note': note};
}

Future<Map<String, dynamic>> _doctorReport(Map<String, dynamic> args) async {
  final format = '${args['format'] ?? 'md'}'.toLowerCase().trim();
  final from = args['from']?.toString().trim();
  final to = args['to']?.toString().trim();
  final userName = '${args['user_name'] ?? args['userName'] ?? ''}'.trim();
  final data = exportOmniData(
      from: from?.isEmpty == true ? null : from,
      to: to?.isEmpty == true ? null : to);
  final input = ClinicalReportInput(
    data: data,
    userName: userName,
    from: from?.isEmpty == true ? null : from,
    to: to?.isEmpty == true ? null : to,
    t: _t,
  );
  final stamp = '${DateTime.now().year.toString().padLeft(4, '0')}-'
      '${DateTime.now().month.toString().padLeft(2, '0')}-'
      '${DateTime.now().day.toString().padLeft(2, '0')}';
  if (format == 'md' || format == 'markdown') {
    return {
      'ok': true,
      'format': 'md',
      'filename': 'omni_dossier_$stamp.md',
      'content': buildClinicalMarkdown(input)
    };
  }
  if (format == 'txt' || format == 'text') {
    return {
      'ok': true,
      'format': 'txt',
      'filename': 'omni_dossier_$stamp.txt',
      'content': buildClinicalText(input)
    };
  }
  if (format == 'csv') {
    return {
      'ok': true,
      'format': 'csv',
      'filename': 'omni_dossier_$stamp.csv',
      'content': buildClinicalCsv(input)
    };
  }
  Uint8List? bytes;
  String? mime;
  String? filename;
  if (format == 'pdf') {
    bytes = await buildClinicalPdf(input);
    mime = 'application/pdf';
    filename = 'omni_dossier_$stamp.pdf';
  } else if (format == 'docx') {
    bytes = buildClinicalDocx(input);
    mime =
        'application/vnd.openxmlformats-officedocument.wordprocessingml.document';
    filename = 'omni_dossier_$stamp.docx';
  } else if (format == 'xlsx') {
    bytes = buildClinicalXlsx(input);
    mime = 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet';
    filename = 'omni_dossier_$stamp.xlsx';
  } else {
    throw OmniToolException(
        'Unknown format "$format". Use md, txt, csv, pdf, docx, or xlsx.');
  }
  final path = await saveReportFile(filename, bytes);
  if (path == null) {
    throw OmniToolException(
        'Could not save $filename on this platform. Use md, txt, or csv to get the content.');
  }
  return {
    'ok': true,
    'format': format,
    'filename': filename,
    'path': path,
    'bytes': bytes.length,
    'mime': mime,
  };
}

const String _kCliHelp = '''Omni CLI - control your Omni data

  help
  summary
  list
  query <tracker> [from] [to] [limit]
  add <tracker> <json>
  log <quick-log command>
  tasks [list [--all] | add <title> | done <id|title>]
  notes [list | add <title> [body...]]
  report [md|txt|csv|pdf|docx|xlsx] [from] [to] [user name...]''';

List<String> _splitCliTokens(String line) {
  final tokens = <String>[];
  final current = StringBuffer();
  var quote = '';
  var hasContent = false;
  for (var i = 0; i < line.length; i++) {
    final ch = line[i];
    if (quote.isNotEmpty) {
      if (ch == quote) {
        quote = '';
      } else {
        current.write(ch);
      }
      continue;
    }
    if (ch == '"' || ch == "'") {
      quote = ch;
      hasContent = true;
      continue;
    }
    if (RegExp(r'\s').hasMatch(ch)) {
      if (hasContent || current.isNotEmpty) {
        tokens.add(current.toString());
        current.clear();
        hasContent = false;
      }
      continue;
    }
    current.write(ch);
    hasContent = true;
  }
  if (hasContent || current.isNotEmpty) tokens.add(current.toString());
  return tokens;
}

Future<Map<String, dynamic>> _runCli(Map<String, dynamic> args) async {
  final input = (args['command'] ?? '').toString().trim();
  if (input.isEmpty) return {'ok': true, 'output': _kCliHelp};
  final tokens = _splitCliTokens(input);
  if (tokens.isEmpty) return {'ok': true, 'output': _kCliHelp};
  final cmd = tokens.first.toLowerCase();
  final rest = tokens.sublist(1);
  try {
    switch (cmd) {
      case 'help':
      case '?':
        return {'ok': true, 'output': _kCliHelp};
      case 'summary':
        final res = await _healthSummary({});
        final b = StringBuffer()
          ..writeln('Omni health summary (${res['date']})')
          ..writeln('Water today: ${res['water_today_ml']} ml')
          ..writeln('Caffeine today: ${res['caffeine_today_mg']} mg');
        if (res['last_sleep_hours'] != null) {
          b.writeln(
              'Last sleep: ${res['last_sleep_hours']} h${res['last_sleep_quality_pct'] == null ? '' : ' (${res['last_sleep_quality_pct']}%)'}');
        }
        if (res['last_glucose_value'] != null) {
          b.writeln(
              'Last glucose: ${res['last_glucose_value']} ${res['last_glucose_unit']}');
        }
        if (res['last_bp'] is Map) {
          final bp = res['last_bp'] as Map;
          b.writeln(
              'Last blood pressure: ${bp['systolic']}/${bp['diastolic']} mmHg (MAP ${bp['map']})');
        }
        if (res['last_weight_kg'] != null)
          b.writeln('Last weight: ${res['last_weight_kg']} kg');
        if (res['last_activity_min'] != null)
          b.writeln('Last activity: ${res['last_activity_min']} min');
        b
          ..writeln('Pending tasks: ${res['pending_tasks']}')
          ..writeln('Record counts: ${jsonEncode(res['counts'])}');
        return {'ok': true, 'output': b.toString().trimRight(), 'result': res};
      case 'list':
        final res = await _listTrackers({});
        final b = StringBuffer('Omni trackers (${res['count']}):');
        for (final raw in res['trackers'] as List) {
          final t = raw as Map;
          b.writeln('\n  ${t['name']}  ->  ${t['store_key']}  (${t['label']})');
        }
        return {'ok': true, 'output': b.toString(), 'result': res};
      case 'query':
        if (rest.isEmpty)
          return {
            'ok': false,
            'output': 'Usage: query <tracker> [from] [to] [limit]'
          };
        final qargs = <String, dynamic>{'tracker': rest[0]};
        if (rest.length > 1 && rest[1].isNotEmpty) qargs['from'] = rest[1];
        if (rest.length > 2 && rest[2].isNotEmpty) qargs['to'] = rest[2];
        if (rest.length > 3) qargs['limit'] = int.tryParse(rest[3]) ?? 50;
        final res = await _queryRecords(qargs);
        return {
          'ok': true,
          'output': const JsonEncoder.withIndent('  ').convert(res),
          'result': res
        };
      case 'add':
        if (rest.length < 2)
          return {'ok': false, 'output': 'Usage: add <tracker> <json object>'};
        final data = jsonDecode(rest.sublist(1).join(' '));
        if (data is! Map)
          return {
            'ok': false,
            'output': 'Error: record data must be a JSON object.'
          };
        final res = await _addRecord(
            {'tracker': rest[0], 'data': Map<String, dynamic>.from(data)});
        return {
          'ok': true,
          'output': 'Saved ${res['tracker']}: ${jsonEncode(res['record'])}',
          'result': res
        };
      case 'log':
        if (rest.isEmpty)
          return {
            'ok': false,
            'output': 'Usage: log <quick-log command>, for example: log w 250'
          };
        final res = await _quickLog({'command': rest.join(' ')});
        return {
          'ok': true,
          'output': '${res['ok'] == true ? 'OK' : 'Failed'}: ${res['message']}',
          'result': res
        };
      case 'tasks':
        final action = rest.isEmpty ? 'list' : rest.first.toLowerCase();
        if (action == 'list') {
          final res =
              await _tasksList({'include_done': rest.contains('--all')});
          final tasks = res['tasks'] as List;
          if (tasks.isEmpty)
            return {'ok': true, 'output': 'No open tasks.', 'result': res};
          final b =
              StringBuffer('Tasks (${tasks.length}, ${res['pending']} open):');
          for (final raw in tasks) {
            final task = raw as Map;
            final mark = task['status'] == 'done' ? '[x]' : '[ ]';
            b.writeln('\n  $mark ${task['id']}  ${task['title']}');
          }
          return {'ok': true, 'output': b.toString(), 'result': res};
        }
        if (action == 'add') {
          final title = rest.sublist(1).join(' ').trim();
          if (title.isEmpty)
            return {'ok': false, 'output': 'Usage: tasks add <title>'};
          final res = await _tasksAdd({'title': title});
          return {
            'ok': true,
            'output':
                'Added task ${res['task']['id']}: ${res['task']['title']}',
            'result': res
          };
        }
        if (action == 'done') {
          final target = rest.sublist(1).join(' ').trim();
          if (target.isEmpty)
            return {'ok': false, 'output': 'Usage: tasks done <id or title>'};
          final res = await _tasksComplete(
              target.startsWith('task_') ? {'id': target} : {'title': target});
          return {
            'ok': true,
            'output': 'Completed task: ${res['task']['title']}',
            'result': res
          };
        }
        return {
          'ok': false,
          'output':
              'Usage: tasks [list [--all] | add <title> | done <id or title>]'
        };
      case 'notes':
        final action = rest.isEmpty ? 'list' : rest.first.toLowerCase();
        if (action == 'list') {
          final res = await _notesList({});
          final notes = res['notes'] as List;
          if (notes.isEmpty)
            return {'ok': true, 'output': 'No notes.', 'result': res};
          final b = StringBuffer('Notes (${notes.length}):');
          for (final raw in notes) {
            final note = raw as Map;
            b.writeln('\n  ${note['id']}  ${note['title']}');
          }
          return {'ok': true, 'output': b.toString(), 'result': res};
        }
        if (action == 'add') {
          if (rest.length < 2)
            return {
              'ok': false,
              'output': 'Usage: notes add <title> [body...]'
            };
          final res = await _notesAdd({
            'title': rest[1],
            'body_md': rest.length > 2 ? rest.sublist(2).join(' ') : ''
          });
          return {
            'ok': true,
            'output':
                'Added note ${res['note']['id']}: ${res['note']['title']}',
            'result': res
          };
        }
        return {
          'ok': false,
          'output': 'Usage: notes [list | add <title> [body...]]'
        };
      case 'report':
        final format = rest.isEmpty ? 'md' : rest.first.toLowerCase();
        final from = rest.length > 1 ? rest[1] : '';
        final to = rest.length > 2 ? rest[2] : '';
        final userName =
            rest.length > 3 ? rest.sublist(3).join(' ').trim() : '';
        final res = await _doctorReport(
            {'format': format, 'from': from, 'to': to, 'user_name': userName});
        return {
          'ok': true,
          'output': res['content'] ?? jsonEncode(res),
          'result': res
        };
      default:
        return {'ok': false, 'output': 'Unknown command "$cmd".\n\n$_kCliHelp'};
    }
  } on OmniToolException catch (e) {
    return {'ok': false, 'output': 'Error: ${e.message}'};
  } catch (e) {
    return {'ok': false, 'output': 'Error: $e'};
  }
}

Future<Map<String, dynamic>> _mcpRequest(Map<String, dynamic> args) async {
  final method = (args['method'] ?? '').toString().trim();
  if (method.isEmpty) throw const OmniToolException('method is required');
  final params = args['params'] is Map
      ? Map<String, dynamic>.from(args['params'] as Map)
      : <String, dynamic>{};
  if (method == 'initialize') {
    return {
      'ok': true,
      'result': {
        'protocolVersion':
            params['protocolVersion']?.toString() ?? '2025-03-26',
        'capabilities': {
          'tools': {'listChanged': false}
        },
        'serverInfo': {'name': 'omni', 'version': '3.1.0'},
        'instructions':
            'Omni health tracker. Use tools to read and update health records, tasks, notes, and doctor reports.',
      },
    };
  }
  if (method == 'ping' || method == 'notifications/initialized')
    return {'ok': true, 'result': <String, dynamic>{}};
  if (method == 'tools/list')
    return {
      'ok': true,
      'result': {'tools': OmniToolRegistry.mcpSchemas()}
    };
  if (method == 'resources/list')
    return {
      'ok': true,
      'result': {'resources': <dynamic>[]}
    };
  if (method == 'prompts/list')
    return {
      'ok': true,
      'result': {'prompts': <dynamic>[]}
    };
  if (method == 'tools/call') {
    final name = (params['name'] ?? '').toString().trim();
    if (name.isEmpty)
      throw const OmniToolException('params.name is required for tools/call');
    final toolArgs = params['arguments'] is Map
        ? Map<String, dynamic>.from(params['arguments'] as Map)
        : <String, dynamic>{};
    try {
      final output = await OmniToolRegistry.call(name, toolArgs);
      return {
        'ok': true,
        'result': {
          'content': [
            {
              'type': 'text',
              'text': const JsonEncoder.withIndent('  ').convert(output)
            }
          ],
          'isError': output['ok'] == false,
        },
      };
    } catch (e) {
      return {
        'ok': false,
        'result': {
          'content': [
            {'type': 'text', 'text': '$e'}
          ],
          'isError': true,
        },
      };
    }
  }
  throw OmniToolException('Unsupported MCP method: $method');
}

List<OmniTool> _buildTools() => [
      OmniTool(
        name: 'health_summary',
        description:
            'Read the user\'s current Omni health summary: today water and caffeine, latest sleep, glucose, blood pressure, weight, activity, pending tasks, and record counts.',
        parameters: {
          'type': 'object',
          'properties': {},
          'additionalProperties': false
        },
        run: _healthSummary,
      ),
      OmniTool(
        name: 'list_trackers',
        description:
            'List all trackers that Omni can read and write, with their field names and store keys.',
        parameters: {
          'type': 'object',
          'properties': {},
          'additionalProperties': false
        },
        run: _listTrackers,
      ),
      OmniTool(
        name: 'query_records',
        description:
            'Read records from one Omni tracker, newest first, with optional date range and limit.',
        parameters: {
          'type': 'object',
          'properties': {
            'tracker': {
              'type': 'string',
              'description':
                  'Tracker name from list_trackers, for example water, glucose, bloodPressure.'
            },
            'from': {
              'type': 'string',
              'description': 'Start date YYYY-MM-DD (optional).'
            },
            'to': {
              'type': 'string',
              'description': 'End date YYYY-MM-DD (optional).'
            },
            'limit': {
              'type': 'integer',
              'description': 'Maximum records to return (default 50, max 500).'
            },
          },
          'required': ['tracker'],
        },
        run: _queryRecords,
      ),
      OmniTool(
        name: 'add_record',
        description:
            'Add one record to any Omni tracker. Use query_records or list_trackers to see expected field names. The app fills id, date, time, and timestamps when missing.',
        parameters: {
          'type': 'object',
          'properties': {
            'tracker': {
              'type': 'string',
              'description': 'Tracker name or store key from list_trackers.'
            },
            'data': {
              'type': 'object',
              'description':
                  'Record fields, for example {"amountMl": 250} for water.'
            },
            'date': {
              'type': 'string',
              'description': 'Date YYYY-MM-DD (optional, default today).'
            },
            'time': {
              'type': 'string',
              'description': 'Time HH:mm (optional, default now).'
            },
          },
          'required': ['tracker', 'data'],
        },
        run: _addRecord,
      ),
      OmniTool(
        name: 'quick_log',
        description:
            'Run an Omni quick-log command: w 250, bp 120 80, caf 95, glu 95, wt 74.5, slp 7.5 88, med iron.',
        parameters: {
          'type': 'object',
          'properties': {
            'command': {
              'type': 'string',
              'description': 'Quick-log command text, for example "w 250".'
            },
          },
          'required': ['command'],
        },
        run: _quickLog,
      ),
      OmniTool(
        name: 'tasks_list',
        description:
            'List Omni tasks that are marked AI readable. By default only open tasks are returned. Items not marked AI readable are hidden unless the user enables full access in AI settings.',
        parameters: {
          'type': 'object',
          'properties': {
            'include_done': {
              'type': 'boolean',
              'description': 'Include completed tasks too.'
            },
          },
        },
        run: _tasksList,
      ),
      OmniTool(
        name: 'tasks_add',
        description: 'Create an Omni task.',
        parameters: {
          'type': 'object',
          'properties': {
            'title': {'type': 'string'},
            'body_md': {'type': 'string'},
            'priority': {'type': 'integer'},
            'due_at': {
              'type': 'string',
              'description': 'Due date or time text (optional).'
            },
            'ai_readable': {
              'type': 'boolean',
              'description':
                  'Allow AI to read this task (default true for tasks created by AI).'
            },
          },
          'required': ['title'],
        },
        run: _tasksAdd,
      ),
      OmniTool(
        name: 'tasks_complete',
        description:
            'Mark an AI-readable Omni task as done by id or title. Tasks not marked AI readable are hidden unless the user enables full access.',
        parameters: {
          'type': 'object',
          'properties': {
            'id': {'type': 'string'},
            'title': {'type': 'string'},
          },
        },
        run: _tasksComplete,
      ),
      OmniTool(
        name: 'notes_list',
        description:
            'List Omni notes that are marked AI readable. Notes not marked AI readable are hidden unless the user enables full access in AI settings.',
        parameters: {
          'type': 'object',
          'properties': {},
          'additionalProperties': false
        },
        run: _notesList,
      ),
      OmniTool(
        name: 'notes_add',
        description: 'Create an Omni note with markdown body.',
        parameters: {
          'type': 'object',
          'properties': {
            'title': {'type': 'string'},
            'body_md': {'type': 'string'},
            'tags': {
              'type': 'array',
              'items': {'type': 'string'}
            },
            'ai_readable': {
              'type': 'boolean',
              'description':
                  'Allow AI to read this note (default true for notes created by AI).'
            },
          },
          'required': ['title'],
        },
        run: _notesAdd,
      ),
      OmniTool(
        name: 'doctor_report',
        description:
            'Generate a formatted clinical report for a doctor. Returns markdown, text, or CSV content directly, and saves PDF, DOCX (Google Docs), or XLSX (Google Sheets) files to the app report folder.',
        parameters: {
          'type': 'object',
          'properties': {
            'format': {
              'type': 'string',
              'enum': ['md', 'txt', 'csv', 'pdf', 'docx', 'xlsx']
            },
            'from': {
              'type': 'string',
              'description': 'Start date YYYY-MM-DD (optional).'
            },
            'to': {
              'type': 'string',
              'description': 'End date YYYY-MM-DD (optional).'
            },
            'user_name': {
              'type': 'string',
              'description': 'Patient name shown on the report (optional).'
            },
          },
        },
        run: _doctorReport,
      ),
      OmniTool(
        name: 'run_cli',
        description:
            'Run any Omni CLI command with full app access: help, summary, list, query, add, log, tasks, notes, report. Use this to do anything the in-app terminal can do.',
        parameters: {
          'type': 'object',
          'properties': {
            'command': {
              'type': 'string',
              'description':
                  'Full CLI command, for example "log w 250", "query glucose 2026-01-01 2026-01-31 20", "report md", "tasks add Buy milk".'
            },
          },
          'required': ['command'],
        },
        run: _runCli,
      ),
      OmniTool(
        name: 'mcp_request',
        description:
            'Call the Omni MCP server locally using JSON-RPC methods (initialize, ping, tools/list, tools/call, resources/list, prompts/list). Use tools/call to run any Omni tool through the same MCP protocol external AI clients use.',
        parameters: {
          'type': 'object',
          'properties': {
            'method': {
              'type': 'string',
              'description':
                  'MCP method name, for example tools/list or tools/call.'
            },
            'params': {
              'type': 'object',
              'description':
                  'MCP params object. For tools/call use {"name":"query_records","arguments":{"tracker":"water"}}.'
            },
          },
          'required': ['method'],
        },
        run: _mcpRequest,
      ),
    ];

final List<OmniTool> kOmniTools = _buildTools();

/// Registry used by AI tool calling, CLI, and MCP.
class OmniToolRegistry {
  OmniToolRegistry._();

  static List<OmniTool> get tools => kOmniTools;

  static OmniTool? find(String name) {
    for (final tool in kOmniTools) {
      if (tool.name == name) return tool;
    }
    return null;
  }

  static Future<Map<String, dynamic>> call(
      String name, Map<String, dynamic> args) async {
    final tool = find(name);
    if (tool == null) throw OmniToolException('Unknown tool "$name"');
    await LocalStore.instance.init();
    try {
      return await tool.run(args);
    } on OmniToolException {
      rethrow;
    } catch (e) {
      throw OmniToolException('Tool $name failed: $e');
    }
  }

  static List<Map<String, dynamic>> openAiSchemas() =>
      [for (final t in kOmniTools) t.toOpenAi()];
  static List<Map<String, dynamic>> anthropicSchemas() =>
      [for (final t in kOmniTools) t.toAnthropic()];
  static List<Map<String, dynamic>> geminiSchemas() =>
      [for (final t in kOmniTools) t.toGemini()];
  static List<Map<String, dynamic>> mcpSchemas() =>
      [for (final t in kOmniTools) t.toMcp()];
}
