import 'dart:convert';

import 'omni_tools.dart';

/// JSON-RPC 2.0 handler for the Model Context Protocol (MCP).
///
/// Pure Dart so it can be tested and reused by any transport. The IO server
/// exposes it at POST /mcp; the web build cannot listen for connections.
class OmniMcpHandler {
  static const String serverName = 'omni';
  static const String serverVersion = '3.1.0';
  static const String defaultProtocolVersion = '2025-03-26';

  const OmniMcpHandler();

  /// Handles one JSON-RPC request. Returns null for notifications.
  Future<Map<String, dynamic>?> handle(Map<String, dynamic> request) async {
    final id = request['id'];
    final method = '${request['method'] ?? ''}';
    final params = request['params'] is Map ? Map<String, dynamic>.from(request['params'] as Map) : <String, dynamic>{};

    if (method.isEmpty || request['jsonrpc'] != '2.0') {
      if (id == null) return null;
      return _error(id, -32600, 'Invalid Request');
    }

    switch (method) {
      case 'initialize':
        final requested = '${params['protocolVersion'] ?? ''}';
        return _result(id, {
          'protocolVersion': requested.isEmpty ? defaultProtocolVersion : requested,
          'capabilities': {
            'tools': {'listChanged': false},
          },
          'serverInfo': {'name': serverName, 'version': serverVersion},
          'instructions': 'Omni local health tracker. Use tools to read and update health records, tasks, notes, and doctor reports for the user.',
        });
      case 'notifications/initialized':
      case 'notifications/cancelled':
        return null;
      case 'ping':
        return _result(id, {});
      case 'tools/list':
        return _result(id, {'tools': OmniToolRegistry.mcpSchemas()});
      case 'tools/call':
        final name = '${params['name'] ?? ''}';
        final args = params['arguments'] is Map ? Map<String, dynamic>.from(params['arguments'] as Map) : <String, dynamic>{};
        if (name.isEmpty) {
          if (id == null) return null;
          return _error(id, -32602, 'Tool name is required');
        }
        try {
          final result = await OmniToolRegistry.call(name, args);
          final isError = result['ok'] == false;
          return _result(id, {
            'content': [
              {'type': 'text', 'text': const JsonEncoder.withIndent('  ').convert(result)},
            ],
            'isError': isError,
          });
        } on OmniToolException catch (e) {
          return _result(id, {
            'content': [
              {'type': 'text', 'text': e.message},
            ],
            'isError': true,
          });
        } catch (e) {
          return _result(id, {
            'content': [
              {'type': 'text', 'text': 'Tool failed: $e'},
            ],
            'isError': true,
          });
        }
      case 'resources/list':
        return _result(id, {'resources': []});
      case 'prompts/list':
        return _result(id, {'prompts': []});
      default:
        if (method.startsWith('notifications/')) return null;
        return _error(id, -32601, 'Method not found: $method');
    }
  }

  Map<String, dynamic> _result(dynamic id, Map<String, dynamic> result) => {
        'jsonrpc': '2.0',
        'id': id ?? 0,
        'result': result,
      };

  Map<String, dynamic> _error(dynamic id, int code, String message) => {
        'jsonrpc': '2.0',
        'id': id ?? 0,
        'error': {'code': code, 'message': message},
      };
}
