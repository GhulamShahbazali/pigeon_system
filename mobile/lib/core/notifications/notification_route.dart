/// The screen a notification is about, or null when it has none of its own.
String? notificationRoute(String? entityType, String? entityId) {
  if (entityId == null || entityId.isEmpty) return null;
  return switch (entityType) {
    'tournament' => '/tournaments/detail/$entityId',
    'user' => '/user/$entityId',
    'post' => '/posts/detail/$entityId',
    'record' => '/records/live/$entityId',
    _ => null,
  };
}
