/// One numbering system for every data value across apps.
///
/// `NumberFormat.decimalPattern('ar')` renders Latin digits in intl 0.20,
/// while `DateFormat` may render Arabic-Indic digits and insert RLM/LRM
/// controls around separators. Normalizes digits to ASCII and strips bidi
/// control characters so timestamps and identifiers do not mix numbering systems.
String pinDigits(String text) {
  final buffer = StringBuffer();
  for (final rune in text.runes) {
    // Arabic-Indic digits -> ASCII.
    if (rune >= 0x0660 && rune <= 0x0669) {
      buffer.writeCharCode(rune - 0x0660 + 0x30);
      continue;
    }
    // Extended Arabic-Indic digits (Persian) -> ASCII.
    if (rune >= 0x06F0 && rune <= 0x06F9) {
      buffer.writeCharCode(rune - 0x06F0 + 0x30);
      continue;
    }
    // Bidi controls: LRM, RLM, ALM, embeddings/overrides, isolates.
    if (rune == 0x200E ||
        rune == 0x200F ||
        rune == 0x061C ||
        (rune >= 0x202A && rune <= 0x202E) ||
        (rune >= 0x2066 && rune <= 0x2069)) {
      continue;
    }
    buffer.writeCharCode(rune);
  }
  return buffer.toString();
}

/// A numeric range that stays readable inside an RTL sentence.
///
/// Wraps the range in a left-to-right isolate so `1–10` is not reordered to
/// `10–1` by the bidi algorithm while surrounding RTL text reads right to left.
String ltrRange(int from, int to) => '\u2066$from–$to\u2069';
