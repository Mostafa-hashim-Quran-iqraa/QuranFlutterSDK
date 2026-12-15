// Tolerant JSON / SQLite value readers. The Quran data mixes ints, numeric
// strings and empty strings for the same columns, so every reader accepts any
// of them and returns null when the value cannot be read.

int? readInt(Object? value) {
  if (value == null) return null;
  if (value is int) return value;
  if (value is num) return value.toInt();
  return int.tryParse(value.toString().trim());
}

String? readString(Object? value) => value?.toString();

List<T> readList<T>(Object? value, T Function(Map<String, dynamic>) fromJson) {
  if (value is! List) return <T>[];
  return [
    for (final item in value)
      if (item is Map) fromJson(Map<String, dynamic>.from(item)),
  ];
}
