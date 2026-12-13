String normalizeSearch(String value) {
  const diacritics = '\u064B\u064C\u064D\u064E\u064F\u0650\u0651\u0652\u0670';
  return value
      .toLowerCase()
      .replaceAll(RegExp('[$diacritics]'), '')
      .replaceAll('ي', 'ی')
      .replaceAll('ى', 'ی')
      .replaceAll('ك', 'ک')
      .replaceAll('ۀ', 'ه')
      .replaceAll('ة', 'ه')
      .replaceAll('\u200c', ' ')
      .replaceAll(RegExp(r'[^a-z0-9\u0600-\u06ff ]'), ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
}
