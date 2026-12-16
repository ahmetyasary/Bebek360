/// Postgres satırı ↔ Dart dönüşüm yardımcıları.
///
/// Zamanlar sunucuya UTC ISO-8601 olarak gider, cihazda yerel saate çevrilir.
library;

typedef Row = Map<String, dynamic>;

/// DateTime → sunucuya yazılacak metin.
String iso(DateTime t) => t.toUtc().toIso8601String();
String? isoOrNull(DateTime? t) => t == null ? null : iso(t);

/// Sunucudan (ya da yerel kuyruktan) gelen zaman → yerel DateTime.
DateTime? ts(Object? v) {
  if (v is DateTime) return v.toLocal();
  if (v is String && v.isNotEmpty) return DateTime.tryParse(v)?.toLocal();
  return null;
}

/// Zorunlu zaman alanı; yoksa çağ başlangıcı (bozuk satır akışı düşürmesin).
DateTime tsReq(Object? v) => ts(v) ?? DateTime.fromMillisecondsSinceEpoch(0);

double? dbl(Object? v) => v is num ? v.toDouble() : (v is String ? double.tryParse(v) : null);

List<String> strList(Object? v) =>
    v is List ? [for (final e in v) if (e != null) e.toString()] : const [];

T enumByName<T extends Enum>(List<T> values, Object? name, T fallback) {
  for (final v in values) {
    if (v.name == name) return v;
  }
  return fallback;
}

T? enumOrNull<T extends Enum>(List<T> values, Object? name) {
  for (final v in values) {
    if (v.name == name) return v;
  }
  return null;
}
