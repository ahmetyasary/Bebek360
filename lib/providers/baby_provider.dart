import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/db.dart';
import '../data/row.dart';
import '../models/baby.dart';
import '../models/birth_prep.dart';
import '../models/contraction.dart';
import '../models/daily_log.dart';
import '../models/diaper.dart';
import '../models/family.dart';
import '../models/feeding.dart';
import '../models/food_trial.dart';
import '../models/growth.dart';
import '../models/health_log.dart';
import '../models/kick_session.dart';
import '../models/mother_weight.dart';
import '../models/sleep.dart';
import '../models/vaccine_schedule.dart';
import '../services/photo_service.dart';

/// Ailenin bebekleri ve kayıtları (Supabase tabloları, supabase/migrations).
///
/// [bind] FamilyProvider değiştikçe main.dart'taki ProxyProvider tarafından
/// çağrılır. Okumalar canlıdır (eşin kaydı anında görünür); yazmalar [Db]
/// üzerinden çevrimdışı kuyruğa gider ve ekranda hemen görünür. Dönen
/// Future'lar kayıt cihaza alınınca biter. "Kim girdi" sunucuda yazılır.
class BabyProvider with ChangeNotifier {
  BabyProvider({Db? db}) : _dbOverride = db;

  final Db? _dbOverride;
  Db get _db => _dbOverride ?? Db.instance;

  String? _familyId;
  ParentRole? _role;
  StreamSubscription<List<Row>>? _babiesSub;

  List<Baby> _babies = [];
  Baby? _selectedBaby;
  bool _loading = false;
  String? _savedId;

  List<Baby> get babies => _babies;
  Baby? get selectedBaby => _selectedBaby;
  bool get isLoading => _loading;

  /// Aile ya da kullanıcı değişince çağrılır. Aile değiştiyse bebekleri
  /// yeniden dinler; çıkış yapıldıysa (familyId null) her şeyi temizler.
  void bind({String? familyId, String? uid, ParentRole? role}) {
    _role = role;
    if (familyId == _familyId) return;
    _familyId = familyId;
    _babiesSub?.cancel();
    _babiesSub = null;
    _babies = [];
    _selectedBaby = null;
    if (familyId == null) {
      notifyListeners();
      return;
    }
    _loading = true;
    notifyListeners();
    _listenBabies(familyId);
  }

  Future<void> _listenBabies(String familyId) async {
    _savedId = await _savedSelection();
    if (familyId != _familyId) return;
    _babiesSub = _db
        .watch('babies', eq: {'family_id': familyId}, orderBy: 'created_at')
        .listen((rows) {
      _babies = [for (final r in rows) Baby.fromMap(r)];
      final keep = _selectedBaby?.id ?? _savedId;
      _selectedBaby = _babies.isEmpty
          ? null
          : _babies.firstWhere((b) => b.id == keep, orElse: () => _babies.first);
      _loading = false;
      notifyListeners();
    });
  }

  String get _requireFamilyId {
    final id = _familyId;
    if (id == null) throw StateError('Aile bağlı değil');
    return id;
  }

  void selectBaby(String? babyId) {
    _selectedBaby =
        babyId == null ? null : _babies.firstWhere((baby) => baby.id == babyId);
    _savedId = _selectedBaby?.id;
    _rememberSelection();
    notifyListeners();
  }

  /// Seçili bebek cihazda aileye özel saklanır; uygulama açılınca geri gelir.
  String get _selectionKey => 'selectedBaby.$_familyId';

  Future<void> _rememberSelection() async {
    if (_familyId == null) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final id = _selectedBaby?.id;
      if (id == null) {
        await prefs.remove(_selectionKey);
      } else {
        await prefs.setString(_selectionKey, id);
      }
    } catch (_) {
      // Tercih yazılamazsa yalnızca hatırlanmaz; akış bozulmaz.
    }
  }

  Future<String?> _savedSelection() async {
    try {
      return (await SharedPreferences.getInstance()).getString(_selectionKey);
    } catch (_) {
      return null;
    }
  }

  // --- Bebek ---

  /// [draft] formdan gelir; kimlik burada üretilir.
  Future<Baby> addBaby(Baby draft, File? photo) async {
    final familyId = _requireFamilyId;
    var baby = draft.copyWith(id: Db.newId());
    if (photo != null) {
      final path =
          await PhotoService.instance.uploadBabyPhoto(familyId, baby.id, photo);
      if (path != null) baby = baby.copyWith(photoUrl: path);
    }
    await _db.insert('babies', {...baby.toMap(), 'family_id': familyId});
    _selectedBaby = baby; // yeni eklenen bebeğe geç
    _savedId = baby.id;
    _rememberSelection();
    notifyListeners();
    return baby;
  }

  Future<void> updateBaby(Baby baby) =>
      _db.update('babies', {'id': baby.id}, _withoutId(baby.toMap()));

  /// Bebeği siler; kayıtları veritabanında bebeğe bağlı olduğu için onlar da
  /// silinir (on delete cascade).
  Future<void> deleteBaby(String babyId) async {
    final baby = _babies.where((b) => b.id == babyId).firstOrNull;
    await _db.delete('babies', {'id': babyId});
    final photo = baby?.photoUrl;
    if (photo != null) unawaited(PhotoService.instance.deletePhoto(photo));
    if (_selectedBaby?.id == babyId) {
      final rest = _babies.where((b) => b.id != babyId);
      _selectedBaby = rest.isNotEmpty ? rest.first : null;
      _savedId = _selectedBaby?.id;
      _rememberSelection();
      notifyListeners();
    }
  }

  static Row _withoutId(Row m) => Map.of(m)..remove('id');

  Stream<List<T>> _watch<T>(
    String table,
    String babyId,
    T Function(Row) from, {
    String? orderBy,
    bool descending = false,
    int? limit,
    (String, DateTime)? since,
  }) =>
      _db
          .watch(table,
              eq: {'baby_id': babyId},
              orderBy: orderBy,
              descending: descending,
              limit: limit,
              since: since)
          .map((rows) => [for (final r in rows) from(r)]);

  // --- Doğum sonrası günlük ---

  /// Son [window] süresinin (varsayılan 36 sa) emzirme, bez ve uyku
  /// kayıtları tek akışta. İstatistik ekranı 31 günlük pencere kullanır.
  Stream<DayLog> dayLog(String babyId,
      {Duration window = const Duration(hours: 36)}) {
    final since = DateTime.now().subtract(window);
    final feedings = _watch('feedings', babyId, Feeding.fromMap,
        since: ('start_time', since));
    final diapers =
        _watch('diapers', babyId, Diaper.fromMap, since: ('time', since));
    final sleeps = _watch('sleeps', babyId, Sleep.fromMap,
        since: ('start_time', since));

    late StreamController<DayLog> controller;
    final subs = <StreamSubscription>[];
    List<Feeding>? f;
    List<Diaper>? d;
    List<Sleep>? sl;
    void emit() {
      if (f == null || d == null || sl == null) return;
      controller.add(DayLog(feedings: f!, diapers: d!, sleeps: sl!));
    }

    controller = StreamController<DayLog>(
      onListen: () {
        subs
          ..add(feedings.listen((v) {
            f = v;
            emit();
          }, onError: controller.addError))
          ..add(diapers.listen((v) {
            d = v;
            emit();
          }, onError: controller.addError))
          ..add(sleeps.listen((v) {
            sl = v;
            emit();
          }, onError: controller.addError));
      },
      onCancel: () async {
        for (final s in subs) {
          await s.cancel();
        }
      },
    );
    return controller.stream;
  }

  /// Kayıtlar sekmesi için geçmiş (yeniden eskiye).
  Stream<List<LogEntry>> logHistory(String babyId, LogKind kind,
      {int limit = 100}) {
    return switch (kind) {
      LogKind.feeding => _watch('feedings', babyId,
          (r) => LogEntry.feeding(Feeding.fromMap(r)),
          orderBy: 'start_time', descending: true, limit: limit),
      LogKind.diaper => _watch(
          'diapers', babyId, (r) => LogEntry.diaper(Diaper.fromMap(r)),
          orderBy: 'time', descending: true, limit: limit),
      LogKind.sleep => _watch(
          'sleeps', babyId, (r) => LogEntry.sleep(Sleep.fromMap(r)),
          orderBy: 'start_time', descending: true, limit: limit),
    };
  }

  Future<void> startBreastFeeding(String babyId, BreastSide side) {
    final now = DateTime.now();
    return _db.insert(
        'feedings',
        Feeding(
          id: Db.newId(),
          babyId: babyId,
          startTime: now,
          type: FeedingType.breast,
          segments: [FeedSegment(side: side, start: now)],
        ).toMap());
  }

  Future<void> switchFeedingSide(String babyId, Feeding feeding) =>
      _db.update('feedings', {
        'id': feeding.id
      }, {
        'segments': [
          for (final s in switchSide(feeding.segments, DateTime.now())) s.toMap()
        ],
      });

  Future<void> stopFeeding(String babyId, Feeding feeding) {
    final now = DateTime.now();
    return _db.update('feedings', {
      'id': feeding.id
    }, {
      'end_time': iso(now),
      'segments': [
        for (final s in closeSegments(feeding.segments, now)) s.toMap()
      ],
    });
  }

  Future<void> logBottle(String babyId, double ml, DateTime at) => _db.insert(
      'feedings',
      Feeding(
        id: Db.newId(),
        babyId: babyId,
        startTime: at,
        endTime: at,
        type: FeedingType.bottle,
        amount: ml,
      ).toMap());

  Future<void> logDiaper(String babyId, DiaperType type, DateTime at) =>
      _db.insert(
          'diapers',
          Diaper(id: Db.newId(), babyId: babyId, time: at, type: type)
              .toMap());

  Future<void> startSleep(String babyId) => _db.insert(
      'sleeps',
      Sleep(id: Db.newId(), babyId: babyId, startTime: DateTime.now())
          .toMap());

  Future<void> stopSleep(String babyId, Sleep sleep) => _db.update(
      'sleeps', {'id': sleep.id}, {'end_time': iso(DateTime.now())});

  Future<void> deleteLogEntry(String babyId, LogEntry entry) {
    final table = switch (entry.kind) {
      LogKind.feeding => 'feedings',
      LogKind.diaper => 'diapers',
      LogKind.sleep => 'sleeps',
    };
    return _db.delete(table, {'id': entry.id});
  }

  // --- Aşı takvimi ve büyüme ---

  /// Yapılan dozlar (anahtar = takvimdeki doz kimliği), canlı.
  Stream<Map<String, DoseRecord>> doseRecords(String babyId) =>
      _db.watch('vaccine_doses', eq: {'baby_id': babyId}).map((rows) => {
            for (final r in rows)
              r['dose_id'] as String:
                  DoseRecord.fromMap(r['dose_id'] as String, r),
          });

  /// Dozu yapıldı işaretler ya da düzeltir. Düzeltmede kaydı giren korunur
  /// (sunucu tetikleyicisi); boş not/belirti alanları da yazılır.
  Future<void> markDoseDone(String babyId, DoseRecord record,
      {bool exists = false}) {
    if (!exists) {
      return _db.insert(
          'vaccine_doses',
          {'baby_id': babyId, 'dose_id': record.doseId, ...record.toMap()},
          pk: const ['baby_id', 'dose_id']);
    }
    return _db.update('vaccine_doses',
        {'baby_id': babyId, 'dose_id': record.doseId}, record.toMap());
  }

  Future<void> unmarkDose(String babyId, String doseId) =>
      _db.delete('vaccine_doses', {'baby_id': babyId, 'dose_id': doseId});

  /// Ölçümler, eskiden yeniye, canlı.
  Stream<List<Growth>> growthLog(String babyId) =>
      _watch('growth', babyId, Growth.fromMap, orderBy: 'date');

  Future<void> logGrowth(String babyId, DateTime date,
          {double? weight, double? height, double? head}) =>
      _db.insert(
          'growth',
          Growth(
            id: Db.newId(),
            babyId: babyId,
            date: date,
            weight: weight,
            height: height,
            headCircumference: head,
          ).toMap());

  Future<void> deleteGrowth(String babyId, String id) =>
      _db.delete('growth', {'id': id});

  // --- Ek gıda ve alerji ---

  /// Tüm besin denemeleri, yeniden eskiye, canlı.
  Stream<List<FoodTrial>> foodTrials(String babyId) => _watch('food_trials',
      babyId, (r) => FoodTrial.fromMap(r['id'] as String, r),
      orderBy: 'time', descending: true);

  Future<void> logFoodTrial(String babyId, FoodTrial trial) => _db.insert(
      'food_trials', {'id': Db.newId(), 'baby_id': babyId, ...trial.toMap()});

  Future<void> deleteFoodTrial(String babyId, String id) =>
      _db.delete('food_trials', {'id': id});

  /// Alerji işaretli besinler: anahtar → görünen ad.
  Stream<Map<String, String>> foodAllergies(String babyId) =>
      _db.watch('food_allergies', eq: {'baby_id': babyId}).map((rows) => {
            for (final r in rows)
              r['food_key'] as String:
                  r['food'] as String? ?? r['food_key'] as String,
          });

  /// Anahtar besin anahtarı: aynı besin iki kez işaretlenemez.
  Future<void> setFoodAllergy(String babyId, String food, bool allergy) {
    final match = {'baby_id': babyId, 'food_key': foodKey(food)};
    return allergy
        ? _db.insert('food_allergies', {...match, 'food': food},
            pk: const ['baby_id', 'food_key'])
        : _db.delete('food_allergies', match);
  }

  // --- Sağlık günlüğü (ateş, ilaç, doktor) ---

  Stream<List<HealthEntry>> healthLog(String babyId, {int? limit}) => _watch(
      'health_logs', babyId, (r) => HealthEntry.fromMap(r['id'] as String, r),
      orderBy: 'time', descending: true, limit: limit);

  Future<void> logHealth(String babyId, HealthEntry entry) => _db.insert(
      'health_logs', {'id': Db.newId(), 'baby_id': babyId, ...entry.toMap()});

  Future<void> deleteHealth(String babyId, String id) =>
      _db.delete('health_logs', {'id': id});

  // --- Anne kilo takibi (gebelik) ---

  /// Tartılar, eskiden yeniye, canlı.
  Stream<List<MotherWeight>> motherWeights(String babyId) => _watch(
      'mother_weights',
      babyId,
      (r) => MotherWeight.fromMap(r['id'] as String, r),
      orderBy: 'date');

  Future<void> logMotherWeight(String babyId, MotherWeight w) => _db.insert(
      'mother_weights', {'id': Db.newId(), 'baby_id': babyId, ...w.toMap()});

  Future<void> deleteMotherWeight(String babyId, String id) =>
      _db.delete('mother_weights', {'id': id});

  // --- Tekme sayımı (gebelik) ---

  /// Son sayımlar, canlı: eşin girdiği oturum da anında görünür.
  Stream<List<KickSession>> kickSessions(String babyId, {int limit = 20}) =>
      _watch('kicks', babyId, KickSession.fromMap,
          orderBy: 'started_at', descending: true, limit: limit);

  Future<void> addKickSession(String babyId, KickSession session) => _db
      .insert('kicks', {'id': Db.newId(), 'baby_id': babyId, ...session.toMap()});

  Future<void> deleteKickSession(String babyId, String sessionId) =>
      _db.delete('kicks', {'id': sessionId});

  // --- Kasılma zamanlayıcı (gebelik) ---

  /// Son oturumlar, canlı. Etkin oturum (bitiş yok) eşte de görünür.
  Stream<List<ContractionSession>> contractionSessions(String babyId,
          {int limit = 10}) =>
      _watch('contractions', babyId, ContractionSession.fromMap,
          orderBy: 'started_at', descending: true, limit: limit);

  /// İlk kasılmada oturum açar; kimlik istemcide üretilir.
  Future<void> startContractionSession(String babyId, ContractionLog log) =>
      _db.insert('contractions', {
        'id': Db.newId(),
        'baby_id': babyId,
        'started_at': iso(log.items.first.start),
        'ended_at': null,
        'contractions': [for (final c in log.items) c.toMap()],
      });

  /// Her başla/bitir/geri al sonrası kasılma listesini yazar.
  Future<void> saveContractions(
    String babyId,
    String sessionId,
    ContractionLog log, {
    DateTime? endedAt,
  }) =>
      _db.update('contractions', {
        'id': sessionId
      }, {
        'contractions': [for (final c in log.items) c.toMap()],
        if (endedAt != null) 'ended_at': iso(endedAt),
      });

  Future<void> deleteContractionSession(String babyId, String sessionId) =>
      _db.delete('contractions', {'id': sessionId});

  // --- Doğuma hazırlık ---

  Stream<List<BagItem>> bagItems(String babyId) =>
      _db.watch('bag_items', eq: {'baby_id': babyId}).map(
          (rows) => sortBagItems(rows.map(BagItem.fromMap)));

  /// Önerilen listeyi ekler.
  Future<void> addSuggestedBagItems(String babyId) async {
    for (var i = 0; i < kSuggestedBagItems.length; i++) {
      final (cat, title) = kSuggestedBagItems[i];
      await _db.insert('bag_items', {
        'id': Db.newId(),
        'baby_id': babyId,
        ...BagItem(id: '', title: title, category: cat, order: i).toMap(),
      });
    }
  }

  Future<void> addBagItem(String babyId, String title, BagCategory category) =>
      _db.insert('bag_items', {
        'id': Db.newId(),
        'baby_id': babyId,
        ...BagItem(
          id: '',
          title: title.trim(),
          category: category,
          order: DateTime.now().millisecondsSinceEpoch ~/ 1000,
        ).toMap(),
      });

  Future<void> setBagItemChecked(String babyId, String itemId, bool checked) =>
      _db.update('bag_items', {
        'id': itemId
      }, {
        'checked': checked,
        'checked_by_role': checked ? _role?.name : null,
      });

  Future<void> deleteBagItem(String babyId, String itemId) =>
      _db.delete('bag_items', {'id': itemId});

  /// (plan, kayıt var mı). Kayıt yoksa boş plan döner.
  Stream<(BirthPlan, bool)> birthPlan(String babyId) =>
      _db.watch('birth_plans', eq: {'baby_id': babyId}).map((rows) => rows
              .isEmpty
          ? (const BirthPlan(), false)
          : (BirthPlan.fromMap(rows.first), true));

  /// Bebek başına tek plan; eşin güncellemesinde ilk giren korunur (sunucu).
  Future<void> saveBirthPlan(String babyId, BirthPlan plan,
          {required bool exists}) =>
      exists
          ? _db.update('birth_plans', {'baby_id': babyId}, plan.toMap())
          : _db.insert('birth_plans', {'baby_id': babyId, ...plan.toMap()},
              pk: const ['baby_id']);

  /// Doğum: bebeği doğum sonrası moda geçirir, doğum bilgilerini yazar,
  /// ölçümler varsa ilk büyüme kaydını ekler.
  Future<void> recordBirth(
    Baby baby, {
    required DateTime birthDate,
    required BirthInfo info,
    String? name,
    BabyGender? gender,
  }) async {
    final updated = baby.copyWith(
      status: BabyStatus.born,
      birthDate: birthDate,
      name: name,
      gender: gender,
    );
    await _db.update('babies', {'id': baby.id},
        {..._withoutId(updated.toMap()), 'birth': info.toMap()});
    if (info.hasMeasurements) {
      await _db.insert(
          'growth',
          Growth(
            id: Db.newId(),
            babyId: baby.id,
            date: birthDate,
            weight: info.weightKg,
            height: info.lengthCm,
            headCircumference: info.headCm,
            atBirth: true,
          ).toMap());
    }
  }

  @override
  void dispose() {
    _babiesSub?.cancel();
    super.dispose();
  }
}
