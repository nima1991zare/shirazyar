import 'package:flutter_test/flutter_test.dart';
import 'package:shirazyar/features/discovery/domain/search_normalizer.dart';

void main() {
  test('normalizes Arabic and Persian letter forms', () {
    expect(normalizeSearch('مسجد نصير الملك'), 'مسجد نصیر الملک');
  });

  test('removes diacritics and normalizes half spaces', () {
    expect(normalizeSearch('باغِ عفیف\u200cآباد'), 'باغ عفیف آباد');
  });

  test('preserves English transliteration searches', () {
    expect(normalizeSearch('  Naqsh-e Rostam! '), 'naqsh e rostam');
  });
}
