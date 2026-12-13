import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';
import 'package:flutter/services.dart';

part 'app_database.g.dart';

class Destinations extends Table {
  TextColumn get id => text()();
  TextColumn get nameFa => text()();
  TextColumn get nameEn => text().nullable()();
  TextColumn get category => text()();
  RealColumn get latitude => real()();
  RealColumn get longitude => real()();
  IntColumn get durationMinutes => integer()();
  BoolColumn get indoor => boolean()();
  BoolColumn get familyFriendly => boolean()();
  TextColumn get sourceUrl => text()();
  TextColumn get searchAliases => text().withDefault(const Constant('[]'))();
  TextColumn get imageUrl => text().nullable()();
  TextColumn get imageAttribution => text().nullable()();
  BoolColumn get isSaved => boolean().withDefault(const Constant(false))();
  BoolColumn get isVisited => boolean().withDefault(const Constant(false))();
  TextColumn get note => text().withDefault(const Constant(''))();
  DateTimeColumn get lastVerifiedAt => dateTime().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

class Trips extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get title => text()();
  IntColumn get days => integer().withDefault(const Constant(1))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  BoolColumn get active => boolean().withDefault(const Constant(true))();
}

class PlanItems extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get tripId => integer().references(Trips, #id)();
  TextColumn get destinationId => text().references(Destinations, #id)();
  IntColumn get day => integer().withDefault(const Constant(1))();
  IntColumn get position => integer()();
  IntColumn get startMinute => integer()();
  IntColumn get endMinute => integer()();
  IntColumn get travelMinutes => integer()();
  TextColumn get explanation => text()();
  BoolColumn get locked => boolean().withDefault(const Constant(false))();
  TextColumn get note => text().withDefault(const Constant(''))();
}

class AppSettings extends Table {
  TextColumn get key => text()();
  TextColumn get value => text()();

  @override
  Set<Column<Object>> get primaryKey => {key};
}

@DriftDatabase(tables: [Destinations, Trips, PlanItems, AppSettings])
class AppDatabase extends _$AppDatabase {
  AppDatabase([QueryExecutor? executor])
      : super(executor ?? driftDatabase(name: 'shirazyar'));

  @override
  int get schemaVersion => 2;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (migrator) async {
      await migrator.createAll();
      await _importSeed();
    },
    onUpgrade: (migrator, from, to) async {
      if (from < 2) {
        await migrator.addColumn(destinations, destinations.imageUrl);
        await migrator.addColumn(destinations, destinations.imageAttribution);
        // Re-import to fill new columns without wiping user saves
        await _importSeed();
      }
    },
  );

  Future<void> _importSeed() async {
    final raw = await rootBundle.loadString('assets/content/destinations.json');
    final payload = jsonDecode(raw) as Map<String, dynamic>;
    final places = payload['places'] as List<dynamic>;
    await batch((batch) {
      for (final item in places.cast<Map<String, dynamic>>()) {
        batch.insert(
          destinations,
          DestinationsCompanion.insert(
            id: item['id'] as String,
            nameFa: item['nameFa'] as String,
            nameEn: Value(item['nameEn'] as String?),
            category: item['category'] as String,
            latitude: item['latitude'] as double,
            longitude: item['longitude'] as double,
            durationMinutes: item['durationMinutes'] as int,
            indoor: item['indoor'] as bool,
            familyFriendly: item['familyFriendly'] as bool,
            sourceUrl: item['sourceUrl'] as String,
            searchAliases: Value(jsonEncode(item['searchAliases'])),
            imageUrl: Value(item['imageUrl'] as String?),
            imageAttribution: Value(item['imageAttribution'] as String?),
          ),
          mode: InsertMode.insertOrReplace,
        );
      }
      batch.insert(
        appSettings,
        AppSettingsCompanion.insert(
          key: 'content_version',
          value: '${payload['version']}',
        ),
        mode: InsertMode.insertOrReplace,
      );
    });
  }

  Stream<List<Destination>> watchDestinations({bool savedOnly = false}) {
    final query = select(destinations);
    if (savedOnly) query.where((row) => row.isSaved.equals(true));
    query.orderBy([(row) => OrderingTerm.asc(row.nameFa)]);
    return query.watch();
  }

  Future<List<Destination>> allDestinations() => select(destinations).get();

  Future<Destination?> destinationById(String id) => (select(
    destinations,
  )..where((row) => row.id.equals(id))).getSingleOrNull();

  Future<int> savedCount() async {
    final saved = await (select(
      destinations,
    )..where((row) => row.isSaved.equals(true))).get();
    return saved.length;
  }

  Future<bool> canSaveMore({required bool isPremium}) async {
    if (isPremium) return true;
    return (await savedCount()) < 20;
  }

  Future<void> toggleSaved(String id) async {
    final destination = await destinationById(id);
    if (destination == null) return;
    if (!destination.isSaved) {
      final premium = await setting('premium_verified') == 'true';
      if (!premium && (await savedCount()) >= 20) {
        throw StateError('free_saved_limit');
      }
    }
    await (update(destinations)..where((row) => row.id.equals(id))).write(
      DestinationsCompanion(isSaved: Value(!destination.isSaved)),
    );
  }

  Future<int> tripCount() async {
    return (await select(trips).get()).length;
  }

  Future<bool> canCreateTrip({required bool isPremium}) async {
    if (isPremium) return true;
    return (await tripCount()) < 1;
  }

  Stream<List<PlanItemWithDestination>> watchPlan() {
    final query = select(planItems).join([
      innerJoin(
        destinations,
        destinations.id.equalsExp(planItems.destinationId),
      ),
    ])..orderBy([OrderingTerm.asc(planItems.day), OrderingTerm.asc(planItems.position)]);
    return query.watch().map(
      (rows) => rows
          .map(
            (row) => PlanItemWithDestination(
              row.readTable(planItems),
              row.readTable(destinations),
            ),
          )
          .toList(),
    );
  }

  Future<void> replacePlan(List<GeneratedPlanItem> generated) async {
    await transaction(() async {
      var trip = await (select(
        trips,
      )..where((row) => row.active.equals(true))).getSingleOrNull();
      trip ??= await into(
        trips,
      ).insertReturning(TripsCompanion.insert(title: 'سفر من به شیراز'));
      await (delete(
        planItems,
      )..where((row) => row.tripId.equals(trip!.id))).go();
      // Group by day for correct positioning
      final byDay = <int, int>{};
      for (final item in generated) {
        final pos = byDay[item.day] ?? 0;
        await into(planItems).insert(
          PlanItemsCompanion.insert(
            tripId: trip.id,
            destinationId: item.destinationId,
            day: Value(item.day),
            position: pos,
            startMinute: item.startMinute,
            endMinute: item.endMinute,
            travelMinutes: item.travelMinutes,
            explanation: item.explanation,
          ),
        );
        byDay[item.day] = pos + 1;
      }
      // Update trip days count
      final maxDay = generated.isEmpty ? 1 : generated.map((e) => e.day).reduce((a, b) => a > b ? a : b);
      await (update(trips)..where((row) => row.id.equals(trip!.id))).write(
        TripsCompanion(days: Value(maxDay)),
      );
    });
  }

  Future<void> replacePlanForDay(int day, List<GeneratedPlanItem> generated) async {
    final trip = await (select(trips)..where((row) => row.active.equals(true))).getSingleOrNull();
    if (trip == null) {
      await replacePlan(generated);
      return;
    }
    await transaction(() async {
      await (delete(planItems)..where((row) => row.tripId.equals(trip.id) & row.day.equals(day))).go();
      for (var index = 0; index < generated.length; index++) {
        final item = generated[index];
        await into(planItems).insert(
          PlanItemsCompanion.insert(
            tripId: trip.id,
            destinationId: item.destinationId,
            day: Value(day),
            position: index,
            startMinute: item.startMinute,
            endMinute: item.endMinute,
            travelMinutes: item.travelMinutes,
            explanation: item.explanation,
          ),
        );
      }
    });
  }

  Future<void> removePlanItem(int id) =>
      (delete(planItems)..where((row) => row.id.equals(id))).go();

  Future<void> togglePlanLock(PlanItem item) =>
      (update(planItems)..where((row) => row.id.equals(item.id))).write(
        PlanItemsCompanion(locked: Value(!item.locked)),
      );

  Future<void> reorderPlanForDay(int day, List<PlanItemWithDestination> items) async {
    await transaction(() async {
      for (var index = 0; index < items.length; index++) {
        await (update(planItems)
              ..where((row) => row.id.equals(items[index].item.id) & row.day.equals(day)))
            .write(PlanItemsCompanion(position: Value(index)));
      }
    });
  }

  Future<void> reorderPlan(List<PlanItemWithDestination> items) async {
    // Legacy global reorder - now delegates to per-day
    final byDay = <int, List<PlanItemWithDestination>>{};
    for (final item in items) {
      byDay.putIfAbsent(item.item.day, () => []).add(item);
    }
    for (final entry in byDay.entries) {
      await reorderPlanForDay(entry.key, entry.value);
    }
  }

  Future<void> truncatePlanToDays(int days) async {
    final trip = await (select(trips)..where((row) => row.active.equals(true))).getSingleOrNull();
    if (trip == null) return;
    await (delete(planItems)..where((row) => row.tripId.equals(trip.id) & row.day.isBiggerThanValue(days))).go();
    await (update(trips)..where((row) => row.id.equals(trip.id))).write(TripsCompanion(days: Value(days)));
  }

  Future<String?> setting(String key) async =>
      (select(appSettings)..where((row) => row.key.equals(key)))
          .map((row) => row.value)
          .getSingleOrNull();

  Future<void> setSetting(String key, String value) => into(appSettings).insert(
    AppSettingsCompanion.insert(key: key, value: value),
    mode: InsertMode.insertOrReplace,
  );

  Future<void> clearUserData() async {
    await transaction(() async {
      await delete(planItems).go();
      await delete(trips).go();
      await update(destinations).write(
        const DestinationsCompanion(
          isSaved: Value(false),
          isVisited: Value(false),
          note: Value(''),
        ),
      );
      await (delete(
        appSettings,
      )..where((row) => row.key.isNotIn(['content_version']))).go();
    });
  }
}

class PlanItemWithDestination {
  const PlanItemWithDestination(this.item, this.destination);
  final PlanItem item;
  final Destination destination;
}

class GeneratedPlanItem {
  const GeneratedPlanItem({
    required this.destinationId,
    required this.day,
    required this.startMinute,
    required this.endMinute,
    required this.travelMinutes,
    required this.explanation,
  });
  final String destinationId;
  final int day;
  final int startMinute;
  final int endMinute;
  final int travelMinutes;
  final String explanation;
}
