import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Supabase Auth hatalarını kullanıcıya gösterilecek Türkçe metne çevirir.
/// Ham hata yalnızca debug konsoluna yazılır.
String authErrorMessage(Object error) {
  debugPrint('Auth hatası: $error');
  if (error is SocketException || error is TimeoutException ||
      error is AuthRetryableFetchException) {
    return 'İnternet bağlantısı yok gibi görünüyor.';
  }
  if (error is AuthWeakPasswordException) {
    return 'Şifre çok zayıf. En az 6 karakter kullanın.';
  }
  if (error is! AuthException) {
    return 'Beklenmeyen bir hata oluştu. Lütfen tekrar deneyin.';
  }
  switch (error.code) {
    case 'invalid_credentials':
      return 'E-posta ya da şifre hatalı.';
    case 'email_not_confirmed':
      return 'E-posta adresin henüz onaylanmamış. Gelen kutunu kontrol et.';
    case 'user_already_exists':
    case 'email_exists':
      return 'Bu e-posta ile zaten bir hesap var. Giriş yapmayı deneyin.';
    case 'weak_password':
      return 'Şifre çok zayıf. En az 6 karakter kullanın.';
    case 'email_address_invalid':
    case 'validation_failed':
      return 'E-posta adresi geçerli değil.';
    case 'over_request_rate_limit':
    case 'over_email_send_rate_limit':
      return 'Çok fazla deneme yapıldı. Biraz sonra tekrar deneyin.';
    case 'user_banned':
      return 'Bu hesap devre dışı bırakılmış.';
    case 'signup_disabled':
    case 'email_provider_disabled':
      return 'E-posta ile kayıt şu an kullanılamıyor.';
    case 'reauthentication_needed':
      return 'Bu işlem için yeniden giriş yapmanız gerekiyor.';
    default:
      return 'Bir hata oluştu (${error.code ?? error.statusCode}). Lütfen tekrar deneyin.';
  }
}
