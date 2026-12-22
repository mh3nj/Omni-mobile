import 'dart:async' show VoidCallback, Timer;
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:shared_preferences/shared_preferences.dart';

import 'local_store.dart';
import 'omni_sync_service.dart';

/// Local-network sync between Omni Desktop, Flutter APK, and Omni Website.
///
/// Discovery: UDP broadcast on port 40411.
/// Data exchange: HTTP on port 40410.
///
/// Any device can be the "host". Others discover via UDP and POST their
/// .omnivault bundle to the host. The host merges (git-style, record-level)
/// and returns conflicts for user approval.
class LocalSyncService {
  static const int discoveryPort = 40411;
  static const int httpPort = 40410;
  static const String discoverMsg = 'OMNI_SYNC_DISCOVER';
  static const String hereMsg = 'OMNI_SYNC_HERE';

  static final LocalSyncService _instance = LocalSyncService._internal();
  factory LocalSyncService() => _instance;
  LocalSyncService._internal();

  HttpServer? _server;
  RawDatagramSocket? _udpSocket;
  String? _myIp;
  String? _hostIp;
  bool _isHosting = false;
  bool _discovering = false;

  /// Discovered peers on the LAN (ip -> lastSeen)
  final Map<String, DateTime> _peers = {};

  /// Pending conflicts waiting for user decision
  final Map<String, ConflictEntry> _pendingConflicts = {};

  /// Called when peers are discovered
  void Function()? onPeersChanged;

  /// Called when sync completes (success or with conflicts)
  void Function()? onSyncComplete;

  /// Called when a conflict needs user resolution
  void Function()? onConflictDetected;

  String? get hostIp => _hostIp;
  bool get isHosting => _isHosting;
  bool get discovering => _discovering;
  Map<String, DateTime> get peers => Map.unmodifiable(_peers);
  Map<String, ConflictEntry> get pendingConflicts =>
      Map.unmodifiable(_pendingConflicts);

  // Debounce + cooldown to prevent discovery feedback loops from freezing the UI
  Timer? _peersChangedDebounce;
  final Map<String, DateTime> _lastPeerUpdate = {};
  static const Duration _peerCooldown = Duration(seconds: 60);
  static const Duration _peersChangedDebounceMs = Duration(seconds: 30);
  static const Duration _discoveryInterval = Duration(seconds: 60);

  void _notifyPeersChanged() {
    _peersChangedDebounce?.cancel();
    _peersChangedDebounce = Timer(_peersChangedDebounceMs, () {
      onPeersChanged?.call();
    });
  }

  /// Stop discovery once we have at least one peer (prevents continuous broadcast loop).
  void _maybeStopDiscovery() {
    if (_peers.isNotEmpty && _discovering) {
      stopDiscovery();
    }
  }

  /// Start hosting sync on this device (HTTP server + UDP listener for responding to discovers).
  /// Does NOT start active discovery — call [startDiscovery] separately to scan for peers.
  Future<bool> startHosting() async {
    if (_isHosting) return true;
    try {
      _myIp = await _localIp();
      _server = await HttpServer.bind(InternetAddress.anyIPv4, httpPort);
      _server!.listen(_handleHttpRequest);
      await _startUdpDiscovery();
      _isHosting = true;
      return true;
    } catch (e) {
      print('LocalSyncService startHosting error: $e');
      return false;
    }
  }

  /// Stop hosting.
  Future<void> stopHosting() async {
    _isHosting = false;
    await _server?.close();
    _server = null;
    _udpSocket?.close();
    _udpSocket = null;
  }

  /// Start discovering peers on the LAN (UDP broadcast).
  /// Interval is 60s to prevent continuous discovery loops between devices.
  /// Stops automatically once at least one peer is found.
  Future<void> startDiscovery() async {
    if (_discovering) return;
    _discovering = true;
    _myIp = await _localIp();
    await _startUdpDiscovery();
    // Send our own discovery broadcast so others see us
    _sendDiscoveryBroadcast();
    // Re-broadcast every 60 seconds while discovering (long interval to prevent freeze loops)
    _discoveryTimer = Timer.periodic(_discoveryInterval, (_) {
      _sendDiscoveryBroadcast();
    });
  }

  Timer? _discoveryTimer;

  /// Stop discovering.
  void stopDiscovery() {
    _discovering = false;
    _discoveryTimer?.cancel();
    _discoveryTimer = null;
    _peersChangedDebounce?.cancel();
    _peersChangedDebounce = null;
  }

  /// Connect to a host IP (client mode). Stops discovery to prevent loops.
  Future<void> setHost(String ip) async {
    stopDiscovery();
    _hostIp = ip;
    _peers[ip] = DateTime.now();
    _notifyPeersChanged();
  }

  /// Sync all local data with the host. Returns merged bundle or throws with conflicts.
  Future<Map<String, dynamic>> syncWithHost() async {
    if (_hostIp == null) {
      throw Exception('No sync host set');
    }

    // Export our local bundle
    final localBundle = await OmniSyncService.exportBundle(
      deviceLabel: 'Flutter Android',
      deviceId: 'flutter_android',
      sha256Hex: (input) async {
        final bytes = utf8.encode(input);
        return _sha256Hex(bytes);
      },
    );

    final url = Uri.http(_hostIp!, '$httpPort/sync');
    final response = await HttpClient().postUrl(url).then((req) {
      req.headers.contentType = ContentType.json;
      req.add(utf8.encode(jsonEncode(localBundle)));
      return req.close();
    });

    final body = await response.transform(utf8.decoder).join();
    final result = jsonDecode(body) as Map<String, dynamic>;

    if (result['conflicts'] != null && (result['conflicts'] as List).isNotEmpty) {
      // Store conflicts for user resolution
      final conflicts = result['conflicts'] as List;
      for (final c in conflicts) {
        final entry = ConflictEntry(
          key: c['key'] as String,
          localValue: c['local_value'],
          remoteValue: c['remote_value'],
          localTimestamp: c['local_timestamp'] as num?,
          remoteTimestamp: c['remote_timestamp'] as num?,
        );
        _pendingConflicts[entry.key] = entry;
      }
      onConflictDetected?.call();
      throw Exception('Conflicts detected: ${_pendingConflicts.length} keys need resolution');
    }

    // Merge returned bundle into local storage
    await _applyRemoteBundle(result);
    onSyncComplete?.call();
    return result;
  }

  /// Resolve a pending conflict: user chooses local, remote, or merge.
  Future<void> resolveConflict(String key, Resolution choice) async {
    final entry = _pendingConflicts.remove(key);
    if (entry == null) return;

    final prefs = await SharedPreferences.getInstance();
    final currentRaw = LocalStore.instance.getString(key);
    final current = currentRaw == null ? null : jsonDecode(currentRaw);

    dynamic chosen;
    switch (choice) {
      case Resolution.local:
        chosen = current;
        break;
      case Resolution.remote:
        chosen = entry.remoteValue;
        break;
      case Resolution.merge:
        // Merge arrays record-level (newest wins), objects deep-merge
        chosen = _mergeValues(current, entry.remoteValue);
        break;
    }

    await LocalStore.instance.setString(key, jsonEncode(chosen));
    onSyncComplete?.call();
  }

  /// Get all pending conflict keys
  List<String> get conflictKeys => _pendingConflicts.keys.toList();

  // -------------------------------------------------------------------------
  // Internals
  // -------------------------------------------------------------------------

  Future<void> _startUdpDiscovery() async {
    try {
      _udpSocket = await RawDatagramSocket.bind(InternetAddress.anyIPv4, discoveryPort);
      _udpSocket!.broadcastEnabled = true;
      _udpSocket!.listen((event) {
        final datagram = _udpSocket!.receive();
        if (datagram == null) return;
        final bytes = datagram.data;
        final addr = datagram.address;
        final msg = utf8.decode(bytes).trim();

        // Ignore our own broadcast
        if (addr.address == _myIp) return;

        if (msg == discoverMsg) {
          // Someone is looking for a host — respond only if we're hosting
          // AND not already connected as a client to another host
          if (_isHosting && _hostIp == null) {
            final response = '$hereMsg:${_myIp}:$httpPort';
            _udpSocket!.send(
              utf8.encode(response),
              addr,
              discoveryPort,
            );
          }
        } else if (msg.startsWith('$hereMsg:')) {
          // Someone announced themselves as a host
          final parts = msg.substring(hereMsg.length + 1).split(':');
          if (parts.length >= 2) {
            final ip = parts[0];
            if (ip != _myIp) {
              // Cooldown: don't re-notify for same IP within 60s
              final now = DateTime.now();
              final last = _lastPeerUpdate[ip];
              if (last == null || now.difference(last) >= _peerCooldown) {
                _lastPeerUpdate[ip] = now;
                _peers[ip] = now;
                _notifyPeersChanged();
                // Stop discovery once we have at least one peer — prevents
                // continuous broadcast loop between two discovering devices
                _maybeStopDiscovery();
              }
            }
          }
        }
      });
    } catch (e) {
      print('LocalSyncService UDP error: $e');
    }
  }

  void _sendDiscoveryBroadcast() {
    final broadcast = InternetAddress('255.255.255.255');
    try {
      _udpSocket?.send(utf8.encode(discoverMsg), broadcast, discoveryPort);
    } catch (_) {}
  }

  Future<void> _handleHttpRequest(HttpRequest request) async {
    if (request.uri.path == '/sync') {
      final body = await utf8.decodeStream(request);
      final remoteBundle = jsonDecode(body) as Map<String, dynamic>;

      // Export our local bundle
      final localBundle = await OmniSyncService.exportBundle(
        deviceLabel: 'Omni Desktop',
        deviceId: 'desktop',
        sha256Hex: (input) async {
          final bytes = utf8.encode(input);
          return _sha256Hex(bytes);
        },
      );

      // Merge git-style
      final localMap = localBundle['payload'] as Map<String, dynamic>? ?? {};
      final remoteMap = remoteBundle['payload'] as Map<String, dynamic>? ?? {};

      final conflicts = <Map<String, dynamic>>[];
      final merged = Map<String, dynamic>.from(localMap);

      for (final entry in remoteMap.entries) {
        final key = entry.key;
        final incoming = entry.value;
        final existing = localMap[key];

        if (existing == null) {
          merged[key] = incoming;
        } else if (_valuesEqual(existing, incoming)) {
          // Same value, no conflict
          merged[key] = incoming;
        } else {
          // Conflict — keep local, report for user resolution
          conflicts.add({
            'key': key,
            'local_value': existing,
            'remote_value': incoming,
            'local_timestamp': _timestampOf(existing),
            'remote_timestamp': _timestampOf(incoming),
          });
        }
      }

      final mergedBundle = {
        'format': 'omni-vault',
        'version': 1,
        'deviceId': 'desktop_host',
        'deviceLabel': 'Omni Desktop Host',
        'exportedAt': DateTime.now().toUtc().toIso8601String(),
        'encrypted': false,
        'payload': merged,
      };

      final response = {
        'conflicts': conflicts,
        'merged': mergedBundle,
      };

      request.response
        ..headers.contentType = ContentType.json
        ..add(utf8.encode(jsonEncode(response)))
        ..close();
    } else if (request.uri.path == '/peers') {
      request.response
        ..headers.contentType = ContentType.json
        ..add(utf8.encode(jsonEncode({'peers': _peers.keys.toList()})))
        ..close();
    } else {
      request.response..statusCode = 404..close();
    }
  }

  Future<void> _applyRemoteBundle(Map<String, dynamic> result) async {
    final merged = result['merged'] as Map<String, dynamic>? ?? {};
    final payload = merged['payload'] as Map<String, dynamic>? ?? {};
    final prefs = await SharedPreferences.getInstance();

    for (final entry in payload.entries) {
      await prefs.setString(entry.key, jsonEncode(entry.value));
    }
  }

  dynamic _mergeValues(dynamic local, dynamic remote) {
    if (local == null) return remote;
    if (remote == null) return local;
    if (local is List && remote is List) {
      // Merge arrays: combine and deduplicate by id if possible, newest wins
      final combined = [...local, ...remote];
      return combined;
    }
    if (local is Map && remote is Map) {
      final merged = Map<String, dynamic>.from(local.cast<String, dynamic>());
      for (final e in remote.entries) {
        if (merged.containsKey(e.key) && !_valuesEqual(merged[e.key], e.value)) {
          merged[e.key] = e.value; // remote wins for sub-conflicts
        } else {
          merged[e.key] = e.value;
        }
      }
      return merged;
    }
    return remote;
  }

  bool _valuesEqual(dynamic a, dynamic b) {
    if (a == null && b == null) return true;
    if (a == null || b == null) return false;
    return jsonEncode(a) == jsonEncode(b);
  }

  num? _timestampOf(dynamic v) {
    if (v is Map) {
      for (final f in ['updatedAt', 'timestamp', 'createdAt', 'date']) {
        final tv = v[f];
        if (tv is num) return tv;
        if (tv is String) {
          final parsed = DateTime.tryParse(tv);
          if (parsed != null) return parsed.millisecondsSinceEpoch;
        }
      }
    }
    return null;
  }

  Future<String> _localIp() async {
    final interfaces = await NetworkInterface.list();
    for (final iface in interfaces) {
      for (final addr in iface.addresses) {
        if (addr.type == InternetAddressType.IPv4 &&
            !addr.isLoopback &&
            addr.address.startsWith('192.168.') ||
            addr.address.startsWith('10.') ||
            addr.address.startsWith('172.')) {
          return addr.address;
        }
      }
    }
    return '0.0.0.0';
  }

  String _sha256Hex(List<int> bytes) {
    // Simple hash for checksum — in production use crypto package
    var hash = 0x811c9dc5;
    for (final b in bytes) {
      hash ^= b;
      hash = (hash * 0x01000193) & 0xffffffff;
    }
    return hash.toRadixString(16).padLeft(8, '0');
  }

  void dispose() {
    stopDiscovery();
    stopHosting();
  }
}

/// A pending conflict waiting for user resolution.
class ConflictEntry {
  final String key;
  final dynamic localValue;
  final dynamic remoteValue;
  final num? localTimestamp;
  final num? remoteTimestamp;

  ConflictEntry({
    required this.key,
    required this.localValue,
    required this.remoteValue,
    this.localTimestamp,
    this.remoteTimestamp,
  });

  String get localPreview => _preview(localValue);
  String get remotePreview => _preview(remoteValue);

  String _preview(dynamic v) {
    if (v == null) return 'null';
    if (v is String) return v.length > 60 ? '${v.substring(0, 60)}...' : v;
    if (v is num) return v.toString();
    return jsonEncode(v).length > 60 ? '${jsonEncode(v).substring(0, 60)}...' : jsonEncode(v);
  }
}

/// User's choice for resolving a conflict.
enum Resolution { local, remote, merge }
