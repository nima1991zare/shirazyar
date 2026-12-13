import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../features/billing/data/billing_repository.dart';
import '../features/maps/domain/map_provider.dart';
import 'local/app_database.dart';

final localeProvider = FutureProvider<Locale>((ref) async {
  final db = ref.watch(databaseProvider);
  final code = await db.setting('app_locale');
  if (code == 'en') return const Locale('en');
  return const Locale('fa');
});

final databaseProvider = Provider<AppDatabase>((ref) {
  final database = AppDatabase();
  ref.onDispose(database.close);
  return database;
});

final destinationsProvider = StreamProvider<List<Destination>>(
  (ref) => ref.watch(databaseProvider).watchDestinations(),
);

final savedDestinationsProvider = StreamProvider<List<Destination>>(
  (ref) => ref.watch(databaseProvider).watchDestinations(savedOnly: true),
);

final planProvider = StreamProvider<List<PlanItemWithDestination>>(
  (ref) => ref.watch(databaseProvider).watchPlan(),
);

final mapProviderAdapter = Provider<MapProvider>(
  (ref) => const ListFallbackMapProvider(),
);

final billingRepositoryProvider = Provider<BillingRepository>(
  (ref) => BillingRepository(ref.watch(databaseProvider)),
);

final premiumStatusProvider = FutureProvider<bool>((ref) async {
  final db = ref.watch(databaseProvider);
  return (await db.setting('premium_verified')) == 'true';
});

final premiumEntitlementProvider = StreamProvider<bool>((ref) async* {
  final db = ref.watch(databaseProvider);
  while (true) {
    yield (await db.setting('premium_verified')) == 'true';
    await Future<void>.delayed(const Duration(seconds: 2));
  }
});
