import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../core/agent/omni_tools.dart';
import '../../core/storage/local_store.dart';

const kAiChatsKey = 'omni_ai_chats';
const kAiSettingsKey = 'omni_ai_settings';

class AiMessage {
  final String role; // user | assistant | system
  final String content;
  final DateTime timestamp;
  const AiMessage(
      {required this.role, required this.content, required this.timestamp});

  Map<String, dynamic> toJson() => {
        'role': role,
        'content': content,
        'timestamp': timestamp.toIso8601String()
      };
  factory AiMessage.fromJson(Map<String, dynamic> j) => AiMessage(
        role: j['role'] as String,
        content: j['content'] as String,
        timestamp: DateTime.parse(j['timestamp'] as String),
      );
}

class AiConversation {
  final String id;
  String title;
  final List<AiMessage> messages;
  final String provider;
  String? model;
  final DateTime createdAt;
  DateTime updatedAt;
  AiConversation({
    required this.id,
    required this.title,
    required this.messages,
    required this.provider,
    this.model,
    required this.createdAt,
    required this.updatedAt,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'messages': messages.map((m) => m.toJson()).toList(),
        'provider': provider,
        'model': model,
        'createdAt': createdAt.toIso8601String(),
        'updatedAt': updatedAt.toIso8601String(),
      };
  factory AiConversation.fromJson(Map<String, dynamic> j) => AiConversation(
        id: j['id'] as String,
        title: j['title'] as String,
        messages: (j['messages'] as List<dynamic>)
            .map((m) => AiMessage.fromJson(m as Map<String, dynamic>))
            .toList(),
        provider: j['provider'] as String,
        model: j['model'] as String?,
        createdAt: DateTime.parse(j['createdAt'] as String),
        updatedAt: DateTime.parse(j['updatedAt'] as String),
      );
}

const kProviderKeys = [
  'openai',
  'anthropic',
  'google',
  'deepseek',
  'grok',
  'openrouter',
  'groq',
  'mistral',
  'together',
  'perplexity',
  'lmstudio',
  'ollama',
  'atomicchat',
  'vllm',
  'llamacpp',
  'custom',
];

class AiProviderSettings {
  String apiKey;
  String? baseUrl;
  String? model;
  AiProviderSettings({this.apiKey = '', this.baseUrl, this.model});

  Map<String, dynamic> toJson() =>
      {'apiKey': apiKey, 'baseUrl': baseUrl, 'model': model};
  factory AiProviderSettings.fromJson(Map<String, dynamic> j) =>
      AiProviderSettings(
        apiKey: j['apiKey'] as String? ?? '',
        baseUrl: j['baseUrl'] as String?,
        model: j['model'] as String?,
      );
}

class AiSettings {
  final Map<String, AiProviderSettings> providers;
  String defaultProvider;
  int maxTokens;
  double temperature;
  bool enableTools;
  AiSettings(
      {required this.providers,
      required this.defaultProvider,
      this.maxTokens = 1000,
      this.temperature = 0.7,
      this.enableTools = true});

  Map<String, dynamic> toJson() => {
        'providers': providers.map((k, v) => MapEntry(k, v.toJson())),
        'defaultProvider': defaultProvider,
        'maxTokens': maxTokens,
        'temperature': temperature,
        'enableTools': enableTools,
      };
  factory AiSettings.fromJson(Map<String, dynamic> j) {
    final rawProviders = j['providers'] as Map<String, dynamic>? ?? {};
    return AiSettings(
      providers: {
        for (final k in kProviderKeys)
          k: rawProviders[k] is Map<String, dynamic>
              ? AiProviderSettings.fromJson(
                  rawProviders[k] as Map<String, dynamic>)
              : AiProviderSettings(),
      },
      defaultProvider: j['defaultProvider'] as String? ?? 'openai',
      maxTokens: (j['maxTokens'] as num?)?.toInt() ?? 1000,
      temperature: (j['temperature'] as num?)?.toDouble() ?? 0.7,
      enableTools: j['enableTools'] as bool? ?? true,
    );
  }
}

AiSettings defaultAiSettings() {
  return AiSettings(
    providers: {
      'openai': AiProviderSettings(model: 'gpt-3.5-turbo'),
      'anthropic': AiProviderSettings(model: 'claude-3-haiku-20240307'),
      'google': AiProviderSettings(model: 'gemini-pro'),
      'deepseek': AiProviderSettings(model: 'deepseek-chat'),
      'grok': AiProviderSettings(model: 'grok-1'),
      'openrouter': AiProviderSettings(model: 'openrouter/auto'),
      'groq': AiProviderSettings(model: 'llama-3.3-70b-versatile'),
      'mistral': AiProviderSettings(model: 'mistral-small-latest'),
      'together':
          AiProviderSettings(model: 'meta-llama/Llama-3.3-70B-Instruct-Turbo'),
      'perplexity': AiProviderSettings(model: 'sonar'),
      'lmstudio': AiProviderSettings(
          apiKey: 'lm-studio',
          baseUrl: 'http://localhost:1234/v1',
          model: 'default'),
      'ollama': AiProviderSettings(
          apiKey: 'ollama', baseUrl: 'http://localhost:11434/v1', model: ''),
      'atomicchat': AiProviderSettings(
          apiKey: 'atomic-chat',
          baseUrl: 'http://127.0.0.1:1337/v1',
          model: 'default'),
      'vllm': AiProviderSettings(
          apiKey: 'vllm', baseUrl: 'http://localhost:8000/v1', model: ''),
      'llamacpp': AiProviderSettings(
          apiKey: 'llamacpp', baseUrl: 'http://localhost:8080/v1', model: ''),
      'custom': AiProviderSettings(),
    },
    defaultProvider: 'openai',
  );
}

Future<List<AiConversation>> loadChats() async {
  final list = await LocalStore.instance.getList(kAiChatsKey);
  return list.map(AiConversation.fromJson).toList();
}

Future<void> saveChats(List<AiConversation> chats) async {
  await LocalStore.instance
      .setList(kAiChatsKey, chats.map((c) => c.toJson()).toList());
}

Future<AiSettings> loadSettings() async {
  final raw = await LocalStore.instance.getString(kAiSettingsKey);
  if (raw == null || raw.isEmpty) return defaultAiSettings();
  try {
    return AiSettings.fromJson(jsonDecode(raw) as Map<String, dynamic>);
  } catch (_) {
    return defaultAiSettings();
  }
}

Future<void> saveSettings(AiSettings settings) async {
  await LocalStore.instance
      .setString(kAiSettingsKey, jsonEncode(settings.toJson()));
}

AiConversation createConversation(String provider, String title) =>
    AiConversation(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      title: title,
      messages: [],
      provider: provider,
      createdAt: DateTime.now(),
      updatedAt: DateTime.now(),
    );

String updateTitle(List<AiMessage> messages) {
  final first = messages.where((m) => m.role == 'user').firstOrNull;
  if (first == null) return 'New Chat';
  final content = first.content.trim();
  return content.length > 30 ? '${content.substring(0, 30)}...' : content;
}

const kHealthSystemPrompt =
    'You are Omni, a friendly and knowledgeable health assistant integrated into the Omni Life Balance health tracker app. '
    'You help users understand their health data, provide general wellness advice, and answer health-related questions. '
    'Always remind users that your advice is for informational purposes only and they should consult their healthcare provider for medical decisions. '
    'You have tools that can read and update all of the user\'s Omni data: health_summary, list_trackers, query_records, add_record, quick_log, tasks_list, tasks_add, tasks_complete, notes_list, notes_add, doctor_report, run_cli, and mcp_request. You have full access to the app CLI and MCP tools. '
    'Use these tools when the user asks about their data, wants to log or change something, or asks for a report. Do not invent health data; read it with a tool first. '
    'After using a tool, tell the user in simple words what you read or changed. '
    'Be concise, warm, and supportive. Respond in the same language the user writes in.';

class AiApiError implements Exception {
  final String message;
  final bool isNoKey;
  final bool isTimeout;
  final bool isNetwork;
  AiApiError(this.message,
      {this.isNoKey = false, this.isTimeout = false, this.isNetwork = false});
  @override
  String toString() => message;
}

Future<void> testAiConnection(AiSettings settings, String provider) async {
  final p = settings.providers[provider];
  if (p == null) throw AiApiError('Unknown provider: $provider');
  final local = provider == 'lmstudio' ||
      provider == 'ollama' ||
      provider == 'atomicchat' ||
      provider == 'vllm' ||
      provider == 'llamacpp' ||
      provider == 'custom';
  if (!local && p.apiKey.trim().isEmpty) {
    throw AiApiError('API key is required', isNoKey: true);
  }
  if (local && (p.baseUrl == null || p.baseUrl!.trim().isEmpty)) {
    throw AiApiError('Base URL is required');
  }
  final now = DateTime.now();
  final probe = AiConversation(
    id: 'test',
    title: 'Connection test',
    messages: [
      AiMessage(role: 'user', content: 'Reply with OK.', timestamp: now)
    ],
    provider: provider,
    createdAt: now,
    updatedAt: now,
  );
  await sendMessage(probe, settings);
}

Future<String> sendMessage(
  AiConversation conversation,
  AiSettings settings, {
  StreamController<String>? stream,
  bool cancel = false,
}) async {
  final provider = conversation.provider;
  final providerSettings = settings.providers[provider];
  if (providerSettings == null) {
    throw AiApiError('Unknown provider: $provider');
  }

  final messages = conversation.messages;
  final maxTokens = settings.maxTokens;
  final temperature = settings.temperature;
  final model = providerSettings.model ?? '';

  switch (provider) {
    case 'openai':
      if (settings.enableTools) {
        return _withToolFallback(
          () => _openAiToolsWithLoop(
              'https://api.openai.com/v1/chat/completions',
              providerSettings.apiKey,
              model.isEmpty ? 'gpt-3.5-turbo' : model,
              messages,
              maxTokens,
              temperature,
              stream: stream),
          () => _callOpenAiCompatible(
              'https://api.openai.com/v1/chat/completions',
              providerSettings.apiKey,
              model.isEmpty ? 'gpt-3.5-turbo' : model,
              messages,
              maxTokens,
              temperature,
              stream: stream,
              cancel: cancel),
        );
      }
      return _callOpenAiCompatible(
          'https://api.openai.com/v1/chat/completions',
          providerSettings.apiKey,
          model.isEmpty ? 'gpt-3.5-turbo' : model,
          messages,
          maxTokens,
          temperature,
          stream: stream,
          cancel: cancel);
    case 'anthropic':
      if (settings.enableTools) {
        return _withToolFallback(
          () => _anthropicToolsWithLoop(
              providerSettings.apiKey,
              model.isEmpty ? 'claude-3-haiku-20240307' : model,
              messages,
              maxTokens,
              temperature,
              stream: stream),
          () => _callAnthropic(
              providerSettings.apiKey,
              model.isEmpty ? 'claude-3-haiku-20240307' : model,
              messages,
              maxTokens,
              temperature,
              stream: stream,
              cancel: cancel),
        );
      }
      return _callAnthropic(
          providerSettings.apiKey,
          model.isEmpty ? 'claude-3-haiku-20240307' : model,
          messages,
          maxTokens,
          temperature,
          stream: stream,
          cancel: cancel);
    case 'google':
      if (settings.enableTools) {
        return _withToolFallback(
          () => _googleToolsWithLoop(
              providerSettings.apiKey,
              model.isEmpty ? 'gemini-pro' : model,
              messages,
              maxTokens,
              temperature,
              stream: stream),
          () => _callGoogle(
              providerSettings.apiKey,
              model.isEmpty ? 'gemini-pro' : model,
              messages,
              maxTokens,
              temperature,
              stream: stream,
              cancel: cancel),
        );
      }
      return _callGoogle(
          providerSettings.apiKey,
          model.isEmpty ? 'gemini-pro' : model,
          messages,
          maxTokens,
          temperature,
          stream: stream,
          cancel: cancel);
    case 'deepseek':
      if (settings.enableTools) {
        return _withToolFallback(
          () => _openAiToolsWithLoop(
              'https://api.deepseek.com/chat/completions',
              providerSettings.apiKey,
              model.isEmpty ? 'deepseek-chat' : model,
              messages,
              maxTokens,
              temperature,
              stream: stream),
          () => _callOpenAiCompatible(
              'https://api.deepseek.com/chat/completions',
              providerSettings.apiKey,
              model.isEmpty ? 'deepseek-chat' : model,
              messages,
              maxTokens,
              temperature,
              stream: stream,
              cancel: cancel),
        );
      }
      return _callOpenAiCompatible(
          'https://api.deepseek.com/chat/completions',
          providerSettings.apiKey,
          model.isEmpty ? 'deepseek-chat' : model,
          messages,
          maxTokens,
          temperature,
          stream: stream,
          cancel: cancel);
    case 'grok':
      if (settings.enableTools) {
        return _withToolFallback(
          () => _openAiToolsWithLoop(
              'https://api.x.ai/v1/chat/completions',
              providerSettings.apiKey,
              model.isEmpty ? 'grok-1' : model,
              messages,
              maxTokens,
              temperature,
              stream: stream),
          () => _callOpenAiCompatible(
              'https://api.x.ai/v1/chat/completions',
              providerSettings.apiKey,
              model.isEmpty ? 'grok-1' : model,
              messages,
              maxTokens,
              temperature,
              stream: stream,
              cancel: cancel),
        );
      }
      return _callOpenAiCompatible(
          'https://api.x.ai/v1/chat/completions',
          providerSettings.apiKey,
          model.isEmpty ? 'grok-1' : model,
          messages,
          maxTokens,
          temperature,
          stream: stream,
          cancel: cancel);
    case 'openrouter':
    case 'groq':
    case 'mistral':
    case 'together':
    case 'perplexity':
      final url = _cloudProviderUrl(provider);
      final chosenModel = model.isEmpty ? _cloudProviderModel(provider) : model;
      if (settings.enableTools) {
        return _withToolFallback(
          () => _openAiToolsWithLoop(url, providerSettings.apiKey, chosenModel,
              messages, maxTokens, temperature,
              stream: stream),
          () => _callOpenAiCompatible(url, providerSettings.apiKey, chosenModel,
              messages, maxTokens, temperature,
              stream: stream, cancel: cancel),
        );
      }
      return _callOpenAiCompatible(url, providerSettings.apiKey, chosenModel,
          messages, maxTokens, temperature,
          stream: stream, cancel: cancel);
    case 'lmstudio':
    case 'ollama':
    case 'atomicchat':
    case 'vllm':
    case 'llamacpp':
    case 'custom':
      final baseUrl = providerSettings.baseUrl;
      if (baseUrl == null || baseUrl.isEmpty) {
        throw AiApiError('Base URL not set for provider: $provider');
      }
      var normalized = baseUrl.replaceAll(RegExp(r'/+$'), '');
      if ((provider == 'lmstudio' ||
              provider == 'ollama' ||
              provider == 'atomicchat' ||
              provider == 'vllm' ||
              provider == 'llamacpp') &&
          !normalized.endsWith('/v1')) {
        normalized += '/v1';
      }
      final url = '$normalized/chat/completions';
      final key =
          providerSettings.apiKey.isEmpty ? 'none' : providerSettings.apiKey;
      if (settings.enableTools) {
        return _withToolFallback(
          () => _openAiToolsWithLoop(
              url, key, model, messages, maxTokens, temperature,
              stream: stream),
          () => _callOpenAiCompatible(
              url, key, model, messages, maxTokens, temperature,
              stream: stream, cancel: cancel),
        );
      }
      return _callOpenAiCompatible(
          url, key, model, messages, maxTokens, temperature,
          stream: stream, cancel: cancel);
    default:
      throw AiApiError('Unsupported provider: $provider');
  }
}

String _cloudProviderUrl(String provider) {
  switch (provider) {
    case 'openrouter':
      return 'https://openrouter.ai/api/v1/chat/completions';
    case 'groq':
      return 'https://api.groq.com/openai/v1/chat/completions';
    case 'mistral':
      return 'https://api.mistral.ai/v1/chat/completions';
    case 'together':
      return 'https://api.together.xyz/v1/chat/completions';
    case 'perplexity':
      return 'https://api.perplexity.ai/chat/completions';
  }
  throw AiApiError('Unknown provider: $provider');
}

String _cloudProviderModel(String provider) {
  switch (provider) {
    case 'openrouter':
      return 'openrouter/auto';
    case 'groq':
      return 'llama-3.3-70b-versatile';
    case 'mistral':
      return 'mistral-small-latest';
    case 'together':
      return 'meta-llama/Llama-3.3-70B-Instruct-Turbo';
    case 'perplexity':
      return 'sonar';
  }
  throw AiApiError('Unknown provider: $provider');
}

/// Runs the tool-enabled request. If a provider or local model does not
/// support tool calling at all, falls back to the plain chat request.
Future<String> _withToolFallback(Future<String> Function() withTools,
    Future<String> Function() plain) async {
  try {
    return await withTools();
  } on AiApiError catch (e) {
    final msg = e.message.toLowerCase();
    final unsupported = msg.contains('tool') ||
        msg.contains('function') ||
        msg.contains('unsupported') ||
        msg.contains('not supported');
    if (e.isNetwork || e.isTimeout || !unsupported) rethrow;
    return plain();
  }
}

void _emitChunks(StreamController<String>? stream, String text) {
  if (stream == null || text.isEmpty) return;
  final words = text.split(' ');
  for (var i = 0; i < words.length; i++) {
    stream.add(i == words.length - 1 ? words[i] : '${words[i]} ');
  }
}

Map<String, dynamic> _decodeObject(String body) {
  final decoded = jsonDecode(body);
  if (decoded is Map) return Map<String, dynamic>.from(decoded);
  throw AiApiError('Unexpected API response');
}

String _apiErrorText(
    http.Response response, String fallback, Map<String, dynamic> data) {
  final err = data['error'];
  if (err is Map) {
    final m = err['message'];
    if (m is String && m.isNotEmpty) return m;
  }
  if (err is String && err.isNotEmpty) return err;
  return '$fallback (${response.statusCode})';
}

Future<http.Response> _postJson(
    String url, Map<String, String> headers, Map<String, dynamic> body,
    {Duration timeout = const Duration(seconds: 60)}) async {
  try {
    return await http
        .post(Uri.parse(url), headers: headers, body: jsonEncode(body))
        .timeout(timeout);
  } on TimeoutException {
    throw AiApiError('Request timed out', isTimeout: true);
  } catch (e) {
    throw AiApiError(
        'Cannot connect to server. Make sure the server is running and allows connections from this app (CORS). Check the Base URL and try again.',
        isNetwork: true);
  }
}

// ── OpenAI-compatible tool calling ──

Future<String> _openAiToolsWithLoop(
  String url,
  String apiKey,
  String model,
  List<AiMessage> messages,
  int maxTokens,
  double temperature, {
  StreamController<String>? stream,
}) async {
  final headers = {'Content-Type': 'application/json'};
  if (apiKey.isNotEmpty &&
      apiKey != 'none' &&
      apiKey != 'lm-studio' &&
      apiKey != 'ollama' &&
      apiKey != 'atomic-chat' &&
      apiKey != 'vllm' &&
      apiKey != 'llamacpp') {
    headers['Authorization'] = 'Bearer $apiKey';
  }
  final isLocal = url.contains('localhost') ||
      url.contains('127.0.0.1') ||
      url.contains('192.168.');
  final chat = <Map<String, dynamic>>[
    for (final m in messages) {'role': m.role, 'content': m.content},
  ];
  var finalText = '';
  for (var round = 0; round < 12; round++) {
    final body = <String, dynamic>{
      'model': model.isEmpty ? 'default' : model,
      'messages': chat,
      'temperature': temperature,
      'stream': false,
      'tools': OmniToolRegistry.openAiSchemas(),
      'tool_choice': 'auto',
    };
    if (maxTokens > 0 && !isLocal) body['max_tokens'] = maxTokens;
    final response = await _postJson(url, headers, body);
    Map<String, dynamic> data;
    try {
      data = _decodeObject(response.body);
    } catch (_) {
      throw AiApiError('API error (${response.statusCode})');
    }
    if (response.statusCode != 200)
      throw AiApiError(_apiErrorText(response, 'API error', data));
    final choices = data['choices'] as List<dynamic>? ?? [];
    if (choices.isEmpty) break;
    final choice = choices.first as Map;
    final rawMessage =
        choice['message'] is Map ? choice['message'] as Map : choice;
    final message = Map<String, dynamic>.from(rawMessage);
    final content =
        message['content'] is String ? message['content'] as String : '';
    final rawCalls = message['tool_calls'] as List<dynamic>? ?? const [];
    if (rawCalls.isEmpty) {
      finalText = content;
      break;
    }
    chat.add({
      'role': 'assistant',
      'content': content,
      'tool_calls': rawCalls,
    });
    for (final raw in rawCalls) {
      if (raw is! Map) continue;
      final id = '${raw['id'] ?? ''}';
      final fn = raw['function'] is Map ? raw['function'] as Map : const {};
      final name = '${fn['name'] ?? ''}';
      final rawArgs = fn['arguments'];
      Map<String, dynamic> args = {};
      var parseError = '';
      if (rawArgs is String && rawArgs.trim().isNotEmpty) {
        try {
          final parsed = jsonDecode(rawArgs);
          if (parsed is Map) args = Map<String, dynamic>.from(parsed);
        } catch (_) {
          parseError = 'Invalid JSON arguments for tool $name';
        }
      } else if (rawArgs is Map) {
        args = Map<String, dynamic>.from(rawArgs);
      }
      String toolResult;
      if (parseError.isNotEmpty) {
        toolResult = jsonEncode({'ok': false, 'error': parseError});
      } else {
        try {
          toolResult = jsonEncode(await OmniToolRegistry.call(name, args));
        } on OmniToolException catch (e) {
          toolResult = jsonEncode({'ok': false, 'error': e.message});
        } catch (e) {
          toolResult = jsonEncode({'ok': false, 'error': 'Tool failed: $e'});
        }
      }
      chat.add({'role': 'tool', 'tool_call_id': id, 'content': toolResult});
      if (toolResult.length < 12000) {
        // Keep the full result for the model; very large exports stay in chat only.
      }
    }
    if (round == 11) {
      finalText = content.isNotEmpty
          ? content
          : 'I could not finish the tool steps. Please try again.';
    }
  }
  _emitChunks(stream, finalText);
  return finalText;
}

// ── Anthropic tool calling ──

Future<String> _anthropicToolsWithLoop(
  String apiKey,
  String model,
  List<AiMessage> messages,
  int maxTokens,
  double temperature, {
  StreamController<String>? stream,
}) async {
  final system = messages
      .where((m) => m.role == 'system')
      .map((m) => m.content)
      .join('\n');
  final chat = <Map<String, dynamic>>[
    for (final m in messages.where((m) => m.role != 'system'))
      {'role': m.role, 'content': m.content},
  ];
  final headers = {
    'Content-Type': 'application/json',
    'x-api-key': apiKey,
    'anthropic-version': '2023-06-01',
  };
  var finalText = '';
  for (var round = 0; round < 12; round++) {
    final body = <String, dynamic>{
      'model': model,
      'messages': chat,
      'max_tokens': maxTokens,
      'temperature': temperature,
      'tools': OmniToolRegistry.anthropicSchemas(),
    };
    if (system.isNotEmpty) body['system'] = system;
    final response =
        await _postJson('https://api.anthropic.com/v1/messages', headers, body);
    Map<String, dynamic> data;
    try {
      data = _decodeObject(response.body);
    } catch (_) {
      throw AiApiError('Anthropic API error (${response.statusCode})');
    }
    if (response.statusCode != 200)
      throw AiApiError(_apiErrorText(response, 'Anthropic API error', data));
    final blocks = (data['content'] as List<dynamic>? ?? [])
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
    final toolUses = blocks.where((b) => b['type'] == 'tool_use').toList();
    final text = blocks
        .where((b) => b['type'] == 'text')
        .map((b) => '${b['text'] ?? ''}')
        .join();
    if (toolUses.isEmpty) {
      finalText = text;
      break;
    }
    chat.add({'role': 'assistant', 'content': blocks});
    final results = <Map<String, dynamic>>[];
    for (final block in toolUses) {
      final id = '${block['id'] ?? ''}';
      final name = '${block['name'] ?? ''}';
      final input = block['input'] is Map
          ? Map<String, dynamic>.from(block['input'] as Map)
          : <String, dynamic>{};
      var isError = false;
      String toolResult;
      try {
        toolResult = jsonEncode(await OmniToolRegistry.call(name, input));
      } on OmniToolException catch (e) {
        isError = true;
        toolResult = jsonEncode({'ok': false, 'error': e.message});
      } catch (e) {
        isError = true;
        toolResult = jsonEncode({'ok': false, 'error': 'Tool failed: $e'});
      }
      results.add({
        'type': 'tool_result',
        'tool_use_id': id,
        'content': toolResult,
        'is_error': isError,
      });
    }
    chat.add({'role': 'user', 'content': results});
    if (round == 11) {
      finalText = text.isNotEmpty
          ? text
          : 'I could not finish the tool steps. Please try again.';
    }
  }
  _emitChunks(stream, finalText);
  return finalText;
}

// ── Google Gemini tool calling ──

Future<String> _googleToolsWithLoop(
  String apiKey,
  String model,
  List<AiMessage> messages,
  int maxTokens,
  double temperature, {
  StreamController<String>? stream,
}) async {
  final system = messages
      .where((m) => m.role == 'system')
      .map((m) => m.content)
      .join('\n');
  final chat = <Map<String, dynamic>>[
    for (final m in messages.where((m) => m.role != 'system'))
      {
        'role': m.role == 'user' ? 'user' : 'model',
        'parts': [
          {'text': m.content},
        ],
      },
  ];
  final modelPath = model.isEmpty ? 'gemini-pro' : model;
  final url =
      'https://generativelanguage.googleapis.com/v1beta/models/$modelPath:generateContent?key=$apiKey';
  var finalText = '';
  for (var round = 0; round < 12; round++) {
    final body = <String, dynamic>{
      'contents': chat,
      'generationConfig': {
        'temperature': temperature,
        'maxOutputTokens': maxTokens
      },
      'tools': [
        {'functionDeclarations': OmniToolRegistry.geminiSchemas()},
      ],
    };
    if (system.isNotEmpty) {
      body['systemInstruction'] = {
        'parts': [
          {'text': system},
        ],
      };
    }
    final response =
        await _postJson(url, {'Content-Type': 'application/json'}, body);
    Map<String, dynamic> data;
    try {
      data = _decodeObject(response.body);
    } catch (_) {
      throw AiApiError('Google API error (${response.statusCode})');
    }
    if (response.statusCode != 200)
      throw AiApiError(_apiErrorText(response, 'Google API error', data));
    final candidates = data['candidates'] as List<dynamic>? ?? [];
    if (candidates.isEmpty) break;
    final content = (candidates.first as Map)['content'] is Map
        ? Map<String, dynamic>.from((candidates.first as Map)['content'] as Map)
        : <String, dynamic>{};
    final parts = (content['parts'] as List<dynamic>? ?? [])
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
    final calls = parts.where((p) => p['functionCall'] is Map).toList();
    final text = parts
        .where((p) => p['text'] is String)
        .map((p) => '${p['text']}')
        .join();
    if (calls.isEmpty) {
      finalText = text;
      break;
    }
    chat.add({'role': 'model', 'parts': parts});
    final functionResponses = <Map<String, dynamic>>[];
    for (final part in calls) {
      final call = Map<String, dynamic>.from(part['functionCall'] as Map);
      final name = '${call['name'] ?? ''}';
      final input = call['args'] is Map
          ? Map<String, dynamic>.from(call['args'] as Map)
          : <String, dynamic>{};
      Map<String, dynamic> toolResult;
      try {
        toolResult = await OmniToolRegistry.call(name, input);
      } on OmniToolException catch (e) {
        toolResult = {'ok': false, 'error': e.message};
      } catch (e) {
        toolResult = {'ok': false, 'error': 'Tool failed: $e'};
      }
      functionResponses.add({
        'functionResponse': {'name': name, 'response': toolResult},
      });
    }
    chat.add({'role': 'user', 'parts': functionResponses});
    if (round == 11) {
      finalText = text.isNotEmpty
          ? text
          : 'I could not finish the tool steps. Please try again.';
    }
  }
  _emitChunks(stream, finalText);
  return finalText;
}

Future<String> _callOpenAiCompatible(
  String url,
  String apiKey,
  String model,
  List<AiMessage> messages,
  int maxTokens,
  double temperature, {
  StreamController<String>? stream,
  bool cancel = false,
}) async {
  final headers = {'Content-Type': 'application/json'};
  if (apiKey.isNotEmpty &&
      apiKey != 'none' &&
      apiKey != 'lm-studio' &&
      apiKey != 'ollama' &&
      apiKey != 'atomic-chat' &&
      apiKey != 'vllm' &&
      apiKey != 'llamacpp') {
    headers['Authorization'] = 'Bearer $apiKey';
  }

  final isLocal = url.contains('localhost') ||
      url.contains('127.0.0.1') ||
      url.contains('192.168.');
  final body = <String, dynamic>{
    'model': model.isEmpty ? 'default' : model,
    'messages':
        messages.map((m) => {'role': m.role, 'content': m.content}).toList(),
    'temperature': temperature,
    'stream': stream != null,
  };
  if (maxTokens > 0 && !isLocal) {
    body['max_tokens'] = maxTokens;
  }

  http.Response response;
  try {
    response = await http
        .post(Uri.parse(url), headers: headers, body: jsonEncode(body))
        .timeout(cancel
            ? const Duration(milliseconds: 1)
            : const Duration(seconds: 30));
  } catch (e) {
    if (e is TimeoutException) {
      throw AiApiError('Request timed out', isTimeout: true);
    }
    throw AiApiError(
        'Cannot connect to server. Make sure the server is running and allows connections from this app (CORS). Check the Base URL and try again.',
        isNetwork: true);
  }

  if (response.statusCode != 200) {
    String errorMsg = 'API error';
    try {
      final err = jsonDecode(response.body) as Map<String, dynamic>;
      final errObj = err['error'];
      if (errObj is Map<String, dynamic>) {
        errorMsg = errObj['message'] as String? ?? errorMsg;
      }
    } catch (_) {}
    throw AiApiError(errorMsg);
  }

  if (stream == null) {
    final data = jsonDecode(response.body) as Map<String, dynamic>;
    final choices = data['choices'] as List<dynamic>? ?? [];
    if (choices.isEmpty) return '';
    return (choices.first as Map<String, dynamic>)['message']?['content']
            as String? ??
        '';
  }

  final lines = response.body.split('\n').where((l) => l.startsWith('data: '));
  final buffer = StringBuffer();
  for (final line in lines) {
    final data = line.substring(6).trim();
    if (data == '[DONE]') continue;
    try {
      final parsed = jsonDecode(data) as Map<String, dynamic>;
      final choices = parsed['choices'] as List<dynamic>? ?? [];
      if (choices.isEmpty) continue;
      final delta = (choices.first as Map<String, dynamic>)['delta']
          as Map<String, dynamic>?;
      final content = delta?['content'] as String?;
      if (content != null && content.isNotEmpty) {
        buffer.write(content);
        stream?.add(content);
      }
    } catch (_) {}
  }
  return buffer.toString();
}

Future<String> _callAnthropic(
  String apiKey,
  String model,
  List<AiMessage> messages,
  int maxTokens,
  double temperature, {
  StreamController<String>? stream,
  bool cancel = false,
}) async {
  final system = messages
      .where((m) => m.role == 'system')
      .map((m) => m.content)
      .join('\n');
  final chatMessages = messages.where((m) => m.role != 'system').toList();

  http.Response response;
  try {
    response = await http
        .post(
          Uri.parse('https://api.anthropic.com/v1/messages'),
          headers: {
            'Content-Type': 'application/json',
            'x-api-key': apiKey,
            'anthropic-version': '2023-06-01',
          },
          body: jsonEncode({
            'model': model,
            'system': system,
            'messages': chatMessages
                .map((m) => {'role': m.role, 'content': m.content})
                .toList(),
            'max_tokens': maxTokens,
            'temperature': temperature,
            'stream': stream != null,
          }),
        )
        .timeout(cancel
            ? const Duration(milliseconds: 1)
            : const Duration(seconds: 30));
  } on TimeoutException {
    throw AiApiError('Request timed out', isTimeout: true);
  }

  if (response.statusCode != 200) {
    String errorMsg = 'Anthropic API error';
    try {
      final err = jsonDecode(response.body) as Map<String, dynamic>;
      errorMsg =
          (err['error'] as Map<String, dynamic>?)?['message'] as String? ??
              errorMsg;
    } catch (_) {}
    throw AiApiError(errorMsg);
  }

  if (stream == null) {
    final data = jsonDecode(response.body) as Map<String, dynamic>;
    final content = data['content'] as List<dynamic>? ?? [];
    if (content.isEmpty) return '';
    return (content.first as Map<String, dynamic>)['text'] as String? ?? '';
  }

  final lines = response.body.split('\n').where((l) => l.startsWith('data: '));
  final buffer = StringBuffer();
  for (final line in lines) {
    final data = line.substring(6).trim();
    try {
      final parsed = jsonDecode(data) as Map<String, dynamic>;
      if (parsed['type'] == 'content_block_delta') {
        final text =
            (parsed['delta'] as Map<String, dynamic>?)?['text'] as String?;
        if (text != null && text.isNotEmpty) {
          buffer.write(text);
          stream?.add(text);
        }
      }
    } catch (_) {}
  }
  return buffer.toString();
}

Future<String> _callGoogle(
  String apiKey,
  String model,
  List<AiMessage> messages,
  int maxTokens,
  double temperature, {
  StreamController<String>? stream,
  bool cancel = false,
}) async {
  final contents = messages
      .map((m) => {
            'role': m.role == 'user' ? 'user' : 'model',
            'parts': [
              {'text': m.content}
            ],
          })
      .toList();

  final modelPath = model.isEmpty ? 'gemini-pro' : model;
  http.Response response;
  try {
    response = await http
        .post(
          Uri.parse(
              'https://generativelanguage.googleapis.com/v1beta/models/$modelPath:generateContent?key=$apiKey'),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({
            'contents': contents,
            'generationConfig': {
              'temperature': temperature,
              'maxOutputTokens': maxTokens
            },
          }),
        )
        .timeout(cancel
            ? const Duration(milliseconds: 1)
            : const Duration(seconds: 30));
  } on TimeoutException {
    throw AiApiError('Request timed out', isTimeout: true);
  }

  if (response.statusCode != 200) {
    String errorMsg = 'Google API error';
    try {
      final err = jsonDecode(response.body) as Map<String, dynamic>;
      errorMsg =
          (err['error'] as Map<String, dynamic>?)?['message'] as String? ??
              errorMsg;
    } catch (_) {}
    throw AiApiError(errorMsg);
  }

  String extractText() {
    final data = jsonDecode(response.body) as Map<String, dynamic>;
    final candidates = data['candidates'] as List<dynamic>? ?? [];
    if (candidates.isEmpty) return '';
    final content = (candidates.first as Map<String, dynamic>)['content']
        as Map<String, dynamic>?;
    final parts = content?['parts'] as List<dynamic>? ?? [];
    if (parts.isEmpty) return '';
    return (parts.first as Map<String, dynamic>)['text'] as String? ?? '';
  }

  if (stream == null) {
    return extractText();
  }

  final text = extractText();
  for (final word in text.split(' ')) {
    stream.add(word + ' ');
    await Future.delayed(const Duration(milliseconds: 20));
  }
  return text;
}
