import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

/// Firebase Auth hatalarını kullanıcıya gösterilecek Türkçe metne çevirir.
/// Ham hata yalnızca debug konsoluna yazılır.
String authErrorMessage(Object error) {
  debugPrint('Auth hatası: $error');
  if (error is! FirebaseAuthException) {
    return 'Beklenmeyen bir hata oluştu. Lütfen tekrar deneyin.';
  }
  switch (error.code) {
    case 'invalid-email':
      return 'E-posta adresi geçerli değil.';
    case 'user-disabled':
      return 'Bu hesap devre dışı bırakılmış.';
    case 'user-not-found':
    case 'wrong-password':
    case 'invalid-credential':
      return 'E-posta ya da şifre hatalı.';
    case 'email-already-in-use':
      return 'Bu e-posta ile zaten bir hesap var. Giriş yapmayı deneyin.';
    case 'weak-password':
      return 'Şifre çok zayıf. En az 6 karakter kullanın.';
    case 'too-many-requests':
      return 'Çok fazla deneme yapıldı. Biraz sonra tekrar deneyin.';
    case 'network-request-failed':
      return 'İnternet bağlantısı yok gibi görünüyor.';
    case 'operation-not-allowed':
      // Firebase konsolunda e-posta/şifre girişi kapalı (geliştirici hatası).
      return 'E-posta ile giriş şu an kullanılamıyor.'
          '${kDebugMode ? ' (Firebase konsolunda Email/Password sağlayıcısını aç.)' : ''}';
    case 'requires-recent-login':
      return 'Bu işlem için yeniden giriş yapmanız gerekiyor.';
    default:
      return 'Bir hata oluştu (${error.code}). Lütfen tekrar deneyin.';
  }
}
