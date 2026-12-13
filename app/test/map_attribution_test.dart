import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shirazyar/core/theme/app_theme.dart';
import 'package:shirazyar/features/maps/presentation/map_attribution.dart';

Widget _host(ThemeData theme, {TextScaler scaler = TextScaler.noScaling}) =>
    MaterialApp(
      theme: theme,
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: MediaQuery(
          data: MediaQueryData(textScaler: scaler),
          child: const Scaffold(
            body: Center(
              child: SizedBox(
                width: 320,
                height: 260,
                child: Align(
                  alignment: Alignment.bottomRight,
                  child: MapAttribution(),
                ),
              ),
            ),
          ),
        ),
      ),
    );

void main() {
  test('credits OpenStreetMap with the wording the ODbL licence expects', () {
    expect(MapAttribution.label, '© OpenStreetMap contributors');
    expect(
      MapAttribution.copyrightUri.toString(),
      'https://www.openstreetmap.org/copyright',
    );
  });

  for (final entry in {'light': AppTheme.light(), 'dark': AppTheme.dark()}.entries) {
    testWidgets('attribution is visible and opaque in ${entry.key} theme', (
      tester,
    ) async {
      await tester.pumpWidget(_host(entry.value));
      await tester.pumpAndSettle();

      final text = tester.widget<Text>(find.text(MapAttribution.label));
      // Latin credit must not be reordered by the surrounding RTL shell.
      expect(text.textDirection, TextDirection.ltr);
      expect(text.style?.color, entry.value.colorScheme.onSurface);

      final decoration = tester
          .widget<Container>(find.byType(Container))
          .decoration! as BoxDecoration;
      expect((decoration.color!.a), greaterThan(0.9));

      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('attribution wraps instead of overflowing at 2x text scale', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(AppTheme.light(), scaler: const TextScaler.linear(2)),
    );
    await tester.pumpAndSettle();

    expect(find.text(MapAttribution.label), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
