import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../services/photo_service.dart';

/// E-posta/şifre ile giriş (Supabase Auth). Oturum cihazda kalıcıdır;
/// kullanıcı çıkış yapana kadar yeniden giriş gerekmez.
class AuthProvider with ChangeNotifier {
  final SharedPreferences _prefs;
  GoTrueClient get _auth => Supabase.instance.client.auth;
  bool _isLoading = false;
  bool _rememberMe = false;

  AuthProvider(this._prefs) {
    _rememberMe = _prefs.getBool('rememberMe') ?? false;
    // Eski sürümler şifreyi düz metin saklıyordu; varsa sil.
    _prefs.remove('password');
  }

  /// "Beni hatırla" açıkken giriş ekranında doldurulacak e-posta.
  /// Şifre hiçbir zaman saklanmaz.
  String? get rememberedEmail => _rememberMe ? _prefs.getString('email') : null;

  User? get currentUser => _auth.currentUser;
  bool get isLoggedIn => _auth.currentSession != null;
  bool get isLoading => _isLoading;
  bool get rememberMe => _rememberMe;

  void setRememberMe(bool value) {
    _rememberMe = value;
    _prefs.setBool('rememberMe', value);
    if (!value) _prefs.remove('email');
    notifyListeners();
  }

  Future<T> _busy<T>(Future<T> Function() f) async {
    _isLoading = true;
    notifyListeners();
    try {
      return await f();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> signIn(String email, String password) => _busy(() async {
        await _auth.signInWithPassword(email: email, password: password);
        if (_rememberMe) {
          await _prefs.setString('email', email);
        } else {
          await _prefs.remove('email');
        }
      });

  /// Yalnız açık rıza verildikten sonra çağrılır. E-posta onayı açıksa oturum açılmaz ([isLoggedIn] false kalır).
  Future<void> signUp(String email, String password) =>
      _busy(() => _auth.signUp(
            email: email,
            password: password,
            // Kayıt ekranındaki açık rızanın zamanı.
            data: {'consent_at': DateTime.now().toUtc().toIso8601String()},
          ));

  Future<void> signOut() async {
    await _auth.signOut();
    notifyListeners();
  }

  Future<void> resetPassword(String email) =>
      _busy(() => _auth.resetPasswordForEmail(email));

  Future<void> updatePassword(String newPassword) =>
      _busy(() => _auth.updateUser(UserAttributes(password: newPassword)));

  /// Hesabı siler (supabase: delete_my_account). Ailede tek kişiysen aile,
  /// kayıtlar ve fotoğraflar da silinir; eşin varsa kayıtlar ailede kalır.
  Future<void> deleteAccount() => _busy(() async {
        final client = Supabase.instance.client;
        // Üyeleri sunucudan oku: cihazdaki aile bilgisi eski olabilir ve eşin
        // fotoğrafları yanlışlıkla silinmemeli (RLS yalnız kendi aileni verir).
        final members =
            await client.from('family_members').select('family_id');
        if (members.length == 1) {
          // SQL depodaki dosyaları silmez; hesap gidince erişim de kalmaz.
          await PhotoService.instance
              .deleteFamilyPhotos(members.single['family_id'] as String);
        }
        await client.rpc('delete_my_account');
        await _auth.signOut();
        await _clearDevice();
      });

  /// Silinen hesabın bu cihazdaki kopyaları (kayıt önbelleği, bekleyen
  /// yazmalar, yarım tekme sayımı, e-posta). Tema ve dil kalır.
  Future<void> _clearDevice() async {
    const prefixes = [
      'lq.',
      'outbox.',
      'family.',
      'selectedBaby.',
      'kickDraft.',
    ];
    for (final key in _prefs.getKeys().toList()) {
      if (key == 'email' || prefixes.any(key.startsWith)) {
        await _prefs.remove(key);
      }
    }
  }
}
