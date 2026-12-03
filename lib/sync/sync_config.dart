// 通信配置（与 Android 端 sync/SyncDefaults.kt 对齐）
// 构建时可用 --dart-define=SYNC_WS_URL=... 覆盖；
// GitHub Actions 建议用 Secrets 注入，不要把令牌写死进代码。
class SyncConfig {
  static const String wsUrl = String.fromEnvironment(
    'SYNC_WS_URL',
    defaultValue: 'ws://47.104.74.92:8081/jisuanqi/ws',
  );
  static const String apiToken = String.fromEnvironment(
    'SYNC_API_TOKEN',
    defaultValue: 'cww8858609',
  );
  static const String room = String.fromEnvironment(
    'SYNC_ROOM',
    defaultValue: 'room3',
  );
}
