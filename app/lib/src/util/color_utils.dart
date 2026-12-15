import 'dart:ui';

/// Parses `#RRGGBB`, `#AARRGGBB`, `RRGGBB` or `AARRGGBB` (Android
/// `toColorInt` format). Returns [fallback] for anything else.
Color parseHexColor(String code, {Color fallback = const Color(0xFF000000)}) {
  var hex = code.trim();
  if (hex.startsWith('#')) hex = hex.substring(1);
  if (hex.length == 6) hex = 'FF$hex';
  if (hex.length != 8) return fallback;
  final value = int.tryParse(hex, radix: 16);
  return value == null ? fallback : Color(value);
}
