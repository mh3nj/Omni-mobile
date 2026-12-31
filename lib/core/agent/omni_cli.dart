import 'dart:convert';

import 'omni_tools.dart';

/// Runs an Omni CLI command against the local app data.
///
/// Commands:
///   help
///   summary
///   list
///   query <tracker> [from] [to] [limit]
///   add <tracker> <json object>
///   log <quick-log command...>
///   tasks [list|add <title>|done <id|title>]
///   notes [list|add <title> [body...]]
///   report [md|txt|csv|pdf|docx|xlsx] [from] [to] [user name...]
Future<String> runOmniCli(String input) async {
  final line = input.trim();
  if (line.isEmpty) return kOmniCliHelp;
  final tokens = _splitTokens(line);
  if (tokens.isEmpty) return kOmniCliHelp;
  final command = tokens.first.toLowerCase();
  final rest = tokens.sublist(1);
  try {
    switch (command) {
      case 'help':
      case '?':
        return kOmniCliHelp;
      case 'summary':
        final res = await OmniToolRegistry.call('health_summary', {});
        final b = StringBuffer()
          ..writeln('Omni health summary (${res['date']})')
          ..writeln('Water today: ${res['water_today_ml']} ml')
          ..writeln('Caffeine today: ${res['caffeine_today_mg']} mg');
        if (res['last_sleep_hours'] != null) {
          b.writeln('Last sleep: ${res['last_sleep_hours']} h${res['last_sleep_quality_pct'] == null ? '' : ' (${res['last_sleep_quality_pct']}%)'}');
        }
        if (res['last_glucose_value'] != null) {
          b.writeln('Last glucose: ${res['last_glucose_value']} ${res['last_glucose_unit']}');
        }
        if (res['last_bp'] is Map) {
          final bp = res['last_bp'] as Map;
          b.writeln('Last blood pressure: ${bp['systolic']}/${bp['diastolic']} mmHg (MAP ${bp['map']})');
        }
        if (res['last_weight_kg'] != null) b.writeln('Last weight: ${res['last_weight_kg']} kg');
        if (res['last_activity_min'] != null) b.writeln('Last activity: ${res['last_activity_min']} min');
        b
          ..writeln('Pending tasks: ${res['pending_tasks']}')
          ..writeln('Record counts: ${jsonEncode(res['counts'])}');
        return b.toString().trimRight();
      case 'list':
        final res = await OmniToolRegistry.call('list_trackers', {});
        final b = StringBuffer('Omni trackers (${res['count']}):');
        for (final raw in res['trackers'] as List) {
          final t = raw as Map;
          b.writeln('\n  ${t['name']}  ->  ${t['store_key']}  (${t['label']})');
        }
        return b.toString();
      case 'query':
        if (rest.isEmpty) return 'Usage: query <tracker> [from] [to] [limit]';
        final args = <String, dynamic>{'tracker': rest[0]};
        if (rest.length > 1 && rest[1].isNotEmpty) args['from'] = rest[1];
        if (rest.length > 2 && rest[2].isNotEmpty) args['to'] = rest[2];
        if (rest.length > 3) args['limit'] = int.tryParse(rest[3]) ?? 50;
        final res = await OmniToolRegistry.call('query_records', args);
        return const JsonEncoder.withIndent('  ').convert(res);
      case 'add':
        if (rest.length < 2) return 'Usage: add <tracker> <json object>';
        final data = jsonDecode(rest.sublist(1).join(' '));
        if (data is! Map) return 'Error: record data must be a JSON object.';
        final res = await OmniToolRegistry.call('add_record', {
          'tracker': rest[0],
          'data': Map<String, dynamic>.from(data),
        });
        return 'Saved ${res['tracker']}: ${jsonEncode(res['record'])}';
      case 'log':
        if (rest.isEmpty) return 'Usage: log <quick-log command>, for example: log w 250';
        final res = await OmniToolRegistry.call('quick_log', {'command': rest.join(' ')});
        return '${res['ok'] == true ? 'OK' : 'Failed'}: ${res['message']}';
      case 'tasks':
        return _runTasks(rest);
      case 'notes':
        return _runNotes(rest);
      case 'report':
        return _runReport(rest);
      default:
        return 'Unknown command "$command".\n\n$kOmniCliHelp';
    }
  } on OmniToolException catch (e) {
    return 'Error: ${e.message}';
  } catch (e) {
    return 'Error: $e';
  }
}

Future<String> _runTasks(List<String> rest) async {
  final action = rest.isEmpty ? 'list' : rest.first.toLowerCase();
  if (action == 'list') {
    final res = await OmniToolRegistry.call('tasks_list', {'include_done': rest.contains('--all')});
    final tasks = res['tasks'] as List;
    if (tasks.isEmpty) return 'No open tasks.';
    final b = StringBuffer('Tasks (${tasks.length}, ${res['pending']} open):');
    for (final raw in tasks) {
      final task = raw as Map;
      final mark = task['status'] == 'done' ? '[x]' : '[ ]';
      b.writeln('\n  $mark ${task['id']}  ${task['title']}');
    }
    return b.toString();
  }
  if (action == 'add') {
    final title = rest.sublist(1).join(' ').trim();
    if (title.isEmpty) return 'Usage: tasks add <title>';
    final res = await OmniToolRegistry.call('tasks_add', {'title': title});
    return 'Added task ${res['task']['id']}: ${res['task']['title']}';
  }
  if (action == 'done') {
    final target = rest.sublist(1).join(' ').trim();
    if (target.isEmpty) return 'Usage: tasks done <id or title>';
    final res = await OmniToolRegistry.call('tasks_complete', target.startsWith('task_') ? {'id': target} : {'title': target});
    return 'Completed task: ${res['task']['title']}';
  }
  return 'Usage: tasks [list [--all] | add <title> | done <id or title>]';
}

Future<String> _runNotes(List<String> rest) async {
  final action = rest.isEmpty ? 'list' : rest.first.toLowerCase();
  if (action == 'list') {
    final res = await OmniToolRegistry.call('notes_list', {});
    final notes = res['notes'] as List;
    if (notes.isEmpty) return 'No notes.';
    final b = StringBuffer('Notes (${notes.length}):');
    for (final raw in notes) {
      final note = raw as Map;
      b.writeln('\n  ${note['id']}  ${note['title']}');
    }
    return b.toString();
  }
  if (action == 'add') {
    if (rest.length < 2) return 'Usage: notes add <title> [body...]';
    final title = rest[1];
    final body = rest.length > 2 ? rest.sublist(2).join(' ') : '';
    final res = await OmniToolRegistry.call('notes_add', {'title': title, 'body_md': body});
    return 'Added note ${res['note']['id']}: ${res['note']['title']}';
  }
  return 'Usage: notes [list | add <title> [body...]]';
}

Future<String> _runReport(List<String> rest) async {
  final format = rest.isEmpty ? 'md' : rest.first.toLowerCase();
  final args = <String, dynamic>{'format': format};
  if (rest.length > 1 && rest[1].isNotEmpty) args['from'] = rest[1];
  if (rest.length > 2 && rest[2].isNotEmpty) args['to'] = rest[2];
  if (rest.length > 3) args['user_name'] = rest.sublist(3).join(' ');
  final res = await OmniToolRegistry.call('doctor_report', args);
  if (res['content'] != null) return '${res['content']}';
  return 'Saved ${res['filename']} (${res['bytes']} bytes)\n${res['path']}';
}

List<String> _splitTokens(String line) {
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

const String kOmniCliHelp = '''Omni CLI - control your Omni data with commands

  help                                  Show this help
  summary                               Show today's health summary
  list                                  List trackers and their field names
  query <tracker> [from] [to] [limit]   Read records from a tracker
  add <tracker> <json>                  Add a record to a tracker
  log <command>                         Run a quick-log command (w 250, bp 120 80, slp 7.5 88, glu 95, wt 74.5, caf 95, med iron)
  tasks [list [--all] | add <title> | done <id|title>]
  notes [list | add <title> [body...]]
  report [md|txt|csv|pdf|docx|xlsx] [from] [to] [user name...]

The same tools are available to AI tool calling and to MCP clients.''';
