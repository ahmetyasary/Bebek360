import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import '../models/family.dart';

/// Açılış akışını belirler (RootGate):
/// loading → signedOut (giriş) → noFamily (aile kur / katıl) → ready (ana ekran)
enum FamilyStatus { loading, signedOut, noFamily, ready }

/// Kullanıcının dahil olduğu aile. MVP: kullanıcı başına tek aile.
///
/// Aile belgesi canlı dinlenir; eş koda katıldığında davet eden tarafta
/// ekran anında güncellenir.
class FamilyProvider with ChangeNotifier {
  final FirebaseAuth _auth;
  final FirebaseFirestore _db;

  StreamSubscription<User?>? _authSub;
  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _familySub;

  FamilyStatus _status = FamilyStatus.loading;
  Family? _family;
  User? _user;

  FamilyProvider({FirebaseAuth? auth, FirebaseFirestore? db})
      : _auth = auth ?? FirebaseAuth.instance,
        _db = db ?? FirebaseFirestore.instance {
    _authSub = _auth.authStateChanges().listen(_onAuthChanged);
  }

  FamilyStatus get status => _status;
  Family? get family => _family;
  String? get familyId => _family?.id;
  String? get uid => _user?.uid;

  /// Bu cihazdaki kullanıcının aile içindeki kaydı (rol, ad).
  FamilyMember? get me => _user == null ? null : _family?.member(_user!.uid);

  /// Kurulum ekranında ad alanını önceden doldurmak için.
  String get suggestedName {
    final u = _user;
    if (u == null) return '';
    if ((u.displayName ?? '').trim().isNotEmpty) return u.displayName!.trim();
    return u.email?.split('@').first ?? '';
  }

  CollectionReference<Map<String, dynamic>> get _families =>
      _db.collection('families');
  CollectionReference<Map<String, dynamic>> get _invites =>
      _db.collection('invites');

  Future<void> _onAuthChanged(User? user) async {
    await _familySub?.cancel();
    _familySub = null;
    _user = user;
    _family = null;

    if (user == null) {
      _setStatus(FamilyStatus.signedOut);
      return;
    }

    _setStatus(FamilyStatus.loading);
    try {
      final q = await _families
          .where('memberIds', arrayContains: user.uid)
          .limit(1)
          .get();
      if (q.docs.isEmpty) {
        _setStatus(FamilyStatus.noFamily);
      } else {
        _listen(q.docs.first.id);
      }
    } catch (e, st) {
      debugPrint('Aile yüklenemedi: $e\n$st');
      // Çevrimdışı vb. durumda kurulum ekranına düşmesin diye loading'de kalır;
      // RootGate tekrar deneme butonu gösterir.
      _error = e;
      notifyListeners();
    }
  }

  Object? _error;

  /// Aile sorgusu başarısız olduysa hata (RootGate'te gösterilir).
  Object? get error => _error;

  Future<void> retry() async {
    _error = null;
    await _onAuthChanged(_auth.currentUser);
  }

  void _listen(String familyId) {
    _familySub = _families.doc(familyId).snapshots().listen((snap) {
      final data = snap.data();
      // Belge silindiyse ya da kullanıcı aileden çıkarıldıysa.
      if (data == null || !(data['memberIds'] as List).contains(uid)) {
        _family = null;
        _setStatus(FamilyStatus.noFamily);
        return;
      }
      _family = Family.fromMap(snap.id, data);
      _setStatus(FamilyStatus.ready);
    }, onError: (Object e) {
      // Aileden çıkarılan kişi artık okuyamaz: izin hatası = aile yok.
      if (e is FirebaseException && e.code == 'permission-denied') {
        _familySub?.cancel();
        _familySub = null;
        _family = null;
        _setStatus(FamilyStatus.noFamily);
        return;
      }
      debugPrint('Aile dinleme hatası: $e');
      _error = e;
      notifyListeners();
    });
  }

  void _setStatus(FamilyStatus s) {
    _status = s;
    _error = null;
    notifyListeners();
  }

  User _requireUser() {
    final u = _auth.currentUser;
    if (u == null) throw const FamilyException('Oturum bulunamadı');
    return u;
  }

  /// Yeni aile kurar; kurucu ilk üyedir.
  Future<void> createFamily({
    required ParentRole role,
    required String displayName,
  }) async {
    final user = _requireUser();
    final ref = _families.doc();
    await ref.set({
      'createdBy': user.uid,
      'createdAt': FieldValue.serverTimestamp(),
      'memberIds': [user.uid],
      'members': {
        user.uid: FamilyMember(
                uid: user.uid, role: role, displayName: displayName.trim())
            .toMap(),
      },
      'activeInviteCode': null,
    });
    _listen(ref.id);
  }

  /// Davet koduyla mevcut aileye katılır.
  ///
  /// Katılan kişi aile belgesini katılmadan önce okuyamaz (kural gereği);
  /// bu yüzden okuma yapmadan arrayUnion ile kendini ekler. Kural, davet
  /// belgesinin bu aileye ait ve süresi geçmemiş olduğunu doğrular.
  Future<void> joinWithCode(
    String rawCode, {
    required ParentRole role,
    required String displayName,
  }) async {
    final user = _requireUser();
    final code = InviteCode.normalize(rawCode);
    if (!InviteCode.isValid(code)) {
      throw const FamilyException('Kod 6 karakter olmalı');
    }

    final snap = await _invites.doc(code).get();
    if (!snap.exists) throw const FamilyException('Bu kod bulunamadı');
    final invite = FamilyInvite.fromMap(code, snap.data()!);
    if (invite.isExpired()) {
      throw const FamilyException(
          'Bu kodun süresi dolmuş, eşinden yeni kod iste');
    }

    await _families.doc(invite.familyId).update({
      'memberIds': FieldValue.arrayUnion([user.uid]),
      'members.${user.uid}': FamilyMember(
              uid: user.uid, role: role, displayName: displayName.trim())
          .toMap(),
      'joinCode': code,
    });
    _listen(invite.familyId);
  }

  /// Geçerli davet kodunu döndürür; yoksa ya da süresi dolduysa yenisini üretir.
  Future<FamilyInvite> ensureInvite({bool forceNew = false}) async {
    final user = _requireUser();
    final f = _family;
    if (f == null) throw const FamilyException('Önce bir aile kurulmalı');

    if (!forceNew && f.activeInviteCode != null) {
      final snap = await _invites.doc(f.activeInviteCode).get();
      if (snap.exists) {
        final inv = FamilyInvite.fromMap(snap.id, snap.data()!);
        if (!inv.isExpired()) return inv;
      }
    }

    final expiresAt = DateTime.now().add(InviteCode.validFor);
    // Çakışma ihtimali çok düşük ama yine de kontrol et.
    for (var attempt = 0; attempt < 5; attempt++) {
      final code = InviteCode.generate();
      final ref = _invites.doc(code);
      try {
        await _db.runTransaction((tx) async {
          final existing = await tx.get(ref);
          if (existing.exists) throw const _CodeTaken();
          tx.set(ref, {
            'familyId': f.id,
            'createdBy': user.uid,
            'createdAt': FieldValue.serverTimestamp(),
            'expiresAt': Timestamp.fromDate(expiresAt),
          });
          tx.update(_families.doc(f.id), {'activeInviteCode': code});
          if (f.activeInviteCode != null) {
            tx.delete(_invites.doc(f.activeInviteCode));
          }
        });
        return FamilyInvite(code: code, familyId: f.id, expiresAt: expiresAt);
      } on _CodeTaken {
        continue;
      }
    }
    throw const FamilyException('Kod üretilemedi, tekrar deneyin');
  }

  /// Kurucu diğer üyeyi çıkarır ya da üye kendisi ayrılır (kurallar:
  /// validRemoval). Aktif davet kodu da silinir; çıkarılan eski kodla dönemez.
  /// Kayıtlar silinmez, aileye kalır.
  Future<void> removeMember(String memberUid) async {
    _requireUser();
    final f = _family;
    if (f == null) throw const FamilyException('Aile bulunamadı');
    if (memberUid == f.createdBy) {
      throw const FamilyException('Aileyi kuran kişi çıkarılamaz');
    }
    final batch = _db.batch();
    final code = f.activeInviteCode;
    if (code != null) batch.delete(_invites.doc(code));
    batch.update(_families.doc(f.id), {
      'memberIds': FieldValue.arrayRemove([memberUid]),
      'members.$memberUid': FieldValue.delete(),
      if (code != null) 'activeInviteCode': FieldValue.delete(),
    });
    await batch.commit();
  }

  @override
  void dispose() {
    _authSub?.cancel();
    _familySub?.cancel();
    super.dispose();
  }
}

class FamilyException implements Exception {
  final String message;
  const FamilyException(this.message);
  @override
  String toString() => message;
}

class _CodeTaken implements Exception {
  const _CodeTaken();
}
