import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'omni_mcp_protocol.dart';

/// Local HTTP MCP server for Omni (JSON-RPC 2.0 over Streamable HTTP).
///
/// Endpoints:
///   GET  /health  -> status JSON
///   POST /mcp     -> MCP JSON-RPC (also accepts POST /)
class OmniMcpServer {
  OmniMcpServer._();
  static final OmniMcpServer instance = OmniMcpServer._();

  final OmniMcpHandler _handler = const OmniMcpHandler();
  HttpServer? _server;
  int _port = 8765;
  String _token = '';
  bool _allowLan = false;
  String? lastError;

  bool get isRunning => _server != null;
  int get port => _port;
  String get token => _token;
  bool get allowLan => _allowLan;
  String get host => _allowLan ? '0.0.0.0' : '127.0.0.1';
  String get url => 'http://127.0.0.1:$_port/mcp';

  Future<bool> start({int port = 8765, String token = '', bool allowLan = false}) async {
    await stop();
    lastError = null;
    if (port < 1024 || port > 65535) {
      lastError = 'Port must be between 1024 and 65535';
      return false;
    }
    try {
      final server = await HttpServer.bind(
        allowLan ? InternetAddress.anyIPv4 : InternetAddress.loopbackIPv4,
        port,
        shared: false,
      );
      _server = server;
      _port = port;
      _token = token.trim();
      _allowLan = allowLan;
      server.listen(_handle, onError: (_) {});
      return true;
    } catch (e) {
      lastError = e.toString();
      _server = null;
      return false;
    }
  }

  Future<void> stop() async {
    final server = _server;
    _server = null;
    if (server != null) {
      try {
        await server.close(force: true);
      } catch (_) {}
    }
  }

  Future<void> _handle(HttpRequest request) async {
    final response = request.response;
    response.headers.set('Access-Control-Allow-Origin', '*');
    response.headers.set('Access-Control-Allow-Methods', 'GET, POST, OPTIONS');
    response.headers.set('Access-Control-Allow-Headers', 'Content-Type, Authorization, X-Omni-Token, Mcp-Session-Id, MCP-Protocol-Version');

    if (request.method == 'OPTIONS') {
      response.statusCode = HttpStatus.noContent;
      await response.close();
      return;
    }

    final path = request.uri.path;
    if (request.method == 'GET' && (path == '/health' || path == '/')) {
      await _json(response, HttpStatus.ok, {
        'status': 'ok',
        'name': OmniMcpHandler.serverName,
        'version': OmniMcpHandler.serverVersion,
        'tools': 0,
        'mcp': '/mcp',
      });
      return;
    }

    if (request.method == 'POST' && (path == '/mcp' || path == '/')) {
      if (!_authorized(request)) {
        await _json(response, HttpStatus.unauthorized, {
          'jsonrpc': '2.0',
          'id': null,
          'error': {'code': -32001, 'message': 'Unauthorized: send X-Omni-Token or Authorization: Bearer <token>'},
        });
        return;
      }
      String body;
      try {
        body = await utf8.decoder.bind(request).join();
      } catch (_) {
        await _json(response, HttpStatus.badRequest, {
          'jsonrpc': '2.0',
          'id': null,
          'error': {'code': -32700, 'message': 'Parse error'},
        });
        return;
      }
      dynamic decoded;
      try {
        decoded = jsonDecode(body);
      } catch (_) {
        await _json(response, HttpStatus.badRequest, {
          'jsonrpc': '2.0',
          'id': null,
          'error': {'code': -32700, 'message': 'Parse error'},
        });
        return;
      }
      if (decoded is! Map) {
        await _json(response, HttpStatus.badRequest, [
          {
            'jsonrpc': '2.0',
            'id': null,
            'error': {'code': -32600, 'message': 'Invalid Request'},
          }
        ]);
        return;
      }
      final result = await _handler.handle(Map<String, dynamic>.from(decoded));
      if (result == null) {
        response.statusCode = HttpStatus.accepted;
        await response.close();
        return;
      }
      await _json(response, HttpStatus.ok, result);
      return;
    }

    await _json(response, HttpStatus.notFound, {
      'error': 'not_found',
      'message': 'Use POST /mcp for MCP JSON-RPC or GET /health for status.',
    });
  }

  bool _authorized(HttpRequest request) {
    if (_token.isEmpty) return true;
    final header = request.headers.value('x-omni-token') ?? '';
    if (header == _token) return true;
    final auth = request.headers.value('authorization') ?? '';
    return auth == 'Bearer $_token';
  }

  Future<void> _json(HttpResponse response, int status, Object body) async {
    response.statusCode = status;
    response.headers.contentType = ContentType.json;
    response.write(jsonEncode(body));
    await response.close();
  }
}
