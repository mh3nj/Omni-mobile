import 'dart:convert';

import 'package:google_sign_in/google_sign_in.dart';
import 'package:http/http.dart' as http;

class DriveBackupFile {
  final String id;
  final String name;
  final DateTime? createdAt;
  final int size;
  const DriveBackupFile({required this.id, required this.name, this.createdAt, this.size = 0});
}

class GoogleDriveService {
  static const _scope = 'https://www.googleapis.com/auth/drive.file';
  static const _folderName = 'Omni Backups';
  GoogleSignIn? _gsi;
  String? _token;
  String? _email;
  String? _folderId;

  bool get isConnected => _token != null;
  String? get email => _email;

  Future<void> connect(String clientId) async {
    _gsi = GoogleSignIn(scopes: [_scope], serverClientId: clientId.isEmpty ? null : clientId);
    var account = await _gsi!.signInSilently();
    account ??= await _gsi!.signIn();
    if (account == null) throw Exception('Sign in cancelled');
    final auth = await account.authentication;
    final token = auth.accessToken;
    if (token == null || token.isEmpty) throw Exception('No access token');
    _token = token;
    _email = account.email;
    _folderId = null;
  }

  Future<void> disconnect() async {
    try {
      await _gsi?.signOut();
    } catch (_) {}
    _gsi = null;
    _token = null;
    _email = null;
    _folderId = null;
  }

  Map<String, String> _headers() => {'Authorization': 'Bearer $_token'};

  Future<String> _ensureFolder() async {
    if (_folderId != null) return _folderId!;
    final q = Uri.encodeComponent("name='$_folderName' and mimeType='application/vnd.google-apps.folder' and trashed=false");
    final res = await http.get(Uri.parse('https://www.googleapis.com/drive/v3/files?q=$q&spaces=drive&fields=files(id,name)'), headers: _headers());
    if (res.statusCode != 200) throw Exception('Drive error ${res.statusCode}');
    final files = (jsonDecode(res.body)['files'] as List?) ?? [];
    if (files.isNotEmpty) {
      _folderId = (files.first as Map)['id'] as String;
      return _folderId!;
    }
    final create = await http.post(
      Uri.parse('https://www.googleapis.com/drive/v3/files?fields=id'),
      headers: {..._headers(), 'Content-Type': 'application/json'},
      body: jsonEncode({'name': _folderName, 'mimeType': 'application/vnd.google-apps.folder'}),
    );
    if (create.statusCode >= 300) throw Exception('Drive error ${create.statusCode}');
    _folderId = jsonDecode(create.body)['id'] as String;
    return _folderId!;
  }

  Future<List<DriveBackupFile>> listBackups() async {
    if (_token == null) throw Exception('Not connected');
    final folderId = await _ensureFolder();
    final q = Uri.encodeComponent("'$folderId' in parents and trashed=false");
    final res = await http.get(
      Uri.parse('https://www.googleapis.com/drive/v3/files?q=$q&orderBy=createdTime desc&fields=files(id,name,createdTime,modifiedTime,size)'),
      headers: _headers(),
    );
    if (res.statusCode != 200) throw Exception('Drive error ${res.statusCode}');
    final files = (jsonDecode(res.body)['files'] as List?) ?? [];
    return files.map((f) {
      final m = f as Map<String, dynamic>;
      return DriveBackupFile(
        id: m['id'] as String,
        name: m['name'] as String? ?? 'backup.json',
        createdAt: DateTime.tryParse((m['createdTime'] ?? m['modifiedTime'] ?? '') as String),
        size: int.tryParse('${m['size'] ?? 0}') ?? 0,
      );
    }).toList();
  }

  Future<void> uploadBackup(String filename, String jsonData) async {
    if (_token == null) throw Exception('Not connected');
    final folderId = await _ensureFolder();
    const boundary = 'omni_boundary_7f3a';
    final metadata = jsonEncode({'name': filename, 'parents': [folderId], 'mimeType': 'application/json'});
    final body = '--$boundary\r\nContent-Type: application/json; charset=UTF-8\r\n\r\n$metadata\r\n'
        '--$boundary\r\nContent-Type: application/json\r\n\r\n$jsonData\r\n'
        '--$boundary--';
    final res = await http.post(
      Uri.parse('https://www.googleapis.com/upload/drive/v3/files?uploadType=multipart&fields=id,name'),
      headers: {..._headers(), 'Content-Type': 'multipart/related; boundary=$boundary'},
      body: utf8.encode(body),
    );
    if (res.statusCode >= 300) throw Exception('Upload failed ${res.statusCode}');
  }

  Future<String> downloadBackup(String fileId) async {
    if (_token == null) throw Exception('Not connected');
    final res = await http.get(Uri.parse('https://www.googleapis.com/drive/v3/files/$fileId?alt=media'), headers: _headers());
    if (res.statusCode != 200) throw Exception('Download failed ${res.statusCode}');
    return utf8.decode(res.bodyBytes);
  }

  Future<void> deleteBackup(String fileId) async {
    if (_token == null) throw Exception('Not connected');
    final res = await http.delete(Uri.parse('https://www.googleapis.com/drive/v3/files/$fileId'), headers: _headers());
    if (res.statusCode >= 300) throw Exception('Delete failed ${res.statusCode}');
  }
}
