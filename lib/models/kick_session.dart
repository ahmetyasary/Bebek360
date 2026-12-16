import '../data/row.dart';

import 'family.dart';

/// Tekme (bebek hareketi) sayımı.
///
/// Yöntem "10'a kadar say": hareketler tek tek işaretlenir, 10'a ulaşma süresi
/// kaydedilir. ACOG Practice Bulletin 229 (2021): 2 saate kadar sürede 10 ayrı
/// hareket hissedilmesi güven verici kabul edilir; ideal sayı ve süre kesin
/// tanımlı değildir. Sağlık Bakanlığı Doğum Öncesi Bakım Yönetim Rehberi (2018)
/// "bebek hareketlerinde azalma"yı tehlike işareti sayar (PDF s. 21).
/// Uygulama tanı koymaz; yalnızca sayar ve hatırlatır.
const int kKickTarget = 10;
const Duration kKickWindow = Duration(hours: 2);
const String kKickSource =
    'ACOG Practice Bulletin 229 (2021); Sağlık Bakanlığı Doğum Öncesi Bakım '
    'Yönetim Rehberi (2018)';

/// Kaydedilmiş bir sayım oturumu: `families/{f}/babies/{b}/kicks/{id}`.
class KickSession {
  final String id;
  final DateTime startedAt;
  final DateTime endedAt;
  final List<DateTime> kicks;
  final ParentRole? createdByRole;

  const KickSession({
    required this.id,
    required this.startedAt,
    required this.endedAt,
    required this.kicks,
    this.createdByRole,
  });

  int get count => kicks.length;
  Duration get duration => endedAt.difference(startedAt);
  bool get reachedTarget => count >= kKickTarget;

  /// Tablo: kicks
  factory KickSession.fromMap(Row d) => KickSession(
        id: d['id'] as String,
        startedAt: tsReq(d['started_at']),
        endedAt: tsReq(d['ended_at']),
        kicks: [for (final t in (d['kicks'] as List? ?? const [])) tsReq(t)],
        createdByRole: enumOrNull(ParentRole.values, d['created_by_role']),
      );

  Row toMap() => {
        'started_at': iso(startedAt),
        'ended_at': iso(endedAt),
        'count': count,
        'kicks': [for (final k in kicks) iso(k)],
      };
}

/// Ekrandaki çalışan sayım (saf mantık; test edilebilir).
class KickCounter {
  final List<DateTime> _kicks = [];

  KickCounter();

  /// Cihazda saklanan yarım sayımdan devam eder (en fazla [kKickTarget]).
  KickCounter.from(Iterable<DateTime> kicks) {
    _kicks.addAll(kicks.take(kKickTarget));
  }

  List<DateTime> get kicks => List.unmodifiable(_kicks);
  int get count => _kicks.length;
  bool get isStarted => _kicks.isNotEmpty;
  bool get isComplete => count >= kKickTarget;
  DateTime? get startedAt => isStarted ? _kicks.first : null;

  /// Hareket ekler. Hedefe ulaşıldıysa yok sayar ve false döner.
  bool kick(DateTime at) {
    if (isComplete) return false;
    _kicks.add(at);
    return true;
  }

  /// Yanlış dokunuşu geri alır.
  void undo() {
    if (_kicks.isNotEmpty) _kicks.removeLast();
  }

  void reset() => _kicks.clear();

  Duration elapsed(DateTime now) {
    final s = startedAt;
    if (s == null) return Duration.zero;
    // Tamamlandıysa süre 10. harekette durur.
    return (isComplete ? _kicks.last : now).difference(s);
  }

  /// 2 saat doldu ve hedefe ulaşılmadı.
  bool isOverdue(DateTime now) =>
      isStarted && !isComplete && elapsed(now) >= kKickWindow;

  KickSession toSession({DateTime? endedAt}) => KickSession(
        id: '',
        startedAt: _kicks.first,
        endedAt: endedAt ?? _kicks.last,
        kicks: kicks,
      );
}

/// Yarım kalan sayım bu kadar eskiyse geri yüklenmez (pencere 2 saat).
const Duration kKickDraftMaxAge = Duration(hours: 12);

/// Yarım sayımı cihazda saklamak için: hareket zamanları, ms, virgülle.
String encodeKickDraft(List<DateTime> kicks) =>
    kicks.map((k) => k.millisecondsSinceEpoch).join(',');

/// Saklanan yarım sayımı çözer; bozuk, boş, tamamlanmış ya da
/// [kKickDraftMaxAge]'den eskiyse null döner.
List<DateTime>? decodeKickDraft(String? raw, DateTime now) {
  if (raw == null || raw.isEmpty) return null;
  final kicks = <DateTime>[];
  for (final part in raw.split(',')) {
    final ms = int.tryParse(part);
    if (ms == null) return null;
    kicks.add(DateTime.fromMillisecondsSinceEpoch(ms));
  }
  if (kicks.isEmpty || kicks.length >= kKickTarget) return null;
  if (now.difference(kicks.first) > kKickDraftMaxAge) return null;
  return kicks;
}
