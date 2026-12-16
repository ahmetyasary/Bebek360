import 'dart:async';
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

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
import '../models/moment.dart';
import '../models/mother_weight.dart';
import '../models/sleep.dart';
import '../models/vaccine.dart';
import '../models/vaccine_schedule.dart';
import '../services/photo_service.dart';

/// Ailenin bebekleri ve kayıtları: families/{familyId}/babies/...
///
/// [bind] FamilyProvider değiştikçe main.dart'taki ProxyProvider tarafından
/// çağrılır. Her yazılan kayda girenin uid'si ve rolü (Anne/Baba) eklenir.
class BabyProvider with ChangeNotifier {
  final FirebaseFirestore _firestore;

  BabyProvider({FirebaseFirestore? firestore})
      : _firestore = firestore ?? FirebaseFirestore.instance;

  String? _familyId;
  String? _uid;
  ParentRole? _role;

  List<Baby> _babies = [];
  Baby? _selectedBaby;
  bool _loading = false;

  List<Baby> get babies => _babies;
  Baby? get selectedBaby => _selectedBaby;
  bool get isLoading => _loading;

  /// Aile ya da kullanıcı değişince çağrılır. Aile değiştiyse veriyi yeniden
  /// yükler; çıkış yapıldıysa (familyId null) her şeyi temizler.
  void bind({String? familyId, String? uid, ParentRole? role}) {
    _uid = uid;
    _role = role;
    if (familyId == _familyId) return;
    _familyId = familyId;
    _babies = [];
    _selectedBaby = null;
    if (familyId == null) {
      notifyListeners();
    } else {
      loadBabies();
    }
  }

  String get _requireFamilyId {
    final id = _familyId;
    if (id == null) throw StateError('Aile bağlı değil');
    return id;
  }

  CollectionReference<Map<String, dynamic>> get _babiesRef => _firestore
      .collection('families')
      .doc(_requireFamilyId)
      .collection('babies');

  CollectionReference<Map<String, dynamic>> _sub(String babyId, String name) =>
      _babiesRef.doc(babyId).collection(name);

  /// Yeni kayda "kim, ne zaman girdi" bilgisini ekler.
  Map<String, dynamic> _stamp(Map<String, dynamic> data) => {
        ...data,
        'createdBy': _uid,
        'createdByRole': _role?.name,
        'createdAt': FieldValue.serverTimestamp(),
      };

  /// Güncellemede son değiştireni yazar (createdBy korunur).
  Map<String, dynamic> _touch(Map<String, dynamic> data) => {
        ...data,
        'updatedBy': _uid,
        'updatedByRole': _role?.name,
        'updatedAt': FieldValue.serverTimestamp(),
      };

  void selectBaby(String? babyId) {
    _selectedBaby =
        babyId == null ? null : _babies.firstWhere((baby) => baby.id == babyId);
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

  Future<void> loadBabies() async {
    final familyId = _familyId;
    if (familyId == null) return;
    _loading = true;
    notifyListeners();

    try {
      final saved = _selectedBaby?.id ?? await _savedSelection();
      final snap = await _babiesRef.get();
      final loaded = await Future.wait(snap.docs.map((doc) async {
        final baby = Baby.fromMap({...doc.data(), 'id': doc.id});
        return _withRecords(baby);
      }));

      // Yükleme sürerken aile değiştiyse (çıkış vb.) sonucu atla.
      if (familyId != _familyId) return;
      _babies = loaded;
      _selectedBaby = _babies.isEmpty
          ? null
          : _babies.firstWhere((b) => b.id == saved,
              orElse: () => _babies.first);
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  /// Bebeğin tüm alt kayıtlarını paralel yükleyip tek nesnede birleştirir.
  Future<Baby> _withRecords(Baby baby) async {
    Future<List<T>> load<T>(String name, String orderBy, bool desc,
        T Function(Map<String, dynamic>) from) async {
      final q =
          await _sub(baby.id, name).orderBy(orderBy, descending: desc).get();
      return q.docs.map((d) => from({...d.data(), 'id': d.id})).toList();
    }

    final r = await Future.wait([
      load('feedings', 'startTime', true, Feeding.fromMap),
      load('diapers', 'time', true, Diaper.fromMap),
      load('sleeps', 'startTime', true, Sleep.fromMap),
      load('growth', 'date', true, Growth.fromMap),
      load('moments', 'timestamp', true, Moment.fromMap),
      load('vaccines', 'date', false, Vaccine.fromMap),
    ]);
    return baby.copyWith(
      feedings: r[0] as List<Feeding>,
      diapers: r[1] as List<Diaper>,
      sleeps: r[2] as List<Sleep>,
      growthMeasurements: r[3] as List<Growth>,
      moments: r[4] as List<Moment>,
      vaccines: r[5] as List<Vaccine>,
    );
  }

  /// [draft] formdan gelir; id burada Firestore'dan atanır.
  Future<Baby> addBaby(Baby draft, File? photo) async {
    final docRef = _babiesRef.doc();
    var baby = draft.copyWith(id: docRef.id);

    if (photo != null) {
      final url = await PhotoService.instance
          .uploadBabyPhoto(_requireFamilyId, docRef.id, photo);
      baby = baby.copyWith(photoUrl: url);
    }

    await docRef.set(_stamp(baby.toMap()));
    _babies.add(baby);
    _selectedBaby = baby; // yeni eklenen bebeğe geç
    _rememberSelection();
    notifyListeners();
    return baby;
  }

  Future<void> updateBaby(Baby baby) async {
    await _babiesRef.doc(baby.id).update(_touch(baby.toMap()));
    _updateBaby(baby);
  }

  /// Gebelikten doğum sonrası moda geçiş. TDT, erken/geç doğum bilgisi
  /// için saklanmaya devam eder.
  Future<void> markBorn(Baby baby, DateTime birthDate) => updateBaby(
        baby.copyWith(status: BabyStatus.born, birthDate: birthDate),
      );

  /// Not: alt koleksiyonlar istemciden silinmez (Firestore belge silince
  /// alt koleksiyonları silmez). Tam silme ileride Cloud Function ile.
  /// Bebeği tüm alt kayıtlarıyla siler (Firestore alt koleksiyonları
  /// kendiliğinden silmez). Önce alt kayıtlar, en son bebek belgesi.
  static const _babySubcollections = [
    'feedings',
    'diapers',
    'sleeps',
    'growth',
    'moments',
    'vaccines',
    'kicks',
    'contractions',
    'bagItems',
    'plans',
    'allergies',
    'vaccineDoses',
    'foodTrials',
    'foodAllergies',
    'healthLogs',
    'motherWeights',
  ];

  Future<void> deleteBaby(String babyId) async {
    // Alt koleksiyonlar paralel okunur; silmeler 400'lük toplu yazmalarla.
    final snaps = await Future.wait(
        _babySubcollections.map((name) => _sub(babyId, name).get()));
    final refs = [for (final s in snaps) ...s.docs.map((d) => d.reference)];
    final commits = <Future<void>>[];
    for (var i = 0; i < refs.length; i += 400) {
      final batch = _firestore.batch();
      for (final r in refs.skip(i).take(400)) {
        batch.delete(r);
      }
      commits.add(batch.commit());
    }
    await Future.wait(commits);
    await _babiesRef.doc(babyId).delete();
    _babies.removeWhere((baby) => baby.id == babyId);
    if (_selectedBaby?.id == babyId) {
      _selectedBaby = _babies.isNotEmpty ? _babies.first : null;
      _rememberSelection();
    }
    notifyListeners();
  }

  void _updateBaby(Baby baby) {
    final index = _babies.indexWhere((b) => b.id == baby.id);
    if (index == -1) return;
    _babies[index] = baby;
    if (_selectedBaby?.id == baby.id) _selectedBaby = baby;
    notifyListeners();
  }

  Baby _baby(String babyId) => _babies.firstWhere((b) => b.id == babyId);

  // ---- Aşılar ----

  Future<void> addVaccine(
    String babyId,
    String name,
    DateTime date, {
    String? note,
  }) async {
    final docRef = _sub(babyId, 'vaccines').doc();
    final vaccine = Vaccine(
      id: docRef.id,
      babyId: babyId,
      name: name,
      date: date,
      note: note,
    );
    await docRef.set(_stamp(vaccine.toMap()));
    final baby = _baby(babyId);
    _updateBaby(baby.copyWith(vaccines: [...baby.vaccines, vaccine]));
  }

  Future<void> updateVaccine(String babyId, Vaccine vaccine) async {
    await _sub(babyId, 'vaccines')
        .doc(vaccine.id)
        .update(_touch(vaccine.toMap()));
    final baby = _baby(babyId);
    _updateBaby(baby.copyWith(
      vaccines: [
        for (final v in baby.vaccines) v.id == vaccine.id ? vaccine : v
      ],
    ));
  }

  Future<void> deleteVaccine(String babyId, String vaccineId) async {
    await _sub(babyId, 'vaccines').doc(vaccineId).delete();
    final baby = _baby(babyId);
    _updateBaby(baby.copyWith(
      vaccines: baby.vaccines.where((v) => v.id != vaccineId).toList(),
    ));
  }

  // ---- Günlük kayıtlar ----

  Future<void> addFeeding(
    String babyId,
    DateTime startTime,
    FeedingType type, {
    DateTime? endTime,
    double? amount,
    String? note,
  }) async {
    final docRef = _sub(babyId, 'feedings').doc();
    final feeding = Feeding(
      id: docRef.id,
      babyId: babyId,
      startTime: startTime,
      endTime: endTime,
      type: type,
      amount: amount,
      note: note,
    );
    await docRef.set(_stamp(feeding.toMap()));
    final baby = _baby(babyId);
    _updateBaby(baby.copyWith(feedings: [...baby.feedings, feeding]));
  }

  Future<void> addDiaper(
    String babyId,
    DateTime time,
    DiaperType type, {
    String? note,
  }) async {
    final docRef = _sub(babyId, 'diapers').doc();
    final diaper = Diaper(
      id: docRef.id,
      babyId: babyId,
      time: time,
      type: type,
      note: note,
    );
    await docRef.set(_stamp(diaper.toMap()));
    final baby = _baby(babyId);
    _updateBaby(baby.copyWith(diapers: [...baby.diapers, diaper]));
  }

  Future<void> addSleep(
    String babyId,
    DateTime startTime, {
    DateTime? endTime,
    String? note,
  }) async {
    final docRef = _sub(babyId, 'sleeps').doc();
    final sleep = Sleep(
      id: docRef.id,
      babyId: babyId,
      startTime: startTime,
      endTime: endTime,
      note: note,
    );
    await docRef.set(_stamp(sleep.toMap()));
    final baby = _baby(babyId);
    _updateBaby(baby.copyWith(sleeps: [...baby.sleeps, sleep]));
  }

  Future<void> addGrowth(
    String babyId,
    DateTime date, {
    double? weight,
    double? height,
    double? headCircumference,
  }) async {
    final docRef = _sub(babyId, 'growth').doc();
    final growth = Growth(
      id: docRef.id,
      babyId: babyId,
      date: date,
      weight: weight,
      height: height,
      headCircumference: headCircumference,
    );
    await docRef.set(_stamp(growth.toMap()));
    final baby = _baby(babyId);
    _updateBaby(baby
        .copyWith(growthMeasurements: [...baby.growthMeasurements, growth]));
  }

  Future<void> updateBabyPhoto(String babyId, String photoUrl) async {
    await _babiesRef.doc(babyId).update(_touch({'photoUrl': photoUrl}));
    _updateBaby(_baby(babyId).copyWith(photoUrl: photoUrl));
  }

  Future<void> addMoment(String babyId, String photoUrl, {String? note}) async {
    final docRef = _sub(babyId, 'moments').doc();
    final moment = Moment(
      id: docRef.id,
      babyId: babyId,
      photoUrl: photoUrl,
      note: note,
      timestamp: DateTime.now(),
    );
    await docRef.set(_stamp(moment.toMap()));
    final baby = _baby(babyId);
    _updateBaby(baby.copyWith(moments: [...baby.moments, moment]));
  }

  Future<void> deleteMoment(String babyId, String momentId) async {
    await _sub(babyId, 'moments').doc(momentId).delete();
    final baby = _baby(babyId);
    _updateBaby(baby.copyWith(
      moments: baby.moments.where((m) => m.id != momentId).toList(),
    ));
  }

  // --- Doğum sonrası günlük ---
  // Akış canlıdır (eşin kaydı anında görünür). Yazmalar sunucu onayını
  // beklemez; yerel önbellek akışı hemen günceller, Future hata içindir.

  /// Son [window] süresinin (varsayılan 36 sa) emzirme, bez ve uyku
  /// kayıtları tek akışta. İstatistik ekranı 31 günlük pencere kullanır.
  Stream<DayLog> dayLog(String babyId,
      {Duration window = const Duration(hours: 36)}) {
    final since = Timestamp.fromDate(DateTime.now().subtract(window));
    Stream<List<T>> q<T>(
            String name, String field, T Function(Map<String, dynamic>) from) =>
        _sub(babyId, name)
            .where(field, isGreaterThanOrEqualTo: since)
            .snapshots()
            .map((s) =>
                s.docs.map((d) => from({...d.data(), 'id': d.id})).toList());

    final feedings = q('feedings', 'startTime', Feeding.fromMap);
    final diapers = q('diapers', 'time', Diaper.fromMap);
    final sleeps = q('sleeps', 'startTime', Sleep.fromMap);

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
    final (name, field) = switch (kind) {
      LogKind.feeding => ('feedings', 'startTime'),
      LogKind.diaper => ('diapers', 'time'),
      LogKind.sleep => ('sleeps', 'startTime'),
    };
    return _sub(babyId, name)
        .orderBy(field, descending: true)
        .limit(limit)
        .snapshots()
        .map((s) => [
              for (final doc in s.docs)
                switch (kind) {
                  LogKind.feeding => LogEntry.feeding(
                      Feeding.fromMap({...doc.data(), 'id': doc.id})),
                  LogKind.diaper => LogEntry.diaper(
                      Diaper.fromMap({...doc.data(), 'id': doc.id})),
                  LogKind.sleep => LogEntry.sleep(
                      Sleep.fromMap({...doc.data(), 'id': doc.id})),
                },
            ]);
  }

  Future<void> startBreastFeeding(String babyId, BreastSide side) {
    final now = DateTime.now();
    final ref = _sub(babyId, 'feedings').doc();
    return ref.set(_stamp(Feeding(
      id: ref.id,
      babyId: babyId,
      startTime: now,
      type: FeedingType.breast,
      segments: [FeedSegment(side: side, start: now)],
    ).toMap()));
  }

  Future<void> switchFeedingSide(String babyId, Feeding feeding) =>
      _sub(babyId, 'feedings').doc(feeding.id).update(_touch({
            'segments': [
              for (final s in switchSide(feeding.segments, DateTime.now()))
                s.toMap()
            ],
          }));

  Future<void> stopFeeding(String babyId, Feeding feeding) {
    final now = DateTime.now();
    return _sub(babyId, 'feedings').doc(feeding.id).update(_touch({
          'endTime': Timestamp.fromDate(now),
          'segments': [
            for (final s in closeSegments(feeding.segments, now)) s.toMap()
          ],
        }));
  }

  Future<void> logBottle(String babyId, double ml, DateTime at) {
    final ref = _sub(babyId, 'feedings').doc();
    return ref.set(_stamp(Feeding(
      id: ref.id,
      babyId: babyId,
      startTime: at,
      endTime: at,
      type: FeedingType.bottle,
      amount: ml,
    ).toMap()));
  }

  Future<void> logDiaper(String babyId, DiaperType type, DateTime at) {
    final ref = _sub(babyId, 'diapers').doc();
    return ref.set(_stamp(
        Diaper(id: ref.id, babyId: babyId, time: at, type: type).toMap()));
  }

  Future<void> startSleep(String babyId) {
    final ref = _sub(babyId, 'sleeps').doc();
    return ref.set(_stamp(
        Sleep(id: ref.id, babyId: babyId, startTime: DateTime.now()).toMap()));
  }

  Future<void> stopSleep(String babyId, Sleep sleep) => _sub(babyId, 'sleeps')
      .doc(sleep.id)
      .update(_touch({'endTime': Timestamp.fromDate(DateTime.now())}));

  Future<void> deleteLogEntry(String babyId, LogEntry entry) {
    final name = switch (entry.kind) {
      LogKind.feeding => 'feedings',
      LogKind.diaper => 'diapers',
      LogKind.sleep => 'sleeps',
    };
    return _sub(babyId, name).doc(entry.id).delete();
  }

  // --- Aşı takvimi ve büyüme ---

  /// Yapılan dozlar (belge kimliği = takvimdeki doz kimliği), canlı.
  Stream<Map<String, DoseRecord>> doseRecords(String babyId) =>
      _sub(babyId, 'vaccineDoses').snapshots().map((s) => {
            for (final d in s.docs) d.id: DoseRecord.fromFirestore(d),
          });

  /// Dozu yapıldı işaretler. [exists]: kayıt zaten var (tarih/not
  /// düzeltmesi) — eş de düzeltebilsin diye createdBy korunur.
  Future<void> markDoseDone(String babyId, DoseRecord record,
      {bool exists = false}) {
    final ref = _sub(babyId, 'vaccineDoses').doc(record.doseId);
    if (!exists) return ref.set(_stamp(record.toMap()));
    return ref.update(_touch({
      'note': FieldValue.delete(),
      'reactions': FieldValue.delete(),
      ...record.toMap(),
    }));
  }

  Future<void> unmarkDose(String babyId, String doseId) =>
      _sub(babyId, 'vaccineDoses').doc(doseId).delete();

  /// Ölçümler, eskiden yeniye, canlı.
  Stream<List<Growth>> growthLog(String babyId) =>
      _sub(babyId, 'growth').orderBy('date').snapshots().map((s) => s.docs
          .map((d) => Growth.fromMap({...d.data(), 'id': d.id}))
          .toList());

  Future<void> logGrowth(String babyId, DateTime date,
      {double? weight, double? height, double? head}) {
    final ref = _sub(babyId, 'growth').doc();
    return ref.set(_stamp(Growth(
      id: ref.id,
      babyId: babyId,
      date: date,
      weight: weight,
      height: height,
      headCircumference: head,
    ).toMap()));
  }

  Future<void> deleteGrowth(String babyId, String id) =>
      _sub(babyId, 'growth').doc(id).delete();

  // --- Ek gıda ve alerji ---

  /// Tüm besin denemeleri, yeniden eskiye, canlı.
  Stream<List<FoodTrial>> foodTrials(String babyId) => _sub(
          babyId, 'foodTrials')
      .orderBy('time', descending: true)
      .snapshots()
      .map((s) => [for (final d in s.docs) FoodTrial.fromMap(d.id, d.data())]);

  Future<void> logFoodTrial(String babyId, FoodTrial trial) =>
      _sub(babyId, 'foodTrials').doc().set(_stamp(trial.toMap()));

  Future<void> deleteFoodTrial(String babyId, String id) =>
      _sub(babyId, 'foodTrials').doc(id).delete();

  /// Alerji işaretli besinler: anahtar → görünen ad.
  Stream<Map<String, String>> foodAllergies(String babyId) =>
      _sub(babyId, 'foodAllergies').snapshots().map((s) => {
            for (final d in s.docs) d.id: d.data()['food'] as String? ?? d.id,
          });

  /// Belge kimliği besin anahtarı: aynı besin iki kez işaretlenemez.
  Future<void> setFoodAllergy(String babyId, String food, bool allergy) {
    final ref = _sub(babyId, 'foodAllergies').doc(foodKey(food));
    return allergy ? ref.set(_stamp({'food': food})) : ref.delete();
  }

  // --- Sağlık günlüğü (ateş, ilaç, doktor) ---

  Stream<List<HealthEntry>> healthLog(String babyId, {int? limit}) {
    Query<Map<String, dynamic>> q =
        _sub(babyId, 'healthLogs').orderBy('time', descending: true);
    if (limit != null) q = q.limit(limit);
    return q.snapshots().map(
        (s) => [for (final d in s.docs) HealthEntry.fromMap(d.id, d.data())]);
  }

  Future<void> logHealth(String babyId, HealthEntry entry) =>
      _sub(babyId, 'healthLogs').doc().set(_stamp(entry.toMap()));

  Future<void> deleteHealth(String babyId, String id) =>
      _sub(babyId, 'healthLogs').doc(id).delete();

  // --- Anne kilo takibi (gebelik) ---

  /// Tartılar, eskiden yeniye, canlı.
  Stream<List<MotherWeight>> motherWeights(String babyId) =>
      _sub(babyId, 'motherWeights').orderBy('date').snapshots().map((s) =>
          [for (final d in s.docs) MotherWeight.fromMap(d.id, d.data())]);

  Future<void> logMotherWeight(String babyId, MotherWeight w) =>
      _sub(babyId, 'motherWeights').doc().set(_stamp(w.toMap()));

  Future<void> deleteMotherWeight(String babyId, String id) =>
      _sub(babyId, 'motherWeights').doc(id).delete();

  // --- Tekme sayımı (gebelik) ---

  /// Son sayımlar, canlı: eşin girdiği oturum da anında görünür.
  Stream<List<KickSession>> kickSessions(String babyId, {int limit = 20}) =>
      _sub(babyId, 'kicks')
          .orderBy('startedAt', descending: true)
          .limit(limit)
          .snapshots()
          .map((s) => s.docs.map(KickSession.fromFirestore).toList());

  Future<void> addKickSession(String babyId, KickSession session) =>
      _sub(babyId, 'kicks').add(_stamp(session.toMap()));

  Future<void> deleteKickSession(String babyId, String sessionId) =>
      _sub(babyId, 'kicks').doc(sessionId).delete();

  // --- Kasılma zamanlayıcı (gebelik) ---

  /// Son oturumlar, canlı. Etkin oturum (endedAt yok) eşte de görünür.
  Stream<List<ContractionSession>> contractionSessions(String babyId,
          {int limit = 10}) =>
      _sub(babyId, 'contractions')
          .orderBy('startedAt', descending: true)
          .limit(limit)
          .snapshots()
          .map((s) => s.docs.map(ContractionSession.fromFirestore).toList());

  /// İlk kasılmada oturum açar. Kimlik istemcide üretilir; yerel kopya
  /// hemen yazılır, dönen Future sunucu onayını bekler.
  Future<void> startContractionSession(String babyId, ContractionLog log) {
    final ref = _sub(babyId, 'contractions').doc();
    return ref.set(_stamp({
      'startedAt': Timestamp.fromDate(log.items.first.start),
      'endedAt': null,
      'contractions': [for (final c in log.items) c.toMap()],
    }));
  }

  /// Her başla/bitir/geri al sonrası kasılma listesini yazar.
  Future<void> saveContractions(
    String babyId,
    String sessionId,
    ContractionLog log, {
    DateTime? endedAt,
  }) =>
      _sub(babyId, 'contractions').doc(sessionId).update(_touch({
            'contractions': [for (final c in log.items) c.toMap()],
            if (endedAt != null) 'endedAt': Timestamp.fromDate(endedAt),
          }));

  Future<void> deleteContractionSession(String babyId, String sessionId) =>
      _sub(babyId, 'contractions').doc(sessionId).delete();

  // --- Doğuma hazırlık ---
  // Yazmalar sunucu onayını beklemez (çevrimdışı da çalışsın); dönen Future
  // yalnızca hata yakalamak için.

  Stream<List<BagItem>> bagItems(String babyId) => _sub(babyId, 'bagItems')
      .snapshots()
      .map((s) => sortBagItems(s.docs.map(BagItem.fromFirestore)));

  /// Önerilen listeyi tek seferde ekler.
  Future<void> addSuggestedBagItems(String babyId) {
    final batch = _firestore.batch();
    final col = _sub(babyId, 'bagItems');
    for (var i = 0; i < kSuggestedBagItems.length; i++) {
      final (cat, title) = kSuggestedBagItems[i];
      batch.set(
          col.doc(),
          _stamp(
              BagItem(id: '', title: title, category: cat, order: i).toMap()));
    }
    return batch.commit();
  }

  Future<void> addBagItem(String babyId, String title, BagCategory category) =>
      _sub(babyId, 'bagItems').add(_stamp(BagItem(
        id: '',
        title: title.trim(),
        category: category,
        order: DateTime.now().millisecondsSinceEpoch ~/ 1000,
      ).toMap()));

  Future<void> setBagItemChecked(String babyId, String itemId, bool checked) =>
      _sub(babyId, 'bagItems').doc(itemId).update(_touch({
            'checked': checked,
            'checkedByRole': checked ? _role?.name : null,
          }));

  Future<void> deleteBagItem(String babyId, String itemId) =>
      _sub(babyId, 'bagItems').doc(itemId).delete();

  DocumentReference<Map<String, dynamic>> _birthPlanRef(String babyId) =>
      _sub(babyId, 'plans').doc('birth');

  /// (plan, belge var mı). Belge yoksa boş plan döner.
  Stream<(BirthPlan, bool)> birthPlan(String babyId) => _birthPlanRef(babyId)
      .snapshots()
      .map((d) => (BirthPlan.fromMap(d.data()), d.exists));

  /// İlk kayıtta createdBy yazılır; sonra eşin güncellemesi createdBy'ı
  /// korur (kural bunu ister).
  Future<void> saveBirthPlan(String babyId, BirthPlan plan,
      {required bool exists}) {
    final ref = _birthPlanRef(babyId);
    return exists
        ? ref.update(_touch(plan.toMap()))
        : ref.set(_stamp(plan.toMap()));
  }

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
    final batch = _firestore.batch();
    batch.update(_babiesRef.doc(baby.id),
        _touch({...updated.toMap(), 'birth': info.toMap()}));
    if (info.hasMeasurements) {
      batch.set(
          _sub(baby.id, 'growth').doc(),
          _stamp({
            'babyId': baby.id,
            'date': Timestamp.fromDate(birthDate),
            'weight': info.weightKg,
            'height': info.lengthCm,
            'headCircumference': info.headCm,
            'atBirth': true,
          }));
    }
    _updateBaby(updated);
    await batch.commit();
  }
}
