import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'package:omni/core/agent/omni_cli.dart';
import 'package:omni/core/agent/omni_mcp.dart';
import 'package:omni/core/agent/omni_mcp_protocol.dart';
import 'package:omni/core/agent/omni_tools.dart';
import 'package:omni/core/storage/local_store.dart';

/// Bypasses flutter_test's mock HttpClient so the local MCP server can be tested.
class _RealHttpOverrides extends HttpOverrides {}

Future<int> _freePort() async {
  final socket = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
  final port = socket.port;
  await socket.close();
  return port;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await LocalStore.instance.init();
    await LocalStore.instance.clearAll();
    await LocalStore.instance.init();
  });

  tearDown(() async {
    await OmniMcpServer.instance.stop();
  });

  test('tools log, read, and summarize health data', () async {
    final log = await OmniToolRegistry.call('quick_log', {'command': 'w 250'});
    expect(log['ok'], isTrue);

    final summary = await OmniToolRegistry.call('health_summary', {});
    expect(summary['ok'], isTrue);
    expect(summary['water_today_ml'], 250);

    final add = await OmniToolRegistry.call('add_record', {
      'tracker': 'weight',
      'data': {'weightKg': 74.5},
    });
    expect(add['ok'], isTrue);
    expect(add['record']['date'], isNotEmpty);

    final query = await OmniToolRegistry.call('query_records', {'tracker': 'weight'});
    expect(query['returned'], 1);
    expect(query['records'][0]['weightKg'], 74.5);

    expect(OmniToolRegistry.openAiSchemas().length, kOmniTools.length);
    expect(OmniToolRegistry.anthropicSchemas().length, kOmniTools.length);
    expect(OmniToolRegistry.geminiSchemas().length, kOmniTools.length);
    expect(OmniToolRegistry.mcpSchemas().length, kOmniTools.length);
  });

  test('tools manage tasks and notes in omni_core_v1', () async {
    final added = await OmniToolRegistry.call('tasks_add', {'title': 'Check blood pressure'});
    expect(added['ok'], isTrue);
    expect((await OmniToolRegistry.call('health_summary', {}))['pending_tasks'], 1);
    final list = await OmniToolRegistry.call('tasks_list', {});
    expect(list['count'], 1);

    final done = await OmniToolRegistry.call('tasks_complete', {'title': 'blood pressure'});
    expect(done['task']['status'], 'done');
    expect((await OmniToolRegistry.call('health_summary', {}))['pending_tasks'], 0);

    final note = await OmniToolRegistry.call('notes_add', {
      'title': 'Visit note',
      'body_md': 'Bring lab results.',
      'tags': ['doctor'],
    });
    expect(note['ok'], isTrue);
    final notes = await OmniToolRegistry.call('notes_list', {});
    expect(notes['count'], 1);
    expect(notes['notes'][0]['title'], 'Visit note');
  });

  test('doctor report tool returns markdown, text, and csv content', () async {
    await OmniToolRegistry.call('quick_log', {'command': 'w 300'});
    final md = await OmniToolRegistry.call('doctor_report', {'format': 'md', 'user_name': 'Alex'});
    expect(md['ok'], isTrue);
    expect(md['content'], contains('Alex'));
    expect(md['content'], contains('Water'));

    final txt = await OmniToolRegistry.call('doctor_report', {'format': 'txt'});
    expect(txt['content'], contains('Water'));

    final csv = await OmniToolRegistry.call('doctor_report', {'format': 'csv'});
    expect(csv['content'], contains('"Water'));
  });

  test('CLI runs summary, log, tasks, notes, and help', () async {
    expect(kOmniCliHelp, contains('report [md|txt|csv|pdf|docx|xlsx]'));
    final log = await runOmniCli('log w 250');
    expect(log, contains('OK'));
    final summary = await runOmniCli('summary');
    expect(summary, contains('Water today: 250 ml'));
    expect(summary, contains('Pending tasks: 0'));

    await runOmniCli('tasks add Buy fruit');
    expect((await runOmniCli('tasks')).toString(), contains('Buy fruit'));
    expect(await runOmniCli('tasks done Buy fruit'), contains('Completed task'));
    expect(await runOmniCli('notes add "Doctor visit" "Ask about labs"'), contains('Doctor visit'));
    expect(await runOmniCli('unknown'), contains('Unknown command'));
  });

  test('MCP protocol handles initialize, tools/list, and tools/call', () async {
    const handler = OmniMcpHandler();
    final init = await handler.handle({
      'jsonrpc': '2.0',
      'id': 1,
      'method': 'initialize',
      'params': {'protocolVersion': '2025-03-26'},
    });
    expect(init!['result']['serverInfo']['name'], 'omni');
    expect(init['result']['capabilities']['tools'], isNotNull);

    final notification = await handler.handle({'jsonrpc': '2.0', 'method': 'notifications/initialized'});
    expect(notification, isNull);

    final listed = await handler.handle({'jsonrpc': '2.0', 'id': 2, 'method': 'tools/list'});
    expect((listed!['result']['tools'] as List).length, kOmniTools.length);

    final call = await handler.handle({
      'jsonrpc': '2.0',
      'id': 3,
      'method': 'tools/call',
      'params': {
        'name': 'quick_log',
        'arguments': {'command': 'w 200'},
      },
    });
    final content = (call!['result']['content'] as List).first as Map;
    final decoded = jsonDecode(content['text'] as String) as Map<String, dynamic>;
    expect(decoded['ok'], isTrue);
    expect(call['result']['isError'], isFalse);

    final bad = await handler.handle({
      'jsonrpc': '2.0',
      'id': 4,
      'method': 'tools/call',
      'params': {'name': 'no_such_tool', 'arguments': {}},
    });
    expect(bad!['result']['isError'], isTrue);
  });

  test('MCP HTTP server serves health, enforces token, and calls tools', () async {
    await HttpOverrides.runWithHttpOverrides(() async {
      final port = await _freePort();
      final started = await OmniMcpServer.instance.start(port: port, token: 'secret-token');
      expect(started, isTrue);
      final base = 'http://127.0.0.1:$port';

      final health = await http.get(Uri.parse('$base/health'));
      expect(health.statusCode, 200);
      expect(jsonDecode(health.body)['status'], 'ok');

      final initializeBody = jsonEncode({
        'jsonrpc': '2.0',
        'id': 1,
        'method': 'initialize',
        'params': {'protocolVersion': '2025-03-26'},
      });
      final denied = await http.post(
        Uri.parse('$base/mcp'),
        headers: {'Content-Type': 'application/json'},
        body: initializeBody,
      );
      expect(denied.statusCode, 401);

      final init = await http.post(
        Uri.parse('$base/mcp'),
        headers: {'Content-Type': 'application/json', 'X-Omni-Token': 'secret-token'},
        body: initializeBody,
      );
      expect(init.statusCode, 200);
      expect(jsonDecode(init.body)['result']['serverInfo']['name'], 'omni');

      final call = await http.post(
        Uri.parse('$base/mcp'),
        headers: {'Content-Type': 'application/json', 'Authorization': 'Bearer secret-token'},
        body: jsonEncode({
          'jsonrpc': '2.0',
          'id': 2,
          'method': 'tools/call',
          'params': {
            'name': 'quick_log',
            'arguments': {'command': 'w 400'},
          },
        }),
      );
      expect(call.statusCode, 200);
      final callBody = jsonDecode(call.body) as Map<String, dynamic>;
      final text = ((callBody['result']['content'] as List).first as Map)['text'] as String;
      expect(text, contains('+400ml'));

      final summary = await OmniToolRegistry.call('health_summary', {});
      expect(summary['water_today_ml'], 400);
    }, _RealHttpOverrides());
  });
}
