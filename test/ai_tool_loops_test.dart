import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:omni/core/agent/omni_tools.dart';
import 'package:omni/core/storage/local_store.dart';
import 'package:omni/features/ai/ai_utils.dart';

AiSettings _settingsFor(String provider, {String apiKey = 'test-key'}) {
  final settings = defaultAiSettings();
  settings.providers[provider]!.apiKey = apiKey;
  settings.providers[provider]!.model = provider == 'google' ? 'gemini-pro' : (settings.providers[provider]!.model ?? '');
  settings.defaultProvider = provider;
  settings.enableTools = true;
  return settings;
}

AiConversation _conversation(String provider) {
  final now = DateTime.now();
  return AiConversation(
    id: 'test-$provider',
    title: 'Tool loop test',
    messages: [AiMessage(role: 'user', content: 'Log water for me.', timestamp: now)],
    provider: provider,
    createdAt: now,
    updatedAt: now,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await LocalStore.instance.init();
    await LocalStore.instance.clearAll();
    await LocalStore.instance.init();
  });

  test('OpenAI tool loop sends tools, runs tool, and returns final text', () async {
    var calls = 0;
    final client = MockClient((request) async {
      expect(request.url.toString(), 'https://api.openai.com/v1/chat/completions');
      expect(request.headers['Authorization'], 'Bearer test-openai-key');
      final body = jsonDecode(request.body) as Map<String, dynamic>;
      expect((body['tools'] as List).length, kOmniTools.length);
      calls++;
      if (calls == 1) {
        return http.Response(
          jsonEncode({
            'choices': [
              {
                'message': {
                  'role': 'assistant',
                  'content': '',
                  'tool_calls': [
                    {
                      'id': 'call_1',
                      'type': 'function',
                      'function': {
                        'name': 'quick_log',
                        'arguments': jsonEncode({'command': 'w 250'}),
                      },
                    },
                  ],
                },
              },
            ],
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      }
      final messages = body['messages'] as List;
      expect(
        messages.any((m) => m['role'] == 'tool' && m['tool_call_id'] == 'call_1' && '${m['content']}'.contains('250')),
        isTrue,
      );
      return http.Response(
        jsonEncode({
          'choices': [
            {'message': {'role': 'assistant', 'content': 'Logged 250 ml of water.'}},
          ],
        }),
        200,
        headers: {'content-type': 'application/json'},
      );
    });

    final result = await http.runWithClient(
      () => sendMessage(_conversation('openai'), _settingsFor('openai', apiKey: 'test-openai-key')),
      () => client,
    );
    expect(calls, 2);
    expect(result, 'Logged 250 ml of water.');
    final summary = await OmniToolRegistry.call('health_summary', {});
    expect(summary['water_today_ml'], 250);
  });

  test('Anthropic tool loop sends tools, runs tool, and returns final text', () async {
    var calls = 0;
    final client = MockClient((request) async {
      expect(request.url.toString(), 'https://api.anthropic.com/v1/messages');
      expect(request.headers['x-api-key'], 'test-anthropic-key');
      expect(request.headers['anthropic-version'], '2023-06-01');
      final body = jsonDecode(request.body) as Map<String, dynamic>;
      expect((body['tools'] as List).length, kOmniTools.length);
      calls++;
      if (calls == 1) {
        return http.Response(
          jsonEncode({
            'content': [
              {'type': 'text', 'text': 'Logging water.'},
              {
                'type': 'tool_use',
                'id': 'toolu_1',
                'name': 'quick_log',
                'input': {'command': 'w 300'},
              },
            ],
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      }
      final messages = body['messages'] as List;
      final toolResultMessage = messages.last as Map<String, dynamic>;
      expect(toolResultMessage['role'], 'user');
      final results = toolResultMessage['content'] as List;
      expect(results.first['type'], 'tool_result');
      expect(results.first['tool_use_id'], 'toolu_1');
      expect('${results.first['content']}', contains('300'));
      expect(results.first['is_error'], isFalse);
      return http.Response(
        jsonEncode({
          'content': [
            {'type': 'text', 'text': 'Logged 300 ml of water.'},
          ],
        }),
        200,
        headers: {'content-type': 'application/json'},
      );
    });

    final result = await http.runWithClient(
      () => sendMessage(_conversation('anthropic'), _settingsFor('anthropic', apiKey: 'test-anthropic-key')),
      () => client,
    );
    expect(calls, 2);
    expect(result, 'Logged 300 ml of water.');
    final summary = await OmniToolRegistry.call('health_summary', {});
    expect(summary['water_today_ml'], 300);
  });

  test('Google Gemini tool loop sends tools, runs tool, and returns final text', () async {
    var calls = 0;
    final client = MockClient((request) async {
      expect(request.url.host, 'generativelanguage.googleapis.com');
      expect(request.url.path, contains('/models/gemini-pro:generateContent'));
      expect(request.url.queryParameters['key'], 'test-google-key');
      final body = jsonDecode(request.body) as Map<String, dynamic>;
      final tools = body['tools'] as List;
      final declarations = (tools.first as Map)['functionDeclarations'] as List;
      expect(declarations.length, kOmniTools.length);
      calls++;
      if (calls == 1) {
        return http.Response(
          jsonEncode({
            'candidates': [
              {
                'content': {
                  'parts': [
                    {
                      'functionCall': {
                        'name': 'quick_log',
                        'args': {'command': 'w 350'},
                      },
                    },
                  ],
                },
              },
            ],
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      }
      final contents = body['contents'] as List;
      final lastMessage = contents.last as Map<String, dynamic>;
      expect(lastMessage['role'], 'user');
      final parts = lastMessage['parts'] as List;
      final response = (parts.first as Map)['functionResponse'] as Map;
      expect(response['name'], 'quick_log');
      expect('${response['response']}', contains('350'));
      return http.Response(
        jsonEncode({
          'candidates': [
            {
              'content': {
                'parts': [
                  {'text': 'Logged 350 ml of water.'},
                ],
              },
            },
          ],
        }),
        200,
        headers: {'content-type': 'application/json'},
      );
    });

    final result = await http.runWithClient(
      () => sendMessage(_conversation('google'), _settingsFor('google', apiKey: 'test-google-key')),
      () => client,
    );
    expect(calls, 2);
    expect(result, 'Logged 350 ml of water.');
    final summary = await OmniToolRegistry.call('health_summary', {});
    expect(summary['water_today_ml'], 350);
  });

  test('notes and tasks tools respect AI readable consent unless full access is on', () async {
    final core = {
      'version': 1,
      'notes': [
        {
          'id': 'note_private',
          'title': 'Private note',
          'bodyMd': 'Do not share',
          'tags': <String>[],
          'aiReadable': false,
          'createdAt': '2026-01-01T00:00:00.000Z',
          'updatedAt': '2026-01-01T00:00:00.000Z',
          'deletedAt': null,
        },
        {
          'id': 'note_shared',
          'title': 'Shared note',
          'bodyMd': 'AI can read this',
          'tags': <String>[],
          'aiReadable': true,
          'createdAt': '2026-01-01T00:00:00.000Z',
          'updatedAt': '2026-01-01T00:00:00.000Z',
          'deletedAt': null,
        },
      ],
      'tasks': [
        {
          'id': 'task_private',
          'title': 'Private task',
          'status': 'open',
          'priority': 0,
          'dueAt': null,
          'bodyMd': '',
          'parentNoteId': null,
          'aiReadable': false,
          'createdAt': '2026-01-01T00:00:00.000Z',
          'updatedAt': '2026-01-01T00:00:00.000Z',
          'deletedAt': null,
        },
        {
          'id': 'task_shared',
          'title': 'Shared task',
          'status': 'open',
          'priority': 0,
          'dueAt': null,
          'bodyMd': '',
          'parentNoteId': null,
          'aiReadable': true,
          'createdAt': '2026-01-01T00:00:00.000Z',
          'updatedAt': '2026-01-01T00:00:00.000Z',
          'deletedAt': null,
        },
      ],
    };
    await LocalStore.instance.setString('omni_core_v1', jsonEncode(core));
    await LocalStore.instance.setBool(kAiFullAccessKey, false);

    final notes = await OmniToolRegistry.call('notes_list', {});
    expect((notes['notes'] as List).map((e) => e['title']), ['Shared note']);
    final tasks = await OmniToolRegistry.call('tasks_list', {});
    expect((tasks['tasks'] as List).map((e) => e['title']), ['Shared task']);
    expect(tasks['pending'], 1);
    final summary = await OmniToolRegistry.call('health_summary', {});
    expect(summary['pending_tasks'], 1);

    await expectLater(
      OmniToolRegistry.call('tasks_complete', {'title': 'Private task'}),
      throwsA(isA<OmniToolException>()),
    );
    final done = await OmniToolRegistry.call('tasks_complete', {'id': 'task_shared'});
    expect(done['task']['status'], 'done');

    await LocalStore.instance.setBool(kAiFullAccessKey, true);
    final allNotes = await OmniToolRegistry.call('notes_list', {});
    expect((allNotes['notes'] as List).length, 2);
    final allTasks = await OmniToolRegistry.call('tasks_list', {'include_done': true});
    expect((allTasks['tasks'] as List).length, 2);
    final privateDone = await OmniToolRegistry.call('tasks_complete', {'id': 'task_private'});
    expect(privateDone['task']['status'], 'done');
  });
}
