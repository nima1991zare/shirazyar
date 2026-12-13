import 'package:flutter_test/flutter_test.dart';
import 'package:shirazyar/features/planner/domain/itinerary_engine.dart';

const places = [
  PlanningPlace(
    id: 'garden',
    name: 'باغ',
    category: 'باغ\u200cهای ایرانی',
    latitude: 29.615,
    longitude: 52.546,
    durationMinutes: 90,
    indoor: false,
    familyFriendly: true,
  ),
  PlanningPlace(
    id: 'museum',
    name: 'موزه',
    category: 'موزه\u200cها',
    latitude: 29.7,
    longitude: 52.7,
    durationMinutes: 60,
    indoor: true,
    familyFriendly: true,
  ),
];

void main() {
  test('is deterministic and explains interest matching', () {
    const preferences = PlannerPreferences(interests: {'باغ\u200cهای ایرانی'});
    const engine = ItineraryEngine();
    final first = engine.generate(places, preferences);
    final second = engine.generate(places, preferences);
    expect(
      first.map((item) => item.place.id),
      second.map((item) => item.place.id),
    );
    expect(first.first.place.id, 'garden');
    expect(first.first.explanation, contains('باغ'));
    expect(first.first.usesEstimatedRoute, isTrue);
  });

  test('respects exclusions, time window, and no duplicates', () {
    const preferences = PlannerPreferences(
      interests: {},
      excludedIds: {'garden'},
      startMinute: 9 * 60,
      endMinute: 11 * 60,
    );
    final result = const ItineraryEngine().generate(places, preferences);
    expect(result.map((item) => item.place.id), isNot(contains('garden')));
    expect(result.map((item) => item.place.id).toSet().length, result.length);
    expect(
      result.every((item) => item.endMinute <= preferences.endMinute),
      isTrue,
    );
  });

  test('haversine fallback returns realistic local distance', () {
    final km = haversineKm(29.615, 52.545, 29.625, 52.555);
    expect(km, inInclusiveRange(1, 2));
  });
}
