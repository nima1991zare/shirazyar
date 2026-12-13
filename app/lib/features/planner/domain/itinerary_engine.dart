import 'dart:math' as math;

class PlanningPlace {
  const PlanningPlace({
    required this.id,
    required this.name,
    required this.category,
    required this.latitude,
    required this.longitude,
    required this.durationMinutes,
    required this.indoor,
    required this.familyFriendly,
    this.openMinute,
    this.closeMinute,
  });

  final String id;
  final String name;
  final String category;
  final double latitude;
  final double longitude;
  final int durationMinutes;
  final bool indoor;
  final bool familyFriendly;
  final int? openMinute;
  final int? closeMinute;
}

class PlannerPreferences {
  const PlannerPreferences({
    required this.interests,
    this.family = false,
    this.preferIndoor,
    this.startMinute = 9 * 60,
    this.endMinute = 18 * 60,
    this.maxStops = 4,
    this.startLatitude = 29.615,
    this.startLongitude = 52.545,
    this.excludedIds = const {},
    this.visitedIds = const {},
  });

  final Set<String> interests;
  final bool family;
  final bool? preferIndoor;
  final int startMinute;
  final int endMinute;
  final int maxStops;
  final double startLatitude;
  final double startLongitude;
  final Set<String> excludedIds;
  final Set<String> visitedIds;
}

class PlannedStop {
  const PlannedStop({
    required this.place,
    required this.startMinute,
    required this.endMinute,
    required this.travelMinutes,
    required this.explanation,
    required this.usesEstimatedRoute,
  });

  final PlanningPlace place;
  final int startMinute;
  final int endMinute;
  final int travelMinutes;
  final String explanation;
  final bool usesEstimatedRoute;
}

class ItineraryEngine {
  const ItineraryEngine();

  List<PlannedStop> generate(
    List<PlanningPlace> places,
    PlannerPreferences preferences,
  ) {
    final candidates = places
        .where(
          (place) =>
              !preferences.excludedIds.contains(place.id) &&
              !preferences.visitedIds.contains(place.id),
        )
        .toList();
    final result = <PlannedStop>[];
    var minute = preferences.startMinute;
    var latitude = preferences.startLatitude;
    var longitude = preferences.startLongitude;
    var categories = <String>{};

    while (candidates.isNotEmpty && result.length < preferences.maxStops) {
      final ranked =
          candidates.map((place) {
            final distance = haversineKm(
              latitude,
              longitude,
              place.latitude,
              place.longitude,
            );
            final travelMinutes = math.max(5, (distance / 22 * 60).round());
            final arrival = minute + travelMinutes;
            final openCompatible =
                (place.openMinute == null || arrival >= place.openMinute!) &&
                (place.closeMinute == null ||
                    arrival + place.durationMinutes <= place.closeMinute!);
            var score = preferences.interests.contains(place.category)
                ? 50.0
                : 10.0;
            score -= distance * 3;
            if (preferences.family && place.familyFriendly) score += 15;
            if (preferences.preferIndoor != null &&
                preferences.preferIndoor == place.indoor) {
              score += 12;
            }
            if (!categories.contains(place.category)) score += 8;
            if (!openCompatible) score -= 1000;
            return (
              place: place,
              score: score,
              travel: travelMinutes,
              distance: distance,
            );
          }).toList()..sort((a, b) {
            final scoreOrder = b.score.compareTo(a.score);
            return scoreOrder != 0
                ? scoreOrder
                : a.place.id.compareTo(b.place.id);
          });

      final best = ranked.first;
      final start = minute + best.travel;
      final end = start + best.place.durationMinutes;
      if (end > preferences.endMinute) break;
      final explanation = _explanation(best.place, preferences, best.distance);
      result.add(
        PlannedStop(
          place: best.place,
          startMinute: start,
          endMinute: end,
          travelMinutes: best.travel,
          explanation: explanation,
          usesEstimatedRoute: true,
        ),
      );
      minute = end + 20;
      latitude = best.place.latitude;
      longitude = best.place.longitude;
      categories = {...categories, best.place.category};
      candidates.remove(best.place);
    }
    return result;
  }

  /// Generate a full multi-day plan. Each day starts fresh at the same start
  /// location/time, avoids duplicates across days, and respects maxStops per day.
  List<List<PlannedStop>> generateMultiDay(
    int days,
    List<PlanningPlace> places,
    PlannerPreferences preferences,
  ) {
    if (days <= 0) return [];
    final remaining = places
        .where(
          (p) =>
              !preferences.excludedIds.contains(p.id) &&
              !preferences.visitedIds.contains(p.id),
        )
        .toList();
    final allDays = <List<PlannedStop>>[];
    final usedIds = <String>{};
    for (var day = 1; day <= days; day++) {
      final available = remaining.where((p) => !usedIds.contains(p.id)).toList();
      if (available.isEmpty) {
        allDays.add([]);
        continue;
      }
      final dayResult = generate(available, preferences);
      allDays.add(dayResult);
      for (final stop in dayResult) {
        usedIds.add(stop.place.id);
      }
      // If not enough places to fill, stop early but keep empty days for UI
      if (usedIds.length >= remaining.length) {
        // Fill remaining days with empty lists to keep day numbers consistent
        while (allDays.length < days) {
          allDays.add([]);
        }
        break;
      }
    }
    return allDays;
  }

  /// Suggest a replacement for a specific place within a day, keeping other locked items.
  PlanningPlace? suggestReplacement(
    String excludeId,
    List<PlanningPlace> places,
    PlannerPreferences preferences,
    Set<String> alreadyUsedIds,
  ) {
    final candidates = places.where((p) =>
        p.id != excludeId &&
        !preferences.excludedIds.contains(p.id) &&
        !preferences.visitedIds.contains(p.id) &&
        !alreadyUsedIds.contains(p.id)).toList();
    if (candidates.isEmpty) return null;
    // Score by interest + distance from start
    candidates.sort((a, b) {
      final scoreA = (preferences.interests.contains(a.category) ? 50 : 10) - haversineKm(preferences.startLatitude, preferences.startLongitude, a.latitude, a.longitude) * 3;
      final scoreB = (preferences.interests.contains(b.category) ? 50 : 10) - haversineKm(preferences.startLatitude, preferences.startLongitude, b.latitude, b.longitude) * 3;
      if (scoreB != scoreA) return scoreB.compareTo(scoreA);
      return a.id.compareTo(b.id);
    });
    return candidates.first;
  }

  String _explanation(
    PlanningPlace place,
    PlannerPreferences preferences,
    double distance,
  ) {
    if (preferences.interests.contains(place.category)) {
      return 'متناسب با علاقه شما به ${place.category}';
    }
    if (distance < 2) return 'نزدیک به مقصد قبلی شما';
    if (preferences.family && place.familyFriendly) {
      return 'مناسب برای سفر خانوادگی';
    }
    return 'برای تنوع برنامه روزانه شما';
  }
}

double haversineKm(double lat1, double lon1, double lat2, double lon2) {
  const radius = 6371.0;
  double radians(double value) => value * math.pi / 180;
  final deltaLat = radians(lat2 - lat1);
  final deltaLon = radians(lon2 - lon1);
  final a =
      math.sin(deltaLat / 2) * math.sin(deltaLat / 2) +
      math.cos(radians(lat1)) *
          math.cos(radians(lat2)) *
          math.sin(deltaLon / 2) *
          math.sin(deltaLon / 2);
  return radius * 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
}
