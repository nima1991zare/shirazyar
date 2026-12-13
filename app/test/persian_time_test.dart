import 'package:flutter_test/flutter_test.dart';
import 'package:shirazyar/core/time/persian_time.dart';

void main() {
  test('converts UTC to Asia Tehran without changing the instant', () {
    final utc = DateTime.utc(2026, 3, 21, 0);
    final tehran = PersianTime.inTehran(utc);
    expect(tehran.toUtc(), utc);
    expect(tehran.timeZoneOffset, const Duration(hours: 3, minutes: 30));
  });

  test('creates a valid Jalali date for Tehran', () {
    final jalali = PersianTime.jalaliInTehran(DateTime.utc(2026, 3, 21));
    expect(jalali.year, 1405);
    expect(jalali.month, 1);
  });
}
