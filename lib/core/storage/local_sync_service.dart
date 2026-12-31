import 'dart:async';
import 'dart:convert';
import 'dart:io';

import '../services/data_portability.dart' show applySnapshot;
import 'local_store.dart';
import 'omni_sync_service.dart';

/// Direct local-network sync between Omni Desktop, Flutter Mobile and Omni Web.
///
/// Host: HTTP server on port 40410.
/// Client: POST /sync with a plain .omnivault bundle. The host merges both
/// sides, saves the merged data, and returns the merged bundle. The client
/// saves the returned bundle too. No UDP, no polling, no background loops.
class LocalSyncService {
  static const int httpPort = 40410;

  static final LocalSyncService _instance = LocalSyncService._internal();
  factory LocalSyncService() => _instance;
  LocalSyncService._internal();

  HttpServer? _server;
  String? _myIp;
  String? _hostIp;
  bool _isHosting = false;
  String? _lastErrorCode;

  /// Called after a successful sync.
  void Function()? onSyncComplete;

  String? get hostIp => _hostIp;
  String? get myIp => _myIp;
  String? get lastErrorCode => _lastErrorCode;
  bool get isHosting => _isHosting;
  String? get hostingAddress => _myIp == null ? null : '$_myIp:$httpPort';

  /// Start hosting sync on this device. Binds the HTTP server only.
  Future<bool> startHosting() async {
    if (_isHosting && _server != null) return true;
    _lastErrorCode = null;
    try {
      _myIp = await _localIp();
      _server = await HttpServer.bind(InternetAddress.anyIPv4, httpPort);
      _server!.listen(_handleHttpRequest);
      _isHosting = true;
      return true;
    } catch (e) {
      _lastErrorCode = 'port_busy';
      _server = null;
      _isHosting = false;
      return false;
    }
  }

  Future<void> stopHosting() async {
    _isHosting = false;
    try {
      await _server?.close(force: true);
    } catch (_) {}
    _server = null;
  }

  /// Normalize a host entered by the user. Accepts "192.168.1.2",
  /// "192.168.1.2:40410" or "http://192.168.1.2:40410/".
  String normalizeHost(String input) {
    var value = input.trim();
    if (value.isEmpty) throw const LocalSyncException('enter_host');
    if (value.contains('://')) value = value.substring(value.indexOf('://') + 3);
    value = value.split('/').first.trim();
    if (value.isEmpty) throw const LocalSyncException('enter_host');
    if (!RegExp(r'^[0-9a-zA-Z.\-]+(:\d+)?$').hasMatch(value)) {
      throw const LocalSyncException('invalid_host');
    }
    if (!value.contains(':')) value = '$value:$httpPort';
    final parts = value.split(':');
    final port = int.tryParse(parts[1]);
    if (parts[0].isEmpty || port == null || port <= 0 || port > 65535) {
      throw const LocalSyncException('invalid_host');
    }
    return '${parts[0]}:$port';
  }

  /// Full two-way sync with a host on the local network.
  Future<Map<String, int>> syncWithHostAddress(String input) async {
    final authority = normalizeHost(input);
    await LocalStore.instance.init();

    final localBundle = await OmniSyncService.exportBundle(
      deviceLabel: 'Omni Mobile',
      deviceId: 'flutter_android',
      sha256Hex: (text) async => _fnvHash(text),
    );
    final localPayload = _extractPayload(localBundle);

    final client = HttpClient()..connectionTimeout = const Duration(seconds: 8);
    try {
      final request = await client
          .postUrl(Uri.parse('http://$authority/sync'))
          .timeout(const Duration(seconds: 8));
      request.headers.contentType = ContentType.json;
      // Send an explicit Content-Length. Without it Dart uses chunked
      // transfer encoding, which the desktop sync host does not parse.
      final bodyBytes = utf8.encode(jsonEncode(localBundle));
      request.contentLength = bodyBytes.length;
      request.add(bodyBytes);
      final response = await request.close().timeout(const Duration(seconds: 25));
      final body = await response
          .transform(utf8.decoder)
          .join()
          .timeout(const Duration(seconds: 25));
      if (response.statusCode != 200) {
        throw _readError(body, response.statusCode);
      }
      dynamic decoded;
      try {
        decoded = jsonDecode(body);
      } catch (_) {
        throw const LocalSyncException('invalid_bundle');
      }
      final remotePayload = _extractPayload(decoded);
      if (remotePayload.isEmpty && localPayload.isNotEmpty) {
        throw const LocalSyncException('empty_payload');
      }
      final merged = OmniSyncService.mergeMaps(localPayload, remotePayload);
      await applySnapshot(merged);
      _hostIp = authority;

      var added = 0;
      var updated = 0;
      for (final entry in remotePayload.entries) {
        final before = localPayload[entry.key];
        if (before == null) {
          added++;
        } else if (jsonEncode(before) != jsonEncode(entry.value)) {
          updated++;
        }
      }
      onSyncComplete?.call();
      return {
        'keys': merged.length,
        'added': added,
        'updated': updated,
      };
    } on TimeoutException {
      throw const LocalSyncException('host_timeout');
    } on SocketException {
      throw const LocalSyncException('host_unreachable');
    } on HttpException {
      throw const LocalSyncException('host_unreachable');
    } on FormatException {
      throw const LocalSyncException('invalid_bundle');
    } finally {
      client.close(force: true);
    }
  }

  Future<Map<String, int>> syncWithHost() async {
    if (_hostIp == null) throw const LocalSyncException('enter_host');
    return syncWithHostAddress(_hostIp!);
  }

  // ---------------------------------------------------------------------------
  // Host HTTP server
  // ---------------------------------------------------------------------------

  Future<void> _handleHttpRequest(HttpRequest request) async {
    final response = request.response;
    _addCors(response);
    try {
      if (request.method == 'OPTIONS') {
        response.statusCode = 204;
        await response.close();
        return;
      }
      if (request.method == 'GET' && request.uri.path == '/ping') {
        await _sendJson(response, 200, {
          'name': 'omni-sync',
          'version': 1,
          'app': 'mobile',
          'deviceLabel': 'Omni Mobile',
          'port': httpPort,
        });
        return;
      }
      if (request.method == 'GET' && request.uri.path == '/peers') {
        await _sendJson(response, 200, {'peers': <String>[]});
        return;
      }
      if (request.method == 'POST' && request.uri.path == '/sync') {
        final body = await utf8.decoder.bind(request).join();
        dynamic remoteBundle;
        try {
          remoteBundle = jsonDecode(body);
        } catch (_) {
          throw const LocalSyncException('invalid_bundle');
        }
        final remotePayload = _extractPayload(remoteBundle);

        final hostBundle = await OmniSyncService.exportBundle(
          deviceLabel: 'Omni Mobile Host',
          deviceId: 'flutter_android_host',
          sha256Hex: (text) async => _fnvHash(text),
        );
        final hostPayload = _extractPayload(hostBundle);
        final merged = OmniSyncService.mergeMaps(hostPayload, remotePayload);
        await applySnapshot(merged);

        final payloadText = OmniSyncService.stableStringify(merged);
        await _sendJson(response, 200, {
          'format': OmniSyncService.formatId,
          'version': OmniSyncService.schemaVersion,
          'deviceId': 'flutter_android_host',
          'deviceLabel': 'Omni Mobile Host',
          'exportedAt': DateTime.now().toUtc().toIso8601String(),
          'encrypted': false,
          'checksum': _fnvHash(payloadText),
          'payload': payloadText,
        });
        return;
      }
      await _sendJson(response, 404, {'error': 'Not found'});
    } catch (e) {
      final code = e is LocalSyncException ? e.code : 'host_error';
      try {
        await _sendJson(response, 400, {'error': code});
      } catch (_) {}
    }
  }

  void _addCors(HttpResponse response) {
    response.headers.set('Access-Control-Allow-Origin', '*');
    response.headers.set('Access-Control-Allow-Methods', 'GET, POST, OPTIONS');
    response.headers.set('Access-Control-Allow-Headers', 'Content-Type');
    response.headers.set('Access-Control-Allow-Private-Network', 'true');
  }

  Future<void> _sendJson(HttpResponse response, int status, Map<String, dynamic> data) async {
    response.statusCode = status;
    response.headers.contentType = ContentType.json;
    response.write(jsonEncode(data));
    await response.close();
  }

  Map<String, dynamic> _extractPayload(dynamic raw) {
    if (raw is! Map) throw const LocalSyncException('invalid_bundle');
    if (raw['encrypted'] == true) {
      throw const LocalSyncException('encrypted_not_supported');
    }
    dynamic source = raw['payload'];
    if (source == null && raw['merged'] is Map) {
      final merged = raw['merged'] as Map;
      source = merged['payload'] ?? merged;
    }
    source ??= raw['data'];
    if (source == null) throw const LocalSyncException('empty_payload');
    if (source is String) {
      try {
        source = jsonDecode(source);
      } catch (_) {
        throw const LocalSyncException('invalid_bundle');
      }
    }
    if (source is! Map) throw const LocalSyncException('invalid_bundle');
    final out = <String, dynamic>{};
    for (final entry in source.entries) {
      final key = entry.key.toString();
      if (OmniSyncService.allowedSyncKeys.contains(key)) {
        out[key] = entry.value;
      }
    }
    return out;
  }

  LocalSyncException _readError(String body, int status) {
    try {
      final parsed = jsonDecode(body);
      if (parsed is Map && parsed['error'] is String) {
        final code = parsed['error'] as String;
        if (RegExp(r'^[a-z_]+$').hasMatch(code)) {
          return LocalSyncException(code, status: status);
        }
      }
    } catch (_) {}
    return LocalSyncException('http_status', status: status);
  }

  Future<String> _localIp() async {
    try {
      final interfaces = await NetworkInterface.list(type: InternetAddressType.IPv4);
      String? fallback;
      for (final iface in interfaces) {
        for (final addr in iface.addresses) {
          if (addr.isLoopback) continue;
          final ip = addr.address;
          if (ip.startsWith('192.168.') ||
              ip.startsWith('10.') ||
              RegExp(r'^172\.(1[6-9]|2\d|3[01])\.').hasMatch(ip)) {
            return ip;
          }
          fallback ??= ip;
        }
      }
      return fallback ?? '127.0.0.1';
    } catch (_) {
      return '127.0.0.1';
    }
  }

  String _fnvHash(String input) {
    var hash = 0x811c9dc5;
    for (final b in utf8.encode(input)) {
      hash ^= b;
      hash = (hash * 0x01000193) & 0xffffffff;
    }
    return hash.toRadixString(16).padLeft(8, '0');
  }

  void dispose() {
    stopHosting();
  }
}

/// Typed sync failure carrying a translation code (`sync.error_<code>`).
class LocalSyncException implements Exception {
  final String code;
  final int? status;
  const LocalSyncException(this.code, {this.status});

  @override
  String toString() => code;
}
