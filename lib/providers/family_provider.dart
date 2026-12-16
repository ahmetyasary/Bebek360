import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../data/db.dart';
import '../models/family.dart';

/// Açılış akışını belirler (RootGate):
/// loading → signedOut (giriş) → noFamily (aile kur / katıl) → ready (ana ekran)
enum FamilyStatus { loading, signedOut, noFamily, ready }

/// Kullanıcının dahil olduğu aile (kullanıcı başına tek aile).
///
/// Üyelik ve aile satırları Realtime ile dinlenir: eş koda katıldığında davet
/// eden tarafta ekran anında güncellenir; aileden çıkarılan kişi kurulum
/// ekranına düşer. Son bilinen aile cihazda saklanır (çevrimdışı açılış).
class FamilyProvider with ChangeNotifier {
  FamilyProvider({Db? db}) : _db = db ?? Db.instance {
    _authSub = _auth.onAuthStateChange.listen((s) => _onUser(s.session?.user));
    _onUser(_auth.currentUser);
  }

  final Db _db;
  SupabaseClient get _client => _db.client;
  GoTrueClient get _auth => _client.auth;

  StreamSubscription<AuthState>? _authSub;
  RealtimeChannel? _channel;
  Timer? _debounce;

  FamilyStatus _status = FamilyStatus.loading;
  Family? _family;
  User? _user;
  Object? _error;
  bool _started = false;

  FamilyStatus get status => _status;
  Family? get family => _family;
  String? get familyId => _family?.id;
  String? get uid => _user?.id;

  /// Aile yüklenemediyse hata (RootGate'te gösterilir).
  Object? get error => _error;

  /// Bu cihazdaki kullanıcının aile içindeki kaydı (rol, ad).
  FamilyMember? get me => _user == null ? null : _family?.member(_user!.id);

  /// Kurulum ekranında ad alanını önceden doldurmak için.
  String get suggestedName => _user?.email?.split('@').first ?? '';

  String get _cacheKey => 'family.${_user?.id}';

  Future<void> _onUser(User? user) async {
    // Oturum yenilemesi vb. aynı kullanıcıyla tekrar gelir: yeniden yükleme yok.
    if (_started && user?.id == _user?.id) return;
    _started = true;
    _user = user;
    _family = null;
    _error = null;
    await _unsubscribe();
    _db.uid = user?.id;
    _db.role = null;
    _db.outbox.bindUser(user?.id);

    if (user == null) {
      _setStatus(FamilyStatus.signedOut);
      return;
    }
    _setStatus(FamilyStatus.loading);
    _restoreCache();
    _subscribe();
    await _load();
  }

  /// Çevrimdışı açılışta son bilinen aileyle devam edilir.
  void _restoreCache() {
    final raw = _db.prefs.getString(_cacheKey);
    if (raw == null) return;
    try {
      final j = jsonDecode(raw) as Map<String, dynamic>;
      _apply(Family.fromRows(
        (j['family'] as Map).cast<String, dynamic>(),
        [for (final m in j['members'] as List) (m as Map).cast<String, dynamic>()],
      ));
    } catch (_) {}
  }

  Future<void> _load() async {
    final user = _user;
    if (user == null) return;
    try {
      final mine = await _client
          .from('family_members')
          .select('family_id')
          .eq('user_id', user.id)
          .maybeSingle()
          .timeout(const Duration(seconds: 15));
      if (user.id != _user?.id) return;
      if (mine == null) {
        _family = null;
        _db.role = null;
        await _db.prefs.remove(_cacheKey);
        _setStatus(FamilyStatus.noFamily);
        return;
      }
      final fid = mine['family_id'] as String;
      final familyRow = await _client
          .from('families')
          .select()
          .eq('id', fid)
          .single()
          .timeout(const Duration(seconds: 15));
      final memberRows = await _client
          .from('family_members')
          .select()
          .eq('family_id', fid)
          .timeout(const Duration(seconds: 15));
      if (user.id != _user?.id) return;
      _apply(Family.fromRows(familyRow, memberRows));
      unawaited(_db.prefs.setString(
          _cacheKey, jsonEncode({'family': familyRow, 'members': memberRows})));
    } catch (e, st) {
      debugPrint('Aile yüklenemedi: $e\n$st');
      // Önbellekte aile varsa onunla devam edilir; yoksa RootGate tekrar
      // deneme gösterir (kurulum ekranına düşmesin).
      if (_family == null) {
        _error = e;
        notifyListeners();
      }
      _debounce?.cancel();
      _debounce = Timer(const Duration(seconds: 15), _load);
    }
  }

  void _apply(Family f) {
    _family = f;
    _db.role = f.member(_user!.id)?.role.name;
    _setStatus(FamilyStatus.ready);
  }

  void _subscribe() {
    void soon(PostgresChangePayload _) {
      _debounce?.cancel();
      _debounce = Timer(const Duration(milliseconds: 300), _load);
    }

    _channel = _client
        .channel('family-${_user!.id}')
        .onPostgresChanges(
            event: PostgresChangeEvent.all,
            schema: 'public',
            table: 'family_members',
            callback: soon)
        .onPostgresChanges(
            event: PostgresChangeEvent.all,
            schema: 'public',
            table: 'families',
            callback: soon)
        .subscribe();
  }

  Future<void> _unsubscribe() async {
    _debounce?.cancel();
    final ch = _channel;
    _channel = null;
    if (ch != null) await _client.removeChannel(ch);
  }

  Future<void> retry() async {
    _error = null;
    notifyListeners();
    await _load();
  }

  void _setStatus(FamilyStatus s) {
    _status = s;
    _error = null;
    notifyListeners();
  }

  /// RPC çağrısı; fonksiyonların Türkçe hata mesajı kullanıcıya gösterilir.
  Future<dynamic> _rpc(String fn, [Map<String, dynamic>? params]) async {
    if (_auth.currentUser == null) {
      throw const FamilyException('Oturum bulunamadı');
    }
    try {
      return await _client
          .rpc(fn, params: params)
          .timeout(const Duration(seconds: 15));
    } on PostgrestException catch (e) {
      throw FamilyException(e.message);
    } on TimeoutException {
      throw const FamilyException(
          'Sunucuya ulaşılamadı, bağlantını kontrol et');
    }
  }

  /// Yeni aile kurar; kurucu ilk üyedir.
  Future<void> createFamily({
    required ParentRole role,
    required String displayName,
  }) async {
    await _rpc('create_family', {
      'p_role': role.name,
      'p_display_name': displayName.trim(),
    });
    await _load();
  }

  /// Davet koduyla mevcut aileye katılır (kod kullanılınca silinir).
  Future<void> joinWithCode(
    String rawCode, {
    required ParentRole role,
    required String displayName,
  }) async {
    final code = InviteCode.normalize(rawCode);
    if (!InviteCode.isValid(code)) {
      throw const FamilyException('Kod 6 karakter olmalı');
    }
    await _rpc('join_family', {
      'p_code': code,
      'p_role': role.name,
      'p_display_name': displayName.trim(),
    });
    await _load();
  }

  /// Geçerli davet kodunu döndürür; yoksa ya da süresi dolduysa yenisini üretir.
  Future<FamilyInvite> ensureInvite({bool forceNew = false}) async {
    final f = _family;
    if (f == null) throw const FamilyException('Önce bir aile kurulmalı');
    final rows = await _rpc('ensure_invite', {'p_force': forceNew}) as List;
    if (rows.isEmpty) {
      throw const FamilyException('Kod üretilemedi, tekrar deneyin');
    }
    return FamilyInvite.fromMap(
        {...(rows.first as Map).cast<String, dynamic>(), 'family_id': f.id});
  }

  /// Kurucu diğer üyeyi çıkarır ya da üye kendisi ayrılır; kurucu çıkarılamaz.
  /// Aktif davet kodu da silinir. Kayıtlar silinmez, aileye kalır.
  Future<void> removeMember(String memberUid) async {
    final f = _family;
    if (f == null) throw const FamilyException('Aile bulunamadı');
    if (memberUid == f.createdBy) {
      throw const FamilyException('Aileyi kuran kişi çıkarılamaz');
    }
    await _rpc('remove_member', {'p_user': memberUid});
    await _load();
  }

  @override
  void dispose() {
    _authSub?.cancel();
    _unsubscribe();
    super.dispose();
  }
}

class FamilyException implements Exception {
  final String message;
  const FamilyException(this.message);
  @override
  String toString() => message;
}
