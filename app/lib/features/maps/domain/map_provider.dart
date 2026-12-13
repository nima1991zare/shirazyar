class RouteEstimate {
  const RouteEstimate({required this.minutes, required this.isFallback});
  final int minutes;
  final bool isFallback;
}

abstract interface class MapProvider {
  String get attribution;
  bool get canRenderMap;
  Future<RouteEstimate?> route({
    required double fromLatitude,
    required double fromLongitude,
    required double toLatitude,
    required double toLongitude,
  });
}

class ListFallbackMapProvider implements MapProvider {
  const ListFallbackMapProvider();

  @override
  String get attribution => '';

  @override
  bool get canRenderMap => false;

  @override
  Future<RouteEstimate?> route({
    required double fromLatitude,
    required double fromLongitude,
    required double toLatitude,
    required double toLongitude,
  }) async => null;
}
