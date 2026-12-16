import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import '../models/baby.dart';
import '../models/diaper.dart';
import '../models/family.dart';
import '../models/feeding.dart';
import '../models/growth.dart';
import '../models/kick_session.dart';
import '../models/moment.dart';
import '../models/sleep.dart';
import '../models/vaccine.dart';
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
    notifyListeners();
  }

  Future<void> loadBabies() async {
    final familyId = _familyId;
    if (familyId == null) return;
    _loading = true;
    notifyListeners();

    try {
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
          : _babies.firstWhere((b) => b.id == _selectedBaby?.id,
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
    _selectedBaby ??= baby;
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
  Future<void> deleteBaby(String babyId) async {
    await _babiesRef.doc(babyId).delete();
    _babies.removeWhere((baby) => baby.id == babyId);
    if (_selectedBaby?.id == babyId) {
      _selectedBaby = _babies.isNotEmpty ? _babies.first : null;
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
}
