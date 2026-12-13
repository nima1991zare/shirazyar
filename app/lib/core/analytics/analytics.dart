abstract interface class Analytics {
  Future<void> track(
    String event, [
    Map<String, Object?> properties = const {},
  ]);
}

class PrivacySafeAnalytics implements Analytics {
  const PrivacySafeAnalytics();

  @override
  Future<void> track(
    String event, [
    Map<String, Object?> properties = const {},
  ]) async {
    // Intentionally local/no-op until a reviewed endpoint and user consent are configured.
  }
}
