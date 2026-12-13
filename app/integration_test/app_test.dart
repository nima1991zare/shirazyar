import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:shirazyar/main.dart' as app;

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('free offline onboarding to discovery happy path', (
    tester,
  ) async {
    app.main();
    await tester.pumpAndSettle(const Duration(seconds: 3));

    final skip = find.text('فعلاً رد می\u200cکنم');
    if (skip.evaluate().isNotEmpty) {
      await tester.tap(skip);
      await tester.pumpAndSettle();
    }
    expect(find.text('سلام، برای شیراز آماده\u200cای؟'), findsOneWidget);
    await tester.tap(find.text('کشف شیراز'));
    await tester.pumpAndSettle();
    expect(find.text('نام فارسی یا انگلیسی مقصد'), findsOneWidget);
    expect(
      find.text('نقشه در دسترس نیست؛ فهرست مقصدها فعال است.'),
      findsOneWidget,
    );
  });
}
