import 'package:shamsi_date/shamsi_date.dart';
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

abstract final class PersianTime {
  static bool _initialized = false;

  static void initialize() {
    if (_initialized) return;
    tz_data.initializeTimeZones();
    _initialized = true;
  }

  static tz.TZDateTime inTehran(DateTime utc) {
    initialize();
    return tz.TZDateTime.from(utc.toUtc(), tz.getLocation('Asia/Tehran'));
  }

  static Jalali jalaliInTehran(DateTime utc) =>
      Jalali.fromDateTime(inTehran(utc));
}
