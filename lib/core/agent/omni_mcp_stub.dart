/// Web stub: browsers cannot host a local MCP HTTP server.
class OmniMcpServer {
  OmniMcpServer._();
  static final OmniMcpServer instance = OmniMcpServer._();

  bool get isRunning => false;
  int get port => 8765;
  String get token => '';
  bool get allowLan => false;
  String get host => '127.0.0.1';
  String get url => 'http://127.0.0.1:$port/mcp';
  String? lastError = 'MCP server is available in the Android, Windows, macOS, and Linux apps.';

  Future<bool> start({int port = 8765, String token = '', bool allowLan = false}) async => false;
  Future<void> stop() async {}
}
