// WebSocket 接收端（移植 Android sync/WebSocketSyncClient.kt 的 Subscriber 模式）
// 流程：connect -> auth -> subscribe(房间) -> 接收 {sync, value, version}。
// version 只接受递增；断线后自动重连。
import 'dart:async';
import 'dart:convert';

import 'package:web_socket_channel/web_socket_channel.dart';

enum SyncStatus { connecting, connected, reconnecting, error }

typedef SyncListener = void Function(SyncStatus status, String? value, int? version);

class WebSocketSyncClient {
  WebSocketSyncClient({
    required this.wsUrl,
    required this.apiToken,
    required this.room,
    required SyncListener onEvent,
  }) : _onEvent = onEvent;

  final String wsUrl;
  final String apiToken;
  final String room;
  final SyncListener _onEvent;

  WebSocketChannel? _channel;
  StreamSubscription<dynamic>? _subscription;
  Timer? _reconnectTimer;
  bool _shouldRun = false;
  bool _authed = false;
  int _lastVersion = 0;
  bool _disposed = false;

  String get lastValue => _lastValue;
  String _lastValue = '0';
  bool get authed => _authed;

  void start() {
    _shouldRun = true;
    _connect();
  }

  void stop() {
    _shouldRun = false;
    _reconnectTimer?.cancel();
    _subscription?.cancel();
    _channel?.sink.close();
    _channel = null;
    _authed = false;
    _disposed = true;
  }

  void _connect() {
    if (!_shouldRun || _disposed) return;
    _onEvent(SyncStatus.connecting, null, null);
    try {
      _channel = WebSocketChannel.connect(Uri.parse(wsUrl));
    } catch (e) {
      _onEvent(SyncStatus.error, e.toString(), null);
      _scheduleReconnect();
      return;
    }
    _subscription = _channel!.stream.listen(
      _onMessage,
      onDone: () {
        _authed = false;
        if (!_shouldRun || _disposed) return;
        _onEvent(SyncStatus.reconnecting, null, null);
        _scheduleReconnect();
      },
      onError: (Object e) {
        _authed = false;
        if (!_shouldRun || _disposed) return;
        _onEvent(SyncStatus.error, e.toString(), null);
        _scheduleReconnect();
      },
    );
    _channel!.sink.add(jsonEncode({'action': 'auth', 'token': apiToken}));
  }

  void _onMessage(dynamic data) {
    if (data is! String) return;
    Map<String, dynamic> json;
    try {
      json = jsonDecode(data) as Map<String, dynamic>;
    } catch (_) {
      return;
    }
    final action = json['action'];
    if (action == 'auth') {
      if (json['ok'] == true) {
        _authed = true;
        _onEvent(SyncStatus.connected, null, null);
        _channel?.sink.add(jsonEncode({'action': 'subscribe', 'room': room}));
      }
    } else if (action == 'sync') {
      if (json['ok'] != true) return;
      final version = (json['version'] as num?)?.toInt() ?? 0;
      if (version <= _lastVersion && _lastVersion > 0) return;
      _lastVersion = version;
      final value = (json['value'] ?? '0').toString();
      _lastValue = value;
      _onEvent(SyncStatus.connected, value, version);
    } else if (action == 'error') {
      _onEvent(SyncStatus.error, (json['error'] ?? 'unknown').toString(), null);
    }
  }

  void _scheduleReconnect() {
    if (!_shouldRun || _disposed) return;
    _reconnectTimer?.cancel();
    _reconnectTimer = Timer(const Duration(milliseconds: 500), _connect);
  }
}
