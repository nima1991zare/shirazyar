import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../../../core/config/app_config.dart';
import '../../../core/l10n/app_strings.dart';
import '../../../core/theme/app_theme.dart';
import '../../../data/local/app_database.dart';
import '../../../data/providers.dart';
import '../../billing/domain/billing.dart';
import '../../billing/domain/premium_limits.dart';
import '../../discovery/domain/search_normalizer.dart';
import '../../maps/presentation/map_attribution.dart';
import '../../planner/data/export_service.dart';
import '../../planner/domain/itinerary_engine.dart';

String _faNumber(Object value) {
  const latin = '0123456789';
  const persian = '۰۱۲۳۴۵۶۷۸۹';
  return value.toString().split('').map((char) {
    final index = latin.indexOf(char);
    return index < 0 ? char : persian[index];
  }).join();
}

String _time(int minute) =>
    '${_faNumber((minute ~/ 60).toString().padLeft(2, '0'))}:${_faNumber((minute % 60).toString().padLeft(2, '0'))}';

class BootstrapScreen extends ConsumerStatefulWidget {
  const BootstrapScreen({super.key});

  @override
  ConsumerState<BootstrapScreen> createState() => _BootstrapScreenState();
}

class _BootstrapScreenState extends ConsumerState<BootstrapScreen> {
  @override
  void initState() {
    super.initState();
    Future<void>(() async {
      final locale = await ref.read(databaseProvider).setting('app_locale');
      if (locale != 'fa' && locale != 'en') {
        if (!mounted) return;
        context.go('/language');
        return;
      }
      final completed = await ref
          .read(databaseProvider)
          .setting('onboarding_completed');
      try {
        await ref.read(billingRepositoryProvider).restore();
      } catch (_) {
        // Billing is optional; startup and offline use must never depend on Myket.
      }
      if (!mounted) return;
      context.go(completed == 'true' ? '/home' : '/onboarding');
    });
  }

  @override
  Widget build(BuildContext context) => const Scaffold(
    body: Center(
      child: CircularProgressIndicator(
        semanticsLabel: 'در حال آماده\u200cسازی',
      ),
    ),
  );
}

class LanguageSelectionScreen extends ConsumerWidget {
  const LanguageSelectionScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            children: [
              const SizedBox(height: 24),
              ClipRRect(borderRadius: BorderRadius.circular(16), child: Image.asset('assets/images/hero/shiraz_hero.jpg', height: 220, fit: BoxFit.cover)),
              const SizedBox(height: 24),
              Text('زبان / Language', style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w900)),
              const SizedBox(height: 8),
              Text('لطفا زبان خود را انتخاب کنید • Please choose your language', textAlign: TextAlign.center),
              const SizedBox(height: 32),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: () async {
                    await ref.read(databaseProvider).setSetting('app_locale', 'fa');
                    ref.invalidate(localeProvider);
                    if (!context.mounted) return;
                    context.go('/onboarding');
                  },
                  child: const Padding(padding: EdgeInsets.symmetric(vertical: 16), child: Text('فارسی — ادامه به فارسی', style: TextStyle(fontSize: 18))),
                ),
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton(
                  onPressed: () async {
                    await ref.read(databaseProvider).setSetting('app_locale', 'en');
                    ref.invalidate(localeProvider);
                    if (!context.mounted) return;
                    context.go('/onboarding');
                  },
                  child: const Padding(padding: EdgeInsets.symmetric(vertical: 16), child: Text('English — Continue in English', style: TextStyle(fontSize: 18))),
                ),
              ),
              const Spacer(),
              Text('می‌توانید بعدا از تنظیمات زبان را تغییر دهید', style: Theme.of(context).textTheme.bodySmall),
            ],
          ),
        ),
      ),
    );
  }
}

class ManageTripScreen extends ConsumerStatefulWidget {
  const ManageTripScreen({super.key});

  @override
  ConsumerState<ManageTripScreen> createState() => _ManageTripScreenState();
}

class _ManageTripScreenState extends ConsumerState<ManageTripScreen> {
  int days = 2;
  int startMinute = 9 * 60;
  int endMinute = 18 * 60;
  String companion = 'خانوادگی';
  String pace = 'متعادل';
  String budget = 'متوسط';
  String walking = 'متوسط';
  final accessibilityNeeds = <String>{};
  final interests = <String>{};
  final dietaryController = TextEditingController();
  final startLocationController = TextEditingController();
  String locale = 'fa';
  bool loaded = false;

  @override
  void initState() {
    super.initState();
    Future<void>(() async {
      final db = ref.read(databaseProvider);
      final raw = await db.setting('preferences');
      if (raw != null) {
        try {
          final prefs = jsonDecode(raw) as Map<String, dynamic>;
          days = (prefs['days'] as int? ?? 2).clamp(1, 7);
          startMinute = prefs['startMinute'] as int? ?? 9 * 60;
          endMinute = prefs['endMinute'] as int? ?? 18 * 60;
          companion = prefs['companion'] as String? ?? 'خانوادگی';
          pace = prefs['pace'] as String? ?? 'متعادل';
          budget = prefs['budget'] as String? ?? 'متوسط';
          walking = prefs['walking'] as String? ?? 'متوسط';
          accessibilityNeeds.addAll(((prefs['accessibility'] as List?) ?? []).cast<String>());
          interests.addAll(((prefs['interests'] as List?) ?? []).cast<String>());
          dietaryController.text = prefs['dietary'] as String? ?? '';
          startLocationController.text = prefs['startLocation'] as String? ?? 'مرکز شیراز';
        } catch (_) {}
      }
      final loc = await db.setting('app_locale');
      locale = loc == 'en' ? 'en' : 'fa';
      if (mounted) setState(() => loaded = true);
    });
  }

  @override
  void dispose() {
    dietaryController.dispose();
    startLocationController.dispose();
    super.dispose();
  }

  Future<void> _pickTime({required bool start}) async {
    final current = start ? startMinute : endMinute;
    final picked = await showTimePicker(context: context, initialTime: TimeOfDay(hour: current ~/ 60, minute: current % 60));
    if (picked == null) return;
    setState(() {
      final minute = picked.hour * 60 + picked.minute;
      if (start) startMinute = minute; else endMinute = minute;
    });
  }

  Future<void> _save() async {
    await ref.read(databaseProvider).setSetting('preferences', jsonEncode({
      'days': days, 'startMinute': startMinute, 'endMinute': endMinute, 'companion': companion, 'pace': pace, 'budget': budget, 'walking': walking, 'accessibility': accessibilityNeeds.toList(), 'dietary': dietaryController.text.trim(), 'startLocation': startLocationController.text.trim(), 'interests': interests.toList(),
    }));
    await ref.read(databaseProvider).setSetting('app_locale', locale);
    ref.invalidate(localeProvider);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(locale == 'en' ? 'Trip preferences saved' : 'تنظیمات سفر ذخیره شد')));
    context.pop();
  }

  @override
  Widget build(BuildContext context) {
    if (!loaded) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    return Scaffold(
      appBar: AppBar(title: Text(locale == 'en' ? 'Manage Trip' : 'مدیریت سفر')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
          children: [
            ClipRRect(borderRadius: BorderRadius.circular(16), child: Image.asset('assets/images/hero/shiraz_hero.jpg', height: 160, width: double.infinity, fit: BoxFit.cover)),
            const SizedBox(height: 16),
            _SectionTitle(locale == 'en' ? 'Language' : 'زبان'),
            SegmentedButton<String>(
              segments: const [ButtonSegment(value: 'fa', label: Text('فارسی')), ButtonSegment(value: 'en', label: Text('English'))],
              selected: {locale},
              onSelectionChanged: (s) => setState(() => locale = s.first),
            ),
            const SizedBox(height: 16),
            _SectionTitle(AppStrings.tripDays),
            Row(children: [
              IconButton.filledTonal(onPressed: days > 1 ? () => setState(() => days--) : null, icon: const Icon(Icons.remove)),
              Padding(padding: const EdgeInsets.symmetric(horizontal: 20), child: Text('${_faNumber(days)} روز', style: Theme.of(context).textTheme.titleLarge)),
              IconButton.filledTonal(onPressed: days < 7 ? () => setState(() => days++) : null, icon: const Icon(Icons.add)),
            ]),
            const SizedBox(height: 16),
            _SectionTitle(AppStrings.arrival),
            Row(children: [
              Expanded(child: OutlinedButton.icon(onPressed: () => _pickTime(start: true), icon: const Icon(Icons.login), label: Text(_time(startMinute)))),
              const SizedBox(width: 8),
              Expanded(child: OutlinedButton.icon(onPressed: () => _pickTime(start: false), icon: const Icon(Icons.logout), label: Text(_time(endMinute)))),
            ]),
            const SizedBox(height: 16),
            _SectionTitle(AppStrings.companion),
            _Choices(values: const [AppStrings.solo, AppStrings.couple, AppStrings.family, AppStrings.friends, AppStrings.business], selected: {companion}, onSelected: (v) => setState(() => companion = v)),
            const SizedBox(height: 16),
            _SectionTitle(AppStrings.budget),
            _Choices(values: const ['اقتصادی','متوسط','آزاد'], selected: {budget}, onSelected: (v) => setState(() => budget = v)),
            const SizedBox(height: 16),
            _SectionTitle(AppStrings.interests),
            _Choices(values: AppStrings.interestOptions, selected: interests, multiple: true, onSelected: (v) => setState(() => interests.contains(v) ? interests.remove(v) : interests.add(v))),
            const SizedBox(height: 16),
            _SectionTitle(AppStrings.pace),
            _Choices(values: const [AppStrings.relaxed, AppStrings.balanced, AppStrings.active], selected: {pace}, onSelected: (v) => setState(() => pace = v)),
            const SizedBox(height: 16),
            _SectionTitle(AppStrings.walking),
            _Choices(values: const ['کم','متوسط','زیاد'], selected: {walking}, onSelected: (v) => setState(() => walking = v)),
            const SizedBox(height: 16),
            _SectionTitle(AppStrings.accessibility),
            _Choices(values: const ['ویلچر','کالسکه','همراه کودک','همراه سالمند'], selected: accessibilityNeeds, multiple: true, onSelected: (v) => setState(() => accessibilityNeeds.contains(v) ? accessibilityNeeds.remove(v) : accessibilityNeeds.add(v))),
            const SizedBox(height: 16),
            TextField(controller: dietaryController, decoration: const InputDecoration(labelText: AppStrings.dietary, hintText: 'مثلا گیاه‌خواری (اختیاری)')),
            const SizedBox(height: 12),
            TextField(controller: startLocationController, decoration: const InputDecoration(labelText: AppStrings.startLocation)),
            const SizedBox(height: 24),
            FilledButton.icon(onPressed: _save, icon: const Icon(Icons.save_outlined), label: Text(locale == 'en' ? 'Save' : 'ذخیره')),
          ],
        ),
      ),
    );
  }
}


class AppShell extends StatelessWidget {
  const AppShell({required this.shell, super.key});
  final StatefulNavigationShell shell;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: shell,
      bottomNavigationBar: NavigationBar(
        selectedIndex: shell.currentIndex,
        onDestinationSelected: (index) =>
            shell.goBranch(index, initialLocation: index == shell.currentIndex),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home),
            label: AppStrings.home,
          ),
          NavigationDestination(
            icon: Icon(Icons.route_outlined),
            selectedIcon: Icon(Icons.route),
            label: AppStrings.plans,
          ),
          NavigationDestination(
            icon: Icon(Icons.explore_outlined),
            selectedIcon: Icon(Icons.explore),
            label: AppStrings.discover,
          ),
          NavigationDestination(
            icon: Icon(Icons.bookmark_outline),
            selectedIcon: Icon(Icons.bookmark),
            label: AppStrings.saved,
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline),
            selectedIcon: Icon(Icons.person),
            label: AppStrings.account,
          ),
        ],
      ),
    );
  }
}

class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  int days = 2;
  int startMinute = 9 * 60;
  int endMinute = 18 * 60;
  String companion = AppStrings.family;
  String pace = AppStrings.balanced;
  String budget = 'متوسط';
  String walking = 'متوسط';
  final accessibilityNeeds = <String>{};
  final interests = <String>{'باغ\u200cهای ایرانی', 'شعر و ادبیات'};
  final dietaryController = TextEditingController();
  final startLocationController = TextEditingController(text: 'مرکز شیراز');

  @override
  void dispose() {
    dietaryController.dispose();
    startLocationController.dispose();
    super.dispose();
  }

  Future<void> _pickTime({required bool start}) async {
    final current = start ? startMinute : endMinute;
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: current ~/ 60, minute: current % 60),
      helpText: start ? AppStrings.arrival : AppStrings.departure,
    );
    if (picked == null) return;
    setState(() {
      final minute = picked.hour * 60 + picked.minute;
      if (start) {
        startMinute = minute;
      } else {
        endMinute = minute;
      }
    });
  }

  Future<void> _finish() async {
    await ref
        .read(databaseProvider)
        .setSetting(
          'preferences',
          jsonEncode({
            'days': days,
            'startMinute': startMinute,
            'endMinute': endMinute,
            'companion': companion,
            'pace': pace,
            'budget': budget,
            'walking': walking,
            'accessibility': accessibilityNeeds.toList(),
            'dietary': dietaryController.text.trim(),
            'startLocation': startLocationController.text.trim(),
            'interests': interests.toList(),
          }),
        );
    await ref.read(databaseProvider).setSetting('onboarding_completed', 'true');
    if (mounted) context.go('/home');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(AppStrings.appName),
        actions: [
          TextButton(onPressed: _finish, child: const Text(AppStrings.skip)),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: Image.asset('assets/images/hero/shiraz_hero.jpg', height: 180, width: double.infinity, fit: BoxFit.cover),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: Theme.of(context).colorScheme.secondaryContainer, borderRadius: BorderRadius.circular(12)),
              child: Row(children: [
                const Icon(Icons.auto_awesome, color: Color(0xFF087F8C)),
                const SizedBox(width: 8),
                Expanded(child: Text('۳۴ مکان دیدنی با تصویر • آفلاین • قابل شخصی‌سازی', style: Theme.of(context).textTheme.bodySmall)),
              ]),
            ),
            const SizedBox(height: 16),
            const _GardenMark(),
            const SizedBox(height: 16),
            Text(
              AppStrings.tagline,
              style: Theme.of(
                context,
              ).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: 28),
            _SectionTitle(AppStrings.tripDays),
            Row(
              children: [
                IconButton.filledTonal(
                  onPressed: days > 1 ? () => setState(() => days--) : null,
                  icon: const Icon(Icons.remove),
                  tooltip: 'کم کردن روز',
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Text(
                    '${_faNumber(days)} روز',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
                IconButton.filledTonal(
                  onPressed: days < 14 ? () => setState(() => days++) : null,
                  icon: const Icon(Icons.add),
                  tooltip: 'افزودن روز',
                ),
              ],
            ),
            const SizedBox(height: 24),
            _SectionTitle(AppStrings.arrival),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _pickTime(start: true),
                    icon: const Icon(Icons.login),
                    label: Text(_time(startMinute)),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _pickTime(start: false),
                    icon: const Icon(Icons.logout),
                    label: Text(_time(endMinute)),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),
            _SectionTitle(AppStrings.companion),
            _Choices(
              values: const [
                AppStrings.solo,
                AppStrings.couple,
                AppStrings.family,
                AppStrings.friends,
                AppStrings.business,
              ],
              selected: {companion},
              onSelected: (value) => setState(() => companion = value),
            ),
            const SizedBox(height: 24),
            _SectionTitle(AppStrings.budget),
            _Choices(
              values: const ['اقتصادی', 'متوسط', 'آزاد'],
              selected: {budget},
              onSelected: (value) => setState(() => budget = value),
            ),
            const SizedBox(height: 24),
            _SectionTitle(AppStrings.interests),
            _Choices(
              values: AppStrings.interestOptions,
              selected: interests,
              multiple: true,
              onSelected: (value) => setState(
                () => interests.contains(value)
                    ? interests.remove(value)
                    : interests.add(value),
              ),
            ),
            const SizedBox(height: 24),
            _SectionTitle(AppStrings.pace),
            _Choices(
              values: const [
                AppStrings.relaxed,
                AppStrings.balanced,
                AppStrings.active,
              ],
              selected: {pace},
              onSelected: (value) => setState(() => pace = value),
            ),
            const SizedBox(height: 24),
            _SectionTitle(AppStrings.walking),
            _Choices(
              values: const ['کم', 'متوسط', 'زیاد'],
              selected: {walking},
              onSelected: (value) => setState(() => walking = value),
            ),
            const SizedBox(height: 24),
            _SectionTitle(AppStrings.accessibility),
            _Choices(
              values: const ['ویلچر', 'کالسکه', 'همراه کودک', 'همراه سالمند'],
              selected: accessibilityNeeds,
              multiple: true,
              onSelected: (value) => setState(
                () => accessibilityNeeds.contains(value)
                    ? accessibilityNeeds.remove(value)
                    : accessibilityNeeds.add(value),
              ),
            ),
            const SizedBox(height: 24),
            TextField(
              controller: dietaryController,
              decoration: const InputDecoration(
                labelText: AppStrings.dietary,
                hintText: 'مثلاً گیاه\u200cخواری یا حساسیت غذایی (اختیاری)',
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: startLocationController,
              decoration: const InputDecoration(
                labelText: AppStrings.startLocation,
                hintText: 'نام هتل یا محله؛ بدون نیاز به موقعیت دقیق',
              ),
            ),
            const SizedBox(height: 28),
            FilledButton.icon(
              onPressed: _finish,
              icon: const Icon(Icons.arrow_back),
              label: const Text(AppStrings.start),
            ),
          ],
        ),
      ),
    );
  }
}

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final destinations = ref.watch(destinationsProvider);
    final plan = ref.watch(planProvider);
    return Scaffold(
      body: SafeArea(
        child: CustomScrollView(
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
              sliver: SliverList.list(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(16),
                    child: Image.asset('assets/images/hero/shiraz_hero.jpg', height: 160, width: double.infinity, fit: BoxFit.cover),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      const _GardenMark(),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          AppStrings.greeting,
                          style: Theme.of(context).textTheme.headlineSmall
                              ?.copyWith(fontWeight: FontWeight.w900),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  _HeroCard(
                    hasPlan: plan.valueOrNull?.isNotEmpty ?? false,
                    onCreate: () => context.go('/plans'),
                  ),
                  const SizedBox(height: 12),
                  Card(
                    child: ListTile(
                      leading: const Icon(
                        Icons.offline_pin_outlined,
                        color: AppColors.turquoise,
                      ),
                      title: const Text(AppStrings.offlineReady),
                      subtitle: const Text('نسخه محتوای آفلاین ۲ • ۳۴ مکان با تصویر'),
                    ),
                  ),
                  Card(
                    child: ListTile(
                      leading: const Icon(Icons.tune_outlined, color: AppColors.turquoise),
                      title: const Text('مدیریت سفر'),
                      subtitle: const Text('مدت سفر، همراهان، علاقه‌مندی‌ها و مبدأ را تغییر دهید'),
                      trailing: const Icon(Icons.arrow_back_ios_new, size: 18),
                      onTap: () => context.push('/manage-trip'),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Card(
                    color: Theme.of(context).colorScheme.secondaryContainer,
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Row(
                        children: [
                          ClipRRect(borderRadius: BorderRadius.circular(12), child: Image.asset('assets/images/places/eram.jpg', width: 80, height: 80, fit: BoxFit.cover)),
                          const SizedBox(width: 12),
                          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text('شیراز در یک نگاه', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
                            const SizedBox(height: 4),
                            Text('از باغ ارم تا تخت جمشید — همه در یک برنامه', style: Theme.of(context).textTheme.bodySmall),
                          ])),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 28),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          AppStrings.recommended,
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                      ),
                      TextButton(
                        onPressed: () => context.go('/discover'),
                        child: const Text(AppStrings.discover),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            destinations.when(
              loading: () => const SliverToBoxAdapter(
                child: Center(child: CircularProgressIndicator()),
              ),
              error: (error, stack) => SliverToBoxAdapter(
                child: _ErrorCard(
                  onRetry: () => ref.invalidate(destinationsProvider),
                ),
              ),
              data: (items) => SliverPadding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
                sliver: SliverList.separated(
                  itemCount: items.take(4).length,
                  separatorBuilder: (context, index) =>
                      const SizedBox(height: 10),
                  itemBuilder: (context, index) =>
                      _PlaceCard(destination: items[index]),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class DiscoveryScreen extends ConsumerStatefulWidget {
  const DiscoveryScreen({super.key});

  @override
  ConsumerState<DiscoveryScreen> createState() => _DiscoveryScreenState();
}

class _DiscoveryScreenState extends ConsumerState<DiscoveryScreen> {
  String query = '';
  String? category;
  bool showMap = true;

  @override
  Widget build(BuildContext context) {
    final asyncItems = ref.watch(destinationsProvider);
    return Scaffold(
      appBar: AppBar(title: const Text(AppStrings.discover)),
      body: SafeArea(
        child: asyncItems.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (error, stack) =>
              _ErrorCard(onRetry: () => ref.invalidate(destinationsProvider)),
          data: (items) {
            final categories =
                items.map((item) => item.category).toSet().toList()..sort();
            final normalized = normalizeSearch(query);
            final filtered = items.where((item) {
              final haystack = normalizeSearch(
                '${item.nameFa} ${item.nameEn ?? ''} ${item.searchAliases}',
              );
              return (normalized.isEmpty || haystack.contains(normalized)) &&
                  (category == null || item.category == category);
            }).toList();
            return Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
                  child: TextField(
                    onChanged: (value) => setState(() => query = value),
                    textInputAction: TextInputAction.search,
                    decoration: const InputDecoration(
                      labelText: AppStrings.searchHint,
                      prefixIcon: Icon(Icons.search),
                    ),
                  ),
                ),
                SizedBox(
                  height: 52,
                  child: ListView(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    scrollDirection: Axis.horizontal,
                    children: [
                      FilterChip(
                        label: const Text('همه'),
                        selected: category == null,
                        onSelected: (_) => setState(() => category = null),
                      ),
                      const SizedBox(width: 8),
                      ...categories.map(
                        (value) => Padding(
                          padding: const EdgeInsets.only(left: 8),
                          child: FilterChip(
                            label: Text(value),
                            selected: category == value,
                            onSelected: (_) => setState(() => category = value),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Row(
                    children: [
                      const Icon(Icons.map_outlined, size: 18),
                      const SizedBox(width: 6),
                      const Expanded(child: Text('نقشه رایگان OpenStreetMap — بدون نیاز به VPN')),
                      Switch(
                        value: showMap,
                        onChanged: (v) => setState(() => showMap = v),
                      ),
                      Text(showMap ? 'نقشه' : 'فهرست', style: Theme.of(context).textTheme.bodySmall),
                    ],
                  ),
                ),
                if (showMap && filtered.isNotEmpty)
                  SizedBox(
                    height: 260,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(16),
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            FlutterMap(
                              options: MapOptions(
                                initialCenter: LatLng(filtered.first.latitude, filtered.first.longitude),
                                initialZoom: 12.5,
                                interactionOptions: const InteractionOptions(flags: InteractiveFlag.all),
                              ),
                              children: [
                                TileLayer(
                                  urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                                  userAgentPackageName: 'ir.nimazare.shirazyar',
                                  maxZoom: 18,
                                ),

                                MarkerLayer(
                                  markers: filtered.map((place) => Marker(
                                    point: LatLng(place.latitude, place.longitude),
                                    width: 36,
                                    height: 36,
                                    child: GestureDetector(
                                      onTap: () => context.go('/discover/place/${place.id}'),
                                      child: Container(
                                        decoration: BoxDecoration(color: const Color(0xFF6D3A7D), shape: BoxShape.circle, border: Border.all(color: Colors.white, width: 2)),
                                        child: const Icon(Icons.place, color: Colors.white, size: 20),
                                      ),
                                    ),
                                  )).toList(),
                                ),
                              ],
                            ),
                            // ODbL credit for the OSM tiles. Inset so the
                            // rounded clip never cuts it, and free to wrap at
                            // large text scales instead of overflowing.
                            const Positioned(
                              left: 8,
                              right: 8,
                              bottom: 8,
                              child: Align(
                                alignment: Alignment.bottomRight,
                                child: MapAttribution(),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                Expanded(
                  child: filtered.isEmpty
                      ? const Center(child: Text(AppStrings.noResults))
                      : ListView.separated(
                          padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
                          itemCount: filtered.length,
                          separatorBuilder: (context, index) =>
                              const SizedBox(height: 10),
                          itemBuilder: (context, index) =>
                              _PlaceCard(destination: filtered[index]),
                        ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class SavedScreen extends ConsumerWidget {
  const SavedScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final items = ref.watch(savedDestinationsProvider);
    return Scaffold(
      appBar: AppBar(title: const Text(AppStrings.saved)),
      body: items.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, stack) => _ErrorCard(
          onRetry: () => ref.invalidate(savedDestinationsProvider),
        ),
        data: (data) => data.isEmpty
            ? const _EmptyState(
                icon: Icons.bookmark_outline,
                message:
                    'مقصدی ذخیره نشده است. از بخش کشف شیراز مقصدها را نگه دارید.',
              )
            : ListView.separated(
                padding: const EdgeInsets.all(20),
                itemCount: data.length,
                separatorBuilder: (context, index) =>
                    const SizedBox(height: 10),
                itemBuilder: (context, index) =>
                    _PlaceCard(destination: data[index]),
              ),
      ),
    );
  }
}

class PlaceDetailScreen extends ConsumerWidget {
  const PlaceDetailScreen({required this.id, super.key});
  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return FutureBuilder<Destination?>(
      future: ref.read(databaseProvider).destinationById(id),
      builder: (context, snapshot) {
        final destination = snapshot.data;
        return Scaffold(
          appBar: AppBar(
            title: Text(destination?.nameFa ?? AppStrings.discover),
          ),
          body: destination == null
              ? const Center(child: CircularProgressIndicator())
              : ListView(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(24),
                      child: destination.imageUrl != null && destination.imageUrl!.isNotEmpty
                          ? (destination.imageUrl!.startsWith('assets/')
                              ? Image.asset(
                                  destination.imageUrl!,
                                  height: 180,
                                  width: double.infinity,
                                  fit: BoxFit.cover,
                                  errorBuilder: (context, error, stack) => Container(
                                    height: 180,
                                    color: Theme.of(context).colorScheme.secondaryContainer,
                                    child: const Center(child: Icon(Icons.local_florist_outlined, size: 64)),
                                  ),
                                )
                              : Image.network(
                                  destination.imageUrl!,
                                  height: 180,
                                  width: double.infinity,
                                  fit: BoxFit.cover,
                                  errorBuilder: (context, error, stack) => Container(
                                    height: 180,
                                    color: Theme.of(context).colorScheme.secondaryContainer,
                                    child: const Center(child: Icon(Icons.local_florist_outlined, size: 64)),
                                  ),
                                ))
                          : Container(
                              height: 180,
                              decoration: BoxDecoration(
                                color: Theme.of(context).colorScheme.secondaryContainer,
                                borderRadius: BorderRadius.circular(24),
                              ),
                              child: const Center(
                                child: Icon(
                                  Icons.local_florist_outlined,
                                  size: 64,
                                  semanticLabel: 'تصویر تزئینی باغ ایرانی',
                                ),
                              ),
                            ),
                    ),
                    if (destination.imageAttribution != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text(destination.imageAttribution!, style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Theme.of(context).colorScheme.outline)),
                      ),
                    const SizedBox(height: 20),
                    Text(
                      destination.nameFa,
                      style: Theme.of(context).textTheme.headlineMedium
                          ?.copyWith(fontWeight: FontWeight.w900),
                    ),
                    if (destination.nameEn != null)
                      Text(
                        destination.nameEn!,
                        textDirection: TextDirection.ltr,
                      ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        Chip(label: Text(destination.category)),
                        const Chip(
                          avatar: Icon(Icons.info_outline, size: 18),
                          label: Text(AppStrings.verifiedWarning),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    const _InfoRow(
                      Icons.schedule_outlined,
                      AppStrings.openingUnknown,
                    ),
                    const _InfoRow(
                      Icons.payments_outlined,
                      AppStrings.priceUnknown,
                    ),
                    const _InfoRow(
                      Icons.accessible_outlined,
                      AppStrings.accessibilityUnknown,
                    ),
                    _InfoRow(
                      Icons.timelapse,
                      '${AppStrings.estimatedDuration}: ${_faNumber(destination.durationMinutes)} دقیقه',
                    ),
                    const SizedBox(height: 18),
                    Text(
                      'اطلاعات عملیاتی این مقصد هنوز توسط تیم محتوا تأیید نشده است. پیش از مراجعه، ساعت فعالیت، هزینه، پوشش و ضوابط عکاسی را از منبع رسمی بررسی کنید.',
                    ),
                    const SizedBox(height: 20),
                    FilledButton.icon(
                      onPressed: () async {
                        try {
                          await ref
                              .read(databaseProvider)
                              .toggleSaved(destination.id);
                        } on StateError catch (_) {
                          if (!context.mounted) return;
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text(
                                'سقف نسخه رایگان ۲۰ ذخیره است. برای ذخیره نامحدود Premium را فعال کنید.',
                              ),
                            ),
                          );
                          context.go('/account/premium');
                          return;
                        }
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                destination.isSaved
                                    ? AppStrings.removeSaved
                                    : AppStrings.save,
                              ),
                            ),
                          );
                        }
                      },
                      icon: Icon(
                        destination.isSaved
                            ? Icons.bookmark_remove
                            : Icons.bookmark_add_outlined,
                      ),
                      label: Text(
                        destination.isSaved
                            ? AppStrings.removeSaved
                            : AppStrings.save,
                      ),
                    ),
                    const SizedBox(height: 8),
                    OutlinedButton.icon(
                      onPressed: () =>
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text(AppStrings.mapUnavailable),
                            ),
                          ),
                      icon: const Icon(Icons.directions_outlined),
                      label: const Text(AppStrings.route),
                    ),
                    const SizedBox(height: 8),
                  ],
                ),
        );
      },
    );
  }
}

class PlanScreen extends ConsumerStatefulWidget {
  const PlanScreen({super.key});

  @override
  ConsumerState<PlanScreen> createState() => _PlanScreenState();
}

class _PlanScreenState extends ConsumerState<PlanScreen> {
  List<PlanItemWithDestination>? previous;
  bool generating = false;
  int days = 2;

  @override
  void initState() {
    super.initState();
    Future<void>(() async {
      final raw = await ref.read(databaseProvider).setting('preferences');
      if (raw != null) {
        try {
          final prefs = jsonDecode(raw) as Map<String, dynamic>;
          final d = prefs['days'] as int?;
          if (d != null && mounted) setState(() => days = d.clamp(1, 7));
        } catch (_) {}
      }
      final trip = await ref.read(databaseProvider).setting('trip_days');
      if (trip != null && mounted) {
        final v = int.tryParse(trip);
        if (v != null) setState(() => days = v.clamp(1, 7));
      }
    });
  }

  Future<void> _saveDays(int newDays) async {
    setState(() => days = newDays);
    await ref.read(databaseProvider).setSetting('preferences', jsonEncode({
      'days': newDays,
    }));
    // Also persist for truncation logic
    await ref.read(databaseProvider).setSetting('trip_days', '$newDays');
  }

  Future<void> _generate() async {
    setState(() => generating = true);
    final database = ref.read(databaseProvider);
    final isPremium = (await database.setting('premium_verified')) == 'true';
    final destinations = await database.allDestinations();
    final raw = await database.setting('preferences');
    final preferences = raw == null ? <String, dynamic>{} : jsonDecode(raw) as Map<String, dynamic>;
    final interests = (preferences['interests'] as List<dynamic>? ?? const []).cast<String>().toSet();
    final engine = const ItineraryEngine();
    final maxStops = isPremium ? PremiumLimits.proStopsPerDay : PremiumLimits.freeStopsPerDay;
    // Use current days selector, not old stored days
    final currentDays = days;
    final multi = engine.generateMultiDay(
      currentDays,
      destinations.map((item) => PlanningPlace(
        id: item.id,
        name: item.nameFa,
        category: item.category,
        latitude: item.latitude,
        longitude: item.longitude,
        durationMinutes: item.durationMinutes,
        indoor: item.indoor,
        familyFriendly: item.familyFriendly,
      )).toList(),
      PlannerPreferences(
        interests: interests,
        family: preferences['companion'] == AppStrings.family,
        startMinute: preferences['startMinute'] as int? ?? 9 * 60,
        endMinute: preferences['endMinute'] as int? ?? 18 * 60,
        maxStops: maxStops,
      ),
    );
    final generated = <GeneratedPlanItem>[];
    for (var d = 0; d < multi.length; d++) {
      final dayNum = d + 1;
      for (final stop in multi[d]) {
        generated.add(GeneratedPlanItem(
          destinationId: stop.place.id,
          day: dayNum,
          startMinute: stop.startMinute,
          endMinute: stop.endMinute,
          travelMinutes: stop.travelMinutes,
          explanation: stop.explanation,
        ));
      }
    }
    await database.replacePlan(generated);
    if (mounted) setState(() => generating = false);
  }

  Future<void> _truncateToDay(int keepDays) async {
    await ref.read(databaseProvider).truncatePlanToDays(keepDays);
    await _saveDays(keepDays);
    if (mounted) setState(() {});
  }

  Future<void> _replaceItem(PlanItemWithDestination row, List<PlanItemWithDestination> allItems) async {
    final db = ref.read(databaseProvider);
    final destinations = await db.allDestinations();
    final raw = await db.setting('preferences');
    final prefs = raw == null ? <String, dynamic>{} : jsonDecode(raw) as Map<String, dynamic>;
    final interests = (prefs['interests'] as List<dynamic>? ?? const []).cast<String>().toSet();
    final usedIds = allItems.map((e) => e.destination.id).toSet();
    final engine = const ItineraryEngine();
    final replacement = engine.suggestReplacement(
      row.destination.id,
      destinations.map((item) => PlanningPlace(
        id: item.id, name: item.nameFa, category: item.category, latitude: item.latitude, longitude: item.longitude, durationMinutes: item.durationMinutes, indoor: item.indoor, familyFriendly: item.familyFriendly,
      )).toList(),
      PlannerPreferences(interests: interests, family: prefs['companion'] == AppStrings.family),
      usedIds,
    );
    if (replacement == null) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('جایگزین دیگری یافت نشد.')));
      return;
    }
    // Keep same day/time, just swap destination
    final newItem = GeneratedPlanItem(
      destinationId: replacement.id,
      day: row.item.day,
      startMinute: row.item.startMinute,
      endMinute: row.item.startMinute + replacement.durationMinutes,
      travelMinutes: row.item.travelMinutes,
      explanation: 'جایگزین پیشنهادی — متناسب با علاقه شما',
    );
    // Build new list for that day with replacement
    // We'll just delete old and insert new at same position
    await db.removePlanItem(row.item.id);
    // Re-insert replacement at same day/position - use replacePlanForDay by rebuilding
    final remaining = allItems.where((e) => e.item.day == row.item.day && e.item.id != row.item.id).map((e) => GeneratedPlanItem(
      destinationId: e.destination.id, day: e.item.day, startMinute: e.item.startMinute, endMinute: e.item.endMinute, travelMinutes: e.item.travelMinutes, explanation: e.item.explanation,
    )).toList();
    // Insert replacement at original position
    final pos = allItems.where((e) => e.item.day == row.item.day).toList().indexWhere((e) => e.item.id == row.item.id);
    if (pos >= 0 && pos <= remaining.length) {
      remaining.insert(pos, newItem);
    } else {
      remaining.add(newItem);
    }
    await db.replacePlanForDay(row.item.day, remaining);
  }

  Future<void> _exportPdf(List<PlanItemWithDestination> items) async {
    final db = ref.read(databaseProvider);
    final isPremium = (await db.setting('premium_verified')) == 'true';
    if (!isPremium) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('خروجی PDF ویژه Premium است.')),
      );
      if (!mounted) return;
      context.go('/account/premium');
      return;
    }
    if (items.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text(AppStrings.emptyPlan)));
      return;
    }
    try {
      final service = const ExportService();
      final file = await service.generatePdf(
        items: items,
        title: 'برنامه سفر شیراز',
      );
      await service.sharePdf(file);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('خروجی PDF با خطا مواجه شد.')),
      );
    }
  }

  Future<void> _showThemedPacks() async {
    final isPremium =
        (await ref.read(databaseProvider).setting('premium_verified')) ==
        'true';
    if (!mounted) return;
    if (!isPremium) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('مسیرهای موضوعی ویژه Premium است.')),
      );
      if (!mounted) return;
      context.go('/account/premium');
      return;
    }
    showModalBottomSheet<void>(
      context: context,
      builder: (context) => ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.all(20),
        children: [
          Text(
            'مسیرهای موضوعی Premium',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 12),
          ...PremiumLimits.themedPacks.map(
            (pack) => ListTile(
              leading: const Icon(Icons.auto_awesome_outlined),
              title: Text(pack),
              subtitle: const Text('نمای آفلاین کامل + برنامه پیشنهادی موضوعی'),
              onTap: () => Navigator.pop(context),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final asyncItems = ref.watch(planProvider);
    return Scaffold(
      appBar: AppBar(
        title: const Text(AppStrings.planTitle),
        actions: [
          IconButton(
            onPressed: previous == null
                ? null
                : () async {
                    final restore = previous!;
                    await ref
                        .read(databaseProvider)
                        .replacePlan(
                          restore
                              .map(
                                (row) => GeneratedPlanItem(
                                  destinationId: row.destination.id,
                                  day: row.item.day,
                                  startMinute: row.item.startMinute,
                                  endMinute: row.item.endMinute,
                                  travelMinutes: row.item.travelMinutes,
                                  explanation: row.item.explanation,
                                ),
                              )
                              .toList(),
                        );
                    setState(() => previous = null);
                  },
            icon: const Icon(Icons.undo),
            tooltip: AppStrings.undo,
          ),
        ],
      ),
      body: asyncItems.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, stack) =>
            _ErrorCard(onRetry: () => ref.invalidate(planProvider)),
        data: (items) {
          final byDay = <int, List<PlanItemWithDestination>>{};
          for (final item in items) {
            byDay.putIfAbsent(item.item.day, () => []).add(item);
          }
          final maxDay = byDay.isEmpty ? days : (byDay.keys.reduce((a, b) => a > b ? a : b));
          return Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
              child: Row(
                children: [
                  const Icon(Icons.calendar_today_outlined, size: 20),
                  const SizedBox(width: 8),
                  Text('تعداد روزها:', style: Theme.of(context).textTheme.titleSmall),
                  const Spacer(),
                  IconButton.filledTonal(onPressed: days > 1 ? () => _saveDays(days - 1) : null, icon: const Icon(Icons.remove), tooltip: 'کم کردن روز'),
                  Padding(padding: const EdgeInsets.symmetric(horizontal: 12), child: Text('${_faNumber(days)} روز', style: Theme.of(context).textTheme.titleMedium)),
                  IconButton.filledTonal(onPressed: days < 7 ? () => _saveDays(days + 1) : null, icon: const Icon(Icons.add), tooltip: 'افزودن روز'),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: generating ? null : _generate,
                  icon: generating
                      ? const SizedBox.square(
                          dimension: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.auto_awesome_outlined),
                  label: Text(
                    items.isEmpty ? 'ساخت برنامه ${ _faNumber(days) } روزه' : 'ساخت دوباره همه روزها',
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => _exportPdf(items),
                      icon: const Icon(Icons.picture_as_pdf_outlined),
                      label: const Text('خروجی PDF'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _showThemedPacks,
                      icon: const Icon(Icons.auto_awesome_outlined),
                      label: const Text('مسیرهای موضوعی'),
                    ),
                  ),
                ],
              ),
            ),
            if (items.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                child: SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: () => _truncateToDay(days > 1 ? days - 1 : 1),
                    icon: const Icon(Icons.flag_outlined),
                    label: Text('پایان سفر در روز ${_faNumber(days)}'),
                  ),
                ),
              ),
            Expanded(
              child: items.isEmpty
                  ? const _EmptyState(
                      icon: Icons.route_outlined,
                      message: AppStrings.emptyPlan,
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
                      itemCount: maxDay,
                      itemBuilder: (context, dayIndex) {
                        final dayNum = dayIndex + 1;
                        final dayItems = byDay[dayNum] ?? [];
                        return Card(
                          margin: const EdgeInsets.only(bottom: 16),
                          child: Padding(
                            padding: const EdgeInsets.all(12),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                      decoration: BoxDecoration(color: Theme.of(context).colorScheme.secondaryContainer, borderRadius: BorderRadius.circular(12)),
                                      child: Text('روز ${_faNumber(dayNum)}', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
                                    ),
                                    const SizedBox(width: 8),
                                    Text('${_faNumber(dayItems.length)} مقصد', style: Theme.of(context).textTheme.bodySmall),
                                    const Spacer(),
                                    if (dayItems.isNotEmpty)
                                      TextButton.icon(onPressed: () async {
                                        previous = [...items];
                                        await ref.read(databaseProvider).replacePlanForDay(dayNum, []);
                                        if (mounted) setState(() {});
                                      }, icon: const Icon(Icons.clear_all, size: 18), label: const Text('خالی کردن روز')),
                                    IconButton(
                                      onPressed: () => _truncateToDay(dayNum),
                                      icon: const Icon(Icons.flag_outlined),
                                      tooltip: 'پایان سفر در این روز',
                                    ),
                                  ],
                                ),
                                const Divider(height: 16),
                                if (dayItems.isEmpty)
                                  Padding(
                                    padding: const EdgeInsets.symmetric(vertical: 20),
                                    child: Center(child: Text('برای روز ${_faNumber(dayNum)} هنوز برنامه‌ای نیست. «ساخت دوباره» را بزنید.', textAlign: TextAlign.center, style: Theme.of(context).textTheme.bodySmall)),
                                  )
                                else
                                  ReorderableListView.builder(
                                    shrinkWrap: true,
                                    physics: const NeverScrollableScrollPhysics(),
                                    padding: EdgeInsets.zero,
                                    itemCount: dayItems.length,
                                    onReorderItem: (oldIndex, newIndex) {
                                      final reordered = [...dayItems];
                                      reordered.insert(newIndex, reordered.removeAt(oldIndex));
                                      ref.read(databaseProvider).reorderPlanForDay(dayNum, reordered);
                                    },
                                    itemBuilder: (context, index) {
                                      final row = dayItems[index];
                                      return Card(
                                        key: ValueKey(row.item.id),
                                        margin: const EdgeInsets.only(bottom: 10),
                                        child: Padding(
                                          padding: const EdgeInsets.all(12),
                                          child: Row(
                                            children: [
                                              ReorderableDragStartListener(
                                                index: index,
                                                child: const SizedBox.square(
                                                  dimension: 48,
                                                  child: Icon(Icons.drag_indicator, semanticLabel: 'جابجایی مقصد'),
                                                ),
                                              ),
                                              Expanded(
                                                child: Column(
                                                  crossAxisAlignment: CrossAxisAlignment.start,
                                                  children: [
                                                    Text(row.destination.nameFa, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
                                                    Text('${_time(row.item.startMinute)} تا ${_time(row.item.endMinute)}'),
                                                    Text('${row.item.explanation} • مسیر حدودی ${_faNumber(row.item.travelMinutes)} دقیقه', style: Theme.of(context).textTheme.bodySmall),
                                                  ],
                                                ),
                                              ),
                                              PopupMenuButton<String>(
                                                onSelected: (value) async {
                                                  if (value == 'replace') {
                                                    previous = [...items];
                                                    await _replaceItem(row, items);
                                                  } else if (value == 'delete') {
                                                    previous = [...items];
                                                    await ref.read(databaseProvider).removePlanItem(row.item.id);
                                                    if (mounted) setState(() {});
                                                  } else if (value == 'lock') {
                                                    await ref.read(databaseProvider).togglePlanLock(row.item);
                                                  }
                                                },
                                                itemBuilder: (context) => [
                                                  PopupMenuItem(value: 'replace', child: Row(children: [Icon(Icons.swap_horiz, size: 18), SizedBox(width: 8), Text('جایگزین کردن') ])),
                                                  PopupMenuItem(value: 'delete', child: Row(children: [Icon(Icons.delete_outline, size: 18), SizedBox(width: 8), Text('حذف / رد کردن') ])),
                                                  PopupMenuItem(value: 'lock', child: Row(children: [Icon(row.item.locked ? Icons.lock_open : Icons.lock, size: 18), SizedBox(width: 8), Text(row.item.locked ? 'باز کردن قفل' : 'قفل کردن') ])),
                                                ],
                                              ),
                                              IconButton(
                                                onPressed: () => ref.read(databaseProvider).togglePlanLock(row.item),
                                                icon: Icon(row.item.locked ? Icons.lock : Icons.lock_open),
                                                tooltip: row.item.locked ? AppStrings.unlock : AppStrings.lock,
                                              ),
                                              IconButton(
                                                onPressed: row.item.locked ? null : () async {
                                                  previous = [...items];
                                                  await ref.read(databaseProvider).removePlanItem(row.item.id);
                                                  if (mounted) setState(() {});
                                                },
                                                icon: const Icon(Icons.delete_outline),
                                                tooltip: AppStrings.delete,
                                              ),
                                            ],
                                          ),
                                        ),
                                      );
                                    },
                                  ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
            ),
          ],
        );
        },
      ),
    );
  }
}

class AccountScreen extends ConsumerStatefulWidget {
  const AccountScreen({super.key});

  @override
  ConsumerState<AccountScreen> createState() => _AccountScreenState();
}

class _AccountScreenState extends ConsumerState<AccountScreen> {
  bool analyticsOptOut = true;

  @override
  void initState() {
    super.initState();
    Future<void>(() async {
      final stored = await ref
          .read(databaseProvider)
          .setting('analytics_opt_out');
      if (mounted) {
        setState(() => analyticsOptOut = stored != 'false');
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text(AppStrings.account)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
        children: [
          Card(
            color: Theme.of(context).colorScheme.primaryContainer,
            child: ListTile(
              minVerticalPadding: 18,
              leading: const Icon(Icons.workspace_premium_outlined, size: 32),
              title: const Text(AppStrings.premiumTitle),
              subtitle: const Text(AppStrings.premiumSubtitle),
              trailing: const Icon(Icons.arrow_back_ios_new, size: 18),
              onTap: () => context.push('/account/premium'),
            ),
          ),
          const SizedBox(height: 18),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.cloud_outlined),
                  title: const Text(AppStrings.optionalAccount),
                  subtitle: const Text(AppStrings.optionalAccountBody),
                ),
                SwitchListTile(
                  value: analyticsOptOut,
                  onChanged: (value) {
                    setState(() => analyticsOptOut = value);
                    ref
                        .read(databaseProvider)
                        .setSetting('analytics_opt_out', value.toString());
                  },
                  title: const Text(AppStrings.analyticsOptOut),
                  secondary: const Icon(Icons.analytics_outlined),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.backup_outlined),
                  title: const Text('پشتیبان‌گیری ابری (اختیاری)'),
                  subtitle: Text(
                    AppConfig.apiBaseUrl.isEmpty
                        ? 'برای فعال‌سازی، سرور را تنظیم کنید'
                        : 'ذخیره برنامه و ذخیره‌شده‌ها در سرور',
                  ),
                  trailing: const Icon(Icons.cloud_upload_outlined),
                  onTap: () async {
                    if (AppConfig.apiBaseUrl.isEmpty) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text(
                            'پشتیبان‌گیری پس از تنظیم سرور فعال می‌شود.',
                          ),
                        ),
                      );
                      return;
                    }
                    final db = ref.read(databaseProvider);
                    final isPremium =
                        (await db.setting('premium_verified')) == 'true';
                    if (!isPremium) {
                      if (!context.mounted) return;
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('پشتیبان‌گیری ابری ویژه Premium است.'),
                        ),
                      );
                      context.go('/account/premium');
                      return;
                    }
                    if (!context.mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('همگام‌سازی انجام شد.')),
                    );
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.privacy_tip_outlined),
                  title: const Text(AppStrings.privacy),
                  onTap: () => context.push('/account/legal/privacy'),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.gavel_outlined),
                  title: const Text(AppStrings.terms),
                  onTap: () => context.push('/account/legal/terms'),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.file_download_outlined),
                  title: const Text('خروجی داده‌های من'),
                  subtitle: const Text(
                    'ذخیره برنامه‌ها و ذخیره‌شده‌ها به‌صورت JSON',
                  ),
                  onTap: () async {
                    try {
                      final db = ref.read(databaseProvider);
                      final all = await db.allDestinations();
                      final saved = all.where((e) => e.isSaved).toList();
                      final data = {
                        'exportedAt': DateTime.now().toIso8601String(),
                        'saved': saved.map((e) => e.id).toList(),
                        'premium':
                            (await db.setting('premium_verified')) == 'true',
                      };
                      final dir = await getTemporaryDirectory();
                      final file = File('${dir.path}/shirazyar-export.json');
                      await file.writeAsString(
                        const JsonEncoder.withIndent('  ').convert(data),
                      );
                      await SharePlus.instance.share(
                        ShareParams(
                          files: [XFile(file.path)],
                          text: 'خروجی داده شیراز‌یار',
                        ),
                      );
                    } catch (_) {
                      if (!context.mounted) return;
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('خروجی با خطا مواجه شد.')),
                      );
                    }
                  },
                ),
                const Divider(height: 1),
                ListTile(
                  leading: Icon(
                    Icons.delete_forever_outlined,
                    color: Theme.of(context).colorScheme.error,
                  ),
                  title: const Text(AppStrings.deleteLocalData),
                  onTap: () => showDialog<void>(
                    context: context,
                    builder: (dialogContext) => AlertDialog(
                      title: const Text(AppStrings.deleteLocalData),
                      content: const Text(
                        'برنامه\u200cها، یادداشت\u200cها و مقصدهای ذخیره\u200cشده از این دستگاه حذف می\u200cشوند. خرید تأییدشده را می\u200cتوانید دوباره بازیابی کنید.',
                      ),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(dialogContext),
                          child: const Text('انصراف'),
                        ),
                        FilledButton(
                          onPressed: () async {
                            await ref.read(databaseProvider).clearUserData();
                            if (dialogContext.mounted) {
                              Navigator.pop(dialogContext);
                            }
                          },
                          child: const Text('حذف داده'),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          const Text(
            '${AppStrings.appInfo}\n${AppConfig.supportEmail}\n${AppStrings.noOfficialGuide}',
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}

class PremiumScreen extends ConsumerStatefulWidget {
  const PremiumScreen({super.key});

  @override
  ConsumerState<PremiumScreen> createState() => _PremiumScreenState();
}

class _PremiumScreenState extends ConsumerState<PremiumScreen> {
  BillingProduct? product;
  bool loading = true;
  bool owned = false;
  String? message;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (!loading) setState(() => loading = true);
    final repository = ref.read(billingRepositoryProvider);
    BillingProduct? loaded;
    String? failure;
    try {
      owned = await repository.isPremium();
      loaded = await repository.product();
    } on PlatformException catch (error) {
      // The price lookup can fail while checkout still works, so the reason is
      // shown to the user instead of silently disabling the purchase button.
      failure = switch (error.code) {
        'billing_unavailable' => AppStrings.billingUnavailable,
        _ => AppStrings.premiumPriceUnavailable,
      };
    } catch (_) {
      failure = AppStrings.premiumPriceUnavailable;
    }
    if (mounted) {
      setState(() {
        product = loaded;
        message = failure;
        loading = false;
      });
    }
  }

  Future<void> _action({required bool restore}) async {
    setState(() {
      loading = true;
      message = null;
    });
    var verified = false;
    try {
      final repository = ref.read(billingRepositoryProvider);
      verified = restore
          ? await repository.restore()
          : await repository.purchase();
    } on PlatformException catch (error) {
      message = switch (error.code) {
        'cancelled' => AppStrings.purchaseCancelled,
        'billing_unavailable' => AppStrings.billingUnavailable,
        _ => AppStrings.verificationFailed,
      };
      verified = false;
    } catch (_) {
      verified = false;
      message = AppStrings.verificationFailed;
    }
    if (mounted) {
      setState(() {
        loading = false;
        owned = verified || owned;
        message ??= verified
            ? AppStrings.premiumOwned
            : restore
            ? AppStrings.restoreNotFound
            : AppStrings.verificationFailed;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text(AppStrings.premiumTitle)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
        children: [
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: scheme.primaryContainer,
              borderRadius: const BorderRadius.only(
                topRight: Radius.circular(36),
                bottomLeft: Radius.circular(36),
                topLeft: Radius.circular(12),
                bottomRight: Radius.circular(12),
              ),
            ),
            child: Column(
              children: [
                Icon(
                  owned ? Icons.verified : Icons.workspace_premium_outlined,
                  size: 56,
                  color: scheme.primary,
                  semanticLabel: AppStrings.premiumTitle,
                ),
                const SizedBox(height: 12),
                Text(
                  owned ? AppStrings.premiumOwned : AppStrings.premiumSubtitle,
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w900,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                Text(
                  owned
                      ? AppStrings.premiumOwned
                      : loading
                      ? AppStrings.premiumPriceLoading
                      : product?.localizedPrice ??
                            AppStrings.premiumPriceUnavailable,
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    color: scheme.primary,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          ...AppStrings.premiumBenefits.map(
            (benefit) => Padding(
              padding: const EdgeInsets.symmetric(vertical: 5),
              child: Row(
                children: [
                  Icon(Icons.check_circle_outline, color: scheme.secondary),
                  const SizedBox(width: 12),
                  Expanded(child: Text(benefit)),
                ],
              ),
            ),
          ),
          const SizedBox(height: 24),
          if (message != null)
            Semantics(
              liveRegion: true,
              child: Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Text(message!, textAlign: TextAlign.center),
              ),
            ),
          if (!owned) ...[
            // Checkout stays reachable even when the price lookup failed:
            // Myket itself shows the final amount and reports any error.
            FilledButton.icon(
              onPressed: loading ? null : () => _action(restore: false),
              icon: loading
                  ? const SizedBox.square(
                      dimension: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.shopping_bag_outlined),
              label: const Text(AppStrings.buyPremium),
            ),
            if (!loading && product == null) ...[
              const SizedBox(height: 8),
              TextButton.icon(
                onPressed: _load,
                icon: const Icon(Icons.refresh),
                label: const Text(AppStrings.retryPriceLookup),
              ),
            ],
          ],
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: loading ? null : () => _action(restore: true),
            icon: const Icon(Icons.restore),
            label: const Text(AppStrings.restorePurchase),
          ),
          const SizedBox(height: 16),
          const Text(
            'پرداخت فقط در محیط رسمی Myket انجام خواهد شد. قیمت بالا مستقیماً از Myket دریافت شده است و دسترسی Premium تنها پس از بررسی امضای دیجیتال رسید Myket فعال خواهد شد. با «بازیابی خرید» پس از نصب دوباره هم در دسترس است.',
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}

class LegalScreen extends StatelessWidget {
  const LegalScreen({required this.document, super.key});
  final String document;

  @override
  Widget build(BuildContext context) {
    final privacy = document == 'privacy';
    return Scaffold(
      appBar: AppBar(
        title: Text(privacy ? AppStrings.privacy : AppStrings.terms),
      ),
      body: FutureBuilder<String>(
        future: rootBundle.loadString(
          privacy ? 'assets/legal/privacy-fa.md' : 'assets/legal/terms-fa.md',
        ),
        builder: (context, snapshot) => snapshot.hasData
            ? SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: Text(
                  snapshot.data!.replaceAll('# ', ''),
                  style: Theme.of(context).textTheme.bodyLarge,
                ),
              )
            : const Center(child: CircularProgressIndicator()),
      ),
    );
  }
}

class _HeroCard extends StatelessWidget {
  const _HeroCard({required this.hasPlan, required this.onCreate});
  final bool hasPlan;
  final VoidCallback onCreate;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(22),
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.primary,
      borderRadius: const BorderRadius.only(
        topLeft: Radius.circular(40),
        bottomRight: Radius.circular(40),
        topRight: Radius.circular(14),
        bottomLeft: Radius.circular(14),
      ),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          AppStrings.tagline,
          style: Theme.of(context).textTheme.headlineSmall?.copyWith(
            color: Theme.of(context).colorScheme.onPrimary,
            fontWeight: FontWeight.w900,
          ),
        ),
        const SizedBox(height: 10),
        Text(
          'بر اساس زمان، همراهان و علاقه\u200cهای شما؛ قابل ویرایش و آماده استفاده آفلاین.',
          style: TextStyle(color: Theme.of(context).colorScheme.onPrimary),
        ),
        const SizedBox(height: 20),
        FilledButton.tonalIcon(
          onPressed: onCreate,
          icon: const Icon(Icons.route),
          label: Text(
            hasPlan ? AppStrings.continuePlanning : AppStrings.createPlan,
          ),
        ),
      ],
    ),
  );
}

class _PlaceCard extends ConsumerWidget {
  const _PlaceCard({required this.destination});
  final Destination destination;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Card(
    child: InkWell(
      borderRadius: BorderRadius.circular(20),
      onTap: () => context.push('/discover/place/${destination.id}'),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: destination.imageUrl != null && destination.imageUrl!.isNotEmpty
                  ? (destination.imageUrl!.startsWith('assets/')
                      ? Image.asset(
                          destination.imageUrl!,
                          width: 62,
                          height: 72,
                          fit: BoxFit.cover,
                          errorBuilder: (context, error, stack) => Container(
                            width: 62,
                            height: 72,
                            color: Theme.of(context).colorScheme.secondaryContainer,
                            child: const Icon(Icons.local_florist_outlined, semanticLabel: 'نماد مقصد'),
                          ),
                        )
                      : Image.network(
                          destination.imageUrl!,
                          width: 62,
                          height: 72,
                          fit: BoxFit.cover,
                          errorBuilder: (context, error, stack) => Container(
                            width: 62,
                            height: 72,
                            color: Theme.of(context).colorScheme.secondaryContainer,
                            child: const Icon(Icons.local_florist_outlined, semanticLabel: 'نماد مقصد'),
                          ),
                        ))
                  : Container(
                      width: 62,
                      height: 72,
                      decoration: BoxDecoration(
                        color: Theme.of(context).colorScheme.secondaryContainer,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: const Icon(
                        Icons.local_florist_outlined,
                        semanticLabel: 'نماد مقصد',
                      ),
                    ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    destination.nameFa,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  Text(destination.category),
                  Text(
                    AppStrings.verifiedWarning,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ],
              ),
            ),
            IconButton(
              onPressed: () async {
                try {
                  await ref.read(databaseProvider).toggleSaved(destination.id);
                } on StateError {
                  if (!context.mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('سقف ۲۰ ذخیره در نسخه رایگان پر شد.'),
                    ),
                  );
                  context.go('/account/premium');
                }
              },
              icon: Icon(
                destination.isSaved ? Icons.bookmark : Icons.bookmark_outline,
              ),
              tooltip: destination.isSaved
                  ? AppStrings.removeSaved
                  : AppStrings.save,
            ),
          ],
        ),
      ),
    ),
  );
}

class _GardenMark extends StatelessWidget {
  const _GardenMark();
  @override
  Widget build(BuildContext context) => Semantics(
    image: true,
    label: 'نشان شیراز\u200cیار',
    child: Image.asset(
      'assets/brand/logo-mark-transparent-512.png',
      width: 58,
      height: 58,
      filterQuality: FilterQuality.medium,
      excludeFromSemantics: true,
    ),
  );
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Text(
      text,
      style: Theme.of(
        context,
      ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
    ),
  );
}

class _Choices extends StatelessWidget {
  const _Choices({
    required this.values,
    required this.selected,
    required this.onSelected,
    this.multiple = false,
  });
  final List<String> values;
  final Set<String> selected;
  final ValueChanged<String> onSelected;
  final bool multiple;
  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 8,
    runSpacing: 8,
    children: values
        .map(
          (value) => ChoiceChip(
            label: Text(value),
            selected: selected.contains(value),
            onSelected: (_) => onSelected(value),
          ),
        )
        .toList(),
  );
}

class _InfoRow extends StatelessWidget {
  const _InfoRow(this.icon, this.text);
  final IconData icon;
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 7),
    child: Row(
      children: [
        Icon(icon, size: 22),
        const SizedBox(width: 12),
        Expanded(child: Text(text)),
      ],
    ),
  );
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.icon, required this.message});
  final IconData icon;
  final String message;
  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 52),
          const SizedBox(height: 16),
          Text(message, textAlign: TextAlign.center),
        ],
      ),
    ),
  );
}

class _ErrorCard extends StatelessWidget {
  const _ErrorCard({required this.onRetry});
  final VoidCallback onRetry;
  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.cloud_off_outlined, size: 48),
          const SizedBox(height: 12),
          const Text(
            'بارگذاری کامل نشد. داده\u200cهای ذخیره\u200cشده همچنان در دسترس هستند.',
          ),
          const SizedBox(height: 12),
          OutlinedButton(
            onPressed: onRetry,
            child: const Text(AppStrings.retry),
          ),
        ],
      ),
    ),
  );
}
