import 'package:pandora_actions/core/auth/session_store.dart';
import 'package:pandora_actions/core/auth/auth_session.dart';
import 'package:pandora_actions/core/runtime/client_endpoint.dart';

/// Test-only session storage; never wired into production.
class InMemorySessionStore implements SessionStore {
  final Map<ClientEndpoint, AuthSession> _sessions =
      <ClientEndpoint, AuthSession>{};

  int readCount = 0;
  int writeCount = 0;
  int clearCount = 0;

  bool contains(ClientEndpoint endpoint) => _sessions.containsKey(endpoint);

  @override
  Future<AuthSession?> read(ClientEndpoint endpoint) async {
    readCount++;
    return _sessions[endpoint];
  }

  @override
  Future<void> write(ClientEndpoint endpoint, AuthSession session) async {
    writeCount++;
    if (session.endpoint != endpoint) {
      throw ArgumentError('会话入口与写入入口不一致。');
    }
    _sessions[endpoint] = session;
  }

  @override
  Future<void> clear(ClientEndpoint endpoint) async {
    clearCount++;
    _sessions.remove(endpoint);
  }
}
