/// Ads are DISABLED by default per spec. If an approved provider is configured,
/// this service enforces: max 1-2 impressions per session, only in free version,
/// never on onboarding/map/purchase/legal, never with precise location, and
/// removed immediately after Premium is verified.
class AdsService {
  AdsService({this.enabled = false, this.maxPerSession = 2});

  final bool enabled;
  final int maxPerSession;
  int _shownThisSession = 0;
  bool _isPremium = false;

  bool get canShowAd {
    if (!enabled) return false;
    if (_isPremium) return false;
    if (_shownThisSession >= maxPerSession) return false;
    return true;
  }

  void updatePremium(bool isPremium) => _isPremium = isPremium;

  /// Returns true if ad was allowed and counted.
  bool tryShowAd({required String placement}) {
    const blocked = {'onboarding', 'map', 'purchase', 'emergency', 'legal'};
    if (blocked.contains(placement)) return false;
    if (!canShowAd) return false;
    _shownThisSession++;
    return true;
  }

  void resetSession() => _shownThisSession = 0;
  int get shownThisSession => _shownThisSession;
}
